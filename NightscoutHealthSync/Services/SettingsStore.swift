import Foundation
import Observation

@MainActor
@Observable
final class SettingsStore {
    private let defaults: UserDefaults

    var baseURLString: String {
        didSet { defaults.set(baseURLString, forKey: Keys.baseURLString) }
    }

    var authMethod: AuthMethod {
        didSet { defaults.set(authMethod.rawValue, forKey: Keys.authMethod) }
    }

    var selectedDataTypes: Set<SyncDataType> {
        didSet { saveSelectedDataTypes() }
    }

    var automaticRefreshEnabled: Bool {
        didSet { defaults.set(automaticRefreshEnabled, forKey: Keys.automaticRefreshEnabled) }
    }

    var allowHTTPForLocalTesting: Bool {
        didSet { defaults.set(allowHTTPForLocalTesting, forKey: Keys.allowHTTPForLocalTesting) }
    }

    var detectedUnit: NightscoutGlucoseUnit {
        didSet { defaults.set(detectedUnit.rawValue, forKey: Keys.detectedUnit) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.baseURLString = defaults.string(forKey: Keys.baseURLString) ?? ""
        self.authMethod = AuthMethod(rawValue: defaults.string(forKey: Keys.authMethod) ?? "") ?? .accessToken
        self.automaticRefreshEnabled = defaults.object(forKey: Keys.automaticRefreshEnabled) as? Bool ?? true
        self.allowHTTPForLocalTesting = defaults.object(forKey: Keys.allowHTTPForLocalTesting) as? Bool ?? false
        self.detectedUnit = NightscoutGlucoseUnit(rawValue: defaults.string(forKey: Keys.detectedUnit) ?? "") ?? .milligramsPerDeciliter

        let rawTypes = defaults.stringArray(forKey: Keys.selectedDataTypes) ?? SyncDataType.allCases.map(\.rawValue)
        self.selectedDataTypes = Set(rawTypes.compactMap(SyncDataType.init(rawValue:)))
        if self.selectedDataTypes.isEmpty {
            self.selectedDataTypes = Set(SyncDataType.allCases)
        }
    }

    func credentialValue() -> String? {
        do {
            let value = try KeychainService.read(account: authMethod.rawValue)
            if let value {
                try? KeychainService.save(value, account: authMethod.rawValue)
            }
            return value
        } catch {
            return nil
        }
    }

    func updateCredential(_ value: String) throws {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            try KeychainService.delete(account: authMethod.rawValue)
        } else {
            try KeychainService.save(trimmed, account: authMethod.rawValue)
        }
    }

    func snapshot() -> SyncSettingsSnapshot {
        SyncSettingsSnapshot(
            baseURLString: baseURLString,
            authMethod: authMethod,
            credential: credentialValue(),
            selectedDataTypes: selectedDataTypes,
            automaticRefreshEnabled: automaticRefreshEnabled,
            allowHTTPForLocalTesting: allowHTTPForLocalTesting
        )
    }

    func clearSensitiveData() throws {
        for method in AuthMethod.allCases {
            try KeychainService.delete(account: method.rawValue)
        }
        baseURLString = ""
    }

    func migrateStoredCredentialsForBackgroundSync() {
        for method in AuthMethod.allCases {
            guard let value = try? KeychainService.read(account: method.rawValue) else {
                continue
            }
            try? KeychainService.save(value, account: method.rawValue)
        }
    }

    private func saveSelectedDataTypes() {
        defaults.set(selectedDataTypes.map(\.rawValue).sorted(), forKey: Keys.selectedDataTypes)
    }
}

private enum Keys {
    static let baseURLString = "baseURLString"
    static let authMethod = "authMethod"
    static let selectedDataTypes = "selectedDataTypes"
    static let automaticRefreshEnabled = "automaticRefreshEnabled"
    static let allowHTTPForLocalTesting = "allowHTTPForLocalTesting"
    static let detectedUnit = "detectedUnit"
}
