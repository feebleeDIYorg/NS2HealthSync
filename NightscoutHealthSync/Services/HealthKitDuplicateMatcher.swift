import Foundation
import HealthKit

enum HealthKitDuplicateMatcher {
    static func exactPayloadMatches(_ sample: HKQuantitySample, candidate: HealthKitImportCandidate) -> Bool {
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

    static func isHeuristicDuplicate(_ sample: HKQuantitySample, candidate: HealthKitImportCandidate) -> Bool {
        let dateDelta = abs(sample.startDate.timeIntervalSince(candidate.startDate))
        guard dateDelta <= candidate.duplicateWindow else {
            return false
        }

        let quantityDelta = abs(sample.quantity.doubleValue(for: candidate.unit) - candidate.quantity)
        return quantityDelta <= candidate.quantityTolerance
            && insulinReasonMatches(sample, candidate: candidate, requiresExplicitReason: false)
    }

    private static func insulinReasonMatches(
        _ sample: HKQuantitySample,
        candidate: HealthKitImportCandidate,
        requiresExplicitReason: Bool
    ) -> Bool {
        guard let expectedReason = candidate.insulinDeliveryReason else {
            return true
        }
        guard let rawReason = insulinReason(from: sample) else {
            return !requiresExplicitReason
        }
        return rawReason == expectedReason.rawValue
    }

    private static func insulinReason(from sample: HKQuantitySample) -> Int? {
        let value = sample.metadata?[HKMetadataKeyInsulinDeliveryReason]
        if let intValue = value as? Int {
            return intValue
        }
        if let numberValue = value as? NSNumber {
            return numberValue.intValue
        }
        return nil
    }
}
