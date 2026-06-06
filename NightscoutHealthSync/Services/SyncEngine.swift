import Foundation
import SwiftData

@MainActor
final class SyncEngine {
    private let modelContainer: ModelContainer
    private let settings: SyncSettingsSnapshot
    private let healthKit: HealthKitSyncService

    init(
        modelContainer: ModelContainer,
        settings: SyncSettingsSnapshot,
        healthKit: HealthKitSyncService = HealthKitSyncService()
    ) {
        self.modelContainer = modelContainer
        self.settings = settings
        self.healthKit = healthKit
    }

    func run(range: DateInterval, trigger: SyncTrigger) async -> SyncRunResult {
        let context = ModelContext(modelContainer)
        let logger = SyncLogger(modelContext: context)
        let startedAt = Date()
        var result = SyncRunResult()

        do {
            try validateSettings()
            logger.log(.info, category: "Sync", "\(trigger.title) gestartet.")

            guard healthKit.isProtectedDataAvailable else {
                result.status = .deferred
                logger.log(
                    .warning,
                    category: "HealthKit",
                    "Sync verschoben.",
                    details: "Geschützte Gesundheitsdaten sind momentan nicht verfügbar. Der nächste automatische Lauf versucht es erneut."
                )
                saveStatistic(startedAt: startedAt, trigger: trigger, result: result, in: context)
                return result
            }

            try await healthKit.requestAuthorization(for: settings.selectedDataTypes)

            let client = NightscoutClient(
                configuration: NightscoutClientConfiguration(
                    baseURLString: settings.baseURLString,
                    authMethod: settings.authMethod,
                    credential: settings.credential,
                    allowHTTPForLocalTesting: settings.allowHTTPForLocalTesting
                )
            )

            let status = try await client.fetchStatus()
            let preferredUnit = status.glucoseUnit
            var candidates: [HealthKitImportCandidate] = []

            for chunk in chunks(in: range, maximumDays: 14) {
                if settings.selectedDataTypes.contains(.glucose) {
                    let entries = try await client.fetchEntries(from: chunk.start, to: chunk.end)
                    candidates.append(contentsOf: NightscoutMapper.glucoseCandidates(from: entries, preferredUnit: preferredUnit))
                }

                if settings.selectedDataTypes.contains(.carbohydrates)
                    || settings.selectedDataTypes.contains(.bolusInsulin)
                    || settings.selectedDataTypes.contains(.basalInsulin) {
                    let treatments = try await client.fetchTreatments(from: chunk.start, to: chunk.end)
                    candidates.append(contentsOf: NightscoutMapper.treatmentCandidates(from: treatments, selectedDataTypes: settings.selectedDataTypes))
                }
            }

            let uniqueCandidates = deduplicated(candidates)
            var stoppedForProtectedHealthData = false
            logger.log(
                .info,
                category: "Nightscout",
                "\(uniqueCandidates.count) Kandidaten aus Nightscout geladen.",
                details: "Zeitraum: \(range.start) bis \(range.end)"
            )

            for candidate in uniqueCandidates.sorted(by: { $0.startDate < $1.startDate }) {
                do {
                    let outcome = try await healthKit.importCandidate(candidate)
                    switch outcome {
                    case .imported(let uuid):
                        result.addImported(candidate.dataType)
                        upsertRecord(for: candidate, healthKitUUID: uuid, in: context)
                    case .corrected(let uuid):
                        result.correctedEntries += 1
                        result.addImported(candidate.dataType)
                        upsertRecord(for: candidate, healthKitUUID: uuid, in: context)
                    case .skippedDuplicate:
                        result.skippedDuplicates += 1
                    }
                } catch {
                    if isProtectedHealthDataInaccessible(error) || !healthKit.isProtectedDataAvailable {
                        stoppedForProtectedHealthData = true
                        result.status = result.totalImported > 0 ? .partial : .deferred
                        logger.log(
                            .warning,
                            category: "HealthKit",
                            "Sync pausiert.",
                            details: "\(candidate.externalKey): Geschützte Gesundheitsdaten wurden unzugänglich. Bereits importierte Daten bleiben erhalten; der nächste Lauf setzt fort."
                        )
                        break
                    }

                    result.failedEntries += 1
                    logger.log(
                        .warning,
                        category: "HealthKit",
                        "Ein Datensatz konnte nicht importiert werden.",
                        details: "\(candidate.externalKey): \(error.localizedDescription)"
                    )
                }
            }

            if stoppedForProtectedHealthData {
                result.status = result.totalImported > 0 ? .partial : .deferred
            } else if result.failedEntries > 0 {
                result.status = result.totalImported > 0 ? .partial : .failed
            }

            saveStatistic(startedAt: startedAt, trigger: trigger, result: result, in: context)

            logger.log(
                logLevel(for: result.status),
                category: "Sync",
                completionMessage(for: result)
            )
        } catch {
            if isProtectedHealthDataInaccessible(error) || !healthKit.isProtectedDataAvailable {
                result.status = .deferred
                logger.log(
                    .warning,
                    category: "HealthKit",
                    "Sync verschoben.",
                    details: "Geschützte Gesundheitsdaten sind momentan nicht verfügbar. Der nächste automatische Lauf versucht es erneut."
                )
                saveStatistic(startedAt: startedAt, trigger: trigger, result: result, in: context)
                return result
            }

            result.status = .failed
            result.failedEntries += 1
            logger.log(.error, category: "Sync", "Sync fehlgeschlagen.", details: error.localizedDescription)
            saveStatistic(startedAt: startedAt, trigger: trigger, result: result, in: context)
        }

        return result
    }

