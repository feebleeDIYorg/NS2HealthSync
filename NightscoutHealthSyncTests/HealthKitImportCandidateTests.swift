import HealthKit
import Testing
@testable import NightscoutHealthSync

struct HealthKitImportCandidateTests {
    @Test
    func buildsExternalKeyAndStablePayloadHash() throws {
        let date = try #require(ISO8601DateFormatter().date(from: "2026-05-01T10:00:00Z"))
        let candidate = HealthKitImportCandidate(
            dataType: .carbohydrates,
            externalID: "meal-1:carbs",
            startDate: date,
            endDate: date,
            quantity: 42,
            unit: .gram(),
            sourceEventType: "Meal Bolus",
            sourceSummary: "carbs=42.0; eventType=Meal Bolus"
        )

        let sameCandidate = HealthKitImportCandidate(
            dataType: .carbohydrates,
            externalID: "meal-1:carbs",
            startDate: date,
            endDate: date,
            quantity: 42,
            unit: .gram(),
            sourceEventType: "Meal Bolus",
            sourceSummary: "carbs=42.0; eventType=Meal Bolus"
        )

        #expect(candidate.externalKey == "carbohydrates:meal-1:carbs")
        #expect(candidate.payloadHash == sameCandidate.payloadHash)
    }

    @Test
    func payloadHashChangesWhenPayloadChanges() throws {
        let date = try #require(ISO8601DateFormatter().date(from: "2026-05-01T10:00:00Z"))
        let original = HealthKitImportCandidate(
            dataType: .bolusInsulin,
            externalID: "meal-1:bolus",
            startDate: date,
            endDate: date,
            quantity: 4.5,
            unit: .internationalUnit(),
            sourceEventType: "Meal Bolus",
            sourceSummary: "insulin=4.5; eventType=Meal Bolus"
        )
        let changed = HealthKitImportCandidate(
            dataType: .bolusInsulin,
            externalID: "meal-1:bolus",
            startDate: date,
            endDate: date,
            quantity: 4.0,
            unit: .internationalUnit(),
            sourceEventType: "Meal Bolus",
            sourceSummary: "insulin=4.0; eventType=Meal Bolus"
        )

        #expect(original.payloadHash != changed.payloadHash)
    }

    @Test
    func exposesSpecifiedDuplicateWindowsAndTolerances() throws {
        let date = try #require(ISO8601DateFormatter().date(from: "2026-05-01T10:00:00Z"))
        let glucose = HealthKitImportCandidate(
            dataType: .glucose,
            externalID: "g1:glucose",
            startDate: date,
            endDate: date,
            quantity: 120,
            unit: .nightscoutMilligramsPerDeciliter,
            sourceEventType: nil,
            sourceSummary: "sgv=120"
        )
        let carbs = HealthKitImportCandidate(
            dataType: .carbohydrates,
            externalID: "c1:carbs",
            startDate: date,
            endDate: date,
            quantity: 20,
            unit: .gram(),
            sourceEventType: nil,
            sourceSummary: "carbs=20"
        )
        let insulin = HealthKitImportCandidate(
            dataType: .bolusInsulin,
            externalID: "b1:bolus",
            startDate: date,
            endDate: date,
            quantity: 1.2,
            unit: .internationalUnit(),
            sourceEventType: nil,
            sourceSummary: "insulin=1.2"
        )

        #expect(glucose.duplicateWindow == 150)
        #expect(carbs.duplicateWindow == 300)
        #expect(insulin.duplicateWindow == 300)
        #expect(glucose.quantityTolerance == 0.2)
        #expect(carbs.quantityTolerance == 0.1)
        #expect(insulin.quantityTolerance == 0.01)
    }

    @Test
    func makesSampleWithNightscoutMetadataAndInsulinReason() throws {
        let date = try #require(ISO8601DateFormatter().date(from: "2026-05-01T10:00:00Z"))
        let candidate = HealthKitImportCandidate(
            dataType: .basalInsulin,
            externalID: "basal-1:basal",
            startDate: date,
            endDate: date.addingTimeInterval(1_800),
            quantity: 0.6,
            unit: .internationalUnit(),
            sourceEventType: "Temp Basal",
            sourceSummary: "basalRate=1.2; duration=30.0; eventType=Temp Basal"
        )

        let sample = candidate.makeSample()

        #expect(sample.metadata?[HKMetadataKeyExternalUUID] as? String == "basal-1:basal")
        #expect(sample.metadata?["NightscoutDataType"] as? String == "basalInsulin")
        #expect(sample.metadata?["NightscoutPayloadHash"] as? String == candidate.payloadHash)
        #expect(sample.metadata?["NightscoutEventType"] as? String == "Temp Basal")
        #expect(sample.metadata?[HKMetadataKeyInsulinDeliveryReason] as? Int == HKInsulinDeliveryReason.basal.rawValue)
    }
}
