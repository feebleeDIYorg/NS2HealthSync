import HealthKit
import Testing
@testable import NightscoutHealthSync

struct HealthKitDuplicateMatcherTests {
    @Test
    func exactPayloadMatchUsesPayloadHash() throws {
        let candidate = try makeCandidate(dataType: .glucose, quantity: 120)
        let sample = candidate.makeSample()

        #expect(HealthKitDuplicateMatcher.exactPayloadMatches(sample, candidate: candidate))
    }

    @Test
    func exactPayloadMismatchDetectsChangedOwnPayload() throws {
        let original = try makeCandidate(dataType: .carbohydrates, quantity: 42)
        let changed = try makeCandidate(dataType: .carbohydrates, quantity: 35)
        let sample = original.makeSample()

        #expect(HealthKitDuplicateMatcher.exactPayloadMatches(sample, candidate: changed) == false)
    }

    @Test
    func heuristicDuplicateMatchesWithinWindowAndTolerance() throws {
        let candidate = try makeCandidate(dataType: .glucose, quantity: 120)
        let sample = HKQuantitySample(
            type: candidate.quantityType,
            quantity: HKQuantity(unit: candidate.unit, doubleValue: 120.1),
            start: candidate.startDate.addingTimeInterval(90),
            end: candidate.endDate.addingTimeInterval(90)
        )

        #expect(HealthKitDuplicateMatcher.isHeuristicDuplicate(sample, candidate: candidate))
    }

    @Test
    func heuristicDuplicateRejectsOutsideWindowOrTolerance() throws {
        let candidate = try makeCandidate(dataType: .carbohydrates, quantity: 20)
        let outsideWindow = HKQuantitySample(
            type: candidate.quantityType,
            quantity: HKQuantity(unit: candidate.unit, doubleValue: 20),
            start: candidate.startDate.addingTimeInterval(candidate.duplicateWindow + 1),
            end: candidate.endDate.addingTimeInterval(candidate.duplicateWindow + 1)
        )
        let outsideTolerance = HKQuantitySample(
            type: candidate.quantityType,
            quantity: HKQuantity(unit: candidate.unit, doubleValue: 20.2),
            start: candidate.startDate,
            end: candidate.endDate
        )

        #expect(HealthKitDuplicateMatcher.isHeuristicDuplicate(outsideWindow, candidate: candidate) == false)
        #expect(HealthKitDuplicateMatcher.isHeuristicDuplicate(outsideTolerance, candidate: candidate) == false)
    }

    @Test
    func insulinHeuristicDuplicateRespectsDeliveryReasonWhenPresent() throws {
        let candidate = try makeCandidate(dataType: .bolusInsulin, quantity: 1.2)
        let basalSample = HKQuantitySample(
            type: candidate.quantityType,
            quantity: HKQuantity(unit: candidate.unit, doubleValue: 1.2),
            start: candidate.startDate,
            end: candidate.endDate,
            metadata: [HKMetadataKeyInsulinDeliveryReason: HKInsulinDeliveryReason.basal.rawValue]
        )

        #expect(HealthKitDuplicateMatcher.isHeuristicDuplicate(basalSample, candidate: candidate) == false)
    }

    private func makeCandidate(dataType: SyncDataType, quantity: Double) throws -> HealthKitImportCandidate {
        let date = try #require(ISO8601DateFormatter().date(from: "2026-05-01T10:00:00Z"))
        let unit: HKUnit = dataType == .carbohydrates ? .gram() : dataType == .glucose ? .nightscoutMilligramsPerDeciliter : .internationalUnit()
        return HealthKitImportCandidate(
            dataType: dataType,
            externalID: "\(dataType.rawValue)-1",
            startDate: date,
            endDate: date,
            quantity: quantity,
            unit: unit,
            sourceEventType: nil,
            sourceSummary: "\(dataType.rawValue)=\(quantity)"
        )
    }
}
