//
//  Recipe.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//
import Foundation

public enum RecipeSource: String, Hashable, Codable {
    case curated
    case aiGenerated

    public var badgeText: String {
        switch self {
        case .curated:
            return "Curated match"
        case .aiGenerated:
            return "AI generated"
        }
    }
}

public struct Recipe: Identifiable, Hashable, Codable {
    public let id: String
    public var title: String
    public var timeMinutes: Int?
    public var servings: Int?
    public var source: RecipeSource?

    // Existing MVP
    public var ingredients: [String]
    public var steps: [String]
    public var macrosPerServing: NutritionMacros?
    public var missingIngredients: [String]

    // ✅ NEW: Structured ingredient amounts + macro assumption notes
    public var ingredientItems: [RecipeIngredientItem]?
    public var macroAssumptions: [String]?

    public init(
        id: String,
        title: String,
        timeMinutes: Int? = nil,
        servings: Int? = nil,
        source: RecipeSource? = nil,
        ingredients: [String],
        steps: [String],
        macrosPerServing: NutritionMacros? = nil,
        missingIngredients: [String] = [],
        ingredientItems: [RecipeIngredientItem]? = nil,
        macroAssumptions: [String]? = nil
    ) {
        self.id = id
        self.title = title
        self.timeMinutes = timeMinutes
        self.servings = servings
        self.source = source
        self.ingredients = ingredients
        self.steps = steps
        self.macrosPerServing = macrosPerServing
        self.missingIngredients = missingIngredients
        self.ingredientItems = ingredientItems
        self.macroAssumptions = macroAssumptions
    }
}

public struct RecipeIngredientItem: Hashable, Codable {
    public var name: String
    public var quantity: Double?
    public var unit: String?
    public var notes: String?

    public init(name: String, quantity: Double? = nil, unit: String? = nil, notes: String? = nil) {
        self.name = name
        self.quantity = quantity
        self.unit = unit
        self.notes = notes
    }

    public var displayLine: String {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedUnit = unit?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let quantityText: String? = {
            guard let quantity else { return nil }
            let rounded = (quantity * 10).rounded() / 10
            if rounded == floor(rounded) { return "\(Int(rounded))" }
            return "\(rounded)"
        }()

        let loweredName = trimmedName.lowercased()
        let loweredUnit = trimmedUnit.lowercased()
        var parts: [String] = []

        if let quantityText,
           !loweredName.hasPrefix(quantityText.lowercased()),
           !loweredUnit.hasPrefix(quantityText.lowercased()) {
            parts.append(quantityText)
        }
        if !trimmedUnit.isEmpty,
           !loweredName.hasPrefix(loweredUnit) {
            parts.append(trimmedUnit)
        }
        parts.append(trimmedName)
        if let notes, !notes.isEmpty { parts.append("(\(notes))") }
        return parts.joined(separator: " ")
    }
}
