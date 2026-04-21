//
//  GetRecipeDetailUseCase.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//


import Foundation

struct GetRecipeDetailUseCase {
    private let recipeRepository: RecipeRepository

    public init(recipeRepository: RecipeRepository) {
        self.recipeRepository = recipeRepository
    }

    public func callAsFunction(id: String) async throws -> Recipe {
        try await recipeRepository.getRecipeDetail(id: id)
    }
}
