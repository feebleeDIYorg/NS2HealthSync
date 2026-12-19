import SwiftData
import SwiftUI

struct RootView: View {
    let modelContainer: ModelContainer

    var body: some View {
        TabView {
            Tab("Übersicht", systemImage: "heart.text.square") {
                DashboardView(modelContainer: modelContainer)
            }

            Tab("Sync", systemImage: "arrow.triangle.2.circlepath") {
                SyncView(modelContainer: modelContainer)
            }

            Tab("Protokoll", systemImage: "list.bullet.rectangle.portrait") {
                LogsView()
            }

            Tab("Einstellungen", systemImage: "gearshape") {
                SettingsView(modelContainer: modelContainer)
            }
        }
    }
}
