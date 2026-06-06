import HealthKit
import Testing
@testable import NightscoutHealthSync

struct NightscoutMapperTests {
    @Test
    func calculatesDeliveredBasalFromRateAndDuration() throws {
        let json = """
        {
          "_id": "basal-1",
          "eventType": "Temp Basal",
          "created_at": "2026-05-01T10:00:00Z",
          "absolute": 1.2,
          "duration": 30
        }
        """.data(using: .utf8)!

        let treatment = try JSONDecoder().decode(NightscoutTreatment.self, from: json)
        let basal = try #require(NightscoutMapper.deliveredBasal(for: treatment))

        #expect(abs(basal.units - 0.6) < 0.001)
    }

    @Test
    func mapsBolusAndCarbsFromSingleTreatment() throws {
        let json = """
        {
          "_id": "meal-1",
          "eventType": "Meal Bolus",
          "created_at": "2026-05-01T12:00:00Z",
          "insulin": 4.5,
          "carbs": 42
        }
        """.data(using: .utf8)!

        let treatment = try JSONDecoder().decode(NightscoutTreatment.self, from: json)
        let candidates = NightscoutMapper.treatmentCandidates(
            from: [treatment],
            selectedDataTypes: [.carbohydrates, .bolusInsulin, .basalInsulin]
        )

        #expect(candidates.map(\.dataType).contains(.carbohydrates))
        #expect(candidates.map(\.dataType).contains(.bolusInsulin))
        #expect(!candidates.map(\.dataType).contains(.basalInsulin))
    }
}
