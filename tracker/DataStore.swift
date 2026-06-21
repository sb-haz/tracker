import Foundation
import Observation

enum DataExportRange {
    case full
    case last7Days
}

@Observable
class DataStore {
    var foodEntries: [FoodEntry] = [] {
        didSet { onFoodDataChanged() }
    }
    var savedFoods: [SavedFood] = [] {
        didSet { onFoodDataChanged() }
    }
    var mealTemplates: [MealTemplate] = [] {
        didSet { onFoodDataChanged() }
    }
    var mealUsageLogs: [MealUsageLog] = [] {
        didSet { onFoodDataChanged() }
    }
    var bowelEntries: [BowelEntry] = []
    var weightEntries: [WeightEntry] = []

    /// Cached today entries, sorted ascending by date. Rebuilt synchronously on every food mutation.
    private(set) var todayEntries: [FoodEntry] = []
    private(set) var todayCalories: Int = 0
    /// Cached entries grouped by day, sorted descending by day. Rebuilt synchronously on every food mutation.
    private(set) var groupedByDay: [(date: Date, calories: Int, entries: [FoodEntry])] = []

    /// Predictions for "right now". Pre-computed at launch and refreshed in the background after data changes,
    /// so opening AddFoodView / AddMealView doesn't have to crunch through history.
    private(set) var cachedLikelyFoodsNow: [SavedFood] = []
    private(set) var cachedLikelyMealsNow: [MealTemplate] = []

    /// When adding food for today, reuse last entry time if saved within 5 minutes.
    private var lastFoodSavedDateForQuickAdd: Date?
    private var lastFoodSavedAtForQuickAdd: Date?

    /// When > 0, didSet observers on food data won't trigger cache rebuilds; used to batch bulk mutations.
    private var batchDepth = 0
    private var predictionRefreshTask: Task<Void, Never>?

    init() {
        load()
        rebuildFoodCaches()
        rebuildPredictionsSync()
    }

    // MARK: - Cache rebuilding

    private func onFoodDataChanged() {
        guard batchDepth == 0 else { return }
        rebuildFoodCaches()
        schedulePredictionRefresh()
    }

    /// Run `body` without rebuilding caches between mutations; rebuild once when it returns.
    private func performBatch(_ body: () -> Void) {
        batchDepth += 1
        body()
        batchDepth -= 1
        if batchDepth == 0 {
            rebuildFoodCaches()
            schedulePredictionRefresh()
        }
    }

    /// Cheap, main-thread rebuild of today / per-day summaries.
    private func rebuildFoodCaches() {
        let cal = Calendar.current
        let todays = foodEntries
            .filter { cal.isDateInToday($0.date) }
            .sorted { $0.date < $1.date }
        todayEntries = todays
        todayCalories = todays.reduce(0) { $0 + $1.calories }

        let grouped = Dictionary(grouping: foodEntries) { cal.startOfDay(for: $0.date) }
        groupedByDay = grouped.map { key, value in
            (date: key,
             calories: value.reduce(0) { $0 + $1.calories },
             entries: value.sorted { $0.date < $1.date })
        }
        .sorted { $0.date > $1.date }
    }

    /// Synchronous prediction rebuild used at launch so the first AddFoodView open is instant.
    private func rebuildPredictionsSync() {
        let now = Date()
        cachedLikelyFoodsNow = Self.computeFoodPredictions(
            foodEntries: foodEntries,
            savedFoods: savedFoods,
            referenceDate: now,
            maxResults: 5
        )
        cachedLikelyMealsNow = Self.computeMealPredictions(
            mealUsageLogs: mealUsageLogs,
            mealTemplates: mealTemplates,
            referenceDate: now,
            maxResults: 3
        )
    }

    /// Debounced background recompute of predictions. Captures snapshots so the work runs off the main thread.
    private func schedulePredictionRefresh() {
        let foodSnapshot = foodEntries
        let savedSnapshot = savedFoods
        let logsSnapshot = mealUsageLogs
        let templatesSnapshot = mealTemplates

        predictionRefreshTask?.cancel()
        predictionRefreshTask = Task.detached(priority: .utility) { [weak self] in
            try? await Task.sleep(nanoseconds: 200_000_000)
            if Task.isCancelled { return }
            let now = Date()
            let foods = Self.computeFoodPredictions(
                foodEntries: foodSnapshot,
                savedFoods: savedSnapshot,
                referenceDate: now,
                maxResults: 5
            )
            let meals = Self.computeMealPredictions(
                mealUsageLogs: logsSnapshot,
                mealTemplates: templatesSnapshot,
                referenceDate: now,
                maxResults: 3
            )
            if Task.isCancelled { return }
            await MainActor.run { [weak self] in
                self?.cachedLikelyFoodsNow = foods
                self?.cachedLikelyMealsNow = meals
            }
        }
    }

