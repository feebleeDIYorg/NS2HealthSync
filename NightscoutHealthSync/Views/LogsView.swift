import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct LogsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \SyncLogEntry.createdAt, order: .reverse) private var logs: [SyncLogEntry]
    @Query(sort: \SyncStatistic.startedAt, order: .reverse) private var statistics: [SyncStatistic]
    @State private var isConfirmingDeletion = false

    private var isEmpty: Bool {
        logs.isEmpty && statistics.isEmpty
    }

    var body: some View {
        NavigationStack {
            List {
                if !statistics.isEmpty {
                    Section("Läufe") {
                        ForEach(statistics.prefix(20)) { statistic in
                            StatisticRow(statistic: statistic)
                        }
                    }
                }

                if !logs.isEmpty {
                    Section("Ereignisse") {
                        ForEach(logs) { log in
                            LogRow(entry: log)
                        }
                    }
                }
            }
            .overlay {
                if isEmpty {
                    ContentUnavailableView(
                        "Noch keine Einträge",
                        systemImage: "list.bullet.rectangle.portrait",
                        description: Text("Hier erscheinen die Sync-Läufe und ihre Ereignisse.")
                    )
                }
            }
            .navigationTitle("Protokoll")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(
                        item: LogExportFile(logs: logs, statistics: statistics),
                        preview: SharePreview("Nightscout Sync Protokoll")
                    ) {
                        Label("Als CSV teilen", systemImage: "square.and.arrow.up")
                    }
                    .disabled(isEmpty)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .destructive) {
                        isConfirmingDeletion = true
                    } label: {
                        Label("Protokoll löschen", systemImage: "trash")
                    }
                    .disabled(isEmpty)
                }
            }
            .confirmationDialog(
                "Protokoll löschen?",
                isPresented: $isConfirmingDeletion,
                titleVisibility: .visible
            ) {
                Button("Protokoll löschen", role: .destructive, action: clearLogs)
            } message: {
                Text("Alle Läufe und Ereignisse werden von diesem Gerät entfernt. Die Daten in Health bleiben erhalten.")
            }
        }
    }

    private func clearLogs() {
        logs.forEach(modelContext.delete)
        statistics.forEach(modelContext.delete)
        try? modelContext.save()
    }
}

private struct StatisticRow: View {
    let statistic: SyncStatistic

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    Text(statistic.trigger.title)
                        .font(.headline)
                    Spacer()
                    Text(statistic.startedAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Text("\(statistic.totalImported) importiert · \(statistic.skippedDuplicates) Duplikate · \(statistic.correctedEntries) korrigiert · \(statistic.failedEntries) Fehler")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        } icon: {
            Image(systemName: statistic.status.symbolName)
                .foregroundStyle(statistic.status.tint)
                .accessibilityLabel(statistic.status.title)
        }
        .accessibilityElement(children: .combine)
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
