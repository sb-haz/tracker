import SwiftUI

/// Stored in AppStorage; "system" | "light" | "dark"
private enum AppearanceOption: String, CaseIterable, Identifiable {
    case system = "system"
    case light = "light"
    case dark = "dark"
    var id: String { rawValue }
    var label: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

struct ContentView: View {
    @AppStorage("appearance") private var appearanceRaw = AppearanceOption.system.rawValue

    private var colorScheme: ColorScheme? {
        AppearanceOption(rawValue: appearanceRaw)?.colorScheme
    }

    var body: some View {
        TabView {
            Tab("Food", systemImage: "fork.knife") {
                FoodListView()
            }
            Tab("Bowel", systemImage: "list.clipboard") {
                BowelListView()
            }
            Tab("Weight", systemImage: "scalemass") {
                WeightListView()
            }
            Tab("Analytics", systemImage: "chart.bar.xaxis") {
                AnalyticsView()
            }
            Tab("Settings", systemImage: "gearshape") {
                SettingsView()
            }
        }
        .preferredColorScheme(colorScheme)
    }
}
