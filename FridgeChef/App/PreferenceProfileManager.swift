//
//  PreferenceProfileManager.swift
//  FridgeChef
//
//  Created by Codex on 2026-03-13.
//
import Foundation
import Combine

@MainActor
final class PreferenceProfileManager: ObservableObject {
    @Published private(set) var profile: UserPreferenceProfile

    private let store: PersistenceStore

    init(store: PersistenceStore) {
        self.store = store
        self.profile = store.loadPreferenceProfile()
    }

    var promptSummary: String? {
        profile.promptSummary
    }

    var isEnabled: Bool {
        profile.isEnabled
    }

    var topTags: [String] {
        profile.topTags
    }

    var topGuidancePhrases: [String] {
        profile.topGuidancePhrases
    }

    var hasSignals: Bool {
        profile.hasSignals
    }

    func recordSavedRecipe(_ recipe: Recipe) {
        apply(tags: inferredTags(for: recipe), weight: 3)
    }

    func recordOpenedRecipe(_ recipe: Recipe) {
        apply(tags: inferredTags(for: recipe), weight: 1)
    }

    func recordGuidance(_ guidance: String) {
        guard profile.isEnabled else { return }

        let trimmed = guidance.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        for tag in inferredTags(fromGuidance: trimmed) {
            profile.tagWeights[tag, default: 0] += 2
        }

        let key = normalizedGuidanceSnippet(from: trimmed)
        if !key.isEmpty {
            profile.guidanceWeights[key, default: 0] += 1
        }

        persist()
    }

    func setPersonalizationEnabled(_ isEnabled: Bool) {
        guard profile.isEnabled != isEnabled else { return }
        profile.isEnabled = isEnabled
        persist()
    }

    func resetProfile() {
        profile = UserPreferenceProfile(isEnabled: profile.isEnabled)
        persist()
    }

    private func apply(tags: [String], weight: Int) {
        guard profile.isEnabled else { return }
        guard !tags.isEmpty else { return }
        for tag in tags {
            profile.tagWeights[tag, default: 0] += weight
        }
        persist()
    }

    private func persist() {
        store.savePreferenceProfile(profile)
    }

    private func inferredTags(for recipe: Recipe) -> [String] {
        let haystack = ([recipe.title] + recipe.ingredients + (recipe.ingredientItems?.map(\.name) ?? []))
            .joined(separator: " ")
            .lowercased()

        var tags: Set<String> = []

        if containsAny(haystack, terms: ["chili", "jalapeno", "hot sauce", "buffalo", "sriracha", "spicy"]) {
            tags.insert("spicy")
        }
        if containsAny(haystack, terms: ["salad", "lemon", "cucumber", "yogurt", "herb", "mint"]) {
            tags.insert("fresh")
        }
        if containsAny(haystack, terms: ["comfort", "pasta", "mac", "bake", "casserole", "pot pie"]) {
            tags.insert("comfort food")
        }
        if containsAny(haystack, terms: ["cheese", "parmesan", "cheddar", "mozzarella", "quesadilla", "grilled cheese"]) {
            tags.insert("cheesy")
        }
        if containsAny(haystack, terms: ["creamy", "cream", "alfredo", "mayo", "aioli", "yogurt sauce"]) {
            tags.insert("creamy")
        }
        if containsAny(haystack, terms: ["crispy", "crunch", "roasted", "toasted", "fried", "seared"]) {
            tags.insert("crispy")
        }
        if containsAny(haystack, terms: ["garlic", "garlicky", "aioli", "garlic butter"]) {
            tags.insert("garlicky")
        }
        if containsAny(haystack, terms: ["smoked", "smoky", "chipotle", "charred"]) {
            tags.insert("smoky")
        }
        if containsAny(haystack, terms: ["herb", "basil", "cilantro", "parsley", "dill", "thyme", "oregano"]) {
            tags.insert("herby")
        }
        if containsAny(haystack, terms: ["sauce", "glaze", "dressing", "tahini", "marinade", "gravy"]) {
            tags.insert("saucy")
        }
        if containsAny(haystack, terms: ["savory", "umami", "mushroom", "soy sauce", "miso", "parmesan"]) {
            tags.insert("savory")
        }
        if containsAny(haystack, terms: ["lemon", "lime", "citrus", "vinegar", "pickled"]) {
            tags.insert("bright")
        }
        if containsAny(haystack, terms: ["hearty", "stew", "beans", "potato", "rice bowl", "lentil"]) {
            tags.insert("hearty")
        }
        if containsAny(haystack, terms: ["light", "salad", "broth", "lettuce", "cucumber"]) {
            tags.insert("light")
        }

        return Array(tags)
    }

    private func inferredTags(fromGuidance guidance: String) -> [String] {
        let lowered = guidance.lowercased()
        var tags: [String] = []

        let mappings: [(String, [String])] = [
            ("comfort food", ["comfort", "cozy"]),
            ("spicy", ["spicy", "hot"]),
            ("fresh", ["fresh", "light"]),
            ("cheesy", ["cheesy", "cheese"]),
            ("creamy", ["creamy"]),
            ("crispy", ["crispy", "crunchy"]),
            ("garlicky", ["garlicky", "garlic"]),
            ("smoky", ["smoky", "smoked"]),
            ("herby", ["herby", "herbaceous", "herb"]),
            ("saucy", ["saucy", "saucey", "sauce"]),
            ("savory", ["savory", "umami"]),
            ("bright", ["bright", "citrusy", "zesty"]),
            ("hearty", ["hearty"]),
            ("light", ["light"])
        ]

        for (tag, keywords) in mappings where keywords.contains(where: lowered.contains) {
            tags.append(tag)
        }

        return tags
    }

    private func containsAny(_ text: String, terms: [String]) -> Bool {
        terms.contains(where: text.contains)
    }

    private func normalizedGuidanceSnippet(from guidance: String) -> String {
        guidance
            .lowercased()
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .prefix(50)
            .description
    }
}
