import SwiftUI
import Charts

// MARK: - Axis helpers for range-based labels

private enum ChartRangeStyle {
    case days       // 7 days: show weekday names
    case weeks      // 2-4 weeks: show weekly labels
    case months     // 1-6 months: show monthly labels
    case years      // > 6 months: show quarterly/yearly labels
}

private func chartRangeStyle(_ range: AnalyticsRange, dataSpanDays: Int) -> ChartRangeStyle {
    switch range {
    case .last7: return .days
    case .last14: return .weeks
    case .last30: return dataSpanDays > 21 ? .months : .weeks
    case .all:
        if dataSpanDays <= 21 { return .weeks }
        if dataSpanDays <= 90 { return .months }
        return .years
    }
}

private func axisStrideDays(for style: ChartRangeStyle, dataSpanDays: Int) -> Int {
    switch style {
    case .days: return 1
    case .weeks: return 7
    case .months: return max(7, dataSpanDays / 5)
    case .years: return max(30, dataSpanDays / 6)
    }
}

private func weekBoundaryDates(in dataDates: [Date], calendar: Calendar) -> [Date] {
    guard let minD = dataDates.min(), let maxD = dataDates.max() else { return [] }
    var start = calendar.startOfDay(for: minD)
    let weekday = calendar.component(.weekday, from: start)
    let firstWeekday = calendar.firstWeekday
    let daysIntoWeek = (weekday - firstWeekday + 7) % 7
    if let s = calendar.date(byAdding: .day, value: -daysIntoWeek, to: start) { start = s }
    let end = calendar.startOfDay(for: maxD)
    var boundaries: [Date] = []
    var d = start
    while d <= end {
        boundaries.append(d)
        d = calendar.date(byAdding: .day, value: 7, to: d) ?? d
    }
    return boundaries
}

private func dynamicAxisLabel(from date: Date, style: ChartRangeStyle, calendar: Calendar, today: Date) -> String {
    let todayStart = calendar.startOfDay(for: today)
    let dateStart = calendar.startOfDay(for: date)
    let comps = calendar.dateComponents([.day], from: dateStart, to: todayStart)
    let days = comps.day ?? 0

    switch style {
    case .days:
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"
        return formatter.string(from: date)
    case .weeks:
        if days <= 0 { return "Now" }
        let weeks = days / 7
        if weeks == 0 { return "This wk" }
        return weeks == 1 ? "1w" : "\(weeks)w"
    case .months:
        if days <= 7 { return "Now" }
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: date)
    case .years:
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM yy"
        return formatter.string(from: date)
    }
}

private func startOfWeek(for date: Date, calendar: Calendar) -> Date {
    let d = calendar.startOfDay(for: date)
    let weekday = calendar.component(.weekday, from: d)
    let firstWeekday = calendar.firstWeekday
    let daysBack = (weekday - firstWeekday + 7) % 7
    return calendar.date(byAdding: .day, value: -daysBack, to: d) ?? d
}

private func dataSpanDays(from dates: [Date]) -> Int {
    guard let minD = dates.min(), let maxD = dates.max() else { return 0 }
    let cal = Calendar.current
    return (cal.dateComponents([.day], from: cal.startOfDay(for: minD), to: cal.startOfDay(for: maxD)).day ?? 0) + 1
}

// MARK: - Chart subviews

private struct CaloriesWeekChart: View {
    let data: [(date: Date, calories: Int)]
    let range: AnalyticsRange

    private let cal = Calendar.current
    private var today: Date { Date() }
    private var spanDays: Int { dataSpanDays(from: data.map(\.date)) }
    private var style: ChartRangeStyle { chartRangeStyle(range, dataSpanDays: spanDays) }
    private var strideDays: Int { axisStrideDays(for: style, dataSpanDays: spanDays) }

