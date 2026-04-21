//
//  RecipeRepository.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//
import Foundation

protocol RecipeRepository {
    func getRecipes(from ingredients: [Ingredient], intent: RecipeIntent, guidance: String?) async throws -> [Recipe]
    func getRecipeDetail(id: String) async throws -> Recipe
}