    private func validateSettings() throws {
        guard !settings.baseURLString.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw NightscoutClientError.missingURL
        }
        guard settings.credential?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false else {
            throw NightscoutClientError.missingCredential
        }
        guard !settings.selectedDataTypes.isEmpty else {
            throw NightscoutClientError.badResponse(-1, "Kein Datentyp ausgewählt.")
        }
    }

    private func chunks(in interval: DateInterval, maximumDays: Int) -> [DateInterval] {
        var chunks: [DateInterval] = []
        let maximumInterval = TimeInterval(maximumDays * 86_400)
        var start = interval.start

        while start < interval.end {
            let end = min(start.addingTimeInterval(maximumInterval), interval.end)
            chunks.append(DateInterval(start: start, end: end))
            start = end
        }

        return chunks
    }

    private func deduplicated(_ candidates: [HealthKitImportCandidate]) -> [HealthKitImportCandidate] {
        var seen = Set<String>()
        var unique: [HealthKitImportCandidate] = []
        for candidate in candidates {
            guard !seen.contains(candidate.externalKey) else { continue }
            seen.insert(candidate.externalKey)
            unique.append(candidate)
        }
        return unique
    }

    private func isProtectedHealthDataInaccessible(_ error: Error) -> Bool {
        let description = (error as NSError).localizedDescription.lowercased()
        return description.contains("protected health data")
            || description.contains("geschützte gesundheitsdaten")
            || (description.contains("protected") && description.contains("inaccessible"))
    }

    private func saveStatistic(
        startedAt: Date,
        trigger: SyncTrigger,
        result: SyncRunResult,
        in context: ModelContext
    ) {
        let statistic = SyncStatistic(
            startedAt: startedAt,
            endedAt: Date(),
            trigger: trigger,
            result: result
        )
        context.insert(statistic)
        try? context.save()
    }

    private func logLevel(for status: SyncRunStatus) -> SyncLogLevel {
        switch status {
        case .success:
            .info
        case .partial, .deferred:
            .warning
        case .failed:
            .error
        }
    }

    private func completionMessage(for result: SyncRunResult) -> String {
        switch result.status {
        case .deferred:
            "Sync verschoben: HealthKit-Daten sind derzeit geschützt."
        case .failed:
            "Sync fehlgeschlagen."
        case .partial:
            "Sync teilweise abgeschlossen: \(result.totalImported) importiert, \(result.skippedDuplicates) Duplikate übersprungen."
        case .success:
            "Sync abgeschlossen: \(result.totalImported) importiert, \(result.skippedDuplicates) Duplikate übersprungen."
        }
    }

    private func upsertRecord(
        for candidate: HealthKitImportCandidate,
        healthKitUUID: UUID,
        in context: ModelContext
    ) {
        let externalKey = candidate.externalKey
        var descriptor = FetchDescriptor<ImportedSampleRecord>(
            predicate: #Predicate { record in
                record.externalKey == externalKey
            }
        )
        descriptor.fetchLimit = 1

        let existingRecords = try? context.fetch(descriptor)
        if let record = existingRecords?.first {
            record.healthKitUUIDString = healthKitUUID.uuidString
            record.startDate = candidate.startDate
            record.endDate = candidate.endDate
            record.quantity = candidate.quantity
            record.payloadHash = candidate.payloadHash
            record.updatedAt = Date()
        } else {
            let record = ImportedSampleRecord(
                externalID: candidate.externalID,
                dataType: candidate.dataType,
                healthKitUUID: healthKitUUID,
                startDate: candidate.startDate,
                endDate: candidate.endDate,
                quantity: candidate.quantity,
                payloadHash: candidate.payloadHash
            )
            context.insert(record)
        }
    }
}
