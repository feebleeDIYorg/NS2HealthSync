import Foundation
import SwiftData

@MainActor
final class SyncEngine {
    private static let maximumChunkDays = 14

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
        await exclusively(trigger: trigger) {
            await performRun(range: range, trigger: trigger)
        }
    }

    func runClosingGaps(trigger: SyncTrigger, now: Date = Date()) async -> SyncRunResult {
        await exclusively(trigger: trigger) {
            await performClosingGaps(trigger: trigger, now: now)
        }
    }

    /// Stellt sicher, dass nie zwei Syncs gleichzeitig laufen (manuell, Backfill, Kurzbefehl,
    /// Hintergrund). Läuft bereits einer, wird der neue nicht gestartet, sondern mit `.skipped`
    /// beendet. Sonst könnten beide Läufe dieselben Einträge vor dem Speichern als „nicht
    /// vorhanden“ sehen und doppelt in Apple Health schreiben.
    private func exclusively(
        trigger: SyncTrigger,
        _ operation: () async -> SyncRunResult
    ) async -> SyncRunResult {
        let coordinator = SyncCoordinator.shared
        guard coordinator.begin(trigger) else {
            let context = ModelContext(modelContainer)
            let running = coordinator.runningTrigger.map { " (\($0.title))" } ?? ""
            SyncLogger(modelContext: context).log(
                .info,
                category: "Sync",
                "Sync (\(trigger.title)) übersprungen: Es läuft bereits ein Sync\(running)."
            )
            var result = SyncRunResult()
            result.status = .skipped
            return result
        }
        defer { coordinator.end() }
        return await operation()
    }

    private func performRun(range: DateInterval, trigger: SyncTrigger) async -> SyncRunResult {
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

            for chunk in chunks(in: range, maximumDays: Self.maximumChunkDays) {
                try Task.checkCancellation()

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
                    try Task.checkCancellation()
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

            if result.status == .success {
                advanceProgressForCompletedRange(
                    dataTypes: settings.selectedDataTypes,
                    interval: range,
                    successfulRunAt: startedAt,
                    in: context
                )
            }
        } catch {
            if error is CancellationError {
                result.status = result.totalImported > 0 ? .partial : .failed
                logger.log(
                    .warning,
                    category: "Sync",
                    "Sync abgebrochen.",
                    details: "Der Lauf wurde vom System beendet. Der nächste Lauf setzt anhand des gespeicherten Fortschritts fort."
                )
                saveStatistic(startedAt: startedAt, trigger: trigger, result: result, in: context)
                return result
            }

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

    private func performClosingGaps(trigger: SyncTrigger, now: Date) async -> SyncRunResult {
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
            var stoppedForProtectedHealthData = false
            var hadChunkFailure = false

            for dataType in SyncDataType.allCases where settings.selectedDataTypes.contains(dataType) {
                try Task.checkCancellation()

                var stoppedCurrentDataType = false
                let window = await progressWindow(for: dataType, now: now, in: context, logger: logger)
                upsertProgressAttempt(for: dataType, interval: window, in: context)

                logger.log(
                    .info,
                    category: "Sync",
                    "Lückenfenster für \(dataType.title) wird verarbeitet.",
                    details: "Zeitraum: \(window.start) bis \(window.end)"
                )

                for chunk in chunks(in: window, maximumDays: Self.maximumChunkDays) {
                    try Task.checkCancellation()

                    let candidates = try await candidates(
                        for: dataType,
                        in: chunk,
                        client: client,
                        preferredUnit: preferredUnit
                    )
                    logger.log(
                        .info,
                        category: "Nightscout",
                        "\(candidates.count) Kandidaten für \(dataType.title) geladen.",
                        details: "Chunk: \(chunk.start) bis \(chunk.end)"
                    )

                    switch await importCandidates(candidates, result: &result, context: context, logger: logger) {
                    case .completed:
                        advanceProgress(
                            for: dataType,
                            to: chunk.end,
                            attemptedInterval: chunk,
                            successfulRunAt: startedAt,
                            in: context
                        )
                    case .failed:
                        hadChunkFailure = true
                        stoppedCurrentDataType = true
                        break
                    case .protectedDataUnavailable:
                        stoppedForProtectedHealthData = true
                        break
                    case .cancelled:
                        throw CancellationError()
                    }

                    if stoppedCurrentDataType || stoppedForProtectedHealthData {
                        break
                    }
                }

                if stoppedForProtectedHealthData {
                    break
                }
            }

            if stoppedForProtectedHealthData {
                result.status = result.totalImported > 0 ? .partial : .deferred
            } else if result.failedEntries > 0 || hadChunkFailure {
                result.status = result.totalImported > 0 ? .partial : .failed
            }

            saveStatistic(startedAt: startedAt, trigger: trigger, result: result, in: context)

            logger.log(
                logLevel(for: result.status),
                category: "Sync",
                completionMessage(for: result)
            )
        } catch {
            if error is CancellationError {
                result.status = result.totalImported > 0 ? .partial : .failed
                logger.log(
                    .warning,
                    category: "Sync",
                    "Sync abgebrochen.",
                    details: "Der Lauf wurde vom System beendet. Der nächste Lauf setzt anhand des gespeicherten Fortschritts fort."
                )
                saveStatistic(startedAt: startedAt, trigger: trigger, result: result, in: context)
                return result
            }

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

    private enum CandidateImportBatchOutcome {
        case completed
        case failed
        case protectedDataUnavailable
        case cancelled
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

    private func candidates(
        for dataType: SyncDataType,
        in interval: DateInterval,
        client: NightscoutClient,
        preferredUnit: NightscoutGlucoseUnit
    ) async throws -> [HealthKitImportCandidate] {
        switch dataType {
        case .glucose:
            let entries = try await client.fetchEntries(from: interval.start, to: interval.end)
            return deduplicated(NightscoutMapper.glucoseCandidates(from: entries, preferredUnit: preferredUnit))
        case .carbohydrates, .bolusInsulin, .basalInsulin:
            let treatments = try await client.fetchTreatments(from: interval.start, to: interval.end)
            return deduplicated(
                NightscoutMapper.treatmentCandidates(from: treatments, selectedDataTypes: [dataType])
            )
        }
    }

    private func importCandidates(
        _ candidates: [HealthKitImportCandidate],
        result: inout SyncRunResult,
        context: ModelContext,
        logger: SyncLogger
    ) async -> CandidateImportBatchOutcome {
        var hasFailures = false

        for candidate in candidates.sorted(by: { $0.startDate < $1.startDate }) {
            if Task.isCancelled {
                return .cancelled
            }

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
                    result.status = result.totalImported > 0 ? .partial : .deferred
                    logger.log(
                        .warning,
                        category: "HealthKit",
                        "Sync pausiert.",
                        details: "\(candidate.externalKey): Geschützte Gesundheitsdaten wurden unzugänglich. Bereits importierte Daten bleiben erhalten; der nächste Lauf setzt fort."
                    )
                    return .protectedDataUnavailable
                }

                hasFailures = true
                result.failedEntries += 1
                logger.log(
                    .warning,
                    category: "HealthKit",
                    "Ein Datensatz konnte nicht importiert werden.",
                    details: "\(candidate.externalKey): \(error.localizedDescription)"
                )
            }
        }

        return hasFailures ? .failed : .completed
    }

    private func progressWindow(
        for dataType: SyncDataType,
        now: Date,
        in context: ModelContext,
        logger: SyncLogger
    ) async -> DateInterval {
        let progress = progressRecord(for: dataType, in: context)
        let lastProcessed = progress?.lastFullyProcessedNightscoutDate

        // Abgleich mit Apple Health: Nur Einträge dieser App zählen. Schlägt eine Abfrage fehl
        // (z. B. gesperrtes Gerät), gilt der gespeicherte Fortschritt unverändert.
        let latestOwnSampleStart = try? await healthKit.latestOwnSampleStartDate(for: dataType)
        var lastImportedSampleMissing = false
        if lastProcessed != nil,
           let lastRecord = latestImportedRecord(for: dataType, in: context),
           let uuidString = lastRecord.healthKitUUIDString,
           let uuid = UUID(uuidString: uuidString),
           let isPresent = try? await healthKit.containsSample(uuid: uuid, dataType: dataType) {
            lastImportedSampleMissing = !isPresent
        }

        let resolution = GapWindowResolver.resolve(
            lastProcessed: lastProcessed,
            latestOwnHealthSampleStart: latestOwnSampleStart,
            lastImportedSampleMissing: lastImportedSampleMissing,
            now: now
        )

        switch resolution.reason {
        case .progress:
            break
        case .initial:
            logger.log(
                .info,
                category: "Sync",
                "Kein Sync-Fortschritt für \(dataType.title) vorhanden.",
                details: "Initialfenster: \(resolution.window.start) bis \(now)"
            )
        case .resumedFromHealth:
            logger.log(
                .info,
                category: "Sync",
                "Kein Sync-Fortschritt für \(dataType.title) vorhanden, Fortsetzung ab letztem eigenen Health-Eintrag.",
                details: "Zeitraum: \(resolution.window.start) bis \(now)"
            )
        case .healthDataMissing:
            logger.log(
                .warning,
                category: "Sync",
                "Importierte \(dataType.title)-Daten fehlen in Apple Health, sie werden erneut importiert.",
                details: "Zeitraum: \(resolution.window.start) bis \(now)"
            )
        }

        if resolution.resetsProgress {
            resetProgress(for: dataType, to: resolution.window.start, in: context)
        }

        return resolution.window
    }

    private func latestImportedRecord(for dataType: SyncDataType, in context: ModelContext) -> ImportedSampleRecord? {
        let rawValue = dataType.rawValue
        var descriptor = FetchDescriptor<ImportedSampleRecord>(
            predicate: #Predicate { record in
                record.dataTypeRaw == rawValue
            },
            sortBy: [SortDescriptor(\.startDate, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    /// Setzt den Fortschritt zurück und entfernt die Importvermerke ab diesem Zeitpunkt. Werden die
    /// Daten erneut importiert, entstehen neue Vermerke. Sonst würde der fehlende Eintrag bei jedem
    /// Lauf erneut einen Rücksprung auslösen.
    private func resetProgress(for dataType: SyncDataType, to date: Date, in context: ModelContext) {
        if let record = progressRecord(for: dataType, in: context) {
            record.lastFullyProcessedNightscoutDate = date
            record.updatedAt = Date()
        }

        let rawValue = dataType.rawValue
        let descriptor = FetchDescriptor<ImportedSampleRecord>(
            predicate: #Predicate { record in
                record.dataTypeRaw == rawValue && record.startDate >= date
            }
        )
        for record in (try? context.fetch(descriptor)) ?? [] {
            context.delete(record)
        }
        try? context.save()
    }

    private func progressRecord(for dataType: SyncDataType, in context: ModelContext) -> SyncProgressRecord? {
        let rawValue = dataType.rawValue
        var descriptor = FetchDescriptor<SyncProgressRecord>(
            predicate: #Predicate { record in
                record.dataTypeRaw == rawValue
            }
        )
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    private func upsertProgressAttempt(
        for dataType: SyncDataType,
        interval: DateInterval,
        in context: ModelContext
    ) {
        let record = progressRecord(for: dataType, in: context) ?? {
            let record = SyncProgressRecord(dataType: dataType)
            context.insert(record)
            return record
        }()

        record.lastAttemptedFromDate = interval.start
        record.lastAttemptedToDate = interval.end
        record.updatedAt = Date()
        try? context.save()
    }

    private func advanceProgress(
        for dataType: SyncDataType,
        to processedDate: Date,
        attemptedInterval: DateInterval,
        successfulRunAt: Date,
        in context: ModelContext
    ) {
        let record = progressRecord(for: dataType, in: context) ?? {
            let record = SyncProgressRecord(dataType: dataType)
            context.insert(record)
            return record
        }()

        record.lastAttemptedFromDate = attemptedInterval.start
        record.lastAttemptedToDate = attemptedInterval.end
        record.updatedAt = Date()

        if record.lastFullyProcessedNightscoutDate.map({ $0 > processedDate }) != true {
            record.lastFullyProcessedNightscoutDate = processedDate
            record.lastSuccessfulRunAt = successfulRunAt
        }

        try? context.save()
    }

    private func advanceProgressForCompletedRange(
        dataTypes: Set<SyncDataType>,
        interval: DateInterval,
        successfulRunAt: Date,
        in context: ModelContext
    ) {
        for dataType in dataTypes {
            advanceProgress(
                for: dataType,
                to: interval.end,
                attemptedInterval: interval,
                successfulRunAt: successfulRunAt,
                in: context
            )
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
        case .success, .skipped:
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
        case .skipped:
            "Sync übersprungen: Es läuft bereits ein Sync."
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
