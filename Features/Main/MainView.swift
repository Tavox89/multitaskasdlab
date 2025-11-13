import SwiftUI

/// Vista principal con navegación a proyectos, reportes y configuración.
struct MainView: View {
    var body: some View {
        TabView {
            NavigationStack {
                ProjectListView()
            }
            .tabItem {
                Label(L10n.projectsTitle, systemImage: "folder")
            }

            NavigationStack {
                ReportView()
            }
            .tabItem {
                Label(L10n.reportsTabTitle, systemImage: "chart.bar")
            }

            NavigationStack {
                SettingsView()
            }
            .tabItem {
                Label(L10n.settingsTabTitle, systemImage: "gearshape")
            }
        }
        .frame(minWidth: 900, minHeight: 600)
    }
}
