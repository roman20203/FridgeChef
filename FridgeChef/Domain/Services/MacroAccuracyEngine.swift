import Foundation

struct MacroAccuracyEngine {
    struct EstimationResult {
        let macrosPerServing: NutritionMacros?
        let assumptions: [String]
    }

    struct FoodProfile {
        let label: String
        let keywords: [String]
        let caloriesPer100g: Double
        let proteinPer100g: Double
        let carbsPer100g: Double
        let fatPer100g: Double
        let gramsByUnit: [String: Double]
    }

    static func isEditableMacroDriver(_ item: RecipeIngredientItem) -> Bool {
        matchedProfile(for: item) != nil
    }

    static func supportedUnits(for item: RecipeIngredientItem) -> [String] {
        guard let profile = matchedProfile(for: item) else {
            return defaultUnits
        }

        let sorted = profile.gramsByUnit.keys.sorted { lhs, rhs in
            unitSortOrder[lhs, default: 999] < unitSortOrder[rhs, default: 999]
        }
        return sorted
    }

    static func estimate(items: [RecipeIngredientItem], servings: Int?) -> EstimationResult {
        let resolvedServingCount = max(servings ?? 1, 1)

        var totalCalories = 0.0
        var totalProtein = 0.0
        var totalCarbs = 0.0
        var totalFat = 0.0
        var matchedLabels: [String] = []
        var unresolvedNames: [String] = []

        for item in items {
            guard let quantity = item.quantity, quantity > 0 else { continue }
            guard let profile = matchedProfile(for: item) else {
                unresolvedNames.append(item.name)
                continue
            }
            guard let grams = grams(for: item, quantity: quantity, profile: profile) else {
                unresolvedNames.append(item.name)
                continue
            }

            let multiplier = grams / 100.0
            totalCalories += profile.caloriesPer100g * multiplier
            totalProtein += profile.proteinPer100g * multiplier
            totalCarbs += profile.carbsPer100g * multiplier
            totalFat += profile.fatPer100g * multiplier
            matchedLabels.append(profile.label)
        }

        let assumptions = buildAssumptions(
            matchedLabels: matchedLabels,
            unresolvedNames: unresolvedNames,
            servings: resolvedServingCount
        )

        guard !matchedLabels.isEmpty else {
            return EstimationResult(macrosPerServing: nil, assumptions: assumptions)
        }

        let perServing = NutritionMacros(
            calories: Int((totalCalories / Double(resolvedServingCount)).rounded()),
            proteinG: roundedTenths(totalProtein / Double(resolvedServingCount)),
            carbsG: roundedTenths(totalCarbs / Double(resolvedServingCount)),
            fatG: roundedTenths(totalFat / Double(resolvedServingCount))
        )

        return EstimationResult(macrosPerServing: perServing, assumptions: assumptions)
    }

    private static func matchedProfile(for item: RecipeIngredientItem) -> FoodProfile? {
        let name = item.name.lowercased()
        return profiles.first { profile in
            profile.keywords.contains { name.contains($0) }
        }
    }

    private static func grams(for item: RecipeIngredientItem, quantity: Double, profile: FoodProfile) -> Double? {
        let normalizedUnit = normalizeUnit(item.unit)
        guard let gramsPerUnit = profile.gramsByUnit[normalizedUnit] ?? profile.gramsByUnit["piece"] else {
            return nil
        }
        return quantity * gramsPerUnit
    }

    private static func normalizeUnit(_ unit: String?) -> String {
        guard let unit else { return "piece" }
        let normalized = unit.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        switch normalized {
        case "gram", "grams":
            return "g"
        case "milliliter", "milliliters":
            return "ml"
        case "cups":
            return "cup"
        case "tablespoon", "tablespoons":
            return "tbsp"
        case "teaspoon", "teaspoons":
            return "tsp"
        case "pieces", "slice", "slices", "egg", "eggs":
            return "piece"
        case "", "count":
            return "piece"
        default:
            return normalized
        }
    }

    private static func buildAssumptions(matchedLabels: [String], unresolvedNames: [String], servings: Int) -> [String] {
        var assumptions: [String] = []
        if !matchedLabels.isEmpty {
            let uniqueMatches = Array(NSOrderedSet(array: matchedLabels)) as? [String] ?? matchedLabels
            assumptions.append("Calculated using common nutrition references for: \(uniqueMatches.joined(separator: ", ")).")
        }
        assumptions.append("Per-serving estimate assumes \(servings) serving\(servings == 1 ? "" : "s").")
        if !unresolvedNames.isEmpty {
            let uniqueUnresolved = Array(NSOrderedSet(array: unresolvedNames)) as? [String] ?? unresolvedNames
            assumptions.append("Some ingredients were not included in the refined calculation: \(uniqueUnresolved.joined(separator: ", ")).")
        }
        assumptions.append("Refined macros remain estimates, not lab-tested nutrition values.")
        return assumptions
    }

    private static func roundedTenths(_ value: Double) -> Double {
        (value * 10).rounded() / 10
    }

    private static let unitSortOrder: [String: Int] = [
        "g": 0,
        "ml": 1,
        "piece": 2,
        "tbsp": 3,
        "tsp": 4,
        "cup": 5
    ]

    private static let defaultUnits: [String] = ["g", "ml", "piece", "tbsp", "tsp", "cup"]

