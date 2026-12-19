import SwiftData
import SwiftUI

struct SyncView: View {
    let modelContainer: ModelContainer

    @Environment(SettingsStore.self) private var settings
    @Query(sort: \SyncProgressRecord.dataTypeRaw) private var progressRecords: [SyncProgressRecord]
    @State private var preset: BackfillPreset = .last24Hours
    @State private var customStart = Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date()
    @State private var customEnd = Date()
    @State private var isRunning = false
    @State private var statusMessage: String?

    var body: some View {
        @Bindable var settings = settings

        NavigationStack {
            Form {
                Section("Datentypen") {
                    ForEach(SyncDataType.allCases) { dataType in
                        Toggle(isOn: binding(for: dataType)) {
                            Label(dataType.title, systemImage: dataType.symbolName)
                        }
                    }
                }

                Section("Zeitraum") {
                    Picker("Backfill", selection: $preset) {
                        ForEach(BackfillPreset.allCases) { preset in
                            Text(preset.title).tag(preset)
                        }
                    }

                    if preset == .custom {
                        DatePicker("Start", selection: $customStart, displayedComponents: [.date, .hourAndMinute])
                        DatePicker("Ende", selection: $customEnd, displayedComponents: [.date, .hourAndMinute])
                    }
                }

                Section("Automatisierung") {
                    Toggle("Automatisch aktualisieren", isOn: $settings.automaticRefreshEnabled)
                        .onChange(of: settings.automaticRefreshEnabled) { _, enabled in
                            BackgroundSyncScheduler.scheduleAppRefresh(enabled: enabled)
                            BackgroundSyncScheduler.scheduleProcessing(enabled: enabled)
                        }

                    Label("Kurzbefehle: Nightscout synchronisieren", systemImage: "shortcuts")
                        .foregroundStyle(.secondary)
                }

                Section("Sync-Fortschritt") {
                    ForEach(progressStates) { state in
                        SyncProgressRow(state: state)
                    }
                }

                Section {
                    Button {
                        runSelectedSync()
                    } label: {
                        Label(isRunning || SyncCoordinator.shared.isRunning ? "Läuft" : syncButtonTitle, systemImage: "arrow.triangle.2.circlepath")
                    }
                    .disabled(isRunning || SyncCoordinator.shared.isRunning)

                    if let statusMessage {
                        Text(statusMessage)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Sync")
        }
    }

    private var syncButtonTitle: String {
        preset == .sinceLastSync ? "Seit letztem Sync synchronisieren" : "Zeitraum synchronisieren"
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
        if preset == .sinceLastSync {
            runGapClosing()
        } else {
            runSync(trigger: preset == .last24Hours ? .manual : .backfill)
        }
    }

    private func runGapClosing() {
        isRunning = true
        statusMessage = nil
        let snapshot = settings.snapshot()

        Task {
            let engine = SyncEngine(modelContainer: modelContainer, settings: snapshot)
            let result = await engine.runClosingGaps(trigger: .manual)
            await MainActor.run {
                finishRun(result)
            }
        }
    }

    private func runSync(trigger: SyncTrigger) {
        isRunning = true
        statusMessage = nil
        let snapshot = settings.snapshot()
        let interval = preset.interval(customStart: customStart, customEnd: customEnd)

        Task {
            let engine = SyncEngine(modelContainer: modelContainer, settings: snapshot)
            let result = await engine.run(range: interval, trigger: trigger)
            await MainActor.run {
                finishRun(result)
            }
        }
    }

    private func finishRun(_ result: SyncRunResult) {
        isRunning = false
        guard result.status != .skipped else {
            statusMessage = "Es läuft bereits ein Sync. Bitte warte, bis er abgeschlossen ist."
            return
        }
        statusMessage = "Importiert: \(result.totalImported), Duplikate: \(result.skippedDuplicates), Fehler: \(result.failedEntries)"
        BackgroundSyncScheduler.scheduleAppRefresh(enabled: settings.automaticRefreshEnabled)
        BackgroundSyncScheduler.scheduleProcessing(enabled: settings.automaticRefreshEnabled)
    }
}

private struct SyncProgressRow: View {
    let state: SyncProgressDisplayState

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: state.dataType.symbolName)
                .frame(width: 28)
                .foregroundStyle(state.isSelected ? Color.accentColor : Color.secondary)

            VStack(alignment: .leading, spacing: 3) {
                Text(state.dataType.title)
                    .font(.subheadline.weight(.semibold))
                Text(state.processedText)
                    .font(.caption)
                if let attemptedText = state.attemptedText {
                    Text(attemptedText)
                        .font(.caption2)
                }
            }
            .foregroundStyle(state.isSelected ? Color.primary : Color.secondary)
        }
        .padding(.vertical, 2)
    }
}
