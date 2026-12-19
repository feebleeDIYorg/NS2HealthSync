import SwiftData
import SwiftUI
import UIKit

struct SettingsView: View {
    let modelContainer: ModelContainer

    @Environment(SettingsStore.self) private var settings
    @State private var credentialDraft = ""
    @State private var isTestingConnection = false
    @State private var connectionResult: ConnectionResult?
    @State private var healthMessage: String?
    @State private var isConfirmingCredentialDeletion = false

    private enum ConnectionResult {
        case success(String)
        case failure(String)
    }

    var body: some View {
        @Bindable var settings = settings

        NavigationStack {
            Form {
                Section {
                    LabeledContent("Adresse") {
                        TextField("https://dein-nightscout.example", text: $settings.baseURLString)
                            .multilineTextAlignment(.trailing)
                            .textContentType(.URL)
                            .textInputAutocapitalization(.never)
                            .keyboardType(.URL)
                            .autocorrectionDisabled()
                    }

                    Picker("Anmeldung", selection: $settings.authMethod) {
                        ForEach(AuthMethod.allCases) { method in
                            Text(method.title).tag(method)
                        }
                    }
                    .onChange(of: settings.authMethod) { _, _ in
                        credentialDraft = settings.credentialValue() ?? ""
                    }

                    LabeledContent(settings.authMethod.title) {
                        SecureField("Erforderlich", text: $credentialDraft)
                            .multilineTextAlignment(.trailing)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                } header: {
                    Text("Nightscout-Server")
                } footer: {
                    Text("Der Zugang wird nur im Schlüsselbund dieses iPhones gespeichert.")
                }

                Section {
                    Button(action: saveAndTestConnection) {
                        HStack {
                            Text("Speichern und Verbindung prüfen")
                            Spacer()
                            if isTestingConnection {
                                ProgressView()
                            }
                        }
                    }
                    .disabled(isTestingConnection || settings.baseURLString.isEmpty || credentialDraft.isEmpty)

                    if let connectionResult {
                        switch connectionResult {
                        case .success(let message):
                            Label(message, systemImage: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        case .failure(let message):
                            Label(message, systemImage: "exclamationmark.triangle.fill")
                                .foregroundStyle(.red)
                        }
                    }
                }

                Section {
                    Button(action: requestHealthKitAuthorization) {
                        Label {
                            Text("Zugriff auf Health erlauben")
                        } icon: {
                            SettingsIcon(systemName: "heart.fill", tint: .pink)
                        }
                    }

                    Button(action: openAppSettings) {
                        Label {
                            Text("Berechtigungen in Einstellungen")
                        } icon: {
                            SettingsIcon(systemName: "gearshape.fill", tint: .gray)
                        }
                    }

                    if let healthMessage {
                        Text(healthMessage)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Health")
                } footer: {
                    Text("Erteilte Berechtigungen änderst du in der Health-App unter Profil › Apps.")
                }

                Section {
                    Toggle("HTTP erlauben", isOn: $settings.allowHTTPForLocalTesting)
                } header: {
                    Text("Erweitert")
                } footer: {
                    Text("Nur für Tests mit einem Server im lokalen Netz. Ohne HTTPS wird der Zugang unverschlüsselt übertragen.")
                }

                Section {
                    PrivacyRow(title: "Zugang im Schlüsselbund", systemName: "key.fill", tint: .gray)
                    PrivacyRow(title: "Nur verschlüsselte Verbindungen", systemName: "lock.fill", tint: .blue)
                    PrivacyRow(title: "Protokoll bleibt auf dem Gerät", systemName: "internaldrive.fill", tint: .indigo)
                    PrivacyRow(title: "Keine Analysedienste", systemName: "hand.raised.fill", tint: .green)
                } header: {
                    Text("Datenschutz")
                }

                Section {
                    Button("Zugang löschen", role: .destructive) {
                        isConfirmingCredentialDeletion = true
                    }
                    .disabled(credentialDraft.isEmpty && settings.credentialValue() == nil)
                    .confirmationDialog(
                        "Zugang löschen?",
                        isPresented: $isConfirmingCredentialDeletion,
                        titleVisibility: .visible
                    ) {
                        Button("Zugang löschen", role: .destructive, action: clearSensitiveData)
                    } message: {
                        Text("Bis du ihn erneut einträgst, kann nicht mehr synchronisiert werden.")
                    }
                }
            }
            .navigationTitle("Einstellungen")
            .onAppear {
                credentialDraft = settings.credentialValue() ?? ""
            }
        }
    }

    private func saveAndTestConnection() {
        isTestingConnection = true
        connectionResult = nil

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
                    connectionResult = .success("Verbunden, Einheit \(status.glucoseUnit.title)")
                    isTestingConnection = false
                }
            } catch {
                await MainActor.run {
                    connectionResult = .failure(error.localizedDescription)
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
                    healthMessage = "Berechtigungen aktualisiert."
                }
            } catch {
                await MainActor.run {
                    healthMessage = error.localizedDescription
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
            connectionResult = nil
        } catch {
            connectionResult = .failure(error.localizedDescription)
        }
    }
}

private struct PrivacyRow: View {
    let title: String
    let systemName: String
    let tint: Color

    var body: some View {
        Label {
            Text(title)
        } icon: {
            SettingsIcon(systemName: systemName, tint: tint)
        }
    }
}
