import SwiftUI

private struct EditableBowelItem: Identifiable {
    let id: UUID
    let entry: BowelEntry
}

struct BowelListView: View {
    @Environment(DataStore.self) private var store
    @State private var showingAddEntry = false
    @State private var entryToEdit: EditableBowelItem?

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.sortedBowelEntries) { entry in
                    Button {
                        entryToEdit = EditableBowelItem(id: entry.id, entry: entry)
                    } label: {
                        BowelEntryRow(entry: entry)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .onDelete { offsets in
                    let sorted = store.sortedBowelEntries
                    for index in offsets {
                        store.deleteBowel(sorted[index])
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Bowel Log")
            .safeAreaInset(edge: .bottom) {
                FloatingAddButton { showingAddEntry = true }
            }
            .sheet(isPresented: $showingAddEntry) {
                AddBowelView()
            }
            .sheet(item: $entryToEdit) { item in
                EditBowelView(entry: item.entry)
            }
            .overlay {
                if store.bowelEntries.isEmpty {
                    ContentUnavailableView(
                        "No Entries",
                        systemImage: "list.clipboard",
                        description: Text("Tap + to log a bowel movement")
                    )
                }
            }
        }
    }
}

struct BowelEntryRow: View {
    let entry: BowelEntry

    private var overallHealthColor: Color {
        guard !entry.segments.isEmpty else { return .secondary }
        let avgScore = Double(entry.segments.map(\.type.healthScore).reduce(0, +)) / Double(entry.segments.count)
        if entry.blood != nil && entry.blood != .none { return .red }
        if avgScore >= 1.5 { return .green }
        if avgScore >= 0.5 { return .yellow }
        if avgScore >= 0 { return .orange }
        return .red
    }

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(overallHealthColor)
                .frame(width: 10, height: 10)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(entry.date, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(entry.date, format: .dateTime.hour().minute())
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }

                HStack(spacing: 8) {
                    Label(entry.amount.rawValue, systemImage: amountIcon(entry.amount))
                    Text("·")
                    Text("\(entry.solidPercentage)% solid")
                    if let color = entry.color, color != .normal {
                        Text("·")
                        Text(color.rawValue)
                    }
                    if let blood = entry.blood, blood != .none {
                        Text("·")
                        Text(blood.rawValue)
                            .foregroundStyle(.red)
                    }
                }
                .font(.subheadline)

                if !entry.segments.isEmpty {
                    HStack(spacing: 4) {
                        ForEach(Array(entry.segments.enumerated()), id: \.element.id) { index, segment in
                            if index > 0 {
                                Image(systemName: "arrow.right")
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }
                            Label(segment.type.rawValue, systemImage: segment.type.icon)
                                .font(.caption)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(healthBackgroundColor(for: segment.type), in: .capsule)
                        }
                    }
                }

                if let notes = entry.notes, !notes.isEmpty {
                    Text(notes)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func amountIcon(_ amount: BowelAmount) -> String {
        switch amount {
        case .little: "smallcircle.filled.circle"
        case .small: "circle.dotted"
        case .moderate: "circle.circle"
        case .aLot: "largecircle.fill.circle"
        }
    }

    private func healthBackgroundColor(for type: StoolType) -> Color {
        switch type.healthScore {
        case 2: return .green.opacity(0.2)
        case 1: return .yellow.opacity(0.2)
        case 0: return .orange.opacity(0.2)
        default: return .red.opacity(0.2)
        }
    }
}
