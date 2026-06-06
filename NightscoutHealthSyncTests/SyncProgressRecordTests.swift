import Foundation
import SwiftData
import Testing
@testable import NightscoutHealthSync

@MainActor
struct SyncProgressRecordTests {
    @Test
    func storesProgressPerDataType() throws {
        let container = try SharedModelContainer.make(inMemory: true)
        let context = ModelContext(container)
        let processedAt = try #require(ISO8601DateFormatter().date(from: "2026-05-01T10:00:00Z"))

        let record = SyncProgressRecord(
            dataType: .glucose,
            lastFullyProcessedNightscoutDate: processedAt,
            lastAttemptedFromDate: processedAt.addingTimeInterval(-1_800),
            lastAttemptedToDate: processedAt,
            lastSuccessfulRunAt: processedAt
        )
        context.insert(record)
        try context.save()

        let records = try context.fetch(FetchDescriptor<SyncProgressRecord>())
        let stored = try #require(records.first)

        #expect(stored.dataType == .glucose)
        #expect(stored.dataTypeRaw == SyncDataType.glucose.rawValue)
        #expect(stored.lastFullyProcessedNightscoutDate == processedAt)
        #expect(stored.lastAttemptedFromDate == processedAt.addingTimeInterval(-1_800))
        #expect(stored.lastAttemptedToDate == processedAt)
        #expect(stored.lastSuccessfulRunAt == processedAt)
    }
}
