//
//  NutritionRepository.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//


import Foundation

protocol NutritionRepository {
    func searchIngredients(query: String) async throws -> [String]
}