    var body: some View {
        Chart(data, id: \.date) {
            BarMark(
                x: .value("Day", $0.date),
                y: .value("Calories", $0.calories)
            )
            .foregroundStyle(style == .days ? Color.primary : Color.secondary.opacity(0.85))
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .day, count: strideDays)) { value in
                AxisValueLabel {
                    if let d = value.as(Date.self) {
                        Text(dynamicAxisLabel(from: d, style: style, calendar: cal, today: today))
                            .font(.caption2)
                    }
                }
                if style != .days {
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                }
            }
        }
        .frame(height: 180)
    }
}

private struct WeightWeekChart: View {
    let entries: [WeightEntry]
    let range: AnalyticsRange

    private static let phoneAdjustment = 0.2
    private static let beforeBowelDrop = 0.25
    private let cal = Calendar.current
    private var today: Date { Date() }
    private var spanDays: Int { dataSpanDays(from: entries.map(\.date)) }
    private var style: ChartRangeStyle { chartRangeStyle(range, dataSpanDays: spanDays) }
    private var strideDays: Int { axisStrideDays(for: style, dataSpanDays: spanDays) }

    private var plotPoints: [(date: Date, adjustedKg: Double, isBeforeBowel: Bool, isWeekStart: Bool)] {
        let sorted = entries.sorted { $0.date < $1.date }
        var seenWeeks: Set<Date> = []
        return sorted.map { e in
            let adj = e.weightKg - (e.holdingPhone == true ? Self.phoneAdjustment : 0)
            let weekStart = startOfWeek(for: e.date, calendar: cal)
            let isFirstInWeek = !seenWeeks.contains(weekStart)
            if isFirstInWeek { seenWeeks.insert(weekStart) }
            return (e.date, adj, e.bowelTiming == .before, isFirstInWeek)
        }
    }

    private var yDomain: ClosedRange<Double> {
        let points = plotPoints
        guard !points.isEmpty else { return 0...100 }
        var minY = points.map { p in p.isBeforeBowel ? p.adjustedKg - Self.beforeBowelDrop : p.adjustedKg }.min() ?? 0
        let maxY = points.map(\.adjustedKg).max() ?? 100
        minY = minY - 0.1
        let paddedMax = maxY + 0.1
        return minY...paddedMax
    }

    private var weekBoundaries: [Date] {
        guard style == .days || style == .weeks else { return [] }
        return weekBoundaryDates(in: plotPoints.map(\.date), calendar: cal)
    }

    var body: some View {
        Chart {
            ForEach(weekBoundaries, id: \.self) { boundary in
                RuleMark(x: .value("Week", boundary))
                    .foregroundStyle(Color.secondary.opacity(0.4))
                    .lineStyle(StrokeStyle(lineWidth: 1.5))
            }
            ForEach(plotPoints, id: \.date) { p in
                LineMark(x: .value("Day", p.date), y: .value("kg", p.adjustedKg))
                PointMark(x: .value("Day", p.date), y: .value("kg", p.adjustedKg))
                    .symbolSize(p.isWeekStart && style != .days ? 60 : 24)
            }
            ForEach(plotPoints.filter(\.isBeforeBowel), id: \.date) { p in
                BarMark(
                    x: .value("Day", p.date),
                    yStart: .value("Low", p.adjustedKg - Self.beforeBowelDrop),
                    yEnd: .value("High", p.adjustedKg),
                    width: .fixed(5)
                )
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color.secondary.opacity(0.15), Color.secondary.opacity(0.5)],
                        startPoint: .bottom,
                        endPoint: .top
                    )
                )
            }
        }
        .chartYScale(domain: yDomain)
        .chartXAxis {
            AxisMarks(values: .stride(by: .day, count: strideDays)) { value in
                AxisValueLabel {
                    if let d = value.as(Date.self) {
                        Text(dynamicAxisLabel(from: d, style: style, calendar: cal, today: today))
                            .font(.caption2)
                    }
                }
                if style != .days {
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                }
            }
        }
        .frame(height: 180)
    }
}

private struct BowelWeekChart: View {
    let data: [(date: Date, count: Int)]
    let range: AnalyticsRange

