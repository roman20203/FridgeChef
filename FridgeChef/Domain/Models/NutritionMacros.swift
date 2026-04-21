//
//  NutritionMacros.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//
import Foundation

public struct NutritionMacros: Hashable, Codable {
    /// All values are per serving unless otherwise specified.
    public var calories: Int?
    public var proteinG: Double?
    public var carbsG: Double?
    public var fatG: Double?

    public init(calories: Int? = nil, proteinG: Double? = nil, carbsG: Double? = nil, fatG: Double? = nil) {
        self.calories = calories
        self.proteinG = proteinG
        self.carbsG = carbsG
        self.fatG = fatG
    }
}
