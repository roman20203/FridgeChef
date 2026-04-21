//
//  RecipeCache.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-05.
//
import Foundation

actor RecipeCache {
    private var byID: [String: Recipe] = [:]
    private var inFlight: [String: Task<[Recipe], Error>] = [:]
    func store(_ recipes: [Recipe]) { for r in recipes { byID[r.id] = r } }
    func get(id: String) -> Recipe? { byID[id] }
    func getInFlight(for requestKey: String) -> Task<[Recipe], Error>? { inFlight[requestKey] }
    func setInFlight(_ task: Task<[Recipe], Error>, for requestKey: String) { inFlight[requestKey] = task }
    func clearInFlight(for requestKey: String) { inFlight[requestKey] = nil }
}

struct RecipeRepositoryOpenAI: RecipeRepository {

    let client: OpenAIClient
    let cache: RecipeCache

    init(client: OpenAIClient, cache: RecipeCache = RecipeCache()) {
        self.client = client
        self.cache = cache
    }

    func getRecipes(from ingredients: [Ingredient], intent: RecipeIntent, guidance: String?) async throws -> [Recipe] {
        let requestKey = Self.requestKey(for: ingredients, intent: intent, guidance: guidance)

        if let existingTask = await cache.getInFlight(for: requestKey) {
            return try await existingTask.value
        }

        let task = Task<[Recipe], Error> {
            let text = try await client.recipesJSON(from: ingredients, intent: intent, guidance: guidance, count: 4)

            // ✅ Debug log if decode fails
            let jsonString = Self.extractJSONObjectRobust(from: text) ?? text

            do {
                let payload = try JSONDecoder().decode(RecipesPayload.self, from: Data(jsonString.utf8))

                return sanitizeRecipes(payload.recipes.map { dto in
                    Recipe(
                        id: dto.id,
                        title: dto.title,
                        timeMinutes: dto.timeMinutes,
                        servings: dto.servings,
                        source: .aiGenerated,
                        ingredients: dto.ingredients,
                        steps: dto.steps,
                        macrosPerServing: dto.macrosPerServing,
                        missingIngredients: dto.missingIngredients,
                        ingredientItems: dto.ingredientItems,
                        macroAssumptions: dto.macroAssumptions
                    )
                }, intent: intent, guidance: guidance)
            } catch {
                print("❌ Recipe JSON decode failed. Raw model output (first 800 chars):")
                print(String(text.prefix(800)))
                throw error
            }
        }

        await cache.setInFlight(task, for: requestKey)

        do {
            let recipes = try await task.value
            await cache.clearInFlight(for: requestKey)
            await cache.store(recipes)
            return recipes
        } catch {
            await cache.clearInFlight(for: requestKey)
            throw error
        }
    }

    func getRecipeDetail(id: String) async throws -> Recipe {
        if let cached = await cache.get(id: id) { return cached }
        throw NSError(domain: "RecipeRepositoryOpenAI", code: 404, userInfo: [
            NSLocalizedDescriptionKey: "Recipe not found (cache miss). Go back and regenerate recipes."
        ])
    }

    /// Tries harder than just first "{" last "}" by stripping common wrappers.
    private static func extractJSONObjectRobust(from text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)

        // Remove markdown fences if present
        let noFences = trimmed
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard let first = noFences.firstIndex(of: "{"),
              let last = noFences.lastIndex(of: "}"),
              first < last else { return nil }

