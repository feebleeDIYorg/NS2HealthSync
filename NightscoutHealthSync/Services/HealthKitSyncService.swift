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
            if sampleMatches(exact, candidate: candidate) {
                return .skippedDuplicate
            }

            if isOwnedByThisApp(exact) {
                try await delete(exact)
                let savedSample = try await save(candidate.makeSample())
                return .corrected(savedSample.uuid)
            }

            return .skippedDuplicate
        }

        if existingSamples.contains(where: { sample in heuristicDuplicate(sample, candidate: candidate) }) {
            return .skippedDuplicate
        }

        let savedSample = try await save(candidate.makeSample())
        return .imported(savedSample.uuid)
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

    private func sampleMatches(_ sample: HKQuantitySample, candidate: HealthKitImportCandidate) -> Bool {
        if let payloadHash = sample.metadata?["NightscoutPayloadHash"] as? String {
            return payloadHash == candidate.payloadHash
        }

        let startMatches = abs(sample.startDate.timeIntervalSince(candidate.startDate)) < 1
        let endMatches = abs(sample.endDate.timeIntervalSince(candidate.endDate)) < 1

        return abs(sample.quantity.doubleValue(for: candidate.unit) - candidate.quantity) <= candidate.quantityTolerance
            && startMatches
            && endMatches
            && insulinReasonMatches(sample, candidate: candidate, requiresExplicitReason: true)
    }

    private func heuristicDuplicate(_ sample: HKQuantitySample, candidate: HealthKitImportCandidate) -> Bool {
        let dateDelta = abs(sample.startDate.timeIntervalSince(candidate.startDate))
        guard dateDelta <= candidate.duplicateWindow else {
            return false
        }

        let quantityDelta = abs(sample.quantity.doubleValue(for: candidate.unit) - candidate.quantity)
        return quantityDelta <= candidate.quantityTolerance
            && insulinReasonMatches(sample, candidate: candidate, requiresExplicitReason: false)
    }

    private func insulinReasonMatches(
        _ sample: HKQuantitySample,
        candidate: HealthKitImportCandidate,
        requiresExplicitReason: Bool
    ) -> Bool {
        guard let expectedReason = candidate.insulinDeliveryReason else {
            return true
        }
        guard let rawReason = sample.metadata?[HKMetadataKeyInsulinDeliveryReason] as? Int else {
            return !requiresExplicitReason
        }
        return rawReason == expectedReason.rawValue
    }

    private func isOwnedByThisApp(_ sample: HKQuantitySample) -> Bool {
        sample.sourceRevision.source.bundleIdentifier == Bundle.main.bundleIdentifier
    }
}
