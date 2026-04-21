//
//  IngredientNormalizer.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//


import Foundation

struct IngredientNormalizer {

    static func normalize(_ raw: String) -> String {
        let s = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        if s.isEmpty { return raw }

        // Remove punctuation and collapse spaces
        let cleaned = s
            .replacingOccurrences(of: "[^a-z0-9\\s]", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        // Map common aliases → canonical ingredient
        if let mapped = aliasToCanonical[cleaned] {
            return mapped
        }

        // Simple plural normalization (very conservative)
        let singular = singularize(cleaned)
        if let mapped = aliasToCanonical[singular] {
            return mapped
        }

        // Title-case for display
        return titleCase(singular)
    }

    // MARK: - Alias map

    private static let aliasToCanonical: [String: String] = [
        // Onions
        "scallion": "Green Onion",
        "scallions": "Green Onion",
        "spring onion": "Green Onion",
        "spring onions": "Green Onion",
        "green onions": "Green Onion",
        "green onion": "Green Onion",

        // Yogurt spelling variants
        "yoghurt": "Yogurt",
        "greek yoghurt": "Greek Yogurt",
        "greek yogurt": "Greek Yogurt",

        // Beans
        "garbanzo bean": "Chickpeas",
        "garbanzo beans": "Chickpeas",
        "chickpea": "Chickpeas",
        "chickpeas": "Chickpeas",

        // Peppers
        "bell peppers": "Bell Pepper",
        "bell pepper": "Bell Pepper",
        "capsicum": "Bell Pepper",

        // Cheese
        "cream cheese": "Cream Cheese",

        // Dips / spreads
        "hummus": "Hummus",

        // Common synonyms
        "aubergine": "Eggplant",
        "courgette": "Zucchini",

        // Proteins
        "chicken breasts": "Chicken Breast",
        "chicken breast": "Chicken Breast",
        "egg": "Eggs",
        "eggs": "Eggs",

        // Pantry
        "olive oils": "Olive Oil",
        "olive oil": "Olive Oil"
    ]

    // MARK: - Helpers

    private static func singularize(_ s: String) -> String {
        // Conservative: avoid singularizing common endings like "-ss" and "-us".
        guard s.count > 3 else { return s }
        if s.hasSuffix("ies"), s.count > 4 {
            return String(s.dropLast(3)) + "y"
        }
        guard s.hasSuffix("s"), !s.hasSuffix("ss"), !s.hasSuffix("us"), !s.hasSuffix("ies") else { return s }
        return String(s.dropLast())
    }

    private static func titleCase(_ s: String) -> String {
        s.split(separator: " ")
            .map { part in
                part.prefix(1).uppercased() + part.dropFirst()
            }
            .joined(separator: " ")
    }
}
