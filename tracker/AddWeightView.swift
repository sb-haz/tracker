import SwiftUI

struct EditWeightView: View {
    @Environment(DataStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let entry: WeightEntry

    @State private var date = Date()
    @State private var weightText = ""
    @State private var bowelTiming: BeforeAfter? = nil
    @State private var clothesLevel: ClothesLevel? = nil
    @State private var holdingPhone: Bool? = nil
    @State private var notes = ""

    private var canSave: Bool {
        Double(weightText.replacingOccurrences(of: ",", with: ".")) != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text("Weight")
                        Spacer()
                        TextField("kg", text: $weightText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 120)
                    }
                    DateTimeSection(date: $date)
                }

                Section("Context (optional)") {
                    Picker("Bowel movement", selection: $bowelTiming) {
                        Text("Not specified").tag(nil as BeforeAfter?)
                        ForEach(BeforeAfter.allCases) { t in
                            Text("\(t.rawValue)").tag(t as BeforeAfter?)
                        }
                    }
                    Picker("Clothes", selection: $clothesLevel) {
                        Text("Not specified").tag(nil as ClothesLevel?)
                        ForEach(ClothesLevel.allCases) { level in
                            Text(level.rawValue).tag(level as ClothesLevel?)
                        }
                    }
                    Picker("Phone etc.", selection: $holdingPhone) {
                        Text("Not specified").tag(nil as Bool?)
                        Text("Yes").tag(true as Bool?)
                        Text("No").tag(false as Bool?)
                    }
                }

                Section("Notes") {
                    TextField("Optional notes…", text: $notes, axis: .vertical)
                        .lineLimit(2...5)
                }
            }
            .onAppear {
                date = entry.date.roundedToNearestFiveMinutes()
                weightText = String(format: "%.1f", entry.weightKg)
                bowelTiming = entry.bowelTiming
                clothesLevel = entry.clothesLevel
                holdingPhone = entry.holdingPhone
                notes = entry.notes ?? ""
            }
            .navigationTitle("Edit Weight")
            .navigationBarTitleDisplayMode(.inline)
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
        let text = weightText.replacingOccurrences(of: ",", with: ".")
        guard let value = Double(text) else { return }

        var updated = entry
        updated.date = date.roundedToNearestFiveMinutes()
        updated.weightKg = value
        updated.bowelTiming = bowelTiming
        updated.clothesLevel = clothesLevel
        updated.holdingPhone = holdingPhone
        updated.notes = notes.isEmpty ? nil : notes
        store.updateWeight(updated)
        dismiss()
    }
}

struct AddWeightView: View {
    @Environment(DataStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var date = Date()
    @State private var weightText = ""
    @State private var bowelTiming: BeforeAfter? = .before
    @State private var clothesLevel: ClothesLevel? = .minimal
    @State private var holdingPhone: Bool? = false
    @State private var notes = ""

    private var canSave: Bool {
        Double(weightText.replacingOccurrences(of: ",", with: ".")) != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text("Weight")
                        Spacer()
                        TextField("kg", text: $weightText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 120)
                    }
                    DateTimeSection(date: $date)
                }

                Section("Context (optional)") {
                    Picker("Bowel movement", selection: $bowelTiming) {
                        Text("Not specified").tag(nil as BeforeAfter?)
                        ForEach(BeforeAfter.allCases) { t in
                            Text("\(t.rawValue)").tag(t as BeforeAfter?)
                        }
                    }
                    Picker("Clothes", selection: $clothesLevel) {
                        Text("Not specified").tag(nil as ClothesLevel?)
                        ForEach(ClothesLevel.allCases) { level in
                            Text(level.rawValue).tag(level as ClothesLevel?)
                        }
                    }
                    Picker("Phone etc.", selection: $holdingPhone) {
                        Text("Not specified").tag(nil as Bool?)
                        Text("Yes").tag(true as Bool?)
                        Text("No").tag(false as Bool?)
                    }
                }

                Section("Notes") {
                    TextField("Optional notes…", text: $notes, axis: .vertical)
                        .lineLimit(2...5)
                }
            }
            .onAppear {
                date = date.roundedToNearestFiveMinutes()
            }
            .navigationTitle("Add Weight")
            .navigationBarTitleDisplayMode(.inline)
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
        let text = weightText.replacingOccurrences(of: ",", with: ".")
        guard let value = Double(text) else { return }

        let entry = WeightEntry(
            date: date.roundedToNearestFiveMinutes(),
            weightKg: value,
            bowelTiming: bowelTiming,
            eatingTiming: nil,
            clothesLevel: clothesLevel,
            holdingPhone: holdingPhone,
            notes: notes.isEmpty ? nil : notes
        )
        store.addWeight(entry)
        dismiss()
    }
}

