//
//  PersistenceStore.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//


import Foundation

final class PersistenceStore {

    enum Key {
        static let ingredients = "fridgechef.ingredients.v1"
        static let ingredientsUpdatedAt = "fridgechef.ingredients-updated-at.v1"
        static let favoriteRecipes = "fridgechef.favorite-recipes.v1"
        static let preferenceProfile = "fridgechef.preference-profile.v1"
        static let recentRecipeHistory = "fridgechef.recent-recipe-history.v1"
        static let premium = "fridgechef.premium.v1"
        static let scansUsed = "fridgechef.scans-used.v1"
    }

    private let defaults: UserDefaults
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func saveIngredients(_ items: [Ingredient]) {
        do {
            let data = try encoder.encode(items)
            defaults.set(data, forKey: Key.ingredients)
            defaults.set(Date(), forKey: Key.ingredientsUpdatedAt)
        } catch {
            // For MVP: fail silently
            // You can log later if you want
        }
    }

    @discardableResult
    func appendIngredientsDeduplicated(_ items: [Ingredient]) -> [Ingredient] {
        let existing = loadIngredients()
        var seen = Set(existing.map { IngredientNormalizer.normalize($0.name) })
        var merged = existing

        for item in items {
            let normalizedName = IngredientNormalizer.normalize(item.name)
            if seen.contains(normalizedName) {
                continue
            }
            seen.insert(normalizedName)
            merged.append(item)
        }

        saveIngredients(merged)
        return merged
    }

    func loadIngredients() -> [Ingredient] {
        guard let data = defaults.data(forKey: Key.ingredients) else { return [] }
        do {
            return try decoder.decode([Ingredient].self, from: data)
        } catch {
            return []
        }
    }

    func clearIngredients() {
        defaults.removeObject(forKey: Key.ingredients)
        defaults.removeObject(forKey: Key.ingredientsUpdatedAt)
    }

    func loadIngredientsUpdatedAt() -> Date? {
        defaults.object(forKey: Key.ingredientsUpdatedAt) as? Date
    }

    func saveFavoriteRecipes(_ recipes: [Recipe]) {
        do {
            let data = try encoder.encode(recipes)
            defaults.set(data, forKey: Key.favoriteRecipes)
        } catch {
        }
    }

    func loadFavoriteRecipes() -> [Recipe] {
        guard let data = defaults.data(forKey: Key.favoriteRecipes) else { return [] }
        do {
            return try decoder.decode([Recipe].self, from: data)
        } catch {
            return [] 
        }
    }

    func savePreferenceProfile(_ profile: UserPreferenceProfile) {
        do {
            let data = try encoder.encode(profile)
            defaults.set(data, forKey: Key.preferenceProfile)
        } catch {
        }
    }

    func loadPreferenceProfile() -> UserPreferenceProfile {
        guard let data = defaults.data(forKey: Key.preferenceProfile) else { return UserPreferenceProfile() }
        do {
            return try decoder.decode(UserPreferenceProfile.self, from: data)
        } catch {
            return UserPreferenceProfile()
        }
    }

    func loadRecentRecipeTitles(for requestKey: String) -> [String] {
        loadRecipeHistory()[requestKey]?.titles ?? []
    }

    func loadRecipeGenerationCount(for requestKey: String) -> Int {
        loadRecipeHistory()[requestKey]?.generationCount ?? 0
    }

    func recordGeneratedRecipeTitles(_ titles: [String], for requestKey: String) {
        var history = loadRecipeHistory()
        var entry = history[requestKey] ?? RecipeHistoryEntry()

        var merged: [String] = []
        for title in titles + entry.titles {
            if merged.contains(where: { $0.caseInsensitiveCompare(title) == .orderedSame }) {
                continue
            }
            merged.append(title)
        }

        entry.titles = Array(merged.prefix(12))
        entry.generationCount += 1
        history[requestKey] = entry
        saveRecipeHistory(history)
    }

    func savePremiumStatus(_ isPremium: Bool) {
        defaults.set(isPremium, forKey: Key.premium)
    }

    func loadPremiumStatus() -> Bool {
        defaults.bool(forKey: Key.premium)
    }

    func saveScansUsed(_ scansUsed: Int) {
        defaults.set(scansUsed, forKey: Key.scansUsed)
    }

    func loadScansUsed() -> Int {
        defaults.integer(forKey: Key.scansUsed)
    }

    private func saveRecipeHistory(_ history: [String: RecipeHistoryEntry]) {
        do {
            let data = try encoder.encode(history)
            defaults.set(data, forKey: Key.recentRecipeHistory)
        } catch {
        }
    }

    private func loadRecipeHistory() -> [String: RecipeHistoryEntry] {
        guard let data = defaults.data(forKey: Key.recentRecipeHistory) else { return [:] }
        do {
            return try decoder.decode([String: RecipeHistoryEntry].self, from: data)
        } catch {
            return [:]
        }
    }
}

private struct RecipeHistoryEntry: Codable {
    var titles: [String] = []
    var generationCount: Int = 0
}
