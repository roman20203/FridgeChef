//
//  IngredientsReviewView.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//
import SwiftUI

struct IngredientsReviewView: View {
    private enum Field: Hashable {
        case recipeGuidance
    }

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var env: AppEnvironment
    @StateObject private var vm: IngredientsViewModel
    @State private var recipeGuidance: String = ""
    @State private var missingIngredientPolicy: MissingIngredientPolicy = .useMostlyWhatIHave
    @State private var saveMessage: String?
    @State private var showPremiumSheet = false
    @State private var showRecipes = false
    @State private var premiumEntryPoint: AccessManager.PremiumFeatureContext = .general
    @FocusState private var focusedField: Field?

    init(initialIngredients: [Ingredient], searchIngredients: SearchIngredientsUseCase) {
        _vm = StateObject(wrappedValue: IngredientsViewModel(
            ingredients: initialIngredients,
            searchIngredients: searchIngredients
        ))
    }

    var body: some View {
        Group {
            if vm.ingredients.isEmpty {
                emptyState
            } else {
                mainList
            }
        }
        .background(AppStyle.background.ignoresSafeArea())
        .navigationTitle("Ingredients")
        .toolbar(.hidden, for: .tabBar)
        .sheet(isPresented: $showPremiumSheet) {
            PremiumSheetView(entryPoint: premiumEntryPoint)
                .environmentObject(env)
        }
        .navigationDestination(isPresented: $showRecipes) {
            RecipesView(
                viewModel: RecipesViewModel(
                    getRecipes: env.getRecipes,
                    initialGuidance: recipeGuidance,
                    missingIngredientPolicy: missingIngredientPolicy,
                    preferenceSummaryProvider: {
                        env.accessManager.isPremium ? env.preferenceProfileManager.promptSummary : nil
                    },
                    loadRecentTitles: env.store.loadRecentRecipeTitles(for:),
                    recordGeneratedTitles: env.store.recordGeneratedRecipeTitles(_:for:)
                ),
                ingredients: vm.ingredients
            )
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    focusedField = nil
                }
            }
        }
    }

    private var mainList: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Ingredients")
                        .font(.largeTitle.bold())
                        .foregroundStyle(AppStyle.accent)
                    Text("\(vm.ingredients.count) found")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .appCard()

                ingredientListCard
                addIngredientCard
                recipeGenerationCard
                pantrySaveCard
            }
            .padding()
        }
    }

    private var ingredientListCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Your Ingredients")
                .font(.headline)
                .foregroundStyle(AppStyle.accent)

            if vm.ingredients.contains(where: \.needsReview) {
                Text("Review anything marked below. Those detections came in with lower confidence.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .appMutedCard()
            }

            ForEach(vm.ingredients) { ingredient in
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(ingredient.name)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        if ingredient.needsReview {
                            Text("Review detection")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppStyle.secondaryAccent)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(AppStyle.pillBackground)
                                .clipShape(Capsule())
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Button {
                        if let index = vm.ingredients.firstIndex(where: { $0.id == ingredient.id }) {
                            vm.delete(at: IndexSet(integer: index))
                        }
                    } label: {
                        Image(systemName: "minus.circle.fill")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }

                if ingredient.id != vm.ingredients.last?.id {
                    Divider()
                }
            }
        }
        .appCard()
    }

    private var addIngredientCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Add Ingredient")
                .font(.headline)
                .foregroundStyle(AppStyle.accent)
            addIngredientSection
        }
        .appCard()
    }

    private var pantrySaveCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Save to Pantry")
                .font(.headline)
                .foregroundStyle(AppStyle.accent)

            if env.accessManager.canPersistIngredients {
                Text("Save this scan to your pantry, or merge it into what is already there.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Button("Replace Pantry") {
                    env.store.saveIngredients(vm.ingredients)
                    saveMessage = "Pantry replaced."
                }
                .appPrimaryButton()

                Button("Add to Pantry") {
                    _ = env.store.appendIngredientsDeduplicated(vm.ingredients)
                    saveMessage = "Only new ingredients were added to pantry."
                }
                .appSecondaryButton()

                if let saveMessage {
                    Text(saveMessage)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } else {
                Text("Pantry is a Premium feature.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Button("See Premium") {
                    premiumEntryPoint = .savedIngredients
                    showPremiumSheet = true
                }
                .appSecondaryButton()
            }
        }
        .appCard()
    }

    private var recipeGenerationCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recipe Generation")
                .font(.headline)
                .foregroundStyle(AppStyle.accent)
            Text("Add a prompt or leave it blank.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            TextField("Quick high-protein dinner", text: $recipeGuidance, axis: .vertical)
                .textInputAutocapitalization(.sentences)
                .padding(14)
                .background(AppStyle.mutedCard)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .focused($focusedField, equals: .recipeGuidance)
                .onSubmit {
                    showRecipes = true
                }

            Picker("Missing ingredient tolerance", selection: $missingIngredientPolicy) {
                ForEach(MissingIngredientPolicy.allCases) { policy in
                    Text(policy.title).tag(policy)
                }
            }
            .pickerStyle(.segmented)

            Text(missingIngredientPolicy == .useMostlyWhatIHave
                ? "Best when you want dinner ideas that stay close to what is already in the fridge."
                : "Best when you are open to picking up a few extra ingredients to get stronger recipe ideas.")
                .font(.footnote)
                .foregroundStyle(.secondary)

            Button("Generate Recipes") {
                showRecipes = true
            }
            .appPrimaryButton()
        }
        .appCard()
    }

    private var addIngredientSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                TextField("Type an ingredient", text: $vm.query)
                    .textInputAutocapitalization(.words)
                    .padding(14)
                    .background(AppStyle.mutedCard)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .onChange(of: vm.query) { _, newValue in
                        vm.onQueryChanged(newValue)
                    }

                if !vm.query.isEmpty {
                    Button {
                        vm.clearSearch()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }

            if vm.isSearching {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Searching…")
                        .foregroundStyle(.secondary)
                        .font(.footnote)
                }
            } else if let err = vm.searchError {
                Text(err)
                    .foregroundStyle(.red)
                    .font(.footnote)
            }

            if !vm.suggestions.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Suggestions")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    ForEach(vm.suggestions, id: \.self) { suggestion in
                        Button {
                            vm.add(name: suggestion)
                        } label: {
                            HStack {
                                Text(suggestion)
                                Spacer()
                                Image(systemName: "plus.circle")
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)

                        Divider()
                    }
                }
                .padding(.top, 4)
            }

            Button {
                vm.add(name: vm.query)
            } label: {
                let trimmed = vm.query.trimmingCharacters(in: .whitespacesAndNewlines)
                Text("Add \"\(trimmed)\"")
            }
            .appSecondaryButton()
            .disabled(vm.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    private var emptyState: some View {
        VStack {
            AppStateCard(
                title: "No Ingredients Left",
                systemImage: "cart",
                description: "Scan again or add a few ingredients manually."
            ) {
                Button {
                    dismiss()
                } label: {
                    Label("Back to Scanner", systemImage: "camera")
                        .frame(maxWidth: .infinity)
                }
                .appPrimaryButton()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }
}
