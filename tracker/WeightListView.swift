import SwiftUI

private struct WeightContextLabel: View {
    let bowel: BeforeAfter?
    let clothes: ClothesLevel?
    let phone: Bool?

    private var parts: [String] {
        var p: [String] = []
        if let b = bowel { p.append("\(b.rawValue) bowel") }
        if let c = clothes { p.append(c.rawValue) }
        if let ph = phone { p.append(ph ? "Phone" : "No phone") }
        return p
    }

    var body: some View {
        if !parts.isEmpty {
            Text(parts.joined(separator: " · "))
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
    }
}

private struct EditableWeightItem: Identifiable {
    let id: UUID
    let entry: WeightEntry
}

struct WeightListView: View {
    @Environment(DataStore.self) private var store
    @State private var showingAddWeight = false
    @State private var entryToEdit: EditableWeightItem?

    var body: some View {
        NavigationStack {
            List {
                if store.weightEntries.isEmpty {
                    Section {
                        ContentUnavailableView(
                            "No Weights Logged",
                            systemImage: "scalemass",
                            description: Text("Tap + to log your weight")
                        )
                    }
                } else {
                    Section {
                        ForEach(store.sortedWeightEntries) { entry in
                            Button {
                                entryToEdit = EditableWeightItem(id: entry.id, entry: entry)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(String(format: "%.1f kg", entry.weightKg))
                                                .font(.body)
                                            Text(entry.date, style: .date)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Text(entry.date, format: .dateTime.hour().minute())
                                            .font(.caption)
                                            .foregroundStyle(.tertiary)
                                    }
                                    if entry.bowelTiming != nil || entry.clothesLevel != nil || entry.holdingPhone != nil {
                                        WeightContextLabel(bowel: entry.bowelTiming, clothes: entry.clothesLevel, phone: entry.holdingPhone)
                                    }
                                }
                                .padding(.vertical, 2)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                        .onDelete { offsets in
                            let entries = store.sortedWeightEntries
                            for index in offsets {
                                store.deleteWeight(entries[index])
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Weight")
            .safeAreaInset(edge: .bottom) {
                FloatingAddButton { showingAddWeight = true }
            }
            .sheet(isPresented: $showingAddWeight) {
                AddWeightView()
            }
            .sheet(item: $entryToEdit) { item in
                EditWeightView(entry: item.entry)
            }
        }
    }
}

