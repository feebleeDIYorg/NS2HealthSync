import BackgroundTasks
import Foundation
import SwiftData

enum AppConstants {
    /// Die Kennungen werden in Config/NS2HealthConfig.xcconfig aus der Bundle-ID abgeleitet
    /// und über die Info.plist bereitgestellt, damit sie zu `BGTaskSchedulerPermittedIdentifiers` passen.
    static let refreshTaskIdentifier = infoValue("NSHBackgroundRefreshIdentifier", fallbackSuffix: "refresh")
    static let processingTaskIdentifier = infoValue("NSHBackgroundProcessingIdentifier", fallbackSuffix: "processing")

    static var bundleIdentifier: String {
        Bundle.main.bundleIdentifier ?? "NightscoutHealthSync"
    }

    private static func infoValue(_ key: String, fallbackSuffix: String) -> String {
        if let value = Bundle.main.object(forInfoDictionaryKey: key) as? String, !value.isEmpty {
            return value
        }
        return "\(bundleIdentifier).\(fallbackSuffix)"
    }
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

        let engine = SyncEngine(modelContainer: modelContainer, settings: snapshot)
        return await engine.runClosingGaps(trigger: trigger)
    }
}