    /// Force a fresh background recompute (e.g. when the user opens AddFoodView and the cached time-of-day is stale).
    func refreshPredictionsInBackground() {
        schedulePredictionRefresh()
    }

    /// Suggested date for a new food entry. Reuses the last saved time within 5 minutes (real time)
    /// when the cached entry was saved on the same day the user is now adding to. Works for both today
    /// and previous days, so back-filling several entries on yesterday at 13:05 won't keep snapping back
    /// to the noon default.
    func suggestedDateForNewFood(dayOverride: Date?) -> Date {
        let cal = Calendar.current
        let now = Date()

        if let lastDate = lastFoodSavedDateForQuickAdd,
           let savedAt = lastFoodSavedAtForQuickAdd,
           now.timeIntervalSince(savedAt) < 5 * 60 {
            let targetDay = dayOverride.map { cal.startOfDay(for: $0) } ?? cal.startOfDay(for: now)
            let cachedDay = cal.startOfDay(for: lastDate)
            if targetDay == cachedDay {
                return lastDate.roundedToNearestFiveMinutes()
            }
        }

        if let d = dayOverride {
            let noon = cal.date(byAdding: .hour, value: 12, to: cal.startOfDay(for: d)) ?? d
            return noon.roundedToNearestFiveMinutes()
        }
        return now.roundedToNearestFiveMinutes()
    }

    private func cutoffDate(for range: DataExportRange) -> Date? {
        guard range == .last7Days else { return nil }
        return Calendar.current.date(byAdding: .day, value: -7, to: Calendar.current.startOfDay(for: Date()))
    }

    // MARK: - Food

    /// When adding a new saved food from the entry, pass unitLabel if logging by amount (e.g. "medium", "slice").
    func addFood(_ entry: FoodEntry, unitLabelForNew: String? = nil) {
        applyAddFoodMutation(entry, unitLabelForNew: unitLabelForNew)
        save()
    }

    /// Applies the mutation to in-memory arrays without persisting. Used by both `addFood` and `addMeal`.
    private func applyAddFoodMutation(_ entry: FoodEntry, unitLabelForNew: String? = nil) {
        foodEntries.append(entry)
        lastFoodSavedDateForQuickAdd = entry.date.roundedToNearestFiveMinutes()
        lastFoodSavedAtForQuickAdd = Date()
        let nameMatch = entry.name.trimmingCharacters(in: .whitespaces).lowercased()
        if !savedFoods.contains(where: { $0.name.lowercased() == nameMatch }) {
            let newFood: SavedFood
            if let w = entry.weightGrams, w > 0 {
                newFood = SavedFood(
                    name: entry.name.trimmingCharacters(in: .whitespaces),
                    calories: nil,
                    weightGrams: nil,
                    caloriesPer100g: Double(entry.calories) / (w / 100),
                    caloriesPerUnit: nil,
                    unitLabel: nil,
                    shop: entry.shop?.isEmpty == true ? nil : entry.shop
                )
            } else {
                let amount = entry.amount ?? 1
                let perUnit = amount > 0 ? Double(entry.calories) / amount : Double(entry.calories)
                newFood = SavedFood(
                    name: entry.name.trimmingCharacters(in: .whitespaces),
                    calories: nil,
                    weightGrams: nil,
                    caloriesPer100g: nil,
                    caloriesPerUnit: perUnit,
                    unitLabel: unitLabelForNew?.isEmpty == true ? nil : (unitLabelForNew ?? "serving"),
                    shop: entry.shop?.isEmpty == true ? nil : entry.shop
                )
            }
            savedFoods.append(newFood)
        }
    }

    func lastPortion(for savedFood: SavedFood) -> (amount: Double?, weightGrams: Double?) {
        let target = savedFood.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !target.isEmpty else { return (nil, nil) }
        let last = foodEntries
            .sorted { $0.date > $1.date }
            .first { $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == target }
        return (last?.amount, last?.weightGrams)
    }

