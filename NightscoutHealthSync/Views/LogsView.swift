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
    private let logs: [LogSnapshot]
    private let statistics: [StatisticSnapshot]

    init(logs: [SyncLogEntry], statistics: [SyncStatistic]) {
        self.logs = logs.map { LogSnapshot(entry: $0) }
        self.statistics = statistics.map { StatisticSnapshot(statistic: $0) }
    }

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { export in
            Data(export.csv.utf8)
        }
        .suggestedFileName("nightscout-sync-logs.csv")
    }

    private var csv: String {
        LogCSVExporter.csv(
            logs: logs.map(\.exportRow),
            statistics: statistics.map(\.exportRow)
        )
    }
}

private struct LogSnapshot: Sendable {
    let createdAt: Date
    let levelTitle: String
    let category: String
    let message: String
    let details: String?

    init(entry: SyncLogEntry) {
        self.createdAt = entry.createdAt
        self.levelTitle = entry.level.title
        self.category = entry.category
        self.message = entry.message
        self.details = entry.details
    }

    var exportRow: LogCSVExporter.LogRow {
        LogCSVExporter.LogRow(
            createdAt: createdAt,
            levelTitle: levelTitle,
            category: category,
            message: message,
            details: details
        )
    }
}

private struct StatisticSnapshot: Sendable {
    let startedAt: Date
    let status: String
    let triggerTitle: String
    let totalImported: Int
    let skippedDuplicates: Int
    let correctedEntries: Int
    let failedEntries: Int

    init(statistic: SyncStatistic) {
        self.startedAt = statistic.startedAt
        self.status = statistic.statusRaw
        self.triggerTitle = statistic.trigger.title
        self.totalImported = statistic.totalImported
        self.skippedDuplicates = statistic.skippedDuplicates
        self.correctedEntries = statistic.correctedEntries
        self.failedEntries = statistic.failedEntries
    }

    var exportRow: LogCSVExporter.StatisticRow {
        LogCSVExporter.StatisticRow(
            startedAt: startedAt,
            status: status,
            triggerTitle: triggerTitle,
            totalImported: totalImported,
            skippedDuplicates: skippedDuplicates,
            correctedEntries: correctedEntries,
            failedEntries: failedEntries
        )
    }
}
