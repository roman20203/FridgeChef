//
//  Ingredient.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//
import Foundation

struct Ingredient: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var category: IngredientCategory?
    var quantity: Double?
    var unit: IngredientUnit?
    var needsReview: Bool

    init(
        id: UUID = UUID(),
        name: String,
        category: IngredientCategory? = nil,
        quantity: Double? = nil,
        unit: IngredientUnit? = nil,
        needsReview: Bool = false
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.quantity = quantity
        self.unit = unit
        self.needsReview = needsReview
    }
}

// If you already have IngredientCategory elsewhere, keep it.
// If not, you can keep it optional or remove it.
enum IngredientCategory: String, Codable {
    case produce, dairy, protein, grains, pantry, other
}
