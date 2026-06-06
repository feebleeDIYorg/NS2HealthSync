import Foundation
import Testing
@testable import NightscoutHealthSync

struct NightscoutModelDecodingTests {
    @Test
    func decodesEntryEpochMillisecondsAndFlexibleSGV() throws {
        let json = """
        {
          "_id": "entry-ms",
          "sgv": "123.4",
          "date": 1770000000000
        }
        """.data(using: .utf8)!

        let entry = try JSONDecoder().decode(NightscoutEntry.self, from: json)

        #expect(entry.sgv == 123.4)
        #expect(entry.sampleDate == Date(timeIntervalSince1970: 1_770_000_000))
    }

    @Test
    func decodesEntryEpochSeconds() throws {
        let json = """
        {
          "_id": "entry-seconds",
          "sgv": 123,
          "date": 1770000000
        }
        """.data(using: .utf8)!

        let entry = try JSONDecoder().decode(NightscoutEntry.self, from: json)

        #expect(entry.sgv == 123)
        #expect(entry.sampleDate == Date(timeIntervalSince1970: 1_770_000_000))
    }

    @Test
    func decodesTreatmentFractionalISODateAndStringNumbers() throws {
        let json = """
        {
          "_id": "treatment-1",
          "eventType": "Meal Bolus",
          "created_at": "2026-05-01T10:00:00.123Z",
          "carbs": "42.5",
          "insulin": "3.25",
          "duration": "30"
        }
        """.data(using: .utf8)!

        let treatment = try JSONDecoder().decode(NightscoutTreatment.self, from: json)

        #expect(treatment.createdAt == ISO8601DateFormatter.fractional.date(from: "2026-05-01T10:00:00.123Z"))
        #expect(treatment.carbs == 42.5)
        #expect(treatment.insulin == 3.25)
        #expect(treatment.duration == 30)
    }

    @Test
    func detectsNightscoutGlucoseUnitFromStatus() throws {
        let mmolJSON = """
        { "settings": { "units": "mmol/L" } }
        """.data(using: .utf8)!
        let mgdlJSON = """
        { "settings": { "units": "mg/dl" } }
        """.data(using: .utf8)!

        let mmolStatus = try JSONDecoder().decode(NightscoutStatus.self, from: mmolJSON)
        let mgdlStatus = try JSONDecoder().decode(NightscoutStatus.self, from: mgdlJSON)

        #expect(mmolStatus.glucoseUnit == .millimolesPerLiter)
        #expect(mgdlStatus.glucoseUnit == .milligramsPerDeciliter)
    }
}

private extension ISO8601DateFormatter {
    static var fractional: ISO8601DateFormatter {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }
}
