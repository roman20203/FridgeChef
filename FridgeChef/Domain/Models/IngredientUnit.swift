//
//  IngredientUnit.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//


import Foundation

enum IngredientUnit: String, CaseIterable, Identifiable, Codable {
    case g
    case ml
    case cup
    case tbsp
    case tsp
    case piece

    var id: String { rawValue }

    var title: String {
        switch self {
        case .g: return "g"
        case .ml: return "ml"
        case .cup: return "cup"
        case .tbsp: return "tbsp"
        case .tsp: return "tsp"
        case .piece: return "piece"
        }
    }

    var isCountUnit: Bool {
        self == .piece
    }
}