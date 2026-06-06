import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct LogsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \SyncLogEntry.createdAt, order: .reverse) private var logs: [SyncLogEntry]
    @Query(sort: \SyncStatistic.startedAt, order: .reverse) private var statistics: [SyncStatistic]

    var body: some View {
        NavigationStack {
            List {
                if statistics.isEmpty && logs.isEmpty {
                    ContentUnavailableView("Keine Vorgänge", systemImage: "list.bullet.rectangle")
                } else {
                    Section("Statistik") {
                        ForEach(statistics.prefix(20)) { statistic in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(statistic.trigger.title)
                                        .font(.headline)
                                    Spacer()
                                    Text(statistic.startedAt.formatted(date: .abbreviated, time: .shortened))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Text("Importiert: \(statistic.totalImported) · Duplikate: \(statistic.skippedDuplicates) · Korrigiert: \(statistic.correctedEntries) · Fehler: \(statistic.failedEntries)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    Section("Logs") {
                        ForEach(logs) { log in
                            LogRow(entry: log)
                        }
                    }
                }
            }
            .navigationTitle("Logs")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    ShareLink(
                        item: LogExportFile(logs: logs, statistics: statistics),
                        preview: SharePreview("Nightscout Sync Logs")
                    ) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .disabled(logs.isEmpty && statistics.isEmpty)

                    Button(role: .destructive) {
                        clearLogs()
                    } label: {
                        Image(systemName: "trash")
                    }
                    .disabled(logs.isEmpty && statistics.isEmpty)
                }
            }
        }
    }

    private func clearLogs() {
        logs.forEach(modelContext.delete)
        statistics.forEach(modelContext.delete)
        try? modelContext.save()
    }
}

struct LogExportFile: Transferable {
    let logs: [SyncLogEntry]
    let statistics: [SyncStatistic]

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { export in
            Data(export.csv.utf8)
        }
        .suggestedFileName("nightscout-sync-logs.csv")
    }

    private var csv: String {
        var rows = [
            ["section", "date", "level", "category", "message", "details"],
            ["statistics", "", "", "", "", ""]
        ]

        for statistic in statistics {
            rows.append([
                "statistic",
                statistic.startedAt.ISO8601Format(),
                statistic.statusRaw,
                statistic.trigger.title,
                "imported=\(statistic.totalImported); duplicates=\(statistic.skippedDuplicates); corrected=\(statistic.correctedEntries); failed=\(statistic.failedEntries)",
                ""
            ])
        }

        rows.append(["logs", "", "", "", "", ""])

        for log in logs {
            rows.append([
                "log",
                log.createdAt.ISO8601Format(),
                log.level.title,
                log.category,
                log.message,
                log.details ?? ""
            ])
        }

        return rows.map { row in
            row.map(Self.escape).joined(separator: ",")
        }
        .joined(separator: "\n")
    }

    private static func escape(_ value: String) -> String {
        let escaped = value.replacingOccurrences(of: "\"", with: "\"\"")
        return "\"\(escaped)\""
    }
}
