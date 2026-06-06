import Foundation
import Testing
@testable import NightscoutHealthSync

@MainActor
struct SettingsStoreTests {
    @Test
    func defaultsToAllDataTypesAndAutomaticRefresh() throws {
        let defaults = try makeDefaults()

        let store = SettingsStore(defaults: defaults)

        #expect(store.baseURLString == "")
        #expect(store.authMethod == .accessToken)
        #expect(store.selectedDataTypes == Set(SyncDataType.allCases))
        #expect(store.automaticRefreshEnabled)
        #expect(store.allowHTTPForLocalTesting == false)
        #expect(store.detectedUnit == .milligramsPerDeciliter)
    }

    @Test
    func persistsNonSensitiveSettings() throws {
        let defaults = try makeDefaults()

        let store = SettingsStore(defaults: defaults)
        store.baseURLString = "https://nightscout.example"
        store.authMethod = .apiSecret
        store.selectedDataTypes = [.glucose, .bolusInsulin]
        store.automaticRefreshEnabled = false
        store.allowHTTPForLocalTesting = true
        store.detectedUnit = .millimolesPerLiter

        let reloaded = SettingsStore(defaults: defaults)

        #expect(reloaded.baseURLString == "https://nightscout.example")
        #expect(reloaded.authMethod == .apiSecret)
        #expect(reloaded.selectedDataTypes == [.glucose, .bolusInsulin])
        #expect(reloaded.automaticRefreshEnabled == false)
        #expect(reloaded.allowHTTPForLocalTesting)
        #expect(reloaded.detectedUnit == .millimolesPerLiter)
    }

    @Test
    func fallsBackToAllDataTypesWhenStoredSelectionIsInvalidOrEmpty() throws {
        let invalidDefaults = try makeDefaults()
        invalidDefaults.set(["unknown"], forKey: "selectedDataTypes")

        let invalidStore = SettingsStore(defaults: invalidDefaults)

        #expect(invalidStore.selectedDataTypes == Set(SyncDataType.allCases))

        let emptyDefaults = try makeDefaults()
        emptyDefaults.set([], forKey: "selectedDataTypes")

        let emptyStore = SettingsStore(defaults: emptyDefaults)

        #expect(emptyStore.selectedDataTypes == Set(SyncDataType.allCases))
    }

    @Test
    func snapshotCopiesCurrentSettings() throws {
        let defaults = try makeDefaults()
        let store = SettingsStore(defaults: defaults)
        store.baseURLString = "https://nightscout.example"
        store.authMethod = .accessToken
        store.selectedDataTypes = [.carbohydrates]
        store.automaticRefreshEnabled = false
        store.allowHTTPForLocalTesting = true

        let snapshot = store.snapshot()

        #expect(snapshot.baseURLString == "https://nightscout.example")
        #expect(snapshot.authMethod == .accessToken)
        #expect(snapshot.selectedDataTypes == [.carbohydrates])
        #expect(snapshot.automaticRefreshEnabled == false)
        #expect(snapshot.allowHTTPForLocalTesting)
    }

    private func makeDefaults() throws -> UserDefaults {
        let suiteName = "NightscoutHealthSyncTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }
}
