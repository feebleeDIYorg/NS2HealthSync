import SwiftData

enum SharedModelContainer {
    static let schema = Schema([
        SyncLogEntry.self,
        SyncStatistic.self,
        ImportedSampleRecord.self
    ])

    static func make(inMemory: Bool = false) throws -> ModelContainer {
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}
