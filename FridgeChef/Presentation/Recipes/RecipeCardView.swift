//
//  RecipeCardView.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//
import SwiftUI

struct RecipeCardView: View {
    let recipe: Recipe

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack(alignment: .bottomLeading) {
                RoundedRectangle(cornerRadius: 18)
                    .fill(
                        LinearGradient(
                            colors: [AppStyle.mutedCard, AppStyle.card],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(height: 126)
                    .overlay(
                        Image(systemName: iconName(for: recipe.title))
                            .font(.system(size: 42, weight: .semibold))
                            .foregroundStyle(AppStyle.secondaryAccent.opacity(0.6))
                    )

                VStack(alignment: .leading, spacing: 6) {
                    Text(recipe.title)
                        .font(.headline)
                        .foregroundStyle(AppStyle.accent)
                        .lineLimit(2)

                    if hasMetaChips {
                        HStack(spacing: 8) {
                            if let timeText {
                                infoChip(timeText)
                            }
                            if let servingsText {
                                infoChip(servingsText)
                            }
                            if recipe.macrosPerServing != nil {
                                EstimateBadge()
                            }
                        }
                    }

                    if let macros = recipe.macrosPerServing {
                        MacroChips(macros: macros)
                    }
                }
                .padding(12)
            }

            if !recipe.missingIngredients.isEmpty {
                Text(missingIngredientsSummary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .appCard()
    }

    private var timeText: String? {
        guard let timeMinutes = recipe.timeMinutes, timeMinutes > 0 else { return nil }
        return "\(timeMinutes) min"
    }

    private var servingsText: String? {
        guard let servings = recipe.servings, servings > 0 else { return nil }
        return servings == 1 ? "1 serving" : "\(servings) servings"
    }

    private var hasMetaChips: Bool {
        timeText != nil || servingsText != nil || recipe.macrosPerServing != nil
    }

    private var missingIngredientsSummary: String {
        let preview = recipe.missingIngredients.prefix(3).joined(separator: ", ")
        if recipe.missingIngredients.count > 3 {
            return "Needs: \(preview), +\(recipe.missingIngredients.count - 3) more"
        }
        return "Needs: \(preview)"
    }

    private func infoChip(_ text: String) -> some View {
        Text(text)
            .font(.caption.weight(.medium))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(AppStyle.pillBackground)
            .clipShape(Capsule())
    }

    private func iconName(for title: String) -> String {
        let t = title.lowercased()
        if t.contains("salad") { return "leaf" }
        if t.contains("omelette") || t.contains("egg") { return "fork.knife.circle" }
        if t.contains("bowl") { return "takeoutbag.and.cup.and.straw" }
        if t.contains("soup") { return "cup.and.saucer" }
        return "fork.knife"
    }
}

// MARK: - UI components

private struct EstimateBadge: View {
    var body: some View {
        Text("Estimate")
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(AppStyle.pillBackground)
            .clipShape(Capsule())
            .foregroundStyle(.secondary)
    }
}

private struct MacroChips: View {
    let macros: NutritionMacros

    var body: some View {
        HStack(spacing: 8) {
            chip(text: caloriesText)
            chip(text: proteinText)
            chip(text: carbsText)
        }
    }

    private func chip(text: String) -> some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(AppStyle.pillBackground)
            .clipShape(Capsule())
    }

    private var caloriesText: String {
        guard let calories = macros.calories else { return "Estimate" }
        return "\(calories) cal"
    }

    private var proteinText: String {
        guard let protein = macros.proteinG else { return "Protein n/a" }
        return "P \(Int(protein))g"
    }

    private var carbsText: String {
        guard let carbs = macros.carbsG else { return "Carbs n/a" }
        return "C \(Int(carbs))g"
    }
}
