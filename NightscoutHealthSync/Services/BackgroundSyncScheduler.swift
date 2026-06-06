import BackgroundTasks
import Foundation
import SwiftData

enum AppConstants {
    static let refreshTaskIdentifier = "com.local.NightscoutHealthSync.refresh"
    static let processingTaskIdentifier = "com.local.NightscoutHealthSync.processing"
}

private struct SendableBackgroundTask: @unchecked Sendable {
    private let task: BGTask

    init(_ task: BGTask) {
        self.task = task
    }

    func complete(success: Bool) {
        task.setTaskCompleted(success: success)
    }
}

enum BackgroundSyncScheduler {
    static func registerProcessingHandler(modelContainer: ModelContainer) {
        _ = BGTaskScheduler.shared.register(forTaskWithIdentifier: AppConstants.processingTaskIdentifier, using: nil) { task in
            let backgroundTask = SendableBackgroundTask(task)
            let syncTask = Task { @MainActor in
                let result = await BackgroundSyncRunner.run(trigger: .backgroundProcessing, modelContainer: modelContainer)
                let settingsStore = SettingsStore()
                scheduleProcessing(enabled: settingsStore.automaticRefreshEnabled)
                backgroundTask.complete(success: result.status != .failed)
            }

            task.expirationHandler = {
                syncTask.cancel()
                backgroundTask.complete(success: false)
            }
        }
    }

    static func scheduleAppRefresh(enabled: Bool) {
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: AppConstants.refreshTaskIdentifier)
        guard enabled else { return }

        let request = BGAppRefreshTaskRequest(identifier: AppConstants.refreshTaskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 30 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    static func scheduleProcessing(enabled: Bool) {
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: AppConstants.processingTaskIdentifier)
        guard enabled else { return }

        let request = BGProcessingTaskRequest(identifier: AppConstants.processingTaskIdentifier)
        request.requiresNetworkConnectivity = true
        request.requiresExternalPower = false
        request.earliestBeginDate = Date(timeIntervalSinceNow: 6 * 60 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }
}

@MainActor
enum BackgroundSyncRunner {
    static func run(trigger: SyncTrigger, modelContainer: ModelContainer) async -> SyncRunResult {
        let settingsStore = SettingsStore()
        let snapshot = settingsStore.snapshot()
        guard snapshot.automaticRefreshEnabled || trigger == .shortcut || trigger == .manual else {
            return SyncRunResult()
        }

        let endDate = Date()
        let startDate = Calendar.current.date(byAdding: .hour, value: -12, to: endDate) ?? endDate.addingTimeInterval(-43_200)
        let engine = SyncEngine(modelContainer: modelContainer, settings: snapshot)
        return await engine.run(range: DateInterval(start: startDate, end: endDate), trigger: trigger)
    }
}
