import Foundation

struct FoodEntry: Identifiable, Codable {
    var id = UUID()
    var name: String
    var calories: Int
    var weightGrams: Double?
    /// Amount when logging by unit (e.g. 2 for "2 bananas")
    var amount: Double?
    var shop: String?
    var date: Date
}

struct SavedFood: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    /// Legacy: total calories for one serving / reference weight
    var calories: Int?
    var weightGrams: Double?
    /// When set: log by weight (g); total = (weight/100) * caloriesPer100g
    var caloriesPer100g: Double?
    /// When set: log by amount; total = amount * caloriesPerUnit
    var caloriesPerUnit: Double?
    var unitLabel: String?
    var shop: String?

    /// Use weight-based logging (enter grams)
    var isWeightBased: Bool {
        caloriesPer100g != nil || (calories != nil && weightGrams != nil && weightGrams! > 0)
    }

    /// Use amount-based logging (enter 1, 2, etc.)
    var isUnitBased: Bool {
        caloriesPerUnit != nil || (calories != nil && (weightGrams == nil || weightGrams == 0))
    }

    /// For display and calculation when logging by weight
    var effectiveCaloriesPer100g: Double? {
        if let c = caloriesPer100g { return c }
        guard let c = calories, let w = weightGrams, w > 0 else { return nil }
        return Double(c) / (w / 100)
    }

    /// (per unit kcal, label) for display and calculation when logging by amount
    var effectiveCaloriesPerUnit: (kcal: Double, label: String)? {
        if let c = caloriesPerUnit { return (c, unitLabel ?? "serving") }
        guard let c = calories else { return nil }
        return (Double(c), unitLabel ?? "serving")
    }

    /// Short summary for lists: "60 kcal/100g" or "105 kcal per medium"
    var kcalSummary: String {
        if let per100 = effectiveCaloriesPer100g {
            return String(format: "%.0f kcal/100g or 100ml", per100)
        }
        if let perUnit = effectiveCaloriesPerUnit {
            return String(format: "%.0f kcal per %@", perUnit.kcal, perUnit.label)
        }
        if let c = calories {
            return "\(c) kcal"
        }
        return "—"
    }
}

struct MealTemplateItem: Identifiable, Codable, Hashable {
    var id = UUID()
    var savedFoodID: UUID
    /// Default amount when saved food is unit-based.
    var defaultAmount: Double?
    /// Default grams/ml when saved food is weight-based.
    var defaultWeightGrams: Double?
}

struct MealTemplate: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var items: [MealTemplateItem]
    var updatedAt: Date = Date()
}

struct MealUsageLog: Identifiable, Codable, Hashable {
    var id = UUID()
    var mealTemplateID: UUID
    var date: Date
}

enum BowelAmount: String, Codable, CaseIterable, Identifiable {
    case little = "Little"
    case small = "Small"
    case moderate = "Moderate"
    case aLot = "A Lot"
    var id: String { rawValue }
}

enum StoolType: String, Codable, CaseIterable, Identifiable {
    case hardLumps = "Hard Lumps"
    case lumpy = "Lumpy"
    case firm = "Firm"
    case thinSolid = "Thin Solid"
    case smallSolidBits = "Small Solid Bits"
    case smooth = "Smooth & Soft"
    case mushy = "Mushy"
    case liquid = "Liquid"
    var id: String { rawValue }

    var icon: String {
        switch self {
        case .hardLumps: "circle.fill"
        case .lumpy: "oval.fill"
        case .firm: "rectangle.fill"
        case .thinSolid: "minus.rectangle.fill"
        case .smallSolidBits: "circle.grid.cross.fill"
        case .smooth: "capsule.fill"
        case .mushy: "cloud.fill"
        case .liquid: "drop.fill"
        }
    }

    var healthScore: Int {
        switch self {
        case .smooth, .firm: return 2
        case .thinSolid, .lumpy, .smallSolidBits: return 1
        case .mushy, .hardLumps: return 0
        case .liquid: return -1
        }
    }

    var healthColor: String {
        switch healthScore {
        case 2: return "green"
        case 1: return "yellow"
        case 0: return "orange"
        default: return "red"
        }
    }
}

enum StoolColor: String, Codable, CaseIterable, Identifiable {
    case normal = "Normal"
    case lighter = "Lighter"
    case darker = "Darker"
    case veryDark = "Very Dark"
    var id: String { rawValue }
}

enum BloodAmount: String, Codable, CaseIterable, Identifiable {
    case none = "None"
    case tinyDrops = "Tiny Drops"
    case some = "Some"
    case significant = "Significant"
    var id: String { rawValue }
}

struct BowelSegment: Identifiable, Codable {
    var id = UUID()
    var type: StoolType
}

struct BowelEntry: Identifiable, Codable {
    var id = UUID()
    var date: Date
    var amount: BowelAmount
    var solidPercentage: Int
    var segments: [BowelSegment]
    var color: StoolColor?
    var blood: BloodAmount?
    var notes: String?
}

/// Before or after (e.g. bowel movement, eating)
enum BeforeAfter: String, Codable, CaseIterable, Identifiable {
    case before = "Before"
    case after = "After"
    var id: String { rawValue }
}

/// How clothed you were when weighing
enum ClothesLevel: String, Codable, CaseIterable, Identifiable {
    case minimal = "Minimal"
    case light = "Light"
    case fullyClothed = "Fully clothed"
    var id: String { rawValue }
}

struct WeightEntry: Identifiable, Codable {
    var id = UUID()
    var date: Date
    /// Body weight in kilograms
    var weightKg: Double
    /// Was this before or after a bowel movement?
    var bowelTiming: BeforeAfter?
    /// Was this before or after eating?
    var eatingTiming: BeforeAfter?
    /// How clothed (minimal / light / fully clothed)
    var clothesLevel: ClothesLevel?
    /// Were you holding phone etc.?
    var holdingPhone: Bool?
    var notes: String?
}
