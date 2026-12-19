import AppIntents
import Foundation

struct RunNightscoutSyncIntent: AppIntent {
    static let title: LocalizedStringResource = "Nightscout synchronisieren"
    static let description = IntentDescription("Überträgt die aktuellen Nightscout-Daten in die Health-App.")
    static let openAppWhenRun = false

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let container = try SharedModelContainer.make()
        let result = await BackgroundSyncRunner.run(trigger: .shortcut, modelContainer: container)
        if result.status == .skipped {
            return .result(dialog: "Es läuft bereits ein Sync. Bitte später erneut versuchen.")
        }
        return .result(dialog: "Importiert: \(result.totalImported), Duplikate: \(result.skippedDuplicates)")
    }
}

struct NightscoutShortcutsProvider: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: RunNightscoutSyncIntent(),
            phrases: [
                "Nightscout mit \(.applicationName) synchronisieren",
                "Gesundheitsdaten mit \(.applicationName) aktualisieren"
            ],
            shortTitle: "Nightscout Sync",
            systemImageName: "arrow.triangle.2.circlepath"
        )
    }
}
