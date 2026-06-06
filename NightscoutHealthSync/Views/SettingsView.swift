import SwiftData
import SwiftUI
import UIKit

struct SettingsView: View {
    let modelContainer: ModelContainer

    @Environment(SettingsStore.self) private var settings
    @State private var credentialDraft = ""
    @State private var isTestingConnection = false
    @State private var statusMessage: String?

    var body: some View {
        @Bindable var settings = settings

        NavigationStack {
            Form {
                Section("Nightscout") {
                    TextField("https://dein-nightscout.example", text: $settings.baseURLString)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()

                    Picker("Authentifizierung", selection: $settings.authMethod) {
                        ForEach(AuthMethod.allCases) { method in
                            Text(method.title).tag(method)
                        }
                    }
                    .onChange(of: settings.authMethod) { _, _ in
                        credentialDraft = settings.credentialValue() ?? ""
                    }

                    SecureField(settings.authMethod.title, text: $credentialDraft)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    Toggle("HTTP-Testmodus", isOn: $settings.allowHTTPForLocalTesting)
                }

                Section("Apple Health") {
                    Button {
                        requestHealthKitAuthorization()
                    } label: {
                        Label("Berechtigungen anfordern", systemImage: "heart.text.square")
                    }

                    Button {
                        openAppSettings()
                    } label: {
                        Label("App-Einstellungen öffnen", systemImage: "gearshape")
                    }
                }

                Section("Verbindung") {
                    Button {
                        saveAndTestConnection()
                    } label: {
                        Label(isTestingConnection ? "Prüfe" : "Speichern und prüfen", systemImage: "checkmark.seal")
                    }
                    .disabled(isTestingConnection)

                    if let statusMessage {
                        Text(statusMessage)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Datenschutz") {
                    Label("Keychain", systemImage: "key.fill")
                    Label("HTTPS", systemImage: "lock.fill")
                    Label("Lokale Logs", systemImage: "internaldrive")
                    Label("Keine Analytics", systemImage: "hand.raised.fill")

                    Button(role: .destructive) {
                        clearSensitiveData()
                    } label: {
                        Label("Zugangsdaten löschen", systemImage: "trash")
                    }
                }
            }
            .navigationTitle("Server")
            .onAppear {
                credentialDraft = settings.credentialValue() ?? ""
            }
        }
    }

    private func saveAndTestConnection() {
        isTestingConnection = true
        statusMessage = nil

        Task {
            do {
                try settings.updateCredential(credentialDraft)
                let client = NightscoutClient(
                    configuration: NightscoutClientConfiguration(
                        baseURLString: settings.baseURLString,
                        authMethod: settings.authMethod,
                        credential: settings.credentialValue(),
                        allowHTTPForLocalTesting: settings.allowHTTPForLocalTesting
                    )
                )
                let status = try await client.fetchStatus()
                await MainActor.run {
                    settings.detectedUnit = status.glucoseUnit
                    statusMessage = "Verbunden, Einheit: \(status.glucoseUnit.title)"
                    isTestingConnection = false
                }
            } catch {
                await MainActor.run {
                    statusMessage = error.localizedDescription
                    isTestingConnection = false
                }
            }
        }
    }

    private func requestHealthKitAuthorization() {
        Task {
            do {
                try await HealthKitSyncService().requestAuthorization(for: settings.selectedDataTypes)
                await MainActor.run {
                    statusMessage = "HealthKit-Berechtigungen aktualisiert."
                }
            } catch {
                await MainActor.run {
                    statusMessage = error.localizedDescription
                }
            }
        }
    }

    private func openAppSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    private func clearSensitiveData() {
        do {
            try settings.clearSensitiveData()
            credentialDraft = ""
            statusMessage = "Zugangsdaten gelöscht."
        } catch {
            statusMessage = error.localizedDescription
        }
    }
}
