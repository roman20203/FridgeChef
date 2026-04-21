//
//  GetRecipesUseCase.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//

import Foundation

struct GetRecipesUseCase {
    private let recipeRepository: RecipeRepository

    init(recipeRepository: RecipeRepository) {
        self.recipeRepository = recipeRepository
    }

    func callAsFunction(from ingredients: [Ingredient], intent: RecipeIntent, guidance: String? = nil) async throws -> [Recipe] {
        try await recipeRepository.getRecipes(from: ingredients, intent: intent, guidance: guidance)
    }
}
