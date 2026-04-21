//
//  FridgeChefTests.swift
//  FridgeChefTests
//
//  Created by Ben Roman on 2026-03-04.
//

import Foundation
import Testing
@testable import FridgeChef

struct FridgeChefTests {
    @Test @MainActor func accessManager_enforcesFreeScanLimit() async throws {
        let defaults = try freshDefaults()
        let store = PersistenceStore(defaults: defaults)
        let manager = AccessManager(store: store)

        #expect(manager.canScan)
        #expect(manager.remainingFreeScans == 3)

        manager.recordCompletedScan()
        manager.recordCompletedScan()
        manager.recordCompletedScan()

        #expect(manager.scansUsed == 3)
        #expect(manager.remainingFreeScans == 0)
        #expect(manager.canScan == false)
    }

    @Test @MainActor func accessManager_premiumEnablesLockedFeatures() async throws {
        let defaults = try freshDefaults()
        let store = PersistenceStore(defaults: defaults)
        store.savePremiumStatus(true)

        let manager = AccessManager(store: store)

        #expect(manager.isPremium)
        #expect(manager.canScan)
        #expect(manager.canRegenerateRecipes)
        #expect(manager.canPersistIngredients)
        #expect(manager.canUseFavorites)
        #expect(manager.canUseMacroAccuracy)
    }

    @Test @MainActor func accessManager_doesNotConsumeScansForPremium() async throws {
        let defaults = try freshDefaults()
        let store = PersistenceStore(defaults: defaults)
        store.savePremiumStatus(true)
        store.saveScansUsed(2)

        let manager = AccessManager(store: store)
        manager.recordCompletedScan()

        #expect(manager.scansUsed == 2)
        #expect(store.loadScansUsed() == 2)
    }

    @Test func persistenceStore_roundTripsIngredients() throws {
        let defaults = try freshDefaults()
        let store = PersistenceStore(defaults: defaults)
        let ingredients = [
            Ingredient(name: "Eggs"),
            Ingredient(name: "Spinach")
        ]

        store.saveIngredients(ingredients)
        let loadedIngredients = store.loadIngredients()

        #expect(loadedIngredients.count == ingredients.count)
        #expect(loadedIngredients.map(\.name) == ingredients.map(\.name))

        store.clearIngredients()
        #expect(store.loadIngredients().isEmpty)
    }

    @Test func persistenceStore_appendIngredientsDeduplicatesNormalizedNames() throws {
        let defaults = try freshDefaults()
        let store = PersistenceStore(defaults: defaults)

        store.saveIngredients([
            Ingredient(name: "Tortillas"),
            Ingredient(name: "Greek Yogurt")
        ])

        let merged = store.appendIngredientsDeduplicated([
            Ingredient(name: " tortilla "),
            Ingredient(name: "greek yogurt"),
            Ingredient(name: "Limes")
        ])

        #expect(merged.count == 3)
        #expect(merged.map(\.name).contains("Limes"))
    }

    @Test func persistenceStore_roundTripsFavoriteRecipes() throws {
        let defaults = try freshDefaults()
        let store = PersistenceStore(defaults: defaults)
        let recipes = [
            Recipe(
                id: "toast",
                title: "Avocado Toast",
                ingredients: ["Bread", "Avocado"],
                steps: ["Toast bread", "Top with avocado"]
            )
        ]

        store.saveFavoriteRecipes(recipes)
        let loadedRecipes = store.loadFavoriteRecipes()

        #expect(loadedRecipes.count == recipes.count)
        #expect(loadedRecipes.first?.id == recipes.first?.id)
        #expect(loadedRecipes.first?.title == recipes.first?.title)
    }

    @Test func persistenceStore_roundTripsPremiumAndScans() throws {
        let defaults = try freshDefaults()
        let store = PersistenceStore(defaults: defaults)

        store.savePremiumStatus(true)
        store.saveScansUsed(3)

        #expect(store.loadPremiumStatus() == true)
        #expect(store.loadScansUsed() == 3)
    }

    @Test func persistenceStore_tracksRecentRecipeHistoryWithoutDuplicateTitles() throws {
        let defaults = try freshDefaults()
        let store = PersistenceStore(defaults: defaults)
        let key = "dinner::eggs|cheese"

        store.recordGeneratedRecipeTitles(["Spicy Egg Tacos", "Cheesy Egg Toast"], for: key)
        store.recordGeneratedRecipeTitles(["spicy egg tacos", "Fresh Egg Bowl"], for: key)

        let titles = store.loadRecentRecipeTitles(for: key)

        #expect(titles.count == 3)
        #expect(titles.first == "spicy egg tacos" || titles.first == "Spicy Egg Tacos")
        #expect(store.loadRecipeGenerationCount(for: key) == 2)
    }

    @Test @MainActor func favoritesManager_togglesAndPersistsRecipes() throws {
        let defaults = try freshDefaults()
        let store = PersistenceStore(defaults: defaults)
        let manager = FavoritesManager(store: store)
        let recipe = Recipe(
            id: "omelette",
            title: "Spinach Omelette",
            ingredients: ["Eggs", "Spinach"],
            steps: ["Whisk eggs", "Cook in pan"],
            macrosPerServing: NutritionMacros(calories: 280, proteinG: 22, carbsG: 4, fatG: 18)
        )

        manager.toggle(recipe)
        #expect(manager.isFavorite(recipe))

        let reloaded = FavoritesManager(store: store)
        #expect(reloaded.isFavorite(recipe))

        reloaded.toggle(recipe)
        #expect(reloaded.isFavorite(recipe) == false)
        #expect(store.loadFavoriteRecipes().isEmpty)
    }

