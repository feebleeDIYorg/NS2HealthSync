import Foundation
import SwiftData

enum SharedModelContainer {
    static let schema = Schema([
        SyncLogEntry.self,
        SyncStatistic.self,
        ImportedSampleRecord.self,
        SyncProgressRecord.self
    ])

    static func make(inMemory: Bool = false) throws -> ModelContainer {
        let configuration = inMemory
            ? ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            : try persistentConfiguration()
        return try ModelContainer(for: schema, configurations: [configuration])
    }

    private static func persistentConfiguration() throws -> ModelConfiguration {
        let storeURL = try persistentStoreURL()
        try prepareStoreDirectory(for: storeURL)
        return ModelConfiguration(schema: schema, url: storeURL)
    }

    static func persistentStoreURL() throws -> URL {
        let applicationSupportURL = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        return applicationSupportURL
            .appendingPathComponent("NightscoutHealthSync", isDirectory: true)
            .appendingPathComponent("NightscoutHealthSync.store")
    }

    private static func prepareStoreDirectory(for storeURL: URL) throws {
        let directory = storeURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try FileManager.default.setAttributes(
            [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
            ofItemAtPath: directory.path
        )
    }
}
