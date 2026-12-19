import Foundation
import Observation

/// Prozessweite Sperre, damit nie zwei Syncs gleichzeitig laufen.
///
/// Alle Sync-Wege (Button, Backfill, Kurzbefehl, Hintergrund-Refresh und -Wartung) laufen im
/// App-Prozess auf dem MainActor und gehen über `SyncEngine`, das diese Sperre nutzt.
/// `isRunning` ist beobachtbar, damit die Oberfläche einen laufenden Hintergrund-Sync anzeigt.
@MainActor
@Observable
final class SyncCoordinator {
    static let shared = SyncCoordinator()

    private(set) var isRunning = false
    private(set) var runningTrigger: SyncTrigger?

    init() {}

    /// Belegt die Sperre. Gibt `false` zurück, wenn bereits ein Sync läuft.
    func begin(_ trigger: SyncTrigger) -> Bool {
        guard !isRunning else { return false }
        isRunning = true
        runningTrigger = trigger
        return true
    }

    func end() {
        isRunning = false
        runningTrigger = nil
    }
}
