import Foundation
import HealthKit
import UIKit

enum HealthKitImportOutcome {
    case imported(UUID)
    case skippedDuplicate
    case corrected(UUID)
}

enum HealthKitSyncError: LocalizedError {
    case unavailable
    case missingType(HKQuantityTypeIdentifier)

    var errorDescription: String? {
        switch self {
        case .unavailable:
            "HealthKit ist auf diesem Gerät nicht verfügbar."
        case .missingType(let identifier):
            "HealthKit-Datentyp fehlt: \(identifier.rawValue)"
        }
    }
}

@MainActor
final class HealthKitSyncService {
    private let healthStore = HKHealthStore()

    var isHealthDataAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    var isProtectedDataAvailable: Bool {
        UIApplication.shared.isProtectedDataAvailable
    }

    func requestAuthorization(for dataTypes: Set<SyncDataType>) async throws {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthKitSyncError.unavailable
        }

        let writeTypes = try healthTypes(for: dataTypes)
        let readTypes = writeTypes

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            healthStore.requestAuthorization(toShare: writeTypes, read: readTypes) { success, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: HealthKitSyncError.unavailable)
                }
            }
        }
    }

    func importCandidate(_ candidate: HealthKitImportCandidate) async throws -> HealthKitImportOutcome {
        let existingSamples = try await matchingSamples(for: candidate)

        if let exact = existingSamples.first(where: { sample in
            (sample.metadata?[HKMetadataKeyExternalUUID] as? String) == candidate.externalID
        }) {
            if HealthKitDuplicateMatcher.exactPayloadMatches(exact, candidate: candidate) {
                return .skippedDuplicate
            }

            if isOwnedByThisApp(exact) {
                try await delete(exact)
                let savedSample = try await save(candidate.makeSample())
                return .corrected(savedSample.uuid)
            }

            return .skippedDuplicate
        }

        if existingSamples.contains(where: { sample in
            HealthKitDuplicateMatcher.isHeuristicDuplicate(sample, candidate: candidate)
        }) {
            return .skippedDuplicate
        }

        let savedSample = try await save(candidate.makeSample())
        return .imported(savedSample.uuid)
    }

    /// Beginn des jüngsten Eintrags, den diese App für den Datentyp in Apple Health geschrieben hat.
    /// Einträge anderer Apps werden ignoriert. Eigene Einträge sind auch ohne Leserecht sichtbar.
    func latestOwnSampleStartDate(for dataType: SyncDataType) async throws -> Date? {
        let sampleType = try quantityType(for: dataType)
        var predicates = [HKQuery.predicateForObjects(from: HKSource.default())]
        if let reason = insulinDeliveryReason(for: dataType) {
            predicates.append(HKQuery.predicateForObjects(
                withMetadataKey: HKMetadataKeyInsulinDeliveryReason,
                operatorType: .equalTo,
                value: reason.rawValue
            ))
        }
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: predicates)
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)

        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Date?, Error>) in
            let query = HKSampleQuery(
                sampleType: sampleType,
                predicate: predicate,
                limit: 1,
                sortDescriptors: [sort]
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: samples?.first?.startDate)
                }
            }
            healthStore.execute(query)
        }
    }

    /// Ist der Eintrag mit dieser UUID noch in Apple Health vorhanden?
    func containsSample(uuid: UUID, dataType: SyncDataType) async throws -> Bool {
        let sampleType = try quantityType(for: dataType)
        let predicate = HKQuery.predicateForObject(with: uuid)

        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Bool, Error>) in
            let query = HKSampleQuery(
                sampleType: sampleType,
                predicate: predicate,
                limit: 1,
                sortDescriptors: nil
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: !(samples ?? []).isEmpty)
                }
            }
            healthStore.execute(query)
        }
    }

    private func quantityType(for dataType: SyncDataType) throws -> HKQuantityType {
        guard let type = try healthTypes(for: [dataType]).first as? HKQuantityType else {
            throw HealthKitSyncError.unavailable
        }
        return type
    }

    private func insulinDeliveryReason(for dataType: SyncDataType) -> HKInsulinDeliveryReason? {
        switch dataType {
        case .bolusInsulin: .bolus
        case .basalInsulin: .basal
        case .glucose, .carbohydrates: nil
        }
    }

    private func healthTypes(for dataTypes: Set<SyncDataType>) throws -> Set<HKSampleType> {
        var identifiers = Set<HKQuantityTypeIdentifier>()
        for dataType in dataTypes {
            switch dataType {
            case .glucose:
                identifiers.insert(.bloodGlucose)
            case .carbohydrates:
                identifiers.insert(.dietaryCarbohydrates)
            case .bolusInsulin, .basalInsulin:
                identifiers.insert(.insulinDelivery)
            }
        }

        return try Set(identifiers.map { identifier in
            guard let type = HKQuantityType.quantityType(forIdentifier: identifier) else {
                throw HealthKitSyncError.missingType(identifier)
            }
            return type
        })
    }

    private func matchingSamples(for candidate: HealthKitImportCandidate) async throws -> [HKQuantitySample] {
        let start = candidate.startDate.addingTimeInterval(-candidate.duplicateWindow)
        let end = max(candidate.endDate, candidate.startDate).addingTimeInterval(candidate.duplicateWindow)
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)

        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[HKQuantitySample], Error>) in
            let query = HKSampleQuery(
                sampleType: candidate.quantityType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: nil
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: samples as? [HKQuantitySample] ?? [])
                }
            }
            healthStore.execute(query)
        }
    }

    private func save(_ sample: HKQuantitySample) async throws -> HKQuantitySample {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<HKQuantitySample, Error>) in
            healthStore.save(sample) { success, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if success {
                    continuation.resume(returning: sample)
                } else {
                    continuation.resume(throwing: HealthKitSyncError.unavailable)
                }
            }
        }
    }

    private func delete(_ sample: HKQuantitySample) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            healthStore.delete(sample) { success, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: HealthKitSyncError.unavailable)
                }
            }
        }
    }

    private func isOwnedByThisApp(_ sample: HKQuantitySample) -> Bool {
        sample.sourceRevision.source.bundleIdentifier == Bundle.main.bundleIdentifier
    }
}
