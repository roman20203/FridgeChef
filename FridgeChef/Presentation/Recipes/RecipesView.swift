//
//  RecipesView.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//
import SwiftUI

struct RecipesView: View {
    @EnvironmentObject private var env: AppEnvironment
    @StateObject private var vm: RecipesViewModel
    @State private var showPremiumSheet = false
    @State private var premiumEntryPoint: AccessManager.PremiumFeatureContext = .general
    @State private var loadingStageIndex = 0

    let ingredients: [Ingredient]

    private let loadingMessages = [
        "Understanding what you have and what you asked for.",
        "Building recipe directions that fit your prompt.",
        "Filtering toward the strongest ideas to show first."
    ]

    init(viewModel: RecipesViewModel, ingredients: [Ingredient]) {
        _vm = StateObject(wrappedValue: viewModel)
        self.ingredients = ingredients
    }

    var body: some View {
        Group {
            switch vm.state {
            case .idle, .loading:
                loadingState

            case .error(let msg):
                errorState(message: msg)

            case .loaded:
                loadedState
            }
        }
        .background(AppStyle.background.ignoresSafeArea())
        .navigationTitle("Recipes")
        .toolbar(.hidden, for: .tabBar)
        .toolbarBackground(AppStyle.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if env.accessManager.canRegenerateRecipes {
                    Button("Regenerate") {
                        if env.accessManager.isPremium {
                            env.preferenceProfileManager.recordGuidance(vm.generationGuidance)
                        }
                        vm.regenerate(from: ingredients)
                    }
                } else {
                    Button("Upgrade") {
                        premiumEntryPoint = .regenerations
                        showPremiumSheet = true
                    }
                }
            }
        }
        .task {
            if vm.state == .idle {
                if env.accessManager.isPremium {
                    env.preferenceProfileManager.recordGuidance(vm.generationGuidance)
                }
                await vm.loadRecipes(from: ingredients)
            }
        }
        .task(id: vm.state) {
            guard case .loading = vm.state else { return }
            loadingStageIndex = 0
            while case .loading = vm.state {
                try? await Task.sleep(for: .milliseconds(1800))
                guard case .loading = vm.state else { break }
                loadingStageIndex = (loadingStageIndex + 1) % loadingMessages.count
            }
        }
        .sheet(isPresented: $showPremiumSheet) {
            PremiumSheetView(entryPoint: premiumEntryPoint)
                .environmentObject(env)
        }
    }

    private var loadingState: some View {
        VStack {
            AppStateCard(
                title: "Generating Recipes",
                systemImage: "fork.knife.circle",
                description: loadingMessages[loadingStageIndex]
            ) {
                ProgressView()
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    private func errorState(message: String) -> some View {
        VStack(spacing: 16) {
            if !vm.generationGuidance.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                guidanceBanner
            }

            AppStateCard(
                title: "Couldn’t Generate Recipes",
                systemImage: "exclamationmark.triangle",
                description: message
            ) {
                Button("Try again") {
                    if env.accessManager.isPremium {
                        env.preferenceProfileManager.recordGuidance(vm.generationGuidance)
                    }
                    vm.regenerate(from: ingredients)
                }
                .appPrimaryButton()

                if !env.accessManager.canRegenerateRecipes {
                    Button("Unlock Unlimited Regenerations") {
                        premiumEntryPoint = .regenerations
                        showPremiumSheet = true
                    }
                    .appSecondaryButton()
                }
            }
        }
        .padding()
    }

    private var loadedState: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                headerSummary

                if !vm.generationGuidance.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    guidanceBanner
                }

                recipeFitBanner

                if !env.accessManager.canRegenerateRecipes {
                    upgradeBanner
                }

                if vm.allRecipes.isEmpty {
                    emptyState
                } else {
                    LazyVStack(spacing: 14) {
                        ForEach(vm.allRecipes) { recipe in
                            NavigationLink {
                                RecipeDetailView(
                                    viewModel: RecipeDetailViewModel(getRecipeDetail: env.getRecipeDetail, initialRecipe: recipe),
                                    recipeID: recipe.id
                                )
                            } label: {
                                RecipeCardView(recipe: recipe)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding()
        }
    }

    private var headerSummary: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Recipes")
                .font(.largeTitle.bold())
                .foregroundStyle(AppStyle.accent)
            if vm.allRecipes.count > 0 {
                Text("\(vm.allRecipes.count) results")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .appCard()
    }

    private var guidanceBanner: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("GUIDANCE")
                .font(.caption.weight(.semibold))
                .tracking(1)
                .foregroundStyle(AppStyle.secondaryAccent)
            Text(vm.generationGuidance)
                .font(.body.weight(.medium))
                .foregroundStyle(AppStyle.accent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    private var recipeFitBanner: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("RECIPE FIT")
                .font(.caption.weight(.semibold))
                .tracking(1)
                .foregroundStyle(AppStyle.secondaryAccent)
            Text(vm.missingIngredientPolicy.title)
                .font(.body.weight(.medium))
                .foregroundStyle(AppStyle.accent)
            Text(vm.missingIngredientPolicy == .useMostlyWhatIHave
                ? "These results are trying to stay close to the ingredients you already have."
                : "These results can introduce a few practical missing items if that improves the meal.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    private var upgradeBanner: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Free plan")
                .font(.headline)
            Text("Unlimited regenerations with Premium.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Button("See Premium") {
                premiumEntryPoint = .regenerations
                showPremiumSheet = true
            }
            .appPrimaryButton()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    private var emptyState: some View {
        AppStateCard(
            title: "No Recipes Yet",
            systemImage: "fork.knife",
            description: "Try again with a different prompt or a cleaner ingredient list."
        ) {
            Button("Try again") {
                if env.accessManager.isPremium {
                    env.preferenceProfileManager.recordGuidance(vm.generationGuidance)
                }
                vm.regenerate(from: ingredients)
            }
            .appPrimaryButton()
        }
    }
}
