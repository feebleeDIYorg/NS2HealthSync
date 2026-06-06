import SwiftData
import SwiftUI

struct SyncView: View {
    let modelContainer: ModelContainer

    @Environment(SettingsStore.self) private var settings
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

                Section {
                    Button {
                        runSync(trigger: preset == .last24Hours ? .manual : .backfill)
                    } label: {
                        Label(isRunning ? "Läuft" : "Synchronisieren", systemImage: "arrow.triangle.2.circlepath")
                    }
                    .disabled(isRunning)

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

    private func runSync(trigger: SyncTrigger) {
        isRunning = true
        statusMessage = nil
        let snapshot = settings.snapshot()
        let interval = preset.interval(customStart: customStart, customEnd: customEnd)

        Task {
            let engine = SyncEngine(modelContainer: modelContainer, settings: snapshot)
            let result = await engine.run(range: interval, trigger: trigger)
            await MainActor.run {
                isRunning = false
                statusMessage = "Importiert: \(result.totalImported), Duplikate: \(result.skippedDuplicates), Fehler: \(result.failedEntries)"
                BackgroundSyncScheduler.scheduleAppRefresh(enabled: settings.automaticRefreshEnabled)
                BackgroundSyncScheduler.scheduleProcessing(enabled: settings.automaticRefreshEnabled)
            }
        }
    }
}
