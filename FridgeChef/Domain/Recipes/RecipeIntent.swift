//
//  RecipeIntent.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-05.
//


import Foundation

enum RecipeIntent: String, CaseIterable, Identifiable, Codable {
    case any
    case snack
    case breakfast
    case lunch
    case dinner
    case midnightSnack

    var id: String { rawValue }

    var title: String {
        switch self {
        case .any: return "Any"
        case .snack: return "Snack"
        case .breakfast: return "Breakfast"
        case .lunch: return "Lunch"
        case .dinner: return "Dinner"
        case .midnightSnack: return "Midnight Snack"
        }
    }

    /// Prompt-friendly phrase
    var promptHint: String {
        switch self {
        case .any: return "any type of recipe"
        case .snack: return "snack recipes"
        case .breakfast: return "breakfast recipes"
        case .lunch: return "lunch recipes"
        case .dinner: return "dinner recipes"
        case .midnightSnack: return "late-night / midnight snack recipes"
        }
    }
}