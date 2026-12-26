import SwiftUI

@main
struct ZigmaFreeApp: App {
    @StateObject private var store = RobotStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .tint(ZigmaPalette.accent)
                .task { if scenePhase == .active { store.startPolling() } }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { store.startPolling() }
                    else { store.stopPolling() }
                }
        }
    }
}
