//
//  RecipeRepositoryFake.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//
import Foundation

struct RecipeRepositoryFake: RecipeRepository {

    func getRecipes(from ingredients: [Ingredient], intent: RecipeIntent, guidance: String?) async throws -> [Recipe] {
        // simple stub
        return [
            Recipe(
                id: "fake-1",
                title: "Quick Omelette",
                timeMinutes: 10,
                servings: 1,
                source: .curated,
                ingredients: ["2 eggs", "1 tsp butter", "salt", "pepper"],
                steps: ["Whisk eggs.", "Cook in butter.", "Fold and serve."],
                macrosPerServing: NutritionMacros(calories: 300, proteinG: 18, carbsG: 2, fatG: 24),
                missingIngredients: [],
                ingredientItems: [
                    RecipeIngredientItem(name: "eggs", quantity: 2, unit: "eggs"),
                    RecipeIngredientItem(name: "butter", quantity: 1, unit: "tsp")
                ],
                macroAssumptions: ["Assumes 2 large eggs", "Assumes 1 tsp butter"]
            )
        ]
    }

    func getRecipeDetail(id: String) async throws -> Recipe {
        // in fake mode just return a placeholder
        return try await getRecipes(from: [], intent: .any, guidance: nil).first!
    }
}
