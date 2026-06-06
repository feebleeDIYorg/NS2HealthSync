import Testing
@testable import NightscoutHealthSync

struct SharedModelContainerTests {
    @Test
    func usesDedicatedPersistentStoreLocation() throws {
        let url = try SharedModelContainer.persistentStoreURL()

        #expect(url.lastPathComponent == "NightscoutHealthSync.store")
        #expect(url.deletingLastPathComponent().lastPathComponent == "NightscoutHealthSync")
    }
}
