//
//  FavoritesManager.swift
//  FridgeChef
//
//  Created by Ben Roman
//
import Foundation
import Combine

@MainActor
final class FavoritesManager: ObservableObject {
    @Published private(set) var recipes: [Recipe]

    private let store: PersistenceStore

    init(store: PersistenceStore) {
        self.store = store
        self.recipes = store.loadFavoriteRecipes()
    }

    func isFavorite(_ recipe: Recipe) -> Bool {
        recipes.contains(where: { $0.id == recipe.id })
    }

    @discardableResult
    func toggle(_ recipe: Recipe) -> Bool {
        if let index = recipes.firstIndex(where: { $0.id == recipe.id }) {
            recipes.remove(at: index)
            store.saveFavoriteRecipes(recipes)
            return false
        } else {
            recipes.insert(recipe, at: 0)
            store.saveFavoriteRecipes(recipes)
            return true
        }
    }
}
