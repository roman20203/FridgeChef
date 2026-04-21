//
//  RecipeDetailView.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//
import SwiftUI

struct RecipeDetailView: View {
    @EnvironmentObject private var env: AppEnvironment
    @StateObject private var vm: RecipeDetailViewModel
    @State private var showPremiumSheet = false
    @State private var showMacroAccuracySheet = false
    @State private var premiumEntryPoint: AccessManager.PremiumFeatureContext = .general
    let recipeID: String

    init(viewModel: RecipeDetailViewModel, recipeID: String) {
        _vm = StateObject(wrappedValue: viewModel)
        self.recipeID = recipeID
    }

    var body: some View {
        Group {
            switch vm.state {
            case .idle, .loading:
                VStack {
                    AppStateCard(
                        title: "Loading Recipe",
                        systemImage: "fork.knife.circle",
                        description: "Pulling in the full recipe details."
                    ) {
                        ProgressView()
                            .padding(.top, 4)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding()
                .task { await vm.load(id: recipeID) }

            case .error(let msg):
                VStack {
                    AppStateCard(
                        title: "Recipe Unavailable",
                        systemImage: "exclamationmark.triangle",
                        description: msg
                    ) {
                        Button("Try again") {
                            Task { await vm.load(id: recipeID) }
                        }
                        .appPrimaryButton()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding()

            case .loaded(let recipe):
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        titleCard(recipe: recipe)

                        if let m = recipe.macrosPerServing {
                            macrosCard(macros: m)
                        }

                        macroAccuracyCard

                        if let assumptions = recipe.macroAssumptions, !assumptions.isEmpty {
                            sectionCard(title: "Macro assumptions") {
                                ForEach(assumptions, id: \.self) { assumption in
                                    Text("• \(assumption)")
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                        }

                        sectionCard(title: "Ingredients") {
                            if let items = recipe.ingredientItems, !items.isEmpty {
                                ForEach(items, id: \.self) { item in
                                    Text(item.displayLine)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            } else {
                                ForEach(recipe.ingredients, id: \.self) { ingredient in
                                    Text(ingredient)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                        }

                        sectionCard(title: "Steps") {
                            ForEach(Array(recipe.steps.enumerated()), id: \.offset) { i, step in
                                HStack(alignment: .top, spacing: 10) {
                                    Text("\(i + 1)")
                                        .font(.caption.weight(.bold))
                                        .frame(width: 24, height: 24)
                                        .background(AppStyle.mutedCard)
                                        .clipShape(Circle())
                                    Text(step)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                        }

                        if !recipe.missingIngredients.isEmpty {
                            sectionCard(title: "Missing ingredients") {
                                ForEach(recipe.missingIngredients, id: \.self) { ingredient in
                                    HStack {
                                        Image(systemName: "cart.badge.plus")
                                            .foregroundStyle(.secondary)
                                        Text(ingredient)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                        }
                    }
                    .padding()
                }
            }
        }
        .background(AppStyle.background.ignoresSafeArea())
        .navigationTitle("Recipe")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbarBackground(AppStyle.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if case .loaded(let recipe) = vm.state {
                    Button {
                        if env.accessManager.canUseFavorites {
                            let isFavorite = env.favoritesManager.toggle(recipe)
                            if isFavorite, env.accessManager.isPremium {
                                env.preferenceProfileManager.recordSavedRecipe(recipe)
                            }
                        } else {
                            premiumEntryPoint = .favorites
                            showPremiumSheet = true
                        }
                    } label: {
                        Image(systemName: favoriteIcon(for: recipe))
                    }
                }
            }
        }
        .sheet(isPresented: $showPremiumSheet) {
            PremiumSheetView(entryPoint: premiumEntryPoint)
                .environmentObject(env)
        }
        .sheet(isPresented: $showMacroAccuracySheet) {
            MacroAccuracySheet(viewModel: vm) {
                showMacroAccuracySheet = false
            }
        }
        .onChange(of: vm.state) { _, newValue in
            guard env.accessManager.isPremium else { return }
            if case .loaded(let recipe) = newValue {
                env.preferenceProfileManager.recordOpenedRecipe(recipe)
            }
        }
    }

    private func fmt(_ v: Double?) -> String {
        guard let v else { return "—" }
        return String(format: "%.0f", v)
    }

    private func titleCard(recipe: Recipe) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(recipe.title)
                .font(.largeTitle.bold())
                .foregroundStyle(AppStyle.accent)
            HStack(spacing: 8) {
                if let timeMinutes = recipe.timeMinutes, timeMinutes > 0 {
                    AppPill(text: "\(timeMinutes) min")
                }
                if let servings = recipe.servings {
                    AppPill(text: "\(servings) servings")
                }
                if !recipe.missingIngredients.isEmpty {
                    AppPill(text: "\(recipe.missingIngredients.count) missing")
                }
            }
        }
        .appCard()
    }

    private func macrosCard(macros: NutritionMacros) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Text("Macros per serving")
                    .font(.headline)
                EstimateBadge()
            }

            HStack(spacing: 10) {
                macroMetric(title: "Calories", value: macros.calories.map(String.init) ?? "—")
                macroMetric(title: "Protein", value: "\(fmt(macros.proteinG))g")
                macroMetric(title: "Carbs", value: "\(fmt(macros.carbsG))g")
                macroMetric(title: "Fat", value: "\(fmt(macros.fatG))g")
            }
            Text("These macros are estimates based on ingredient assumptions.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .appCard()
    }

    private var macroAccuracyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Improve Macro Accuracy")
                .font(.headline)
                .foregroundStyle(AppStyle.accent)
            Text("Recalculates estimated macros from the recipe's ingredient amounts and servings. Best for adjusting high-impact items like oils, cheese, meat, rice, or pasta.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            if env.accessManager.canUseMacroAccuracy {
                if vm.macroAccuracyDrafts.isEmpty {
                    Text("This recipe does not currently include editable high-impact ingredients.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .appMutedCard()
                } else {
                    Button("Refine Macros") {
                        vm.prepareMacroAccuracyDrafts()
                        showMacroAccuracySheet = true
                    }
                    .appSecondaryButton()
                }
            } else {
                Button("Premium Only") {
                    premiumEntryPoint = .macroAccuracy
                    showPremiumSheet = true
                }
                .appSecondaryButton()
            }
        }
        .appCard()
    }

    private func sectionCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
                .foregroundStyle(AppStyle.accent)
            content()
        }
        .appCard()
    }

    private func macroMetric(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline.weight(.semibold))
                .foregroundStyle(AppStyle.accent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(AppStyle.mutedCard)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func favoriteIcon(for recipe: Recipe) -> String {
        guard env.accessManager.canUseFavorites else { return "lock" }
        return env.favoritesManager.isFavorite(recipe) ? "heart.fill" : "heart"
    }
}

private struct EstimateBadge: View {
    var body: some View {
        Text("Estimate")
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color(.systemFill))
            .clipShape(Capsule())
            .foregroundStyle(.secondary)
    }
}

private struct MacroAccuracySheet: View {
    @ObservedObject var viewModel: RecipeDetailViewModel
    let onDone: () -> Void

    var body: some View {
        NavigationStack {
            List {
                if viewModel.macroAccuracyDrafts.isEmpty {
                    ContentUnavailableView(
                        "No High-Impact Ingredients",
                        systemImage: "slider.horizontal.3",
                        description: Text("This recipe does not have editable macro-driver ingredients yet.")
                    )
                } else {
                    Section {
                        Text("Adjust oils, proteins, dairy, grains, and similar high-impact ingredients.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    ForEach($viewModel.macroAccuracyDrafts) { $draft in
                        Section(draft.originalItem.name) {
                            TextField("Amount", text: $draft.quantityText)
                                .keyboardType(.decimalPad)
                            Picker("Unit", selection: $draft.unit) {
                                ForEach(draft.supportedUnits, id: \.self) { unit in
                                    Text(unitLabel(for: unit)).tag(unit)
                                }
                            }
                            .pickerStyle(.segmented)
                        }
                    }
                }
            }
            .navigationTitle("Refine Macros")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        onDone()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") {
                        viewModel.applyMacroAccuracyEdits()
                        onDone()
                    }
                    .disabled(viewModel.macroAccuracyDrafts.isEmpty)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func unitLabel(for unit: String) -> String {
        switch unit {
        case "g":
            return "g"
        case "ml":
            return "ml"
        case "piece":
            return "piece"
        case "tbsp":
            return "tbsp"
        case "tsp":
            return "tsp"
        case "cup":
            return "cup"
        default:
            return unit
        }
    }
}
