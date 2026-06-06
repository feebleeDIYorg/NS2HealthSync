import Foundation

struct NightscoutStatus: Decodable {
    let settings: NightscoutStatusSettings?

    var glucoseUnit: NightscoutGlucoseUnit {
        NightscoutGlucoseUnit.fromNightscoutString(settings?.units)
    }
}

struct NightscoutStatusSettings: Decodable {
    let units: String?
}

struct NightscoutEntry: Decodable, Hashable {
    let id: String?
    let sgv: Double?
    let date: Date?
    let dateString: Date?
    let direction: String?
    let device: String?

    var sampleDate: Date? {
        date ?? dateString
    }

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case sgv
        case date
        case dateString
        case direction
        case device
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(String.self, forKey: .id)
        sgv = try container.decodeFlexibleDoubleIfPresent(forKey: .sgv)
        date = try container.decodeEpochDateIfPresent(forKey: .date)
        dateString = try container.decodeISODateIfPresent(forKey: .dateString)
        direction = try container.decodeIfPresent(String.self, forKey: .direction)
        device = try container.decodeIfPresent(String.self, forKey: .device)
    }
}

struct NightscoutTreatment: Decodable, Hashable {
    let id: String?
    let eventType: String?
    let createdAt: Date?
    let carbs: Double?
    let insulin: Double?
    let duration: Double?
    let absolute: Double?
    let rate: Double?
    let percent: Double?
    let enteredBy: String?
    let notes: String?

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case eventType
        case createdAt = "created_at"
        case carbs
        case insulin
        case duration
        case absolute
        case rate
        case percent
        case enteredBy
        case notes
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(String.self, forKey: .id)
        eventType = try container.decodeIfPresent(String.self, forKey: .eventType)
        createdAt = try container.decodeISODateIfPresent(forKey: .createdAt)
        carbs = try container.decodeFlexibleDoubleIfPresent(forKey: .carbs)
        insulin = try container.decodeFlexibleDoubleIfPresent(forKey: .insulin)
        duration = try container.decodeFlexibleDoubleIfPresent(forKey: .duration)
        absolute = try container.decodeFlexibleDoubleIfPresent(forKey: .absolute)
        rate = try container.decodeFlexibleDoubleIfPresent(forKey: .rate)
        percent = try container.decodeFlexibleDoubleIfPresent(forKey: .percent)
        enteredBy = try container.decodeIfPresent(String.self, forKey: .enteredBy)
        notes = try container.decodeIfPresent(String.self, forKey: .notes)
    }

    var isBasalEvent: Bool {
        guard let eventType else { return false }
        let normalized = eventType.lowercased()
        return normalized.contains("basal")
    }

    var isBolusLikeEvent: Bool {
        guard let eventType else { return false }
        let normalized = eventType.lowercased()
        return normalized.contains("bolus")
            || normalized.contains("correction")
            || normalized.contains("meal")
            || normalized.contains("snack")
    }
}

private extension KeyedDecodingContainer {
    func decodeFlexibleDoubleIfPresent(forKey key: Key) throws -> Double? {
        if let value = try? decodeIfPresent(Double.self, forKey: key) {
            return value
        }
        if let value = try? decodeIfPresent(Int.self, forKey: key) {
            return Double(value)
        }
        if let value = try? decodeIfPresent(String.self, forKey: key) {
            return Double(value.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return nil
    }

    func decodeEpochDateIfPresent(forKey key: Key) throws -> Date? {
        guard let value = try decodeFlexibleDoubleIfPresent(forKey: key) else {
            return nil
        }
        let seconds = value > 10_000_000_000 ? value / 1000 : value
        return Date(timeIntervalSince1970: seconds)
    }

    func decodeISODateIfPresent(forKey key: Key) throws -> Date? {
        guard let string = try decodeIfPresent(String.self, forKey: key) else {
            return nil
        }

        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        let standard = ISO8601DateFormatter()
        standard.formatOptions = [.withInternetDateTime]

        return fractional.date(from: string) ?? standard.date(from: string)
    }
}
