import SwiftUI

struct AddMealView: View {
    @Environment(DataStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var useNewMeal = false
    @State private var selectedTemplateID: UUID?
    @State private var mealName = ""
    @State private var selectedFoodIDs: Set<UUID> = []
    @State private var amountByFoodID: [UUID: String] = [:]
    @State private var weightByFoodID: [UUID: String] = [:]
    @State private var date = Date()

    private var selectedTemplate: MealTemplate? {
        guard let selectedTemplateID else { return nil }
        return store.mealTemplates.first(where: { $0.id == selectedTemplateID })
    }

    private var predictedMeals: [MealTemplate] {
        store.recentMealPredictions(referenceDate: date)
    }

    private var canSave: Bool {
        if useNewMeal {
            let trimmed = mealName.trimmingCharacters(in: .whitespacesAndNewlines)
            return !trimmed.isEmpty && !selectedFoodIDs.isEmpty
        }
        return selectedTemplate != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                if !predictedMeals.isEmpty {
                    Section("Likely meal now") {
                        ForEach(predictedMeals) { template in
                            Button {
                                store.addMeal(template, at: date)
                                dismiss()
                            } label: {
                                HStack {
                                    Text(template.name)
                                    Spacer()
                                    Text("\(template.items.count) items")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                Section("Meal mode") {
                    Picker("", selection: $useNewMeal) {
                        Text("Existing meal").tag(false)
                        Text("New meal").tag(true)
                    }
                    .pickerStyle(.segmented)
                }

                if useNewMeal || store.mealTemplates.isEmpty {
                    Section("Meal name") {
                        TextField("e.g. Lunch Bowl", text: $mealName)
                    }

                    Section("Select foods") {
                        if store.savedFoods.isEmpty {
                            Text("Add foods first, then build meals from them.")
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(store.savedFoods) { food in
                                VStack(alignment: .leading, spacing: 8) {
                                    Toggle(isOn: bindingForFoodSelection(food.id)) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(food.name)
                                            Text(food.kcalSummary)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                    }

                                    if selectedFoodIDs.contains(food.id) {
                                        if food.isWeightBased {
                                            HStack {
                                                Text("Default grams/ml")
                                                    .foregroundStyle(.secondary)
                                                Spacer()
                                                TextField("e.g. 100", text: bindingForWeight(food.id))
                                                    .keyboardType(.decimalPad)
                                                    .multilineTextAlignment(.trailing)
                                                    .frame(maxWidth: 110)
                                            }
                                        } else {
                                            HStack {
                                                Text("Default amount")
                                                    .foregroundStyle(.secondary)
                                                Spacer()
                                                TextField("e.g. 1", text: bindingForAmount(food.id))
                                                    .keyboardType(.decimalPad)
                                                    .multilineTextAlignment(.trailing)
                                                    .frame(maxWidth: 110)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                } else {
                    Section("Saved meals") {
                        Picker("Meal", selection: $selectedTemplateID) {
                            Text("Select a meal").tag(nil as UUID?)
                            ForEach(store.mealTemplates) { template in
                                Text(template.name).tag(template.id as UUID?)
                            }
                        }
                    }

                    if let selectedTemplate {
                        Section("Items") {
                            ForEach(selectedTemplate.items) { item in
                                if let food = store.savedFoods.first(where: { $0.id == item.savedFoodID }) {
                                    HStack {
                                        Text(food.name)
                                        Spacer()
                                        Text(food.isWeightBased ? "\(Int(item.defaultWeightGrams ?? 0)) g" : "\(Int(item.defaultAmount ?? 1))x")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }

                DateTimeSection(date: $date)
            }
            .onAppear {
                date = store.suggestedDateForNewFood(dayOverride: nil)
                if selectedTemplateID == nil {
                    selectedTemplateID = store.mealTemplates.first?.id
                }
                seedPortionDefaults()
            }
            .navigationTitle("Add Meal")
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

    private func bindingForFoodSelection(_ id: UUID) -> Binding<Bool> {
        Binding(
            get: { selectedFoodIDs.contains(id) },
            set: { enabled in
                if enabled {
                    selectedFoodIDs.insert(id)
                } else {
                    selectedFoodIDs.remove(id)
                }
            }
        )
    }

    private func bindingForAmount(_ id: UUID) -> Binding<String> {
        Binding(
            get: { amountByFoodID[id] ?? "1" },
            set: { amountByFoodID[id] = $0 }
        )
    }

    private func bindingForWeight(_ id: UUID) -> Binding<String> {
        Binding(
            get: { weightByFoodID[id] ?? "100" },
            set: { weightByFoodID[id] = $0 }
        )
    }

    private func seedPortionDefaults() {
        for food in store.savedFoods {
            let last = store.lastPortion(for: food)
            if food.isWeightBased {
                let grams = last.weightGrams ?? 100
                weightByFoodID[food.id] = grams == floor(grams) ? String(Int(grams)) : String(format: "%.1f", grams)
            } else {
                let amount = last.amount ?? 1
                amountByFoodID[food.id] = amount == floor(amount) ? String(Int(amount)) : String(format: "%.1f", amount)
            }
        }
    }

    private func save() {
        if useNewMeal || store.mealTemplates.isEmpty {
            let trimmed = mealName.trimmingCharacters(in: .whitespacesAndNewlines)
            let items: [MealTemplateItem] = selectedFoodIDs.compactMap { id in
                guard let food = store.savedFoods.first(where: { $0.id == id }) else { return nil }
                if food.isWeightBased {
                    let grams = Double((weightByFoodID[id] ?? "100").replacingOccurrences(of: ",", with: "."))
                    return MealTemplateItem(savedFoodID: id, defaultAmount: nil, defaultWeightGrams: grams ?? 100)
                } else {
                    let amount = Double((amountByFoodID[id] ?? "1").replacingOccurrences(of: ",", with: "."))
                    return MealTemplateItem(savedFoodID: id, defaultAmount: amount ?? 1, defaultWeightGrams: nil)
                }
            }
            store.saveMealTemplate(name: trimmed, items: items)
            if let saved = store.mealTemplates.first(where: { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }) {
                store.addMeal(saved, at: date)
            }
            dismiss()
            return
        }

        if let selectedTemplate {
            store.addMeal(selectedTemplate, at: date)
            dismiss()
        }
    }
}
