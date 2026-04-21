//
//  RecipeDetailViewModel.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//


import Foundation
import Combine

@MainActor
final class RecipeDetailViewModel: ObservableObject {
    struct MacroAccuracyDraft: Identifiable, Equatable {
        let id: Int
        let originalItem: RecipeIngredientItem
        var quantityText: String
        var unit: String
        let supportedUnits: [String]

        var updatedItem: RecipeIngredientItem {
            RecipeIngredientItem(
                name: originalItem.name,
                quantity: Double(quantityText),
                unit: unit.nilIfEmpty,
                notes: originalItem.notes
            )
        }
    }

    enum ViewState: Equatable {
        case idle
        case loading
        case loaded(Recipe)
        case error(String)
    }

    @Published var state: ViewState = .idle
    @Published var macroAccuracyDrafts: [MacroAccuracyDraft] = []

    private let getRecipeDetail: GetRecipeDetailUseCase
    private let initialRecipe: Recipe?

    init(getRecipeDetail: GetRecipeDetailUseCase, initialRecipe: Recipe? = nil) {
        self.getRecipeDetail = getRecipeDetail
        self.initialRecipe = initialRecipe
    }

    func load(id: String) async {
        if let initialRecipe, initialRecipe.id == id {
            state = .loaded(initialRecipe)
            prepareMacroAccuracyDrafts(from: initialRecipe)
            return
        }

        state = .loading
        do {
            let recipe = try await getRecipeDetail(id: id)
            guard !Task.isCancelled else { return }
            state = .loaded(recipe)
            prepareMacroAccuracyDrafts(from: recipe)
        } catch is CancellationError {
            state = .idle
        } catch {
            state = .error("Failed to load recipe.")
        }
    }

    func prepareMacroAccuracyDrafts() {
        guard case .loaded(let recipe) = state else { return }
        prepareMacroAccuracyDrafts(from: recipe)
    }

    func applyMacroAccuracyEdits() {
        guard case .loaded(var recipe) = state else { return }
        guard let items = recipe.ingredientItems, !items.isEmpty else { return }

        var updatedItems = items
        for draft in macroAccuracyDrafts {
            guard updatedItems.indices.contains(draft.id) else { continue }
            updatedItems[draft.id] = draft.updatedItem
        }

        recipe.ingredientItems = updatedItems
        recipe.ingredients = updatedItems.map(\.displayLine)

        let estimation = MacroAccuracyEngine.estimate(
            items: updatedItems,
            servings: recipe.servings
        )
        if let refinedMacros = estimation.macrosPerServing {
            recipe.macrosPerServing = refinedMacros
        }
        recipe.macroAssumptions = estimation.assumptions

        state = .loaded(recipe)
        prepareMacroAccuracyDrafts(from: recipe)
    }

    private func prepareMacroAccuracyDrafts(from recipe: Recipe) {
        guard let items = recipe.ingredientItems else {
            macroAccuracyDrafts = []
            return
        }

        macroAccuracyDrafts = items.enumerated().compactMap { index, item in
            guard MacroAccuracyEngine.isEditableMacroDriver(item) else { return nil }
            return MacroAccuracyDraft(
                id: index,
                originalItem: item,
                quantityText: item.quantity.map { formatted($0) } ?? "",
                unit: normalizedUnit(for: item),
                supportedUnits: MacroAccuracyEngine.supportedUnits(for: item)
            )
        }
    }

    private func formatted(_ value: Double) -> String {
        let rounded = (value * 10).rounded() / 10
        if rounded == floor(rounded) {
            return String(Int(rounded))
        }
        return String(rounded)
    }

    private func normalizedUnit(for item: RecipeIngredientItem) -> String {
        let preferred = item.unit?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let supportedUnits = MacroAccuracyEngine.supportedUnits(for: item)
        if let preferred, supportedUnits.contains(preferred) {
            return preferred
        }
        return supportedUnits.first ?? "g"
    }
}

private extension String {
    var nilIfEmpty: String? {
        isEmpty ? nil : self
    }
}