    /// Returns predictions for the given reference date. For "right now" reference dates, returns the
    /// pre-computed cache instantly; otherwise falls back to a fresh compute.
    func recentFoodPredictions(referenceDate: Date, maxResults: Int = 5) -> [SavedFood] {
        let isNowish = Calendar.current.isDateInToday(referenceDate)
            && abs(referenceDate.timeIntervalSinceNow) < 30 * 60
        if isNowish, !cachedLikelyFoodsNow.isEmpty {
            return Array(cachedLikelyFoodsNow.prefix(maxResults))
        }
        return Self.computeFoodPredictions(
            foodEntries: foodEntries,
            savedFoods: savedFoods,
            referenceDate: referenceDate,
            maxResults: maxResults
        )
    }

    nonisolated private static func computeFoodPredictions(
        foodEntries: [FoodEntry],
        savedFoods: [SavedFood],
        referenceDate: Date,
        maxResults: Int
    ) -> [SavedFood] {
        let cal = Calendar.current
        guard let since = cal.date(byAdding: .day, value: -7, to: referenceDate) else { return [] }
        let minuteNow = cal.component(.hour, from: referenceDate) * 60 + cal.component(.minute, from: referenceDate)
        let windowMinutes = 90

        let candidates = foodEntries.filter { $0.date >= since }
        let grouped = Dictionary(grouping: candidates) { entry in
            entry.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        }
        let rankedNames = grouped
            .compactMap { key, entries -> (String, Int)? in
                guard !key.isEmpty else { return nil }
                let score = entries.reduce(into: 0) { partial, entry in
                    let m = cal.component(.hour, from: entry.date) * 60 + cal.component(.minute, from: entry.date)
                    if abs(m - minuteNow) <= windowMinutes { partial += 2 } else { partial += 1 }
                }
                return (key, score)
            }
            .sorted { lhs, rhs in
                if lhs.1 == rhs.1 { return lhs.0 < rhs.0 }
                return lhs.1 > rhs.1
            }
            .prefix(maxResults)
            .map(\.0)

        return rankedNames.compactMap { key in
            savedFoods.first { $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == key }
        }
    }

    func deleteFood(_ entry: FoodEntry) {
        foodEntries.removeAll { $0.id == entry.id }
        save()
    }

    func updateFoodEntry(_ entry: FoodEntry) {
        guard let i = foodEntries.firstIndex(where: { $0.id == entry.id }) else { return }
        foodEntries[i] = entry
        save()
    }

    func deleteSavedFood(_ food: SavedFood) {
        savedFoods.removeAll { $0.id == food.id }
        save()
    }

    func updateSavedFood(_ food: SavedFood) {
        guard let i = savedFoods.firstIndex(where: { $0.id == food.id }) else { return }
        savedFoods[i] = food
        save()
    }

