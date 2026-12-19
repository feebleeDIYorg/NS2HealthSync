import SwiftData
import SwiftUI

struct DashboardView: View {
    let modelContainer: ModelContainer

    @Environment(SettingsStore.self) private var settings
    @Query(sort: \SyncStatistic.startedAt, order: .reverse) private var statistics: [SyncStatistic]
    @Query(sort: \SyncLogEntry.createdAt, order: .reverse) private var logs: [SyncLogEntry]

    private var isConfigured: Bool {
        !settings.baseURLString.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            List {
                statusSection

                if isConfigured {
                    importedSection
                    qualitySection
                    recentEventsSection
                }
            }
            .navigationTitle("Übersicht")
        }
    }

    // MARK: Status

    private var statusSection: some View {
        Section {
            if isConfigured {
                HStack(spacing: 12) {
                    SettingsIcon(systemName: "checkmark", tint: .green)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Mit Nightscout verbunden")
                            .font(.headline)
                        Text(serverHost)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                .accessibilityElement(children: .combine)

                if SyncCoordinator.shared.isRunning {
                    HStack(spacing: 12) {
                        ProgressView()
                        Text("Synchronisiert …")
                            .foregroundStyle(.secondary)
                    }
                }

                if let latest = statistics.first {
                    LabeledContent(
                        "Letzter Sync",
                        value: latest.startedAt.formatted(.relative(presentation: .named))
                    )
                    LabeledContent("Ergebnis") {
                        HStack(spacing: 6) {
                            Image(systemName: latest.status.symbolName)
                                .foregroundStyle(latest.status.tint)
                                .accessibilityHidden(true)
                            Text(latest.status.title)
                        }
                    }
                    if let hint = latest.status.hint {
                        Text(hint)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    LabeledContent("Letzter Sync", value: "Noch keiner")
                }

                LabeledContent("Einheit", value: settings.detectedUnit.title)
            } else {
                ContentUnavailableView {
                    Label("Nicht eingerichtet", systemImage: "server.rack")
                } description: {
                    Text("Trage unter „Einstellungen“ die Adresse deines Nightscout-Servers und den Zugang ein.")
                }
            }
        }
    }

    private var serverHost: String {
        let input = settings.baseURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        let withScheme = input.contains("://") ? input : "https://\(input)"
        return URL(string: withScheme)?.host() ?? input
    }

    // MARK: Importiert

    private var importedSection: some View {
        let totals = aggregateStatistics
        return Section {
            ForEach(SyncDataType.allCases) { dataType in
                LabeledContent {
                    Text(totals.count(for: dataType), format: .number)
                        .monospacedDigit()
                } label: {
                    Label {
                        Text(dataType.title)
                    } icon: {
                        SettingsIcon(systemName: dataType.symbolName, tint: dataType.tint)
                    }
                }
                .opacity(settings.selectedDataTypes.contains(dataType) ? 1 : 0.5)
            }
        } header: {
            Text("In Health importiert")
        } footer: {
            Text("Neu übertragene Einträge aus allen Läufen. Werte, die schon in Health stehen, zum Beispiel von einer früheren Installation, zählen unter „Abgleich“ als Duplikate. Ausgegraute Datentypen sind nicht ausgewählt.")
        }
    }

    private var qualitySection: some View {
        let totals = aggregateStatistics
        return Section("Abgleich") {
            LabeledContent {
                Text(totals.duplicates, format: .number).monospacedDigit()
            } label: {
                Label("Duplikate übersprungen", systemImage: "square.on.square")
            }
            LabeledContent {
                Text(totals.corrected, format: .number).monospacedDigit()
            } label: {
                Label("Korrigiert", systemImage: "arrow.uturn.backward.circle")
            }
        }
    }

    // MARK: Ereignisse

    private var recentEventsSection: some View {
        Section("Letzte Ereignisse") {
            if logs.isEmpty {
                Text("Noch keine Ereignisse")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(logs.prefix(5)) { log in
                    LogRow(entry: log)
                }
            }
        }
    }

    private var aggregateStatistics: Totals {
        statistics.reduce(into: Totals()) { totals, statistic in
            totals.glucose += statistic.glucoseImported
            totals.carbs += statistic.carbsImported
            totals.bolus += statistic.bolusImported
            totals.basal += statistic.basalImported
            totals.duplicates += statistic.skippedDuplicates
            totals.corrected += statistic.correctedEntries
        }
    }

    private struct Totals {
        var glucose = 0
        var carbs = 0
        var bolus = 0
        var basal = 0
        var duplicates = 0
        var corrected = 0

        func count(for dataType: SyncDataType) -> Int {
            switch dataType {
            case .glucose: glucose
            case .carbohydrates: carbs
            case .bolusInsulin: bolus
            case .basalInsulin: basal
            }
        }
    }
}

struct LogRow: View {
    let entry: SyncLogEntry

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: entry.level.symbolName)
                .foregroundStyle(entry.level.tint)
                .accessibilityLabel(entry.level.title)

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.message)
                    .font(.subheadline)
                if let details = entry.details, !details.isEmpty {
                    Text(details)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Text("\(entry.category) · \(entry.createdAt.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
