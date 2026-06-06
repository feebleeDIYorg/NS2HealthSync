import SwiftData
import SwiftUI

struct RootView: View {
    let modelContainer: ModelContainer

    var body: some View {
        TabView {
            DashboardView(modelContainer: modelContainer)
                .tabItem {
                    Label("Status", systemImage: "chart.bar.xaxis")
                }

            SyncView(modelContainer: modelContainer)
                .tabItem {
                    Label("Sync", systemImage: "arrow.triangle.2.circlepath")
                }

            SettingsView(modelContainer: modelContainer)
                .tabItem {
                    Label("Server", systemImage: "server.rack")
                }

            LogsView()
                .tabItem {
                    Label("Logs", systemImage: "list.bullet.rectangle")
                }
        }
    }
}
