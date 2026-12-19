import Testing
@testable import NightscoutHealthSync

@MainActor
struct SyncCoordinatorTests {
    @Test
    func secondSyncIsRejectedWhileFirstRuns() {
        let coordinator = SyncCoordinator()

        #expect(coordinator.begin(.backgroundRefresh))
        #expect(coordinator.isRunning)
        #expect(coordinator.runningTrigger == .backgroundRefresh)

        #expect(!coordinator.begin(.manual))
        #expect(!coordinator.begin(.shortcut))
        #expect(coordinator.runningTrigger == .backgroundRefresh)
    }

    @Test
    func syncCanStartAgainAfterEnd() {
        let coordinator = SyncCoordinator()

        #expect(coordinator.begin(.manual))
        coordinator.end()

        #expect(!coordinator.isRunning)
        #expect(coordinator.runningTrigger == nil)
        #expect(coordinator.begin(.backfill))
    }
}
