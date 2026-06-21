import SwiftUI

struct AddFoodView: View {
    @Environment(DataStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    /// When set, new entry is added to this day (e.g. when adding from a past day).
    var initialDate: Date? = nil

    @State private var name = ""
    @State private var weightText = ""
    @State private var amountText = "1"
    @State private var caloriesPer100gText = ""
    @State private var caloriesPerUnitText = ""
    @State private var unitLabelText = "serving"
    @State private var shop = ""
    @State private var date = Date()
    @State private var logByWeight = false
    @State private var weightByPer100g = true
    @State private var totalCaloriesText = ""
    @State private var selectedSavedFood: SavedFood?

    @FocusState private var nameFieldFocused: Bool

    private var suggestions: [SavedFood] {
        store.matchingSavedFoods(query: name)
    }

    private var likelyNowFoods: [SavedFood] {
        store.recentFoodPredictions(referenceDate: date, maxResults: 5)
    }

    private var useWeightMode: Bool {
        if let f = selectedSavedFood { return f.isWeightBased }
        return logByWeight
    }

    private var computedCalories: Int? {
        if useWeightMode {
            guard let w = Double(weightText.replacingOccurrences(of: ",", with: ".")), w > 0 else { return nil }
            if let f = selectedSavedFood {
                guard let p = f.effectiveCaloriesPer100g else { return nil }
                return Int((w / 100) * p)
            }
            if weightByPer100g {
                guard let p = Double(caloriesPer100gText.replacingOccurrences(of: ",", with: ".")) else { return nil }
                return Int((w / 100) * p)
            } else {
                guard let t = Double(totalCaloriesText.replacingOccurrences(of: ",", with: ".")) else { return nil }
                return Int(t.rounded())
            }
        } else {
            guard let a = Double(amountText.replacingOccurrences(of: ",", with: ".")), a > 0 else { return nil }
            let perUnit: Double?
            if let f = selectedSavedFood { perUnit = f.effectiveCaloriesPerUnit?.kcal }
            else { perUnit = Double(caloriesPerUnitText.replacingOccurrences(of: ",", with: ".")) }
            guard let p = perUnit else { return nil }
            return Int(a * p)
        }
    }

    private var canSave: Bool {
        let n = name.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty, let cal = computedCalories, cal > 0 else { return false }
        if selectedSavedFood != nil { return true }
        if useWeightMode {
            guard Double(weightText.replacingOccurrences(of: ",", with: ".")) != nil else { return false }
            if weightByPer100g { return Double(caloriesPer100gText.replacingOccurrences(of: ",", with: ".")) != nil }
            return Double(totalCaloriesText.replacingOccurrences(of: ",", with: ".")) != nil
        }
        return Double(amountText.replacingOccurrences(of: ",", with: ".")) != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !likelyNowFoods.isEmpty {
                    Section("Likely now") {
                        ForEach(likelyNowFoods) { food in
                            Button {
                                fillFrom(food)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(food.name)
                                            .foregroundStyle(.primary)
                                        Text(food.kcalSummary)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "sparkles")
                                        .foregroundStyle(.tertiary)
                                }
                            }
                        }
                    }
                }

                Section {
                    TextField("What did you eat?", text: $name)
                        .focused($nameFieldFocused)
                        .textInputAutocapitalization(.words)
                        .submitLabel(.next)
                        .onChange(of: name) { _, newValue in
                            let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !trimmed.isEmpty else {
                                selectedSavedFood = nil
                                return
                            }
                            guard let exact = store.savedFoods.first(where: {
                                $0.name.trimmingCharacters(in: .whitespacesAndNewlines)
                                    .caseInsensitiveCompare(trimmed) == .orderedSame
                            }) else { return }
                            selectedSavedFood = exact
                            applyPortionDefaults(from: exact)
                        }
                }