        return String(noFences[first...last])
    }

    private static func requestKey(for ingredients: [Ingredient], intent: RecipeIntent, guidance: String?) -> String {
        let normalizedIngredients = ingredients
            .map { $0.name.lowercased() }
            .sorted()
            .joined(separator: "|")
        let normalizedGuidance = guidance?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased() ?? ""
        return "\(intent.rawValue)::\(normalizedGuidance)::\(normalizedIngredients)"
    }

    private func sanitizeRecipes(_ recipes: [Recipe], intent: RecipeIntent, guidance: String?) -> [Recipe] {
        var seenTitles = Set<String>()
        var sanitized: [Recipe] = []

        for (index, recipe) in recipes.enumerated() {
            let cleaned = sanitizeRecipe(recipe, fallbackIndex: index)
            let titleKey = IngredientNormalizer.normalize(cleaned.title)

            guard !cleaned.title.isEmpty else { continue }
            guard !cleaned.ingredients.isEmpty else { continue }
            guard !cleaned.steps.isEmpty else { continue }
            guard !seenTitles.contains(titleKey) else { continue }

            seenTitles.insert(titleKey)
            sanitized.append(cleaned)
        }

        return sanitized
            .sorted { recipeQualityScore(for: $0, intent: intent, guidance: guidance) > recipeQualityScore(for: $1, intent: intent, guidance: guidance) }
    }

    private func sanitizeRecipe(_ recipe: Recipe, fallbackIndex: Int) -> Recipe {
        let title = recipe.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanedIngredients = sanitizeLines(recipe.ingredients)
        let cleanedSteps = sanitizeLines(recipe.steps)
        let cleanedMissingIngredients = sanitizeLines(recipe.missingIngredients)
        let cleanedIngredientItems = recipe.ingredientItems?
            .map(sanitizeIngredientItem(_:))
            .filter { !$0.name.isEmpty }
        let cleanedMacroAssumptions = recipe.macroAssumptions.map(sanitizeLines)
        let id = recipe.id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "generated-\(fallbackIndex)-\(UUID().uuidString.prefix(8))"
            : recipe.id

        return Recipe(
            id: id,
            title: title,
            timeMinutes: sanitizeTime(recipe.timeMinutes),
            servings: sanitizeServings(recipe.servings),
            source: recipe.source,
            ingredients: cleanedIngredients,
            steps: cleanedSteps,
            macrosPerServing: recipe.macrosPerServing,
            missingIngredients: cleanedMissingIngredients,
            ingredientItems: cleanedIngredientItems?.isEmpty == true ? nil : cleanedIngredientItems,
            macroAssumptions: cleanedMacroAssumptions?.isEmpty == true ? nil : cleanedMacroAssumptions
        )
    }

    private func sanitizeIngredientItem(_ item: RecipeIngredientItem) -> RecipeIngredientItem {
        RecipeIngredientItem(
            name: item.name.trimmingCharacters(in: .whitespacesAndNewlines),
            quantity: item.quantity,
            unit: item.unit?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty,
            notes: item.notes?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        )
    }

    private func sanitizeLines(_ lines: [String]) -> [String] {
        var seen = Set<String>()
        var cleaned: [String] = []

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let normalized = IngredientNormalizer.normalize(trimmed)
            guard !seen.contains(normalized) else { continue }
            seen.insert(normalized)
            cleaned.append(trimmed)
        }

        return cleaned
    }

    private func sanitizeTime(_ value: Int?) -> Int? {
        guard let value else { return nil }
        return value > 0 ? value : nil
    }

    private func sanitizeServings(_ value: Int?) -> Int? {
        guard let value else { return nil }
        return value > 0 ? value : nil
    }

    // Lightweight ranking to push stronger, more appetizing results upward.
    private func recipeQualityScore(for recipe: Recipe, intent: RecipeIntent, guidance: String?) -> Int {
        let title = recipe.title.lowercased()
        let ingredientText = recipe.ingredients.joined(separator: " ").lowercased()
        let stepText = recipe.steps.joined(separator: " ").lowercased()
        let fullText = [title, ingredientText, stepText].joined(separator: " ")
        let loweredGuidance = guidance?.lowercased() ?? ""

        var score = 0

        score += min(recipe.ingredients.count, 8)
        score += min(recipe.steps.count, 6) * 2
        score += max(0, 4 - recipe.missingIngredients.count) * 2

        if let ingredientItems = recipe.ingredientItems, ingredientItems.count >= 3 {
            score += 3
        }

        if containsAny(fullText, terms: [
            "garlic", "onion", "shallot", "lime", "lemon", "vinegar", "soy",
            "parmesan", "cheddar", "chili", "paprika", "cumin", "cilantro",
            "basil", "butter", "olive oil", "yogurt", "sauce", "herb"
        ]) {
            score += 6
        }

        if containsAny(fullText, terms: [
            "crispy", "crunchy", "fresh", "bright", "creamy", "charred", "toasted"
        ]) {
            score += 4
        }

        if containsAny(fullText, terms: [
            "roasted", "seared", "caramelized", "golden", "zesty", "smoky", "spiced", "herby"
        ]) {
            score += 4
        }

        for keyword in guidanceKeywords(from: loweredGuidance) where fullText.contains(keyword) {
            score += 5
        }

        if loweredGuidance.contains("mexican"),
           containsAny(fullText, terms: ["taco", "quesadilla", "lime", "cumin", "cilantro", "salsa", "jalapeno"]) {
            score += 8
        }

        if loweredGuidance.contains("italian"),
           containsAny(fullText, terms: ["parmesan", "basil", "oregano", "tomato", "mozzarella"]) {
            score += 8
        }

        if loweredGuidance.contains("high protein"),
           containsAny(fullText, terms: ["chicken", "egg", "greek yogurt", "turkey", "beans", "cottage cheese"]) {
            score += 6
        }

        switch intent {
        case .breakfast:
            if containsAny(fullText, terms: ["egg", "omelet", "breakfast", "toast", "wrap"]) { score += 4 }
        case .lunch:
            if containsAny(fullText, terms: ["salad", "wrap", "bowl", "sandwich"]) { score += 4 }
        case .dinner:
            if containsAny(fullText, terms: ["skillet", "roasted", "quesadilla", "taco", "bake", "dinner"]) { score += 4 }
        case .snack, .midnightSnack:
            if containsAny(fullText, terms: ["snack", "toast", "quesadilla", "dip", "bite"]) { score += 4 }
        case .any:
            break
        }

        if containsAny(title, terms: [
            "plain", "basic", "simple bowl", "quick bowl", "easy scramble", "ingredient bowl",
            "simple wrap", "easy mix", "basic skillet", "quick plate"
        ]) {
            score -= 8
        }

        if recipe.ingredients.count < 3 || recipe.steps.count < 3 {
            score -= 4
        }

        if recipe.missingIngredients.count >= 4 {
            score -= 6
        }

        if loweredGuidance.contains("mexican"),
           !containsAny(fullText, terms: ["taco", "quesadilla", "lime", "cumin", "cilantro", "salsa", "jalapeno"]) {
            score -= 8
        }

        if loweredGuidance.contains("italian"),
           !containsAny(fullText, terms: ["parmesan", "basil", "oregano", "tomato", "mozzarella"]) {
            score -= 8
        }

        if loweredGuidance.contains("quick"),
           (recipe.timeMinutes ?? 999) > 30 {
            score -= 6
        }

        return score
    }

    private func containsAny(_ text: String, terms: [String]) -> Bool {
        terms.contains(where: text.contains)
    }

    private func guidanceKeywords(from guidance: String) -> [String] {
        let known = [
            "mexican", "italian", "spicy", "fresh", "creamy", "comfort", "quick",
            "crispy", "healthy", "high protein", "breakfast", "dinner", "lunch"
        ]
        return known.filter { guidance.contains($0) }
    }
}

private extension String {
    var nilIfEmpty: String? {
        isEmpty ? nil : self
    }
}

private struct RecipesPayload: Decodable {
    let recipes: [RecipeDTO]
}

private struct RecipeDTO: Decodable {
    let id: String
    let title: String
    let timeMinutes: Int?
    let servings: Int?
    let ingredientItems: [RecipeIngredientItem]?
    let ingredients: [String]
    let steps: [String]
    let missingIngredients: [String]
    let macrosPerServing: NutritionMacros?
    let macroAssumptions: [String]?
}
