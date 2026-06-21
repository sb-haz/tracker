import SwiftUI

struct EditFoodEntryView: View {
    @Environment(DataStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let entry: FoodEntry

    @State private var name = ""
    @State private var weightText = ""
    @State private var amountText = "1"
    @State private var caloriesPer100gText = ""
    @State private var totalCaloriesText = ""
    @State private var weightByPer100g = true
    @State private var logByWeight = true
    @State private var shop = ""
    @State private var date = Date()

    private var useWeightMode: Bool {
        logByWeight
    }

    private var computedCalories: Int? {
        if useWeightMode {
            guard let w = Double(weightText.replacingOccurrences(of: ",", with: ".")), w > 0 else { return nil }
            if weightByPer100g {
                guard let p = Double(caloriesPer100gText.replacingOccurrences(of: ",", with: ".")) else { return nil }
                return Int((w / 100) * p)
            } else {
                return Int((Double(totalCaloriesText.replacingOccurrences(of: ",", with: ".")) ?? 0).rounded())
            }
        } else {
            guard let a = Double(amountText.replacingOccurrences(of: ",", with: ".")), a > 0,
                  let p = Double(caloriesPerUnitText.replacingOccurrences(of: ",", with: ".")) else { return nil }
            return Int(a * p)
        }
    }

    @State private var caloriesPerUnitText = ""

    private var canSave: Bool {
        let n = name.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty, let cal = computedCalories, cal > 0 else { return false }
        if useWeightMode {
            guard Double(weightText.replacingOccurrences(of: ",", with: ".")) != nil else { return false }
            if weightByPer100g { return Double(caloriesPer100gText.replacingOccurrences(of: ",", with: ".")) != nil }
            return Int(totalCaloriesText.replacingOccurrences(of: ",", with: ".")) != nil
        }
        return Double(amountText.replacingOccurrences(of: ",", with: ".")) != nil && Double(caloriesPerUnitText.replacingOccurrences(of: ",", with: ".")) != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Name", text: $name)
                }

                Section("How to log") {
                    Picker("", selection: $logByWeight) {
                        Text("By weight / volume (g or ml)").tag(true)
                        Text("By amount (1, 2…)").tag(false)
                    }
                    .pickerStyle(.segmented)
                }

                if useWeightMode {
                    Section("Weight & calories") {
                        HStack {
                            Text("Weight / volume (g or ml)")
                            Spacer()
                            TextField("g or ml", text: $weightText)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(maxWidth: 120)
                        }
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
                } else {
                    Section("Amount & kcal per unit") {
                        HStack {
                            Text("Amount")
                            Spacer()
                            TextField("e.g. 1 or 2", text: $amountText)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(maxWidth: 120)
                        }
                        HStack {
                            Text("kcal per unit")
                            Spacer()
                            TextField("e.g. 105", text: $caloriesPerUnitText)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(maxWidth: 120)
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

                Section("Shop") {
                    TextField("Optional", text: $shop)
                }

                DateTimeSection(date: $date)
            }
            .onAppear {
                date = date.roundedToNearestFiveMinutes()
            }
            .navigationTitle("Edit Entry")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                name = entry.name
                shop = entry.shop ?? ""
                date = entry.date
                logByWeight = entry.weightGrams != nil
                if let w = entry.weightGrams, w > 0 {
                    weightText = w == floor(w) ? String(Int(w)) : String(format: "%.1f", w)
                    caloriesPer100gText = String(format: "%.0f", Double(entry.calories) / (w / 100))
                    totalCaloriesText = "\(entry.calories)"
                    weightByPer100g = true
                } else {
                    amountText = entry.amount.map { $0 == floor($0) ? String(Int($0)) : String(format: "%.1f", $0) } ?? "1"
                    let amt = entry.amount ?? 1
                    caloriesPerUnitText = amt > 0 ? String(format: "%.0f", Double(entry.calories) / amt) : "\(entry.calories)"
                    weightText = ""
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .fontWeight(.semibold)
                        .disabled(!canSave)
                }
            }
        }
    }

    private func save() {
        guard let cal = computedCalories else { return }
        let n = name.trimmingCharacters(in: .whitespaces)
        let weight: Double? = useWeightMode ? Double(weightText.replacingOccurrences(of: ",", with: ".")) : nil
        let amount: Double? = useWeightMode ? nil : Double(amountText.replacingOccurrences(of: ",", with: "."))
        let updated = FoodEntry(
            id: entry.id,
            name: n,
            calories: cal,
            weightGrams: weight,
            amount: amount,
            shop: shop.isEmpty ? nil : shop,
            date: date.roundedToNearestFiveMinutes()
        )
        store.updateFoodEntry(updated)
        dismiss()
    }
}