    func matchingSavedFoods(query: String) -> [SavedFood] {
        guard !query.isEmpty else { return [] }
        return savedFoods.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    func saveMealTemplate(name: String, items: [MealTemplateItem]) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !items.isEmpty else { return }
        if let idx = mealTemplates.firstIndex(where: { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            mealTemplates[idx].name = trimmed
            mealTemplates[idx].items = items
            mealTemplates[idx].updatedAt = Date()
        } else {
            mealTemplates.append(MealTemplate(name: trimmed, items: items))
        }
        save()
    }

    func addMeal(_ template: MealTemplate, at date: Date) {
        let resolvedDate = date.roundedToNearestFiveMinutes()
        performBatch {
            for item in template.items {
                guard let food = savedFoods.first(where: { $0.id == item.savedFoodID }) else { continue }
                if food.isWeightBased {
                    let grams = item.defaultWeightGrams ?? lastPortion(for: food).weightGrams ?? 100
                    guard let per100 = food.effectiveCaloriesPer100g else { continue }
                    let calories = Int((grams / 100) * per100)
                    let entry = FoodEntry(
                        name: food.name,
                        calories: calories,
                        weightGrams: grams,
                        amount: nil,
                        shop: food.shop,
                        date: resolvedDate
                    )
                    applyAddFoodMutation(entry)
                } else {
                    let amount = item.defaultAmount ?? lastPortion(for: food).amount ?? 1
                    guard let perUnit = food.effectiveCaloriesPerUnit?.kcal else { continue }
                    let calories = Int(amount * perUnit)
                    let entry = FoodEntry(
                        name: food.name,
                        calories: calories,
                        weightGrams: nil,
                        amount: amount,
                        shop: food.shop,
                        date: resolvedDate
                    )
                    applyAddFoodMutation(entry)
                }
            }
            mealUsageLogs.append(MealUsageLog(mealTemplateID: template.id, date: resolvedDate))
        }
        save()
    }

    func recentMealPredictions(referenceDate: Date, maxResults: Int = 3) -> [MealTemplate] {
        let isNowish = Calendar.current.isDateInToday(referenceDate)
            && abs(referenceDate.timeIntervalSinceNow) < 30 * 60
        if isNowish, !cachedLikelyMealsNow.isEmpty {
            return Array(cachedLikelyMealsNow.prefix(maxResults))
        }
        return Self.computeMealPredictions(
            mealUsageLogs: mealUsageLogs,
            mealTemplates: mealTemplates,
            referenceDate: referenceDate,
            maxResults: maxResults
        )
    }

    nonisolated private static func computeMealPredictions(
        mealUsageLogs: [MealUsageLog],
        mealTemplates: [MealTemplate],
        referenceDate: Date,
        maxResults: Int
    ) -> [MealTemplate] {
        let cal = Calendar.current
        guard let since = cal.date(byAdding: .day, value: -7, to: referenceDate) else { return [] }
        let minuteNow = cal.component(.hour, from: referenceDate) * 60 + cal.component(.minute, from: referenceDate)
        let windowMinutes = 120

        let scores = mealUsageLogs
            .filter { $0.date >= since }
            .reduce(into: [UUID: Int]()) { partial, log in
                let m = cal.component(.hour, from: log.date) * 60 + cal.component(.minute, from: log.date)
                partial[log.mealTemplateID, default: 0] += abs(m - minuteNow) <= windowMinutes ? 2 : 1
            }

        return mealTemplates
            .sorted { (lhs, rhs) in
                let ls = scores[lhs.id, default: 0]
                let rs = scores[rhs.id, default: 0]
                if ls == rs { return lhs.updatedAt > rhs.updatedAt }
                return ls > rs
            }
            .prefix(maxResults)
            .map { $0 }
    }

    // MARK: - Bowel

    func addBowel(_ entry: BowelEntry) {
        bowelEntries.append(entry)
        save()
    }

    func deleteBowel(_ entry: BowelEntry) {
        bowelEntries.removeAll { $0.id == entry.id }
        save()
    }

    func updateBowel(_ entry: BowelEntry) {
        guard let i = bowelEntries.firstIndex(where: { $0.id == entry.id }) else { return }
        bowelEntries[i] = entry
        save()
    }

    var sortedBowelEntries: [BowelEntry] {
        bowelEntries.sorted { $0.date > $1.date }
    }

    // MARK: - Weight

    func addWeight(_ entry: WeightEntry) {
        weightEntries.append(entry)
        save()
    }

    func deleteWeight(_ entry: WeightEntry) {
        weightEntries.removeAll { $0.id == entry.id }
        save()
    }

    func updateWeight(_ entry: WeightEntry) {
        guard let i = weightEntries.firstIndex(where: { $0.id == entry.id }) else { return }
        weightEntries[i] = entry
        save()
    }

    var sortedWeightEntries: [WeightEntry] {
        weightEntries.sorted { $0.date > $1.date }
    }

    // MARK: - Persistence

    private var documentsURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private func save() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601

        if let data = try? encoder.encode(foodEntries) {
            try? data.write(to: documentsURL.appendingPathComponent("foodEntries.json"))
        }
        if let data = try? encoder.encode(savedFoods) {
            try? data.write(to: documentsURL.appendingPathComponent("savedFoods.json"))
        }
        if let data = try? encoder.encode(mealTemplates) {
            try? data.write(to: documentsURL.appendingPathComponent("mealTemplates.json"))
        }
        if let data = try? encoder.encode(mealUsageLogs) {
            try? data.write(to: documentsURL.appendingPathComponent("mealUsageLogs.json"))
        }
        if let data = try? encoder.encode(bowelEntries) {
            try? data.write(to: documentsURL.appendingPathComponent("bowelEntries.json"))
        }
        if let data = try? encoder.encode(weightEntries) {
            try? data.write(to: documentsURL.appendingPathComponent("weightEntries.json"))
        }
    }

