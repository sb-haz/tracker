import SwiftUI

@main
struct trackerApp: App {
    @State private var store = DataStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                store.refreshPredictionsInBackground()
            }
        }
    }
}
