import Foundation
import Testing
@testable import NightscoutHealthSync

struct SyncRunResultTests {
    @Test
    func countsImportedSamplesByDataType() {
        var result = SyncRunResult()

        result.addImported(.glucose)
        result.addImported(.carbohydrates)
        result.addImported(.bolusInsulin)
        result.addImported(.basalInsulin)
        result.addImported(.glucose)

        #expect(result.glucoseImported == 2)
        #expect(result.carbsImported == 1)
        #expect(result.bolusImported == 1)
        #expect(result.basalImported == 1)
        #expect(result.totalImported == 5)
    }

    @Test
    func statisticCopiesRunResultAndTrigger() throws {
        let startedAt = try #require(ISO8601DateFormatter().date(from: "2026-06-06T10:00:00Z"))
        let endedAt = try #require(ISO8601DateFormatter().date(from: "2026-06-06T10:05:00Z"))
        var result = SyncRunResult(status: .partial)
        result.glucoseImported = 3
        result.carbsImported = 2
        result.bolusImported = 1
        result.basalImported = 4
        result.skippedDuplicates = 5
        result.correctedEntries = 6
        result.failedEntries = 7

        let statistic = SyncStatistic(
            startedAt: startedAt,
            endedAt: endedAt,
            trigger: .backgroundProcessing,
            result: result
        )

        #expect(statistic.startedAt == startedAt)
        #expect(statistic.endedAt == endedAt)
        #expect(statistic.trigger == .backgroundProcessing)
        #expect(statistic.statusRaw == SyncRunStatus.partial.rawValue)
        #expect(statistic.totalImported == 10)
        #expect(statistic.skippedDuplicates == 5)
        #expect(statistic.correctedEntries == 6)
        #expect(statistic.failedEntries == 7)
    }
}