    private func load() {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        performBatch {
            if let data = try? Data(contentsOf: documentsURL.appendingPathComponent("foodEntries.json")),
               let decoded = try? decoder.decode([FoodEntry].self, from: data) {
                foodEntries = decoded
            }
            if let data = try? Data(contentsOf: documentsURL.appendingPathComponent("savedFoods.json")),
               let decoded = try? decoder.decode([SavedFood].self, from: data) {
                savedFoods = decoded
            }
            if let data = try? Data(contentsOf: documentsURL.appendingPathComponent("mealTemplates.json")),
               let decoded = try? decoder.decode([MealTemplate].self, from: data) {
                mealTemplates = decoded
            }
            if let data = try? Data(contentsOf: documentsURL.appendingPathComponent("mealUsageLogs.json")),
               let decoded = try? decoder.decode([MealUsageLog].self, from: data) {
                mealUsageLogs = decoded
            }
        }
        if let data = try? Data(contentsOf: documentsURL.appendingPathComponent("bowelEntries.json")),
           let decoded = try? decoder.decode([BowelEntry].self, from: data) {
            bowelEntries = decoded
        }
        if let data = try? Data(contentsOf: documentsURL.appendingPathComponent("weightEntries.json")),
           let decoded = try? decoder.decode([WeightEntry].self, from: data) {
            weightEntries = decoded
        }
    }

    // MARK: - Export / Import

    struct ExportPayload: Codable {
        var foodEntries: [FoodEntry]
        var savedFoods: [SavedFood]
        var mealTemplates: [MealTemplate]?
        var mealUsageLogs: [MealUsageLog]?
        var bowelEntries: [BowelEntry]
        var weightEntries: [WeightEntry]
    }

    func exportToJSON(range: DataExportRange = .full) -> String? {
        let since = cutoffDate(for: range)
        let foodsFiltered = since.map { s in foodEntries.filter { $0.date >= s } } ?? foodEntries
        let bowelFiltered = since.map { s in bowelEntries.filter { $0.date >= s } } ?? bowelEntries
        let weightFiltered = since.map { s in weightEntries.filter { $0.date >= s } } ?? weightEntries
        let payload = ExportPayload(
            foodEntries: foodsFiltered,
            savedFoods: savedFoods,
            mealTemplates: mealTemplates,
            mealUsageLogs: mealUsageLogs,
            bowelEntries: bowelFiltered,
            weightEntries: weightFiltered
        )
        return encodeToJSON(payload)
    }

    func exportFoodToJSON(range: DataExportRange = .full) -> String? {
        struct FoodPayload: Codable {
            var foodEntries: [FoodEntry]
            var savedFoods: [SavedFood]
        }
        let since = cutoffDate(for: range)
        let foodsFiltered = since.map { s in foodEntries.filter { $0.date >= s } } ?? foodEntries
        return encodeToJSON(FoodPayload(foodEntries: foodsFiltered, savedFoods: savedFoods))
    }

    func exportWeightToJSON(range: DataExportRange = .full) -> String? {
        struct WeightPayload: Codable {
            var weightEntries: [WeightEntry]
        }
        let since = cutoffDate(for: range)
        let weightFiltered = since.map { s in weightEntries.filter { $0.date >= s } } ?? weightEntries
        return encodeToJSON(WeightPayload(weightEntries: weightFiltered))
    }

    func exportBowelToJSON(range: DataExportRange = .full) -> String? {
        struct BowelPayload: Codable {
            var bowelEntries: [BowelEntry]
        }
        let since = cutoffDate(for: range)
        let bowelFiltered = since.map { s in bowelEntries.filter { $0.date >= s } } ?? bowelEntries
        return encodeToJSON(BowelPayload(bowelEntries: bowelFiltered))
    }

    private func encodeToJSON<T: Encodable>(_ value: T) -> String? {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return (try? encoder.encode(value)).flatMap { String(data: $0, encoding: .utf8) }
    }

    /// Replaces all data with the imported payload. Returns nil on success, error message on failure.
    func importFromJSON(_ string: String) -> String? {
        guard let data = string.data(using: .utf8) else { return "Invalid text encoding." }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            let payload = try decoder.decode(ExportPayload.self, from: data)
            performBatch {
                foodEntries = payload.foodEntries
                savedFoods = payload.savedFoods
                mealTemplates = payload.mealTemplates ?? []
                mealUsageLogs = payload.mealUsageLogs ?? []
            }
            bowelEntries = payload.bowelEntries
            weightEntries = payload.weightEntries
            save()
            return nil
        } catch {
            return error.localizedDescription
        }
    }
}
