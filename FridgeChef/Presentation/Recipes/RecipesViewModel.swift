//
//  RecipesViewModel.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//
import Foundation
import Combine

enum MissingIngredientPolicy: String, CaseIterable, Identifiable {
    case useMostlyWhatIHave
    case aFewMissingItemsAreOkay

    var id: String { rawValue }

    var title: String {
        switch self {
        case .useMostlyWhatIHave:
            return "Use mostly what I have"
        case .aFewMissingItemsAreOkay:
            return "A few missing items are okay"
        }
    }

    var promptInstruction: String {
        switch self {
        case .useMostlyWhatIHave:
            return "Missing ingredient tolerance: keep recipes anchored to what the user already has. Avoid requiring a core missing ingredient, and keep missing ingredients limited to small supporting items when possible."
        case .aFewMissingItemsAreOkay:
            return "Missing ingredient tolerance: a few practical missing ingredients are acceptable if they meaningfully improve the meal, but still use the user's existing ingredients well."
        }
    }
}

@MainActor
final class RecipesViewModel: ObservableObject {

    enum ViewState: Equatable {
        case idle
        case loading
        case loaded
        case error(String)
    }

    @Published var state: ViewState = .idle
    @Published var allRecipes: [Recipe] = []
    @Published var generationGuidance: String = ""
    @Published var missingIngredientPolicy: MissingIngredientPolicy

    private let getRecipes: GetRecipesUseCase
    private let preferenceSummaryProvider: (() -> String?)?
    private let loadRecentTitles: ((String) -> [String])?
    private let recordGeneratedTitles: (([String], String) -> Void)?
    private var loadTask: Task<[Recipe], Error>?
    private var activeRequestKey: String?

    init(
        getRecipes: GetRecipesUseCase,
        initialGuidance: String = "",
        missingIngredientPolicy: MissingIngredientPolicy = .useMostlyWhatIHave,
        preferenceSummaryProvider: (() -> String?)? = nil,
        loadRecentTitles: ((String) -> [String])? = nil,
        recordGeneratedTitles: (([String], String) -> Void)? = nil
    ) {
        self.getRecipes = getRecipes
        self.generationGuidance = initialGuidance
        self.missingIngredientPolicy = missingIngredientPolicy
        self.preferenceSummaryProvider = preferenceSummaryProvider
        self.loadRecentTitles = loadRecentTitles
        self.recordGeneratedTitles = recordGeneratedTitles
    }

    var activePreferenceSummary: String? {
        guard let summary = preferenceSummaryProvider?() else { return nil }
        return summary
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .nilIfEmpty
    }

    func loadRecipes(from ingredients: [Ingredient]) async {
        loadTask?.cancel()
        activeRequestKey = Self.requestKey(for: ingredients, guidance: generationGuidance)
        await _loadRecipes(from: ingredients)
    }

    func regenerate(from ingredients: [Ingredient]) {
        loadTask?.cancel()
        activeRequestKey = Self.requestKey(for: ingredients, guidance: generationGuidance)
        loadTask = Task { [weak self] in
            guard let self else { throw CancellationError() }
            return try await self.getRecipes(from: ingredients, intent: .any, guidance: self.effectiveGuidance)
        }

        Task { [weak self] in
            guard let self, let loadTask = self.loadTask else { return }
            self.state = .loading
            do {
                let recipes = try await loadTask.value
                guard !Task.isCancelled else { return }
                self.allRecipes = recipes
                self.persistGeneratedTitles(from: recipes)
                self.state = .loaded
            } catch is CancellationError {
                self.state = .idle
            } catch {
                print("❌ getRecipes error:", String(reflecting: error))
                self.state = .error(self.userMessage(for: error))
            }
        }
    }

    private func _loadRecipes(from ingredients: [Ingredient]) async {
        state = .loading
        do {
            let recipes = try await getRecipes(from: ingredients, intent: .any, guidance: effectiveGuidance)
            guard !Task.isCancelled else { return }
            self.allRecipes = recipes
            persistGeneratedTitles(from: recipes)
            state = .loaded
        } catch is CancellationError {
            state = .idle
        } catch {
            print("❌ getRecipes error:", String(reflecting: error))
            state = .error(userMessage(for: error))
        }
    }

    private func userMessage(for error: Error) -> String {
        if let e = error as? OpenAIClient.ClientError {
            switch e {
            case .httpError(let status, let body):
                let snippet = body.prefix(220)
                return "OpenAI request failed (HTTP \(status)).\n\(snippet)"
            case .missingAPIKey:
                return "Missing OpenAI API key. Set OPENAI_API_KEY in Config/Secrets.local.xcconfig for local builds."
            case .incompleteResponse(let reason):
                return "Recipe generation was cut off (\(reason)). Try a shorter guidance prompt and regenerate."
            default:
                return "OpenAI error: \(String(describing: e))"
            }
        }

        if error is DecodingError {
            return "AI returned an unexpected format (JSON decode failed). Try again."
        }

        return "Failed to generate recipes: \(error.localizedDescription)"
    }

    private var effectiveGuidance: String? {
        let trimmedGuidance = generationGuidance.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPreferenceSummary = trimmedGuidance.isEmpty ? (activePreferenceSummary ?? "") : ""
        let policySummary = missingIngredientPolicy.promptInstruction
        let antiRepeatSummary: String = {
            guard let activeRequestKey else { return "" }
            let titles = loadRecentTitles?(activeRequestKey) ?? []
            guard !titles.isEmpty else { return "" }
            return "Avoid repeating or closely mirroring these recently shown recipes: \(titles.joined(separator: ", "))."
        }()

        let parts = [
            trimmedGuidance,
            policySummary,
            trimmedPreferenceSummary,
            antiRepeatSummary
        ].filter { !$0.isEmpty }

        return parts.isEmpty ? nil : parts.joined(separator: "\n\n")
    }

    private func persistGeneratedTitles(from recipes: [Recipe]) {
        guard let activeRequestKey else { return }
        recordGeneratedTitles?(recipes.map(\.title), activeRequestKey)
    }

    private static func requestKey(for ingredients: [Ingredient], guidance: String) -> String {
        let normalizedIngredients = ingredients
            .map { IngredientNormalizer.normalize($0.name).lowercased() }
            .sorted()
            .joined(separator: "|")
        let normalizedGuidance = guidance
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        return "\(normalizedGuidance)::\(normalizedIngredients)"
    }
}

private extension String {
    var nilIfEmpty: String? {
        isEmpty ? nil : self
    }
}
