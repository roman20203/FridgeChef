//
//  PantryView.swift
//  FridgeChef
//
//  Created by Codex on 2026-03-13.
//
import SwiftUI

struct PantryView: View {
    private enum Field: Hashable {
        case recipeGuidance
    }

    @EnvironmentObject private var env: AppEnvironment
    @StateObject private var vm: IngredientsViewModel
    @State private var pantrySearch = ""
    @State private var recipeGuidance: String = ""
    @State private var missingIngredientPolicy: MissingIngredientPolicy = .useMostlyWhatIHave
    @State private var pantryUpdatedAt: Date?
    @State private var showRecipes = false
    @State private var showClearPantryConfirmation = false
    @FocusState private var focusedField: Field?

    init(initialIngredients: [Ingredient], updatedAt: Date?, searchIngredients: SearchIngredientsUseCase) {
        _vm = StateObject(wrappedValue: IngredientsViewModel(
            ingredients: initialIngredients,
            searchIngredients: searchIngredients
        ))
        _pantryUpdatedAt = State(initialValue: updatedAt)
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
        .navigationTitle("Pantry")
        .onAppear {
            syncPantryFromStore()
        }
        .onChange(of: vm.ingredients) { _, _ in
            persistPantry()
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
                pantrySearchCard
                ingredientListCard
                addIngredientCard
                recipeGenerationCard
                clearPantryCard
            }
            .padding()
        }
    }

    private var ingredientListCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Pantry Items")
                .font(.headline)
                .foregroundStyle(AppStyle.accent)

            if filteredIngredients.isEmpty {
                Text("No pantry items match your search.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            ForEach(filteredIngredients) { ingredient in
                HStack(spacing: 12) {
                    Text(ingredient.name)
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

                if ingredient.id != filteredIngredients.last?.id {
                    Divider()
                }
            }
        }
        .appCard()
    }

    private var pantrySearchCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Find in Pantry")
                .font(.headline)
                .foregroundStyle(AppStyle.accent)

            HStack(spacing: 8) {
                Text("\(vm.ingredients.count) saved")
                if let pantryUpdatedAt {
                    Text("•")
                    Text("Updated \(relativePantryUpdateLabel(from: pantryUpdatedAt))")
                }
            }
            .font(.footnote)
            .foregroundStyle(.secondary)

            TextField("Search saved ingredients", text: $pantrySearch)
                .textInputAutocapitalization(.words)
                .padding(14)
                .background(AppStyle.mutedCard)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .appCard()
    }

    private var addIngredientCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Add to Pantry")
                .font(.headline)
                .foregroundStyle(AppStyle.accent)
            addIngredientSection
        }
        .appCard()
    }

    private var recipeGenerationCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Generate from Pantry")
                .font(.headline)
                .foregroundStyle(AppStyle.accent)
            Text("Use what is already saved here.")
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
                ? "Use pantry-first ideas that stay close to what you already saved."
                : "Allow a few practical extras if they lead to a stronger meal idea.")
                .font(.footnote)
                .foregroundStyle(.secondary)

            Button("Generate Recipes") {
                showRecipes = true
            }
            .appPrimaryButton()
        }
        .appCard()
    }

    private var clearPantryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Pantry Management")
                .font(.headline)
                .foregroundStyle(AppStyle.accent)

            Button("Clear Pantry") {
                showClearPantryConfirmation = true
            }
            .appSecondaryButton()
        }
        .appCard()
        .alert("Clear Pantry?", isPresented: $showClearPantryConfirmation) {
            Button("Cancel", role: .cancel) { }
            Button("Clear", role: .destructive) {
                env.store.clearIngredients()
                vm.ingredients = []
                pantryUpdatedAt = nil
            }
        } message: {
            Text("This will remove all saved pantry items from this device.")
        }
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

            if let duplicatePantryMessage {
                Text(duplicatePantryMessage)
                    .foregroundStyle(.secondary)
                    .font(.footnote)
            }

            Button {
                vm.add(name: vm.query)
            } label: {
                let trimmed = vm.query.trimmingCharacters(in: .whitespacesAndNewlines)
                Text("Add \"\(trimmed)\"")
            }
            .appSecondaryButton()
            .disabled(vm.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isDuplicateQuery)
        }
    }

    private var emptyState: some View {
        VStack {
            AppStateCard(
                title: "Pantry Is Empty",
                systemImage: "square.stack.3d.up.slash",
                description: "Save ingredients from a scan, or add pantry items here."
            ) {
                addIngredientCard
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    private func persistPantry() {
        env.store.saveIngredients(vm.ingredients)
        pantryUpdatedAt = env.store.loadIngredientsUpdatedAt()
    }

    private func syncPantryFromStore() {
        vm.ingredients = env.store.loadIngredients()
        pantryUpdatedAt = env.store.loadIngredientsUpdatedAt()
    }

    private func relativePantryUpdateLabel(from date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: Date())
    }

    private var filteredIngredients: [Ingredient] {
        let trimmed = pantrySearch.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return vm.ingredients }
        let normalized = IngredientNormalizer.normalize(trimmed).lowercased()
        return vm.ingredients.filter { $0.name.lowercased().contains(normalized) }
    }

    private var isDuplicateQuery: Bool {
        let trimmed = vm.query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        let normalized = IngredientNormalizer.normalize(trimmed).lowercased()
        return vm.ingredients.contains { $0.name.lowercased() == normalized }
    }

    private var duplicatePantryMessage: String? {
        guard isDuplicateQuery else { return nil }
        return "\"\(IngredientNormalizer.normalize(vm.query))\" is already in your pantry."
    }
}
