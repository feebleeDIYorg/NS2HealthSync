import Foundation
import Testing
@testable import NightscoutHealthSync

struct LogCSVExporterTests {
    @Test
    func exportsStatisticsAndLogsWithQuotedValues() throws {
        let startedAt = try #require(ISO8601DateFormatter().date(from: "2026-06-06T10:00:00Z"))
        let loggedAt = try #require(ISO8601DateFormatter().date(from: "2026-06-06T10:01:00Z"))

        let csv = LogCSVExporter.csv(
            logs: [
                LogCSVExporter.LogRow(
                    createdAt: loggedAt,
                    levelTitle: "Info",
                    category: "Nightscout",
                    message: "Wert mit \"Anführungszeichen\"",
                    details: "token=plain-token"
                )
            ],
            statistics: [
                LogCSVExporter.StatisticRow(
                    startedAt: startedAt,
                    status: "success",
                    triggerTitle: "Manuell",
                    totalImported: 3,
                    skippedDuplicates: 2,
                    correctedEntries: 1,
                    failedEntries: 0
                )
            ]
        )

        #expect(csv.contains("\"section\",\"date\",\"level\",\"category\",\"message\",\"details\""))
        #expect(csv.contains("\"statistics\",\"\",\"\",\"\",\"\",\"\""))
        #expect(csv.contains("\"logs\",\"\",\"\",\"\",\"\",\"\""))
        #expect(csv.contains("\"imported=3; duplicates=2; corrected=1; failed=0\""))
        #expect(csv.contains("\"Wert mit \"\"Anführungszeichen\"\"\""))
        #expect(csv.contains("plain-token") == false)
        #expect(csv.contains("token=<redacted>"))
    }
}
