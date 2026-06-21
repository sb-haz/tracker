import SwiftUI

struct AddBowelView: View {
    @Environment(DataStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var date = Date()
    @State private var amount: BowelAmount = .moderate
    @State private var solidPercentage: Double = 70
    @State private var segments: [BowelSegment] = [BowelSegment(type: .smooth)]
    @State private var color: StoolColor = .normal
    @State private var blood: BloodAmount = .none
    @State private var notes = ""

    var body: some View {
        NavigationStack {
            Form {
                DateTimeSection(date: $date)

                Section {
                    Picker("Amount", selection: $amount) {
                        ForEach(BowelAmount.allCases) { a in
                            Text(a.rawValue).tag(a)
                        }
                    }
                }

                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Solid")
                            Spacer()
                            Text("\(Int(solidPercentage))%")
                                .foregroundStyle(.secondary)
                                .fontDesign(.rounded)
                        }
                        Slider(value: $solidPercentage, in: 0...100, step: 5)
                            .onChange(of: solidPercentage) { _, newValue in
                                let snapped = (newValue / 5).rounded() * 5
                                if snapped != solidPercentage {
                                    solidPercentage = snapped
                                }
                            }
                    }
                }

                Section("Consistency") {
                    ForEach($segments) { $segment in
                        Picker(selection: $segment.type) {
                            ForEach(StoolType.allCases) { type in
                                Label(type.rawValue, systemImage: type.icon).tag(type)
                            }
                        } label: {
                            Label("Phase", systemImage: "arrow.right")
                        }
                    }
                    .onDelete { offsets in
                        segments.remove(atOffsets: offsets)
                    }

                    Button {
                        segments.append(BowelSegment(type: .smooth))
                    } label: {
                        Label("Add Phase", systemImage: "plus")
                    }
                }

                Section("Appearance") {
                    Picker("Color", selection: $color) {
                        ForEach(StoolColor.allCases) { c in
                            Text(c.rawValue).tag(c)
                        }
                    }
                    Picker("Blood", selection: $blood) {
                        ForEach(BloodAmount.allCases) { b in
                            Text(b.rawValue).tag(b)
                        }
                    }
                }

                Section("Notes") {
                    TextField("Optional notes...", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .onAppear {
                date = date.roundedToNearestFiveMinutes()
            }
            .navigationTitle("Log Bowel Movement")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .fontWeight(.semibold)
                        .disabled(segments.isEmpty)
                }
            }
        }
    }

    private func save() {
        let entry = BowelEntry(
            date: date.roundedToNearestFiveMinutes(),
            amount: amount,
            solidPercentage: Int(solidPercentage),
            segments: segments,
            color: color == .normal ? nil : color,
            blood: blood == .none ? nil : blood,
            notes: notes.isEmpty ? nil : notes
        )
        store.addBowel(entry)
        dismiss()
    }
}

struct EditBowelView: View {
    @Environment(DataStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let entry: BowelEntry

    @State private var date = Date()
    @State private var amount: BowelAmount = .moderate
    @State private var solidPercentage: Double = 70
    @State private var segments: [BowelSegment] = []
    @State private var color: StoolColor = .normal
    @State private var blood: BloodAmount = .none
    @State private var notes = ""

    var body: some View {
        NavigationStack {
            Form {
                DateTimeSection(date: $date)

                Section {
                    Picker("Amount", selection: $amount) {
                        ForEach(BowelAmount.allCases) { a in
                            Text(a.rawValue).tag(a)
                        }
                    }
                }

                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Solid")
                            Spacer()
                            Text("\(Int(solidPercentage))%")
                                .foregroundStyle(.secondary)
                                .fontDesign(.rounded)
                        }
                        Slider(value: $solidPercentage, in: 0...100, step: 5)
                            .onChange(of: solidPercentage) { _, newValue in
                                let snapped = (newValue / 5).rounded() * 5
                                if snapped != solidPercentage {
                                    solidPercentage = snapped
                                }
                            }
                    }
                }

                Section("Consistency") {
                    ForEach($segments) { $segment in
                        Picker(selection: $segment.type) {
                            ForEach(StoolType.allCases) { type in
                                Label(type.rawValue, systemImage: type.icon).tag(type)
                            }
                        } label: {
                            Label("Phase", systemImage: "arrow.right")
                        }
                    }
                    .onDelete { offsets in
                        segments.remove(atOffsets: offsets)
                    }

                    Button {
                        segments.append(BowelSegment(type: .smooth))
                    } label: {
                        Label("Add Phase", systemImage: "plus")
                    }
                }

                Section("Appearance") {
                    Picker("Color", selection: $color) {
                        ForEach(StoolColor.allCases) { c in
                            Text(c.rawValue).tag(c)
                        }
                    }
                    Picker("Blood", selection: $blood) {
                        ForEach(BloodAmount.allCases) { b in
                            Text(b.rawValue).tag(b)
                        }
                    }
                }

                Section("Notes") {
                    TextField("Optional notes...", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .onAppear {
                date = entry.date.roundedToNearestFiveMinutes()
                amount = entry.amount
                solidPercentage = Double(entry.solidPercentage)
                segments = entry.segments
                color = entry.color ?? .normal
                blood = entry.blood ?? .none
                notes = entry.notes ?? ""
            }
            .navigationTitle("Edit Bowel Entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .fontWeight(.semibold)
                        .disabled(segments.isEmpty)
                }
            }
        }
    }

    private func save() {
        var updated = entry
        updated.date = date.roundedToNearestFiveMinutes()
        updated.amount = amount
        updated.solidPercentage = Int(solidPercentage)
        updated.segments = segments
        updated.color = color == .normal ? nil : color
        updated.blood = blood == .none ? nil : blood
        updated.notes = notes.isEmpty ? nil : notes
        store.updateBowel(updated)
        dismiss()
    }
}
