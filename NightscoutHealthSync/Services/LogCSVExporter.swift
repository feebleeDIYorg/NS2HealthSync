import Foundation

enum LogCSVExporter {
    struct LogRow: Sendable {
        let createdAt: Date
        let levelTitle: String
        let category: String
        let message: String
        let details: String?
    }

    struct StatisticRow: Sendable {
        let startedAt: Date
        let status: String
        let triggerTitle: String
        let totalImported: Int
        let skippedDuplicates: Int
        let correctedEntries: Int
        let failedEntries: Int
    }

    static func csv(logs: [LogRow], statistics: [StatisticRow]) -> String {
        var rows = [
            ["section", "date", "level", "category", "message", "details"],
            ["statistics", "", "", "", "", ""]
        ]

        for statistic in statistics {
            rows.append([
                "statistic",
                statistic.startedAt.ISO8601Format(),
                statistic.status,
                statistic.triggerTitle,
                "imported=\(statistic.totalImported); duplicates=\(statistic.skippedDuplicates); corrected=\(statistic.correctedEntries); failed=\(statistic.failedEntries)",
                ""
            ])
        }

        rows.append(["logs", "", "", "", "", ""])

        for log in logs {
            rows.append([
                "log",
                log.createdAt.ISO8601Format(),
                log.levelTitle,
                log.category,
                log.message,
                log.details ?? ""
            ])
        }

        return rows.map { row in
            row.map { escape(Redactor.redact($0) ?? "") }.joined(separator: ",")
        }
        .joined(separator: "\n")
    }

    private static func escape(_ value: String) -> String {
        let escaped = value.replacingOccurrences(of: "\"", with: "\"\"")
        return "\"\(escaped)\""
    }
}
