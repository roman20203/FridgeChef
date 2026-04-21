//
//  FavoritesView.swift
//  FridgeChef
//
//  Created by Codex on 2026-03-10.
//
import SwiftUI

struct FavoritesView: View {
    @EnvironmentObject private var env: AppEnvironment
    @State private var showPremiumSheet = false
    @State private var premiumEntryPoint: AccessManager.PremiumFeatureContext = .favorites
    @State private var searchText = ""

    var body: some View {
        Group {
            if !env.accessManager.isPremium {
                lockedState
            } else if env.favoritesManager.recipes.isEmpty {
                VStack {
                    ContentUnavailableView(
                        "No Favorites Yet",
                        systemImage: "heart",
                        description: Text("Save recipe ideas you want to keep, then come back here anytime.")
                    )
                    .appCard()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding()
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        searchCard

                        if filteredRecipes.isEmpty {
                            ContentUnavailableView(
                                "No Matching Favorites",
                                systemImage: "magnifyingglass",
                                description: Text("Try a different search term.")
                            )
                            .appCard()
                        } else {
                        LazyVStack(spacing: 14) {
                            ForEach(filteredRecipes) { recipe in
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
        }
        .background(AppStyle.background.ignoresSafeArea())
        .navigationTitle("Favorites")
        .toolbarBackground(AppStyle.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .sheet(isPresented: $showPremiumSheet) {
            PremiumSheetView(entryPoint: premiumEntryPoint)
                .environmentObject(env)
        }
    }

    private var filteredRecipes: [Recipe] {
        let trimmedQuery = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedQuery.isEmpty else { return env.favoritesManager.recipes }

        let normalizedQuery = trimmedQuery.lowercased()
        return env.favoritesManager.recipes.filter { recipe in
            recipe.title.lowercased().contains(normalizedQuery) ||
            recipe.ingredients.joined(separator: " ").lowercased().contains(normalizedQuery)
        }
    }

    private var searchCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Find in Favorites")
                .font(.headline)
                .foregroundStyle(AppStyle.accent)

            TextField("Search saved recipes", text: $searchText)
                .textInputAutocapitalization(.never)
                .disableAutocorrection(true)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(AppStyle.pillBackground)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            Text("\(filteredRecipes.count) result\(filteredRecipes.count == 1 ? "" : "s")")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .appCard()
    }

    private var lockedState: some View {
        VStack {
            VStack(spacing: 16) {
                Image(systemName: "lock.heart")
                    .font(.system(size: 42))
                    .foregroundStyle(AppStyle.accent)
                Text("Favorites are Premium")
                    .font(.title3.bold())
                    .foregroundStyle(AppStyle.accent)
                Text("Upgrade to save recipes and food ideas.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("Unlock Favorites") {
                    premiumEntryPoint = .favorites
                    showPremiumSheet = true
                }
                .appPrimaryButton()
            }
            .appCard()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }
}
