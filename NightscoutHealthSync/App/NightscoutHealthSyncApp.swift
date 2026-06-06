import BackgroundTasks
import SwiftData
import SwiftUI

@main
struct NightscoutHealthSyncApp: App {
    private let modelContainer: ModelContainer
    @State private var settingsStore: SettingsStore

    init() {
        do {
            modelContainer = try SharedModelContainer.make()
            _settingsStore = State(wrappedValue: SettingsStore())
            BackgroundSyncScheduler.registerProcessingHandler(modelContainer: modelContainer)
        } catch {
            fatalError("SwiftData konnte nicht gestartet werden: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView(modelContainer: modelContainer)
                .environment(settingsStore)
                .modelContainer(modelContainer)
                .onAppear {
                    settingsStore.migrateStoredCredentialsForBackgroundSync()
                    BackgroundSyncScheduler.scheduleAppRefresh(enabled: settingsStore.automaticRefreshEnabled)
                    BackgroundSyncScheduler.scheduleProcessing(enabled: settingsStore.automaticRefreshEnabled)
                }
        }
        .backgroundTask(.appRefresh(AppConstants.refreshTaskIdentifier)) {
            _ = await BackgroundSyncRunner.run(trigger: .backgroundRefresh, modelContainer: modelContainer)
            await MainActor.run {
                BackgroundSyncScheduler.scheduleAppRefresh(enabled: settingsStore.automaticRefreshEnabled)
                BackgroundSyncScheduler.scheduleProcessing(enabled: settingsStore.automaticRefreshEnabled)
            }
        }
    }
}
