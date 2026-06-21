import SwiftUI
#if os(iOS)
import UIKit
#endif

struct SettingsView: View {
    @Environment(DataStore.self) private var store
    @AppStorage("appearance") private var appearance = "system"
    @State private var showingDeleteFoodAlert = false
    @State private var showingDeleteBowelAlert = false
    @State private var showingDeleteWeightAlert = false
    @State private var dangerZoneExpanded = false
    @State private var showingSavedFoods = false
    @State private var copiedFeedback: String?

    var body: some View {
        NavigationStack {
            List {
                Section("Appearance") {
                    Picker("Theme", selection: $appearance) {
                        Text("System").tag("system")
                        Text("Light").tag("light")
                        Text("Dark").tag("dark")
                    }
                    .pickerStyle(.segmented)
                }

                Section("Saved Foods") {
                    NavigationLink {
                        SavedFoodsListView()
                    } label: {
                        HStack {
                            Label("My Foods", systemImage: "heart.text.clipboard")
                            Spacer()
                            Text("\(store.savedFoods.count)")
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section("Export (copy to clipboard)") {
                    ExportButton(label: "All data — last 7 days", feedback: $copiedFeedback, key: "all7") {
                        store.exportToJSON(range: .last7Days)
                    }
                    ExportButton(label: "All data — full", feedback: $copiedFeedback, key: "allFull") {
                        store.exportToJSON(range: .full)
                    }
                    ExportButton(label: "Food only — last 7 days", feedback: $copiedFeedback, key: "food7") {
                        store.exportFoodToJSON(range: .last7Days)
                    }
                    ExportButton(label: "Food only — full", feedback: $copiedFeedback, key: "foodFull") {
                        store.exportFoodToJSON(range: .full)
                    }
                    ExportButton(label: "Weight only — last 7 days", feedback: $copiedFeedback, key: "weight7") {
                        store.exportWeightToJSON(range: .last7Days)
                    }
                    ExportButton(label: "Weight only — full", feedback: $copiedFeedback, key: "weightFull") {
                        store.exportWeightToJSON(range: .full)
                    }
                    ExportButton(label: "Bowel only — last 7 days", feedback: $copiedFeedback, key: "bowel7") {
                        store.exportBowelToJSON(range: .last7Days)
                    }
                    ExportButton(label: "Bowel only — full", feedback: $copiedFeedback, key: "bowelFull") {
                        store.exportBowelToJSON(range: .full)
                    }
                }

                Section("Import") {
                    NavigationLink {
                        ImportDataView()
                    } label: {
                        Label("Import from backup", systemImage: "square.and.arrow.down")
                    }
                }

                Section("Data") {
                    HStack {
                        Label("Food Entries", systemImage: "fork.knife")
                        Spacer()
                        Text("\(store.foodEntries.count)")
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Label("Weight Entries", systemImage: "scalemass")
                        Spacer()
                        Text("\(store.weightEntries.count)")
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Label("Bowel Entries", systemImage: "list.clipboard")
                        Spacer()
                        Text("\(store.bowelEntries.count)")
                            .foregroundStyle(.secondary)
                    }
                }

                Section {
                    DisclosureGroup("Delete all data…", isExpanded: $dangerZoneExpanded) {
                        Button(role: .destructive) {
                            showingDeleteFoodAlert = true
                        } label: {
                            Label("Delete All Food Data", systemImage: "trash")
                        }
                        .alert("Delete All Food Data?", isPresented: $showingDeleteFoodAlert) {
                            Button("Delete", role: .destructive) {
                                store.foodEntries.removeAll()
                                store.savedFoods.removeAll()
                            }
                            Button("Cancel", role: .cancel) {}
                        } message: {
                            Text("This will permanently delete all food entries and saved foods.")
                        }

                        Button(role: .destructive) {
                            showingDeleteBowelAlert = true
                        } label: {
                            Label("Delete All Bowel Data", systemImage: "trash")
                        }
                        .alert("Delete All Bowel Data?", isPresented: $showingDeleteBowelAlert) {
                            Button("Delete", role: .destructive) {
                                store.bowelEntries.removeAll()
                            }
                            Button("Cancel", role: .cancel) {}
                        } message: {
                            Text("This will permanently delete all bowel movement entries.")
                        }

                        Button(role: .destructive) {
                            showingDeleteWeightAlert = true
                        } label: {
                            Label("Delete All Weight Data", systemImage: "trash")
                        }
                        .alert("Delete All Weight Data?", isPresented: $showingDeleteWeightAlert) {
                            Button("Delete", role: .destructive) {
                                store.weightEntries.removeAll()
                            }
                            Button("Cancel", role: .cancel) {}
                        } message: {
                            Text("This will permanently delete all weight entries.")
                        }
                    }
                }

                Section {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text("1.0")
                            .foregroundStyle(.secondary)
                    }
                } footer: {
                    Text("Tracker — Food & Bowel Logging")
                        .frame(maxWidth: .infinity)
                        .padding(.top, 8)
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Settings")
        }
    }
}

private struct ExportButton: View {
    let label: String
    @Binding var feedback: String?
    let key: String
    let getData: () -> String?

    var body: some View {
        Button {
            if let json = getData() {
                #if os(iOS)
                UIPasteboard.general.string = json
                #endif
                feedback = key
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                    if feedback == key { feedback = nil }
                }
            }
        } label: {
            Label(feedback == key ? "Copied!" : label, systemImage: "doc.on.doc")
        }
        .disabled(feedback == key)
    }
}

struct ImportDataView: View {
    @Environment(DataStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var pastedText = ""
    @State private var message: String?
    @State private var isSuccess = false

    var body: some View {
        Form {
            Section {
                TextEditor(text: $pastedText)
                    .font(.system(.body, design: .monospaced))
                    .frame(minHeight: 200)
                    .overlay(alignment: .topLeading) {
                        if pastedText.isEmpty {
                            Text("Paste JSON backup here…")
                                .foregroundStyle(.secondary)
                                .padding(8)
                                .allowsHitTesting(false)
                        }
                    }
            } header: {
                Text("Backup JSON")
            } footer: {
                Text("Paste the JSON you copied from \"Copy all data\" above. This will replace all current data.")
            }

            Section {
                Button("Import") {
                    let trimmed = pastedText.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else {
                        message = "Nothing to import."
                        isSuccess = false
                        return
                    }
                    if let error = store.importFromJSON(trimmed) {
                        message = error
                        isSuccess = false
                    } else {
                        message = "Import complete."
                        isSuccess = true
                    }
                }
                .disabled(pastedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                if let message {
                    HStack(spacing: 6) {
                        Image(systemName: isSuccess ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(isSuccess ? .green : .orange)
                        Text(message)
                            .foregroundStyle(isSuccess ? .primary : .secondary)
                    }
                }
            }
        }
        .navigationTitle("Import")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct SavedFoodsListView: View {
    @Environment(DataStore.self) private var store
    @AppStorage("savedFoodsSortOrder") private var sortOrder = "alphabetical"

    private var sortedByAlphabet: [SavedFood] {
        store.savedFoods.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// Group by shop (empty = "No shop"), then sort groups by shop name, foods within group by name.
    private var groupedByShop: [(shop: String, foods: [SavedFood])] {
        let grouped = Dictionary(grouping: store.savedFoods) { (food: SavedFood) -> String in
            food.shop?.trimmingCharacters(in: .whitespaces).isEmpty == false ? food.shop! : ""
        }
        return grouped
            .map { (shop: $0.key.isEmpty ? "No shop" : $0.key, foods: $0.value.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }) }
            .sorted { lhs, rhs in
                if lhs.shop == "No shop" { return false }
                if rhs.shop == "No shop" { return true }
                return lhs.shop.localizedCaseInsensitiveCompare(rhs.shop) == .orderedAscending
            }
    }

    var body: some View {
        List {
            if store.savedFoods.isEmpty {
                ContentUnavailableView(
                    "No Saved Foods",
                    systemImage: "tray",
                    description: Text("Foods you log will appear here for quick re-entry")
                )
            } else {
                Section {
                    Picker("Sort", selection: $sortOrder) {
                        Text("A–Z").tag("alphabetical")
                        Text("By shop").tag("byShop")
                    }
                    .pickerStyle(.segmented)
                }

                if sortOrder == "byShop" {
                    ForEach(groupedByShop, id: \.shop) { group in
                        Section(group.shop) {
                            ForEach(group.foods) { food in
                                SavedFoodRow(food: food)
                            }
                            .onDelete { offsets in
                                for index in offsets {
                                    store.deleteSavedFood(group.foods[index])
                                }
                            }
                        }
                    }
                } else {
                    ForEach(sortedByAlphabet) { food in
                        SavedFoodRow(food: food)
                    }
                    .onDelete { offsets in
                        let foods = sortedByAlphabet
                        for index in offsets {
                            store.deleteSavedFood(foods[index])
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Saved Foods")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct SavedFoodRow: View {
    let food: SavedFood

    var body: some View {
        NavigationLink {
            EditSavedFoodView(food: food)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(food.name)
                HStack(spacing: 4) {
                    Text(food.kcalSummary)
                    if let s = food.shop, !s.isEmpty {
                        Text("· \(s)")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
    }
}

struct EditSavedFoodView: View {
    @Environment(DataStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let food: SavedFood

    @State private var name: String = ""
    @State private var shop: String = ""
    @State private var logByWeight: Bool = true
    @State private var caloriesPer100gText: String = ""
    @State private var caloriesPerUnitText: String = ""
    @State private var unitLabelText: String = "serving"

    var body: some View {
        Form {
            Section("Name") {
                TextField("Name", text: $name)
            }
            Section("Shop") {
                TextField("Optional", text: $shop)
            }
            Section("How to log") {
                Picker("", selection: $logByWeight) {
                    Text("By weight / volume (kcal/100g or 100ml)").tag(true)
                    Text("By amount (kcal per unit)").tag(false)
                }
                .pickerStyle(.segmented)
            }
            if logByWeight {
                Section("Calories per 100g or 100ml") {
                    TextField("e.g. 60", text: $caloriesPer100gText)
                        .keyboardType(.decimalPad)
                }
            } else {
                Section("Calories per unit") {
                    TextField("e.g. 105", text: $caloriesPerUnitText)
                        .keyboardType(.decimalPad)
                }
                Section("Unit label") {
                    TextField("e.g. medium, slice", text: $unitLabelText)
                }
            }
        }
        .navigationTitle("Edit Food")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            name = food.name
            shop = food.shop ?? ""
            logByWeight = food.isWeightBased
            if let p = food.caloriesPer100g ?? food.effectiveCaloriesPer100g {
                caloriesPer100gText = String(format: "%.0f", p)
            } else {
                caloriesPer100gText = ""
            }
            if let p = food.caloriesPerUnit ?? food.effectiveCaloriesPerUnit?.kcal {
                caloriesPerUnitText = String(format: "%.0f", p)
            } else {
                caloriesPerUnitText = ""
            }
            unitLabelText = food.unitLabel ?? "serving"
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { save() }
                    .fontWeight(.semibold)
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || !canSave)
            }
        }
    }

    private var canSave: Bool {
        if logByWeight {
            return Double(caloriesPer100gText.replacingOccurrences(of: ",", with: ".")) != nil
        } else {
            return Double(caloriesPerUnitText.replacingOccurrences(of: ",", with: ".")) != nil
        }
    }

    private func save() {
        let n = name.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { return }
        var updated = food
        updated.name = n
        updated.shop = shop.isEmpty ? nil : shop
        updated.calories = nil
        updated.weightGrams = nil
        if logByWeight {
            updated.caloriesPer100g = Double(caloriesPer100gText.replacingOccurrences(of: ",", with: "."))
            updated.caloriesPerUnit = nil
            updated.unitLabel = nil
        } else {
            updated.caloriesPer100g = nil
            updated.caloriesPerUnit = Double(caloriesPerUnitText.replacingOccurrences(of: ",", with: "."))
            updated.unitLabel = unitLabelText.isEmpty ? "serving" : unitLabelText
        }
        store.updateSavedFood(updated)
        dismiss()
    }
}