                if nameFieldFocused && !suggestions.isEmpty {
                    Section("Recent Foods") {
                        ForEach(suggestions.prefix(5)) { food in
                            Button {
                                fillFrom(food)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(food.name)
                                            .foregroundStyle(.primary)
                                        Text(food.kcalSummary)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        if let s = food.shop, !s.isEmpty {
                                            Text(s)
                                                .font(.caption2)
                                                .foregroundStyle(.tertiary)
                                        }
                                    }
                                    Spacer()
                                    Image(systemName: "arrow.up.left")
                                        .font(.caption)
                                        .foregroundStyle(.tertiary)
                                }
                            }
                        }
                    }
                }

                if selectedSavedFood == nil {
                    Section("How to log") {
                        Picker("", selection: $logByWeight) {
                            Text("By weight / volume (g or ml)").tag(true)
                            Text("By amount (1, 2…)").tag(false)
                        }
                        .pickerStyle(.segmented)
                    }
                }

                if useWeightMode {
                    Section(selectedSavedFood != nil ? "Weight" : "Weight & calories") {
                        HStack {
                            Text("Weight / volume")
                            Spacer()
                            TextField("g or ml", text: $weightText)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(maxWidth: 120)
                        }
                        if selectedSavedFood == nil {
                            Picker("Enter as", selection: $weightByPer100g) {
                                Text("Per 100g / 100ml").tag(true)
                                Text("Total").tag(false)
                            }
                            .pickerStyle(.segmented)
                            if weightByPer100g {
                                HStack {
                                    Text("kcal per 100g or 100ml")
                                    Spacer()
                                    TextField("e.g. 60", text: $caloriesPer100gText)
                                        .keyboardType(.decimalPad)
                                        .multilineTextAlignment(.trailing)
                                        .frame(maxWidth: 120)
                                }
                            } else {
                                HStack {
                                    Text("Total kcal")
                                    Spacer()
                                    TextField("e.g. 72", text: $totalCaloriesText)
                                        .keyboardType(.decimalPad)
                                        .multilineTextAlignment(.trailing)
                                        .frame(maxWidth: 120)
                                }
                            }
                        }
                    }
                } else {
                    Section(selectedSavedFood != nil ? "Amount" : "Amount & kcal per unit") {
                        HStack {
                            Text("Amount")
                            Spacer()
                            Button {
                                adjustAmount(by: -1)
                            } label: {
                                Image(systemName: "minus.circle.fill")
                                    .font(.title2)
                                    .symbolRenderingMode(.hierarchical)
                            }
                            .buttonStyle(.borderless)
                            TextField("e.g. 1 or 2", text: $amountText)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.center)
                                .frame(minWidth: 56, maxWidth: 100)
                            Button {
                                adjustAmount(by: 1)
                            } label: {
                                Image(systemName: "plus.circle.fill")
                                    .font(.title2)
                                    .symbolRenderingMode(.hierarchical)
                            }
                            .buttonStyle(.borderless)
                        }
                        if selectedSavedFood == nil {
                            HStack {
                                Text("kcal per unit")
                                Spacer()
                                TextField("e.g. 105", text: $caloriesPerUnitText)
                                    .keyboardType(.decimalPad)
                                    .multilineTextAlignment(.trailing)
                                    .frame(maxWidth: 120)
                            }
                            HStack {
                                Text("Unit label")
                                Spacer()
                                TextField("e.g. medium, slice", text: $unitLabelText)
                                    .multilineTextAlignment(.trailing)
                                    .frame(maxWidth: 140)
                            }
                        }
                    }
                }

                if let cal = computedCalories, cal > 0 {
                    Section {
                        HStack {
                            Text("Total")
                            Spacer()
                            Text("\(cal) kcal")
                                .fontWeight(.medium)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section {
                    HStack {
                        Text("Shop")
                        Spacer()
                        TextField("optional", text: $shop)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 200)
                    }
                }

                DateTimeSection(date: $date)

                Section {
                    Button {
                        // TODO: implement web search
                    } label: {
                        Label("Search Web for Calories", systemImage: "globe")
                    }
                    .disabled(true)

                    Button {
                        // TODO: implement barcode scanning
                    } label: {
                        Label("Scan Barcode", systemImage: "barcode.viewfinder")
                    }
                    .disabled(true)

                    Button {
                        // TODO: implement photo recognition
                    } label: {
                        Label("Take Photo", systemImage: "camera")
                    }
                    .disabled(true)
                }
            }
            .onAppear {
                date = store.suggestedDateForNewFood(dayOverride: initialDate)
            }
            .navigationTitle("Add Food")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") { save() }
                        .fontWeight(.semibold)
                        .disabled(!canSave)
                }
            }
        }
    }

    private func adjustAmount(by delta: Double) {
        let t = amountText.replacingOccurrences(of: ",", with: ".")
        var v = Double(t) ?? 1
        v = max(0.25, v + delta)
        if v == floor(v) {
            amountText = String(Int(v))
        } else {
            amountText = String(format: "%.1f", v)
        }
    }

    private func fillFrom(_ food: SavedFood) {
        name = food.name
        shop = food.shop ?? ""
        selectedSavedFood = food
        applyPortionDefaults(from: food)
        nameFieldFocused = false
    }

    private func applyPortionDefaults(from food: SavedFood) {
        if food.isWeightBased {
            let last = store.lastPortion(for: food).weightGrams
            if let value = last {
                weightText = value == floor(value) ? String(Int(value)) : String(format: "%.1f", value)
            } else {
                weightText = ""
            }
            amountText = "1"
        } else {
            let last = store.lastPortion(for: food).amount
            if let value = last {
                amountText = value == floor(value) ? String(Int(value)) : String(format: "%.1f", value)
            } else {
                amountText = "1"
            }
            weightText = ""
        }
    }

    private func save() {
        guard let cal = computedCalories else { return }
        let n = name.trimmingCharacters(in: .whitespaces)
        let weight: Double? = useWeightMode ? Double(weightText.replacingOccurrences(of: ",", with: ".")) : nil
        let amount: Double? = useWeightMode ? nil : Double(amountText.replacingOccurrences(of: ",", with: "."))
        let entry = FoodEntry(
            name: n,
            calories: cal,
            weightGrams: weight,
            amount: amount,
            shop: shop.isEmpty ? nil : shop,
            date: date.roundedToNearestFiveMinutes()
        )
        var unitLabel: String? = nil
        if selectedSavedFood == nil && !useWeightMode {
            unitLabel = unitLabelText.isEmpty ? "serving" : unitLabelText
        }
        store.addFood(entry, unitLabelForNew: unitLabel)
        dismiss()
    }
}
