import SwiftData
import SwiftUI

struct DashboardView: View {
    let modelContainer: ModelContainer

    @Environment(SettingsStore.self) private var settings
    @Query(sort: \SyncStatistic.startedAt, order: .reverse) private var statistics: [SyncStatistic]
    @Query(sort: \SyncLogEntry.createdAt, order: .reverse) private var logs: [SyncLogEntry]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    statusHeader
                    statisticsGrid
                    selectedTypes
                    latestLogEntries
                }
                .padding()
            }
            .navigationTitle("Nightscout Sync")
        }
    }

    private var statusHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: settings.baseURLString.isEmpty ? "server.rack" : "checkmark.seal.fill")
                    .foregroundColor(settings.baseURLString.isEmpty ? .secondary : .green)
                VStack(alignment: .leading, spacing: 2) {
                    Text(settings.baseURLString.isEmpty ? "Nicht verbunden" : "Verbunden")
                        .font(.headline)
                    Text(settings.detectedUnit.title)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            if let latest = statistics.first {
                Text("Letzter Sync: \(latest.startedAt.formatted(date: .abbreviated, time: .shortened))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var statisticsGrid: some View {
        let totals = aggregateStatistics
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
            MetricTile(title: "Glukose", value: totals.glucose, symbolName: "drop.fill")
            MetricTile(title: "Kohlenhydrate", value: totals.carbs, symbolName: "fork.knife")
            MetricTile(title: "Bolus", value: totals.bolus, symbolName: "syringe.fill")
            MetricTile(title: "Basal", value: totals.basal, symbolName: "waveform.path.ecg")
            MetricTile(title: "Duplikate", value: totals.duplicates, symbolName: "square.on.square")
            MetricTile(title: "Korrigiert", value: totals.corrected, symbolName: "arrow.triangle.2.circlepath")
        }
    }

    private var selectedTypes: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Datentypen")
                .font(.headline)
            ForEach(SyncDataType.allCases) { dataType in
                HStack {
                    Image(systemName: dataType.symbolName)
                        .frame(width: 28)
                    Text(dataType.title)
                    Spacer()
                    Image(systemName: settings.selectedDataTypes.contains(dataType) ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(settings.selectedDataTypes.contains(dataType) ? .green : .secondary)
                }
                .font(.subheadline)
            }
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color(.separator), lineWidth: 1)
        )
    }

    private var latestLogEntries: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Aktuelle Vorgänge")
                .font(.headline)

            if logs.isEmpty {
                ContentUnavailableView("Keine Logs", systemImage: "list.bullet.rectangle")
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else {
                ForEach(logs.prefix(5)) { log in
                    LogRow(entry: log)
                }
            }
        }
    }

    private var aggregateStatistics: (glucose: Int, carbs: Int, bolus: Int, basal: Int, duplicates: Int, corrected: Int) {
        statistics.reduce((0, 0, 0, 0, 0, 0)) { partial, statistic in
            (
                partial.0 + statistic.glucoseImported,
                partial.1 + statistic.carbsImported,
                partial.2 + statistic.bolusImported,
                partial.3 + statistic.basalImported,
                partial.4 + statistic.skippedDuplicates,
                partial.5 + statistic.correctedEntries
            )
        }
    }
}

private struct MetricTile: View {
    let title: String
    let value: Int
    let symbolName: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: symbolName)
                .foregroundStyle(.tint)
            Text(value.formatted())
                .font(.title2.bold())
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color(.separator), lineWidth: 1)
        )
    }
}

struct LogRow: View {
    let entry: SyncLogEntry

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbolName)
                .foregroundStyle(color)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(entry.category)
                        .font(.subheadline.bold())
                    Spacer()
                    Text(entry.createdAt.formatted(date: .omitted, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Text(entry.message)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                if let details = entry.details, !details.isEmpty {
                    Text(details)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
        }
        .padding(.vertical, 6)
    }

    private var symbolName: String {
        switch entry.level {
        case .info: "info.circle"
        case .warning: "exclamationmark.triangle"
        case .error: "xmark.octagon"
        }
    }

    private var color: Color {
        switch entry.level {
        case .info: .blue
        case .warning: .orange
        case .error: .red
        }
    }
}