    private let cal = Calendar.current
    private var today: Date { Date() }
    private var spanDays: Int { dataSpanDays(from: data.map(\.date)) }
    private var style: ChartRangeStyle { chartRangeStyle(range, dataSpanDays: spanDays) }
    private var strideDays: Int { axisStrideDays(for: style, dataSpanDays: spanDays) }
    private var weekBoundaries: [Date] {
        guard style == .days || style == .weeks else { return [] }
        return weekBoundaryDates(in: data.map(\.date), calendar: cal)
    }

    var body: some View {
        Chart {
            ForEach(weekBoundaries, id: \.self) { boundary in
                RuleMark(x: .value("Week", boundary))
                    .foregroundStyle(Color.secondary.opacity(0.4))
                    .lineStyle(StrokeStyle(lineWidth: 1.5))
            }
            ForEach(data, id: \.date) { item in
                BarMark(
                    x: .value("Day", item.date),
                    y: .value("Count", item.count)
                )
                .foregroundStyle(style == .days ? Color.primary : Color.secondary.opacity(0.85))
            }
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .day, count: strideDays)) { value in
                AxisValueLabel {
                    if let d = value.as(Date.self) {
                        Text(dynamicAxisLabel(from: d, style: style, calendar: cal, today: today))
                            .font(.caption2)
                    }
                }
                if style != .days {
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                }
            }
        }
        .frame(height: 180)
    }
}

enum AnalyticsRange: String, CaseIterable, Identifiable {
    case last7 = "7"
    case last14 = "14"
    case last30 = "30"
    case all = "all"
    var id: String { rawValue }
    var label: String {
        switch self {
        case .last7: return "7 days"
        case .last14: return "2 weeks"
        case .last30: return "Month"
        case .all: return "All time"
        }
    }
    var daysBack: Int? {
        switch self {
        case .last7: return 6
        case .last14: return 13
        case .last30: return 29
        case .all: return nil
        }
    }
}

struct AnalyticsView: View {
    @Environment(DataStore.self) private var store
    @State private var selection: AnalyticsSection = .calories
    @AppStorage("analyticsCaloriesRange") private var caloriesRangeRaw = "7"
    @AppStorage("analyticsWeightRange") private var weightRangeRaw = "7"
    @AppStorage("analyticsBowelRange") private var bowelRangeRaw = "7"

    enum AnalyticsSection: String, CaseIterable, Identifiable {
        case calories = "Calories"
        case weight = "Weight"
        case bowel = "Bowel"

        var id: String { rawValue }
    }

    private var caloriesRange: AnalyticsRange { AnalyticsRange(rawValue: caloriesRangeRaw) ?? .last7 }
    private var weightRange: AnalyticsRange { AnalyticsRange(rawValue: weightRangeRaw) ?? .last7 }
    private var bowelRange: AnalyticsRange { AnalyticsRange(rawValue: bowelRangeRaw) ?? .last7 }

    var body: some View {
        NavigationStack {
            VStack(spacing: 6) {
                Picker("Section", selection: $selection) {
                    ForEach(AnalyticsSection.allCases) { section in
                        Text(section.rawValue).tag(section)
                    }
                }
                .pickerStyle(.segmented)

                Picker("Range", selection: rangeBinding) {
                    ForEach(AnalyticsRange.allCases) { r in
                        Text(r.label).tag(r.rawValue)
                    }
                }
                .pickerStyle(.segmented)

                List {
                    switch selection {
                    case .calories:
                        caloriesSection
                    case .weight:
                        weightSection
                    case .bowel:
                        bowelSection
                    }
                }
                .listStyle(.insetGrouped)
            }
            .padding(.horizontal)
            .navigationTitle("Analytics")
        }
    }

    private var rangeBinding: Binding<String> {
        switch selection {
        case .calories: return $caloriesRangeRaw
        case .weight: return $weightRangeRaw
        case .bowel: return $bowelRangeRaw
        }
    }

    // MARK: - Data by range

