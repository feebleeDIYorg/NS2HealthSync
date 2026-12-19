import SwiftData
import SwiftUI

struct SyncView: View {
    let modelContainer: ModelContainer

    @Environment(SettingsStore.self) private var settings
    @Query(sort: \SyncProgressRecord.dataTypeRaw) private var progressRecords: [SyncProgressRecord]
    @State private var preset: BackfillPreset = .sinceLastSync
    @State private var customStart = Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date()
    @State private var customEnd = Date()
    @State private var isRunning = false
    @State private var lastResult: SyncRunResult?

    private var anySyncRunning: Bool {
        isRunning || SyncCoordinator.shared.isRunning
    }

    var body: some View {
        @Bindable var settings = settings

        NavigationStack {
            Form {
                Section {
                    Picker("Zeitraum", selection: $preset) {
                        ForEach(BackfillPreset.allCases) { preset in
                            Text(preset.title).tag(preset)
                        }
                    }

                    if preset == .custom {
                        DatePicker("Von", selection: $customStart, in: ...customEnd, displayedComponents: [.date, .hourAndMinute])
                        DatePicker("Bis", selection: $customEnd, in: customStart...Date(), displayedComponents: [.date, .hourAndMinute])
                    }

                    Button(action: runSelectedSync) {
                        HStack {
                            Label(syncButtonTitle, systemImage: "arrow.triangle.2.circlepath")
                            Spacer()
                            if anySyncRunning {
                                ProgressView()
                            }
                        }
                    }
                    .disabled(anySyncRunning || settings.selectedDataTypes.isEmpty)
                } header: {
                    Text("Synchronisieren")
                } footer: {
                    Text(presetFooter)
                }

                if let lastResult {
                    Section("Ergebnis") {
                        ResultSummary(result: lastResult)
                    }
                }

                Section {
                    ForEach(SyncDataType.allCases) { dataType in
                        Toggle(isOn: binding(for: dataType)) {
                            Label {
                                Text(dataType.title)
                            } icon: {
                                SettingsIcon(systemName: dataType.symbolName, tint: dataType.tint)
                            }
                        }
                    }
                } header: {
                    Text("Datentypen")
                } footer: {
                    Text("Nur ausgewählte Datentypen werden aus Nightscout in Health übertragen.")
                }

                Section {
                    Toggle(isOn: $settings.automaticRefreshEnabled) {
                        Label {
                            Text("Im Hintergrund aktualisieren")
                        } icon: {
                            SettingsIcon(systemName: "clock.arrow.circlepath", tint: .indigo)
                        }
                    }
                    .onChange(of: settings.automaticRefreshEnabled) { _, enabled in
                        BackgroundSyncScheduler.scheduleAppRefresh(enabled: enabled)
                        BackgroundSyncScheduler.scheduleProcessing(enabled: enabled)
                    }
                } header: {
                    Text("Automatisierung")
                } footer: {
                    Text("iOS entscheidet, wann Hintergrundläufe stattfinden. Zusätzlich kannst du in der Kurzbefehle-App die Aktion „Nightscout synchronisieren“ verwenden, etwa in einer Automation.")
                }

                Section {
                    ForEach(progressStates) { state in
                        SyncProgressRow(state: state)
                    }
                } header: {
                    Text("Fortschritt")
                } footer: {
                    Text("Bis zu diesem Zeitpunkt sind die Nightscout-Daten vollständig übertragen. Der nächste Lauf setzt dort fort.")
                }
            }
            .navigationTitle("Sync")
        }
    }

    private var syncButtonTitle: String {
        if anySyncRunning {
            return "Synchronisiert …"
        }
        return preset == .sinceLastSync ? "Jetzt synchronisieren" : "Zeitraum synchronisieren"
    }

    private var presetFooter: String {
        if preset == .sinceLastSync {
            return "Überträgt alles seit dem letzten vollständigen Sync und schließt dabei Lücken."
        }
        return "Überträgt den gewählten Zeitraum erneut. Bereits vorhandene Einträge werden erkannt und nicht doppelt gespeichert."
    }

    private var progressStates: [SyncProgressDisplayState] {
        SyncDataType.allCases.map { dataType in
            SyncProgressDisplayState(
                dataType: dataType,
                isSelected: settings.selectedDataTypes.contains(dataType),
                record: progressRecord(for: dataType)
            )
        }
    }

    private func binding(for dataType: SyncDataType) -> Binding<Bool> {
        Binding {
            settings.selectedDataTypes.contains(dataType)
        } set: { isSelected in
            if isSelected {
                settings.selectedDataTypes.insert(dataType)
            } else {
                settings.selectedDataTypes.remove(dataType)
            }
        }
    }

    private func progressRecord(for dataType: SyncDataType) -> SyncProgressRecord? {
        progressRecords.first { $0.dataTypeRaw == dataType.rawValue }
    }

    private func runSelectedSync() {
        isRunning = true
        lastResult = nil
        let snapshot = settings.snapshot()
        let preset = preset
        let interval = preset.interval(customStart: customStart, customEnd: customEnd)

        Task {
            let engine = SyncEngine(modelContainer: modelContainer, settings: snapshot)
            let result: SyncRunResult
            if preset == .sinceLastSync {
                result = await engine.runClosingGaps(trigger: .manual)
            } else {
                result = await engine.run(range: interval, trigger: preset == .last24Hours ? .manual : .backfill)
            }
            await MainActor.run {
                finishRun(result)
            }
        }
    }

    private func finishRun(_ result: SyncRunResult) {
        isRunning = false
        withAnimation {
            lastResult = result
        }
        BackgroundSyncScheduler.scheduleAppRefresh(enabled: settings.automaticRefreshEnabled)
        BackgroundSyncScheduler.scheduleProcessing(enabled: settings.automaticRefreshEnabled)
    }
}

private struct ResultSummary: View {
    let result: SyncRunResult

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(headline)
                    .font(.headline)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: result.status.symbolName)
                .foregroundStyle(result.status.tint)
                .imageScale(.large)
        }
        .accessibilityElement(children: .combine)
    }

    private var headline: String {
        switch result.status {
        case .success: "Sync abgeschlossen"
        case .partial: "Sync teilweise abgeschlossen"
        case .failed: "Sync fehlgeschlagen"
        case .deferred: "Sync verschoben"
        case .skipped: "Es läuft bereits ein Sync"
        }
    }

    private var detail: String {
        switch result.status {
        case .skipped:
            "Bitte warte, bis der laufende Sync abgeschlossen ist."
        case .deferred:
            "Health-Daten sind gesperrt, solange das iPhone gesperrt ist. Der nächste Lauf versucht es erneut."
        case .failed where result.totalImported == 0 && result.failedEntries <= 1:
            "Details stehen im Protokoll."
        default:
            "\(result.totalImported) importiert · \(result.skippedDuplicates) Duplikate · \(result.failedEntries) Fehler"
        }
    }
}

private struct SyncProgressRow: View {
    let state: SyncProgressDisplayState

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(state.dataType.title)
                Text(state.processedText)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if let attemptedText = state.attemptedText {
                    Text(attemptedText)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
        } icon: {
            SettingsIcon(systemName: state.dataType.symbolName, tint: state.isSelected ? state.dataType.tint : .gray)
        }
        .accessibilityElement(children: .combine)
    }
}
