import Foundation

enum SyncDataType: String, CaseIterable, Codable, Hashable, Identifiable {
    case glucose
    case carbohydrates
    case bolusInsulin
    case basalInsulin

    var id: String { rawValue }

    var title: String {
        switch self {
        case .glucose: "Glukose"
        case .carbohydrates: "Kohlenhydrate"
        case .bolusInsulin: "Bolus"
        case .basalInsulin: "Basal"
        }
    }

    var symbolName: String {
        switch self {
        case .glucose: "drop.fill"
        case .carbohydrates: "fork.knife"
        case .bolusInsulin: "syringe.fill"
        case .basalInsulin: "waveform.path.ecg"
        }
    }
}

enum AuthMethod: String, CaseIterable, Codable, Identifiable {
    case apiSecret
    case accessToken

    var id: String { rawValue }

    var title: String {
        switch self {
        case .apiSecret: "API Secret"
        case .accessToken: "Access Token"
        }
    }
}

enum BackfillPreset: String, CaseIterable, Identifiable {
    case sinceLastSync
    case last24Hours
    case last48Hours
    case last7Days
    case last30Days
    case last90Days
    case lastYear
    case custom
    case allAvailable

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sinceLastSync: "Seit letztem Sync"
        case .last24Hours: "24 Stunden"
        case .last48Hours: "48 Stunden"
        case .last7Days: "7 Tage"
        case .last30Days: "30 Tage"
        case .last90Days: "90 Tage"
        case .lastYear: "1 Jahr"
        case .custom: "Zeitraum"
        case .allAvailable: "Alles"
        }
    }

    func interval(now: Date = Date(), customStart: Date, customEnd: Date) -> DateInterval {
        let calendar = Calendar.current
        let start: Date

        switch self {
        case .sinceLastSync:
            start = now
        case .last24Hours:
            start = calendar.date(byAdding: .hour, value: -24, to: now) ?? now.addingTimeInterval(-86_400)
        case .last48Hours:
            start = calendar.date(byAdding: .hour, value: -48, to: now) ?? now.addingTimeInterval(-172_800)
        case .last7Days:
            start = calendar.date(byAdding: .day, value: -7, to: now) ?? now.addingTimeInterval(-604_800)
        case .last30Days:
            start = calendar.date(byAdding: .day, value: -30, to: now) ?? now.addingTimeInterval(-2_592_000)
        case .last90Days:
            start = calendar.date(byAdding: .day, value: -90, to: now) ?? now.addingTimeInterval(-7_776_000)
        case .lastYear:
            start = calendar.date(byAdding: .year, value: -1, to: now) ?? now.addingTimeInterval(-31_536_000)
        case .custom:
            return DateInterval(start: min(customStart, customEnd), end: max(customStart, customEnd))
        case .allAvailable:
            start = Date(timeIntervalSince1970: 0)
        }

        return DateInterval(start: start, end: now)
    }
}

enum SyncTrigger: String, Codable {
    case manual
    case backfill
    case backgroundRefresh
    case backgroundProcessing
    case shortcut

    var title: String {
        switch self {
        case .manual: "Manuell"
        case .backfill: "Backfill"
        case .backgroundRefresh: "Refresh"
        case .backgroundProcessing: "Wartung"
        case .shortcut: "Kurzbefehle"
        }
    }
}

enum SyncLogLevel: String, Codable {
    case info
    case warning
    case error

    var title: String {
        switch self {
        case .info: "Info"
        case .warning: "Warnung"
        case .error: "Fehler"
        }
    }
}

enum SyncRunStatus: String, Codable {
    case success
    case partial
    case failed
    case deferred
    /// Nicht gestartet, weil bereits ein anderer Sync lief.
    case skipped
}

enum NightscoutGlucoseUnit: String, Codable {
    case milligramsPerDeciliter
    case millimolesPerLiter

    var title: String {
        switch self {
        case .milligramsPerDeciliter: "mg/dL"
        case .millimolesPerLiter: "mmol/L"
        }
    }

    static func fromNightscoutString(_ value: String?) -> NightscoutGlucoseUnit {
        guard let value else { return .milligramsPerDeciliter }
        let normalized = value.lowercased()
        if normalized.contains("mmol") {
            return .millimolesPerLiter
        }
        return .milligramsPerDeciliter
    }
}

struct SyncSettingsSnapshot {
    let baseURLString: String
    let authMethod: AuthMethod
    let credential: String?
    let selectedDataTypes: Set<SyncDataType>
    let automaticRefreshEnabled: Bool
    let allowHTTPForLocalTesting: Bool
}

struct SyncRunResult {
    var status: SyncRunStatus = .success
    var glucoseImported = 0
    var carbsImported = 0
    var bolusImported = 0
    var basalImported = 0
    var skippedDuplicates = 0
    var correctedEntries = 0
    var failedEntries = 0

    var totalImported: Int {
        glucoseImported + carbsImported + bolusImported + basalImported
    }

    mutating func addImported(_ dataType: SyncDataType) {
        switch dataType {
        case .glucose: glucoseImported += 1
        case .carbohydrates: carbsImported += 1
        case .bolusInsulin: bolusImported += 1
        case .basalInsulin: basalImported += 1
        }
    }
}
