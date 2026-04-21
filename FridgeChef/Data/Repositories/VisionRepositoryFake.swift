//
//  VisionRepositoryFake.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//


import Foundation
import UIKit

struct VisionRepositoryFake: VisionRepository {
    func extractIngredients(from images: [UIImage]) async throws -> [Ingredient] {
        // Simulate latency like an API call
        try await Task.sleep(nanoseconds: 500_000_000)

        return [
            Ingredient(name: "Eggs", category: .dairy),
            Ingredient(name: "Spinach", category: .produce),
            Ingredient(name: "Cheddar cheese", category: .dairy),
            Ingredient(name: "Tortillas", category: .grains),
            Ingredient(name: "Chicken breast", category: .protein)
        ]
    }
}