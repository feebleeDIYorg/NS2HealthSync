import HealthKit
import Testing
@testable import NightscoutHealthSync

struct NightscoutMapperTests {
    @Test
    func mapsGlucoseWithDateStringAndMmolUnit() throws {
        let json = """
        {
          "_id": "glucose-1",
          "sgv": "6.4",
          "dateString": "2026-05-01T10:15:00Z",
          "direction": "Flat",
          "device": "test"
        }
        """.data(using: .utf8)!

        let entry = try JSONDecoder().decode(NightscoutEntry.self, from: json)
        let candidates = NightscoutMapper.glucoseCandidates(from: [entry], preferredUnit: .millimolesPerLiter)
        let candidate = try #require(candidates.first)

        #expect(candidates.count == 1)
        #expect(candidate.dataType == .glucose)
        #expect(candidate.externalID == "glucose-1:glucose")
        #expect(candidate.quantity == 6.4)
        #expect(candidate.unit == .nightscoutMillimolesPerLiter)
    }

    @Test
    func ignoresInvalidGlucoseEntries() throws {
        let json = """
        [
          { "_id": "missing-date", "sgv": 120 },
          { "_id": "zero", "sgv": 0, "date": 1770000000000 },
          { "_id": "negative", "sgv": -1, "date": 1770000000000 }
        ]
        """.data(using: .utf8)!

        let entries = try JSONDecoder().decode([NightscoutEntry].self, from: json)
        let candidates = NightscoutMapper.glucoseCandidates(from: entries, preferredUnit: .milligramsPerDeciliter)

        #expect(candidates.isEmpty)
    }

    @Test
    func keepsMilligramUnitWhenMmolPreferenceDoesNotMatchValueScale() throws {
        let json = """
        {
          "_id": "glucose-2",
          "sgv": 120,
          "date": 1770000000000
        }
        """.data(using: .utf8)!

        let entry = try JSONDecoder().decode(NightscoutEntry.self, from: json)
        let candidate = try #require(NightscoutMapper.glucoseCandidates(from: [entry], preferredUnit: .millimolesPerLiter).first)

        #expect(candidate.unit == .nightscoutMilligramsPerDeciliter)
    }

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
    func mapsDirectBasalAmountWithZeroDuration() throws {
        let json = """
        {
          "_id": "basal-direct",
          "eventType": "Temp Basal",
          "created_at": "2026-05-01T10:00:00Z",
          "insulin": "0.8",
          "duration": 0
        }
        """.data(using: .utf8)!

        let treatment = try JSONDecoder().decode(NightscoutTreatment.self, from: json)
        let candidates = NightscoutMapper.treatmentCandidates(from: [treatment], selectedDataTypes: [.basalInsulin])
        let candidate = try #require(candidates.first)

        #expect(candidate.dataType == .basalInsulin)
        #expect(candidate.externalID == "basal-direct:basal")
        #expect(candidate.quantity == 0.8)
        #expect(candidate.startDate == candidate.endDate)
    }

    @Test
    func ignoresBasalWithoutDeliverableAmount() throws {
        let json = """
        {
          "_id": "basal-empty",
          "eventType": "Temp Basal",
          "created_at": "2026-05-01T10:00:00Z",
          "duration": 30
        }
        """.data(using: .utf8)!

        let treatment = try JSONDecoder().decode(NightscoutTreatment.self, from: json)
        let candidates = NightscoutMapper.treatmentCandidates(from: [treatment], selectedDataTypes: [.basalInsulin])

        #expect(candidates.isEmpty)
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
