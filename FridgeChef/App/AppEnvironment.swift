//
//  AppEnvironment.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//
import Foundation
import Combine

final class AppEnvironment: ObservableObject {
    private var cancellables: Set<AnyCancellable> = []

    // Repositories
    let visionRepository: VisionRepository
    let recipeRepository: RecipeRepository
    let nutritionRepository: NutritionRepository

    // Persistence (if you still have it in env)
    let store: PersistenceStore
    let accessManager: AccessManager
    let favoritesManager: FavoritesManager
    let preferenceProfileManager: PreferenceProfileManager

    // Use cases
    let extractIngredients: ExtractIngredientsUseCase
    let getRecipes: GetRecipesUseCase
    let getRecipeDetail: GetRecipeDetailUseCase
    let searchIngredients: SearchIngredientsUseCase

    init(
        visionRepository: VisionRepository? = nil,
        recipeRepository: RecipeRepository? = nil,
        nutritionRepository: NutritionRepository = NutritionRepositoryOFF(),
        store: PersistenceStore = PersistenceStore()
    ) {
        self.store = store
        self.accessManager = AccessManager(store: store)
        self.favoritesManager = FavoritesManager(store: store)
        self.preferenceProfileManager = PreferenceProfileManager(store: store)
        self.nutritionRepository = nutritionRepository

        // 1) Start with injected repos (if provided) or defaults
        var finalVisionRepo: VisionRepository = visionRepository ?? VisionRepositoryFake()
        var finalRecipeRepo: RecipeRepository = recipeRepository ?? RecipeRepositoryFake()

        // 2) Auto-wire OpenAI repositories when a key exists.
        let openAIKey = Self.configuredOpenAIKey()

        let openAIRepository: RecipeRepository? = {
            guard !openAIKey.isEmpty else { return nil }
            let client = OpenAIClient(config: .init(apiKey: openAIKey))
            if visionRepository == nil {
                finalVisionRepo = VisionRepositoryOpenAI(client: client)
            }
            return RecipeRepositoryOpenAI(client: client)
        }()

        if recipeRepository == nil {
            if let openAIRepository {
                finalRecipeRepo = openAIRepository
            }
        }

        // 3) Assign ONCE (fixes your error)
        self.visionRepository = finalVisionRepo
        self.recipeRepository = finalRecipeRepo

        // 4) Use cases
        self.extractIngredients = ExtractIngredientsUseCase(visionRepository: finalVisionRepo)
        self.getRecipes = GetRecipesUseCase(recipeRepository: finalRecipeRepo)
        self.getRecipeDetail = GetRecipeDetailUseCase(recipeRepository: finalRecipeRepo)
        self.searchIngredients = SearchIngredientsUseCase(repository: nutritionRepository)

        bindChildObjects()
    }

    private func bindChildObjects() {
        accessManager.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        favoritesManager.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        preferenceProfileManager.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
    }

    private static func configuredOpenAIKey() -> String {
        let rawValue = (Bundle.main.object(forInfoDictionaryKey: "OPENAI_API_KEY") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        guard !rawValue.isEmpty else { return "" }
        guard !(rawValue.hasPrefix("$(") && rawValue.hasSuffix(")")) else { return "" }
        guard rawValue != "sk-your-openai-key" else { return "" }

        return rawValue
    }
}
