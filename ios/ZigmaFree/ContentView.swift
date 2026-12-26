import SwiftUI

struct ContentView: View {
    @State private var selection = 0

    var body: some View {
        TabView(selection: $selection) {
            NavigationStack {
                DashboardView(openSettings: { selection = 2 })
            }
            .tabItem { Label("Übersicht", systemImage: "circle.grid.2x2.fill") }
            .tag(0)

            NavigationStack { RobotMapView() }
                .tabItem { Label("Karte", systemImage: "map.fill") }
                .tag(1)

            NavigationStack { SettingsView() }
                .tabItem { Label("Einstellungen", systemImage: "slider.horizontal.3") }
                .tag(2)
        }
        .background(ZigmaPalette.canvas)
    }
}
