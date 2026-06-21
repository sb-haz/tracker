import SwiftUI

private struct FloatingAddIcon: View {
    var body: some View {
        Image(systemName: "plus")
            .font(.title2.weight(.semibold))
            .foregroundStyle(.white)
            .frame(width: 56, height: 56)
            .background(Color.black, in: .circle)
            .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
    }
}

private struct FloatingAddBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(
                LinearGradient(
                    colors: [.clear, Color(uiColor: .systemBackground).opacity(0.9)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 100)
                .allowsHitTesting(false),
                alignment: .bottom
            )
    }
}

struct FloatingAddButton: View {
    let action: () -> Void

    var body: some View {
        HStack {
            Spacer()
            Button(action: action) {
                FloatingAddIcon()
            }
            .padding(.trailing, 20)
            .padding(.bottom, 8)
        }
        .modifier(FloatingAddBackground())
    }
}

struct FloatingAddMenu<MenuContent: View>: View {
    @ViewBuilder var content: () -> MenuContent

    var body: some View {
        HStack {
            Spacer()
            Menu {
                content()
            } label: {
                FloatingAddIcon()
            }
            .padding(.trailing, 20)
            .padding(.bottom, 8)
        }
        .modifier(FloatingAddBackground())
    }
}

/// Splits entries (ascending by date) into meal groups: new group when gap > 1h 30m.
func mealGroups(from entries: [FoodEntry], gapMinutes: Int = 90) -> [(title: String, entries: [FoodEntry])] {
    guard !entries.isEmpty else { return [] }
    let formatter = DateFormatter()
    formatter.dateFormat = "HH:mm"
    var groups: [(title: String, entries: [FoodEntry])] = []
    var current: [FoodEntry] = [entries[0]]
    var lastDate = entries[0].date
    for i in 1..<entries.count {
        let e = entries[i]
        if e.date.timeIntervalSince(lastDate) > TimeInterval(gapMinutes * 60) {
            let title = formatter.string(from: current[0].date)
            groups.append((title, current))
            current = [e]
        } else {
            current.append(e)
        }
        lastDate = e.date
    }
    let title = formatter.string(from: current[0].date)
    groups.append((title, current))
    return groups
}

private struct EditableFoodItem: Identifiable {
    let entry: FoodEntry
    var id: UUID { entry.id }
}

struct FoodListView: View {
    @Environment(DataStore.self) private var store
    @State private var showingAddFood = false
    @State private var showingAddMeal = false
    @State private var entryToEdit: EditableFoodItem?
    @State private var refreshID = UUID()

    private var todayTitle: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE d"
        return formatter.string(from: Date())
    }

    var body: some View {
        NavigationStack {
            List {
                todaySection
                Section {
                    NavigationLink {
                        PreviousDaysListView()
                    } label: {
                        HStack {
                            Label("Previous days", systemImage: "calendar")
                            Spacer()
                            if !previousDays.isEmpty {
                                Text("\(previousDays.count) days")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .id(refreshID)
            .listStyle(.insetGrouped)
            .navigationTitle(todayTitle)
            .headerProminence(.increased)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 2) {
                        Text(todayTitle)
                            .font(.headline)
                        Text("\(store.todayCalories) kcal")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                FloatingAddMenu {
                    Button {
                        showingAddFood = true
                    } label: {
                        Label("Add Food", systemImage: "fork.knife")
                    }
                    Button {
                        showingAddMeal = true
                    } label: {
                        Label("Add Meal", systemImage: "list.bullet.rectangle")
                    }
                }
            }
            .sheet(isPresented: $showingAddFood) {
                AddFoodView()
            }
            .sheet(isPresented: $showingAddMeal) {
                AddMealView()
            }
            .sheet(item: $entryToEdit) { item in
                EditFoodEntryView(entry: item.entry)
            }
            .overlay {
                if store.foodEntries.isEmpty {
                    ContentUnavailableView(
                        "No Food Logged",
                        systemImage: "fork.knife",
                        description: Text("Tap + to log your first meal")
                    )
                }
            }
            .onAppear {
                refreshID = UUID()
            }
        }
    }

    private var todaySection: some View {
        Group {
            ForEach(Array(mealGroups(from: store.todayEntries).enumerated()), id: \.offset) { _, group in
                Section {
                    ForEach(group.entries) { entry in
                        Button {
                            entryToEdit = EditableFoodItem(entry: entry)
                        } label: {
                            FoodEntryRow(entry: entry)
                                .contentShape(Rectangle())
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
    }

    private var previousDays: [(date: Date, calories: Int, entries: [FoodEntry])] {
        store.groupedByDay.filter { !Calendar.current.isDateInToday($0.date) }
    }
}

struct PreviousDaysListView: View {
    @Environment(DataStore.self) private var store

    private var previousDays: [(date: Date, calories: Int, entries: [FoodEntry])] {
        store.groupedByDay.filter { !Calendar.current.isDateInToday($0.date) }
    }

    var body: some View {
        List {
            if previousDays.isEmpty {
                ContentUnavailableView(
                    "No Previous Days",
                    systemImage: "calendar",
                    description: Text("Logged days will appear here")
                )
            } else {
                ForEach(previousDays, id: \.date) { day in
                    NavigationLink {
                        DayDetailView(date: day.date)
                    } label: {
                        HStack {
                            Text(day.date, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())
                                .foregroundStyle(.primary)
                            Spacer()
                            Text("\(day.calories) kcal")
                                .foregroundStyle(.secondary)
                                .fontDesign(.rounded)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Previous Days")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct FoodEntryRow: View {
    let entry: FoodEntry

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name)
                    .font(.body)
                HStack(spacing: 4) {
                    if let a = entry.amount, a != 1 {
                        Text("\(a == floor(a) ? String(Int(a)) : String(format: "%.1f", a)) ×")
                    }
                    Text("\(entry.calories) kcal")
                    if let w = entry.weightGrams {
                        Text("·")
                        Text("\(Int(w))g")
                    }
                    if let s = entry.shop, !s.isEmpty {
                        Text("·")
                        Text(s)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer()
            Text(entry.date, format: .dateTime.hour().minute())
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 2)
    }
}