    private func caloriesData(for range: AnalyticsRange) -> [(date: Date, calories: Int)] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let byDay = Dictionary(uniqueKeysWithValues: store.groupedByDay.map { (cal.startOfDay(for: $0.date), $0.calories) })
        if let daysBack = range.daysBack {
            let dayCount = daysBack + 1
            return (0..<dayCount).compactMap { offset in
                cal.date(byAdding: .day, value: -daysBack + offset, to: today)
            }.map { day in
                (day, byDay[day] ?? 0)
            }
        } else {
            let allDays = store.groupedByDay.sorted { $0.date < $1.date }.map { ($0.date, $0.calories) }
            if allDays.isEmpty { return [] }
            let minDay = cal.startOfDay(for: allDays.map(\.0).min()!)
            let maxDay = cal.startOfDay(for: today)
            var out: [(Date, Int)] = []
            var d = minDay
            while d <= maxDay {
                let day = cal.startOfDay(for: d)
                out.append((day, byDay[day] ?? 0))
                d = cal.date(byAdding: .day, value: 1, to: d)!
            }
            return out
        }
    }

    private func weightEntries(for range: AnalyticsRange) -> [WeightEntry] {
        let cal = Calendar.current
        let entries: [WeightEntry]
        if let daysBack = range.daysBack {
            let today = cal.startOfDay(for: Date())
            let start = cal.date(byAdding: .day, value: -daysBack, to: today) ?? today
            entries = store.weightEntries.filter { $0.date >= start }
        } else {
            entries = store.weightEntries
        }
        return entries.sorted { $0.date < $1.date }
    }

    private func bowelData(for range: AnalyticsRange) -> [(date: Date, count: Int)] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let grouped = Dictionary(grouping: store.bowelEntries) { cal.startOfDay(for: $0.date) }
        if let daysBack = range.daysBack {
            let dayCount = daysBack + 1
            return (0..<dayCount).compactMap { offset in
                cal.date(byAdding: .day, value: -daysBack + offset, to: today)
            }.map { day in
                (day, grouped[day].map { $0.count } ?? 0)
            }
        } else {
            let allDays = Set(grouped.keys)
            let sortedDays = (allDays + [today]).sorted()
            let minDay = sortedDays.first!
            var out: [(Date, Int)] = []
            var d = minDay
            while d <= today {
                out.append((d, grouped[d].map { $0.count } ?? 0))
                d = cal.date(byAdding: .day, value: 1, to: d)!
            }
            return out
        }
    }

    // MARK: - Helpers

    private var caloriesSection: some View {
        Group {
            Section(header: Text(rangeSectionTitle(caloriesRange))) {
                let data = caloriesData(for: caloriesRange)
                if data.isEmpty {
                    Text("Log food to see your calories.")
                        .foregroundStyle(.secondary)
                } else {
                    CaloriesWeekChart(data: data, range: caloriesRange)
                }
            }
            Section("Summary") {
                let days = store.groupedByDay.filter { dayInRange(day: $0.date, range: caloriesRange) }.sorted { $0.date < $1.date }
                if days.isEmpty {
                    Text("No data in this range.")
                        .foregroundStyle(.secondary)
                } else {
                    let totals = days.map { $0.calories }
                    let total = totals.reduce(0, +)
                    let avg = Double(total) / Double(totals.count)
                    let maxDay = days.max(by: { $0.calories < $1.calories })
                    let minDay = days.min(by: { $0.calories < $1.calories })

                    HStack {
                        Text("Average")
                        Spacer()
                        Text(String(format: "%.0f kcal", avg))
                            .foregroundStyle(.secondary)
                    }
                    if let maxDay {
                        HStack {
                            Text("Highest day")
                            Spacer()
                            Text("\(maxDay.calories) kcal")
                                .foregroundStyle(.secondary)
                        }
                    }
                    if let minDay {
                        HStack {
                            Text("Lowest day")
                            Spacer()
                            Text("\(minDay.calories) kcal")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    private func dayInRange(day: Date, range: AnalyticsRange) -> Bool {
        guard let daysBack = range.daysBack else { return true }
        let cal = Calendar.current
        let start = cal.date(byAdding: .day, value: -daysBack, to: Date()) ?? Date()
        return day >= cal.startOfDay(for: start)
    }

    private func rangeSectionTitle(_ range: AnalyticsRange) -> String {
        switch range {
        case .last7: return "Last 7 days"
        case .last14: return "Last 2 weeks"
        case .last30: return "Last month"
        case .all: return "All time"
        }
    }

    struct StatRow: Identifiable {
        let id = UUID()
        let title: String
        let value: String
    }

    private func weightStats(for range: AnalyticsRange) -> [StatRow] {
        let entries = weightEntries(for: range)
        guard let first = entries.first, let last = entries.last else {
            return [StatRow(title: "Info", value: "Log weight to see your trend over time.")]
        }
        var rows: [StatRow] = []
        rows.append(StatRow(title: "First in range", value: String(format: "%.1f kg", first.weightKg)))
        rows.append(StatRow(title: "Latest", value: String(format: "%.1f kg", last.weightKg)))
        let diff = last.weightKg - first.weightKg
        let formatted = String(format: "%.1f kg", abs(diff))
        let label: String
        if diff > 0 { label = "Gain" }
        else if diff < 0 { label = "Loss" }
        else { label = "Change" }
        rows.append(StatRow(title: label, value: diff == 0 ? "0.0 kg" : formatted))

        if entries.count >= 2 {
            let cal = Calendar.current
            let daysBetween = cal.dateComponents([.day], from: first.date, to: last.date).day ?? 1
            if daysBetween > 0 {
                let ratePerDay = diff / Double(daysBetween)
                let pred1Month = last.weightKg + (ratePerDay * 30)
                let pred2Months = last.weightKg + (ratePerDay * 60)
                rows.append(StatRow(title: "Predicted (1 month)", value: String(format: "%.1f kg", pred1Month)))
                rows.append(StatRow(title: "Predicted (2 months)", value: String(format: "%.1f kg", pred2Months)))
            }
        }
        return rows
    }

    private func bowelStats(for range: AnalyticsRange) -> [StatRow] {
        let cal = Calendar.current
        let entries: [BowelEntry]
        if let daysBack = range.daysBack {
            let start = cal.date(byAdding: .day, value: -daysBack, to: Date()) ?? Date()
            entries = store.bowelEntries.filter { $0.date >= start }
        } else {
            entries = store.bowelEntries
        }
        guard !entries.isEmpty else {
            return [StatRow(title: "Info", value: "Log bowel movements to see patterns.")]
        }
        let grouped = Dictionary(grouping: entries) { cal.startOfDay(for: $0.date) }
        let total = grouped.values.map { $0.count }.reduce(0, +)
        let avg = Double(total) / Double(max(1, grouped.count))
        var rows: [StatRow] = []
        rows.append(StatRow(title: "Average per day", value: String(format: "%.1f", avg)))
        if let maxGroup = grouped.max(by: { $0.value.count < $1.value.count }) {
            rows.append(StatRow(title: "Busiest day", value: "\(maxGroup.value.count) times"))
        }
        return rows
    }

    private var weightSection: some View {
        Group {
            Section(header: Text(rangeSectionTitle(weightRange))) {
                let entries = weightEntries(for: weightRange)
                if entries.isEmpty {
                    Text("Log weight to see your trend.")
                        .foregroundStyle(.secondary)
                } else {
                    WeightWeekChart(entries: entries, range: weightRange)
                }
            }
            Section("Summary") {
                ForEach(weightStats(for: weightRange)) { stat in
                    HStack {
                        Text(stat.title)
                        Spacer()
                        Text(stat.value)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private var bowelSection: some View {
        Group {
            Section(header: Text(rangeSectionTitle(bowelRange))) {
                let data = bowelData(for: bowelRange)
                if data.allSatisfy({ $0.count == 0 }) {
                    Text("Log bowel movements to see patterns.")
                        .foregroundStyle(.secondary)
                } else {
                    BowelWeekChart(data: data, range: bowelRange)
                }
            }
            Section("Summary") {
                ForEach(bowelStats(for: bowelRange)) { stat in
                    HStack {
                        Text(stat.title)
                        Spacer()
                        Text(stat.value)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

