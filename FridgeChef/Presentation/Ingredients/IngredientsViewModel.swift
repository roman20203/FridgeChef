//
//  IngredientsViewModel.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//
import Foundation
import SwiftUI
import Combine

@MainActor
final class IngredientsViewModel: ObservableObject {

    // Core list the user is editing
    @Published var ingredients: [Ingredient]

    // Add/search input
    @Published var query: String = ""

    // Local dictionary suggestions
    @Published var suggestions: [String] = []

    // For UI state
    @Published var isSearching: Bool = false
    @Published var searchError: String? = nil

    private let searchIngredients: SearchIngredientsUseCase
    private var searchTask: Task<Void, Never>? = nil

    // Speed helpers
    private var cache: [String: [String]] = [:]
    private var lastQueryKey: String? = nil

    init(
        ingredients: [Ingredient],
        searchIngredients: SearchIngredientsUseCase
    ) {
        // ✅ Normalize initial ingredients here so you don't touch Scan code
        self.ingredients = ingredients.map { ing in
            var copy = ing
            copy.name = IngredientNormalizer.normalize(ing.name)
            return copy
        }
        self.searchIngredients = searchIngredients

        // ✅ Deduplicate after normalization (case-insensitive)
        self.ingredients = Self.dedup(self.ingredients)
    }

    func delete(at offsets: IndexSet) {
        ingredients.remove(atOffsets: offsets)
    }

    func add(name: String) {
        // ✅ Normalize every add (typed, suggestion, future AI)
        let normalized = IngredientNormalizer.normalize(name)
        let trimmed = normalized.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let lower = trimmed.lowercased()
        guard !ingredients.contains(where: { $0.name.lowercased() == lower }) else {
            query = ""
            suggestions = []
            return
        }

        ingredients.append(Ingredient(name: trimmed))
        query = ""
        suggestions = []
        searchError = nil
    }

    func clearSearch() {
        query = ""
        suggestions = []
        searchError = nil
        isSearching = false
        searchTask?.cancel()
        searchTask = nil
        lastQueryKey = nil
    }

    /// Call this whenever `query` changes.
    /// Dictionary-first (instant), then OFF fallback if needed.
    func onQueryChanged(_ newValue: String) {
        searchTask?.cancel()
        searchError = nil

        let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let key = trimmed.lowercased()

        guard trimmed.count >= 3 else {
            suggestions = []
            isSearching = false
            lastQueryKey = nil
            return
        }

        if lastQueryKey == key { return }
        lastQueryKey = key

        // 1) ✅ Dictionary-first suggestions (instant + relevant)
        let dict = dictionarySuggestions(for: trimmed)
        if !dict.isEmpty {
            suggestions = dict
            isSearching = false
            return
        }

        // 2) ✅ Cache for repeats (instant)
        if let cached = cache[key] {
            suggestions = cached
            isSearching = false
            return
        }
        suggestions = []
        isSearching = false
    }

    // MARK: - Dictionary matching

    private func dictionarySuggestions(for query: String) -> [String] {
        let q = query.lowercased()
        let existing = Set(ingredients.map { $0.name.lowercased() })

        var matches = IngredientDictionary.common
            .filter { !existing.contains($0.lowercased()) }
            .filter { $0.lowercased().contains(q) }

        // Rank: prefix > contains, then shorter
        matches.sort { a, b in
            let aL = a.lowercased()
            let bL = b.lowercased()
            let aPrefix = aL.hasPrefix(q)
            let bPrefix = bL.hasPrefix(q)
            if aPrefix != bPrefix { return aPrefix && !bPrefix }
            if a.count != b.count { return a.count < b.count }
            return a < b
        }

        return Array(matches.prefix(10))
    }

    private static func dedup(_ items: [Ingredient]) -> [Ingredient] {
        var seen = Set<String>()
        var out: [Ingredient] = []
        out.reserveCapacity(items.count)
        for ing in items {
            let key = ing.name.lowercased()
            if seen.contains(key) { continue }
            seen.insert(key)
            out.append(ing)
        }
        return out
    }
}