    private static let profiles: [FoodProfile] = [
        FoodProfile(
            label: "Olive Oil",
            keywords: ["olive oil", "oil"],
            caloriesPer100g: 884,
            proteinPer100g: 0,
            carbsPer100g: 0,
            fatPer100g: 100,
            gramsByUnit: ["g": 1, "ml": 0.91, "tbsp": 13.5, "tsp": 4.5, "cup": 216]
        ),
        FoodProfile(
            label: "Butter",
            keywords: ["butter"],
            caloriesPer100g: 717,
            proteinPer100g: 0.9,
            carbsPer100g: 0.1,
            fatPer100g: 81.1,
            gramsByUnit: ["g": 1, "tbsp": 14.2, "tsp": 4.7, "cup": 227]
        ),
        FoodProfile(
            label: "Eggs",
            keywords: ["egg", "eggs"],
            caloriesPer100g: 143,
            proteinPer100g: 12.6,
            carbsPer100g: 0.7,
            fatPer100g: 9.5,
            gramsByUnit: ["g": 1, "piece": 50]
        ),
        FoodProfile(
            label: "Chicken Breast",
            keywords: ["chicken breast", "chicken"],
            caloriesPer100g: 165,
            proteinPer100g: 31,
            carbsPer100g: 0,
            fatPer100g: 3.6,
            gramsByUnit: ["g": 1, "piece": 120]
        ),
        FoodProfile(
            label: "Ground Beef",
            keywords: ["ground beef", "beef"],
            caloriesPer100g: 250,
            proteinPer100g: 26,
            carbsPer100g: 0,
            fatPer100g: 17,
            gramsByUnit: ["g": 1, "piece": 85]
        ),
        FoodProfile(
            label: "Turkey",
            keywords: ["turkey"],
            caloriesPer100g: 189,
            proteinPer100g: 29,
            carbsPer100g: 0,
            fatPer100g: 7.4,
            gramsByUnit: ["g": 1, "piece": 85]
        ),
        FoodProfile(
            label: "Salmon",
            keywords: ["salmon"],
            caloriesPer100g: 208,
            proteinPer100g: 20,
            carbsPer100g: 0,
            fatPer100g: 13,
            gramsByUnit: ["g": 1, "piece": 120]
        ),
        FoodProfile(
            label: "Tuna",
            keywords: ["tuna"],
            caloriesPer100g: 132,
            proteinPer100g: 29,
            carbsPer100g: 0,
            fatPer100g: 1,
            gramsByUnit: ["g": 1, "piece": 100]
        ),
        FoodProfile(
            label: "Shrimp",
            keywords: ["shrimp"],
            caloriesPer100g: 99,
            proteinPer100g: 24,
            carbsPer100g: 0.2,
            fatPer100g: 0.3,
            gramsByUnit: ["g": 1, "piece": 12]
        ),
        FoodProfile(
            label: "Greek Yogurt",
            keywords: ["greek yogurt", "yogurt", "yoghurt"],
            caloriesPer100g: 97,
            proteinPer100g: 9,
            carbsPer100g: 3.9,
            fatPer100g: 5,
            gramsByUnit: ["g": 1, "ml": 1, "tbsp": 15, "cup": 245]
        ),
        FoodProfile(
            label: "Milk",
            keywords: ["milk"],
            caloriesPer100g: 61,
            proteinPer100g: 3.2,
            carbsPer100g: 4.8,
            fatPer100g: 3.3,
            gramsByUnit: ["g": 1, "ml": 1.03, "cup": 244]
        ),
        FoodProfile(
            label: "Cheese",
            keywords: ["mozzarella", "parmesan", "cheddar", "cheese"],
            caloriesPer100g: 402,
            proteinPer100g: 25,
            carbsPer100g: 1.3,
            fatPer100g: 33,
            gramsByUnit: ["g": 1, "piece": 28, "cup": 113]
        ),
        FoodProfile(
            label: "Cream Cheese",
            keywords: ["cream cheese"],
            caloriesPer100g: 342,
            proteinPer100g: 6.2,
            carbsPer100g: 4.1,
            fatPer100g: 34,
            gramsByUnit: ["g": 1, "tbsp": 14.5, "piece": 28]
        ),
        FoodProfile(
            label: "Peanut Butter",
            keywords: ["peanut butter"],
            caloriesPer100g: 588,
            proteinPer100g: 25,
            carbsPer100g: 20,
            fatPer100g: 50,
            gramsByUnit: ["g": 1, "tbsp": 16, "tsp": 5.3]
        ),
        FoodProfile(
            label: "Avocado",
            keywords: ["avocado"],
            caloriesPer100g: 160,
            proteinPer100g: 2,
            carbsPer100g: 8.5,
            fatPer100g: 14.7,
            gramsByUnit: ["g": 1, "piece": 150, "cup": 150]
        ),
        FoodProfile(
            label: "Rice",
            keywords: ["rice"],
            caloriesPer100g: 130,
            proteinPer100g: 2.7,
            carbsPer100g: 28,
            fatPer100g: 0.3,
            gramsByUnit: ["g": 1, "cup": 158]
        ),
        FoodProfile(
            label: "Pasta",
            keywords: ["pasta"],
            caloriesPer100g: 157,
            proteinPer100g: 5.8,
            carbsPer100g: 30.9,
            fatPer100g: 0.9,
            gramsByUnit: ["g": 1, "cup": 140]
        ),
        FoodProfile(
            label: "Bread",
            keywords: ["bread", "toast"],
            caloriesPer100g: 265,
            proteinPer100g: 9,
            carbsPer100g: 49,
            fatPer100g: 3.2,
            gramsByUnit: ["g": 1, "piece": 30]
        ),
        FoodProfile(
            label: "Tortilla",
            keywords: ["tortilla", "tortillas"],
            caloriesPer100g: 310,
            proteinPer100g: 8,
            carbsPer100g: 52,
            fatPer100g: 8,
            gramsByUnit: ["g": 1, "piece": 50]
        )
    ]
}
