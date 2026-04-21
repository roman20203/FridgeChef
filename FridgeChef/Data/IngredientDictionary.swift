//
//  IngredientDictionary.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//


import Foundation

struct IngredientDictionary {

    /// Start small; expand over time.
    /// Tip: keep these "generic ingredient" names (not brands).
    static let common: [String] = [
        // Proteins
        "Chicken breast", "Chicken thigh", "Ground chicken",
        "Ground beef", "Ground turkey",
        "Salmon", "Tuna", "Shrimp",
        "Tofu", "Tempeh",

        // Dairy
        "Greek yogurt", "Plain yogurt", "Skyr",
        "Milk", "Almond milk", "Oat milk",
        "Butter",
        "Cream cheese", "Cottage cheese", "Ricotta",
        "Cheddar cheese", "Mozzarella", "Parmesan",

        // Eggs
        "Eggs", "Egg whites",

        // Produce
        "Spinach", "Kale", "Romaine", "Lettuce",
        "Broccoli", "Cauliflower",
        "Carrots", "Cucumber",
        "Onion", "Green onion", "Garlic",
        "Bell pepper", "Mushrooms",
        "Tomatoes", "Avocado",
        "Lemon", "Lime",

        // Carbs / staples
        "Rice", "Brown rice", "Jasmine rice",
        "Quinoa",
        "Pasta",
        "Tortillas",
        "Bread",
        "Potatoes", "Sweet potatoes",
        "Oats",

        // Pantry
        "Olive oil", "Canola oil",
        "Soy sauce", "Hot sauce",
        "Black beans", "Chickpeas", "Lentils",
        "Peanut butter",
        "Honey", "Maple syrup",

        // Spices basics
        "Salt", "Black pepper",
        "Paprika", "Chili powder",
        "Cumin", "Oregano", "Basil"
    ]
}