    @Test func macroAccuracyEngine_estimatesRecipeMacrosFromIngredientItems() {
        let items = [
            RecipeIngredientItem(name: "Eggs", quantity: 2, unit: "piece"),
            RecipeIngredientItem(name: "Bread", quantity: 2, unit: "piece"),
            RecipeIngredientItem(name: "Butter", quantity: 1, unit: "tbsp")
        ]

        let result = MacroAccuracyEngine.estimate(items: items, servings: 2)

        #expect(result.macrosPerServing != nil)
        #expect(result.macrosPerServing?.calories == 202)
        #expect(result.macrosPerServing?.proteinG == 9.1)
        #expect(result.macrosPerServing?.carbsG == 15.1)
        #expect(result.macrosPerServing?.fatG == 11.5)
        #expect(result.assumptions.isEmpty == false)
    }

    @Test func macroAccuracyEngine_returnsSupportedUnitsForKnownItem() {
        let item = RecipeIngredientItem(name: "Olive Oil", quantity: 1, unit: "tbsp")
        let units = MacroAccuracyEngine.supportedUnits(for: item)

        #expect(units.contains("g"))
        #expect(units.contains("ml"))
        #expect(units.contains("tbsp"))
        #expect(units.first == "g")
    }

    @Test func macroAccuracyEngine_reportsUnresolvedIngredients() {
        let items = [
            RecipeIngredientItem(name: "Mystery Sauce", quantity: 2, unit: "tbsp")
        ]

        let result = MacroAccuracyEngine.estimate(items: items, servings: 1)

        #expect(result.macrosPerServing == nil)
        #expect(result.assumptions.contains { $0.contains("not included") })
    }

    @Test @MainActor func preferenceProfileManager_canDisableAndResetPersonalization() throws {
        let defaults = try freshDefaults()
        let store = PersistenceStore(defaults: defaults)
        let manager = PreferenceProfileManager(store: store)
        let recipe = Recipe(
            id: "spicy-pasta",
            title: "Spicy Creamy Garlic Pasta",
            ingredients: ["Pasta", "Garlic", "Cream", "Chili Flakes"],
            steps: ["Boil pasta", "Make sauce"]
        )

        manager.recordSavedRecipe(recipe)
        manager.recordGuidance("fresh but cheesy")

        #expect(manager.hasSignals)
        #expect(manager.promptSummary != nil)

        manager.setPersonalizationEnabled(false)

        #expect(manager.isEnabled == false)
        #expect(manager.promptSummary == nil)

        manager.setPersonalizationEnabled(true)
        #expect(manager.promptSummary != nil)

        manager.resetProfile()

        #expect(manager.hasSignals == false)
        #expect(manager.topTags.isEmpty)
        #expect(manager.topGuidancePhrases.isEmpty)
        #expect(manager.promptSummary == nil)
        #expect(manager.isEnabled)
    }

    @Test @MainActor func preferenceProfileManager_persistsDisabledState() throws {
        let defaults = try freshDefaults()
        let store = PersistenceStore(defaults: defaults)
        let manager = PreferenceProfileManager(store: store)

        manager.setPersonalizationEnabled(false)

        let reloaded = PreferenceProfileManager(store: store)
        #expect(reloaded.isEnabled == false)
        #expect(reloaded.promptSummary == nil)
    }

    @Test func recipesViewModel_usesLivePreferenceSummaryProvider() async throws {
        let providerValue = LockedBox("Learned flavor preferences: spicy.")
        let viewModel = await MainActor.run {
            RecipesViewModel(
                getRecipes: GetRecipesUseCase(recipeRepository: RecipeRepositoryFake()),
                preferenceSummaryProvider: { providerValue.value }
            )
        }

        let initialSummary = await MainActor.run { viewModel.activePreferenceSummary }
        #expect(initialSummary == "Learned flavor preferences: spicy.")

        providerValue.set("Learned flavor preferences: bright.")
        let updatedSummary = await MainActor.run { viewModel.activePreferenceSummary }
        #expect(updatedSummary == "Learned flavor preferences: bright.")

        providerValue.set("")
        let clearedSummary = await MainActor.run { viewModel.activePreferenceSummary }
        #expect(clearedSummary == nil)
    }

    private func freshDefaults() throws -> UserDefaults {
        let suiteName = "FridgeChefTests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            throw TestFailure("Could not create isolated UserDefaults suite.")
        }
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }
}

private struct TestFailure: Error {
    let message: String

    init(_ message: String) {
        self.message = message
    }
}

private final class LockedBox: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: String

    init(_ value: String) {
        storage = value
    }

    var value: String {
        lock.lock()
        defer { lock.unlock() }
        return storage
    }

    func set(_ value: String) {
        lock.lock()
        storage = value
        lock.unlock()
    }
}
