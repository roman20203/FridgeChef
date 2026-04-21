//
//  SearchIngredientsUseCase.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//


import Foundation

struct SearchIngredientsUseCase {

    let repository: NutritionRepository

    func callAsFunction(query: String) async throws -> [String] {
        try await repository.searchIngredients(query: query)
    }
}