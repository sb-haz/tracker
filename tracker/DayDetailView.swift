import SwiftUI

private struct EditableFoodItem: Identifiable {
    let entry: FoodEntry
    var id: UUID { entry.id }
}

struct DayDetailView: View {
    @Environment(DataStore.self) private var store
    let date: Date
    @State private var entryToEdit: EditableFoodItem?
    @State private var showingAddFood = false

    private var entries: [FoodEntry] {
        let cal = Calendar.current
        return store.foodEntries
            .filter { cal.isDate($0.date, inSameDayAs: date) }
            .sorted { $0.date < $1.date }
    }

    private var title: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: date)
    }

    private var totalCalories: Int {
        entries.reduce(0) { $0 + $1.calories }
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text(date, style: .date)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text("\(totalCalories) kcal")
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                }
                .padding(.vertical, 4)
            }

            ForEach(Array(mealGroups(from: entries).enumerated()), id: \.offset) { _, group in
                Section {
                    ForEach(group.entries) { entry in
                        Button {
                            entryToEdit = EditableFoodItem(entry: entry)
                        } label: {
                            FoodEntryRow(entry: entry)
                        }
                        .buttonStyle(.plain)
                    }
                    .onDelete { offsets in
                        for index in offsets {
                            store.deleteFood(group.entries[index])
                        }
                    }
                } header: {
                    Text(group.title)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showingAddFood = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showingAddFood) {
            AddFoodView(initialDate: date)
        }
        .sheet(item: $entryToEdit) { item in
            EditFoodEntryView(entry: item.entry)
        }
    }
}
