//
//  AccessManager.swift
//  FridgeChef
//
//  Created by Codex on 2026-03-10.
//
import Foundation
import Combine
import StoreKit

@MainActor
final class AccessManager: ObservableObject {
    #if DEBUG
    private static let debugPremiumOverrideKey = "fridgechef.debug.force-premium.v1"
    #endif

    enum PremiumFeatureContext: String {
        case general
        case scans
        case savedIngredients
        case favorites
        case regenerations
        case macroAccuracy

        var title: String {
            switch self {
            case .general:
                return "FridgeChef Premium"
            case .scans:
                return "Unlock Unlimited Scans"
            case .savedIngredients:
                return "Unlock Pantry"
            case .favorites:
                return "Unlock Saved Recipes"
            case .regenerations:
                return "Unlock Recipe Regeneration"
            case .macroAccuracy:
                return "Unlock Macro Accuracy"
            }
        }

        var message: String {
            switch self {
            case .general:
                return "Upgrade to unlock the full FridgeChef workflow."
            case .scans:
                return "Premium removes scan limits so the camera can stay part of your daily flow."
            case .savedIngredients:
                return "Premium keeps ingredients on hand so you can generate ideas without rescanning."
            case .favorites:
                return "Premium lets you save recipe ideas and build a reusable personal cookbook."
            case .regenerations:
                return "Premium lets you regenerate recipes until you find the one you actually want to make."
            case .macroAccuracy:
                return "Premium lets you refine recipe quantities for better macro estimates."
            }
        }

        var primaryFeature: String {
            switch self {
            case .general:
                return "Premium"
            case .scans:
                return "Unlimited scans"
            case .savedIngredients:
                return "Pantry"
            case .favorites:
                return "Saved recipes"
            case .regenerations:
                return "Unlimited regenerations"
            case .macroAccuracy:
                return "Macro accuracy mode"
            }
        }
    }

    enum PurchaseState: Equatable {
        case idle
        case loading
        case purchasing
        case restoring
        case failed(String)
    }

    let freeScanLimit: Int = 3

    @Published private(set) var isPremium: Bool
    @Published private(set) var scansUsed: Int
    @Published private(set) var premiumProduct: Product?
    @Published private(set) var purchaseState: PurchaseState = .idle
    @Published private(set) var lastEntitlementRefresh: Date?

    private let store: PersistenceStore
    private let premiumProductID: String
    private var updatesTask: Task<Void, Never>?

    init(store: PersistenceStore) {
        self.store = store
        self.premiumProductID = Bundle.main.object(forInfoDictionaryKey: "PREMIUM_PRODUCT_ID") as? String ?? "fridgechef.premium.monthly"
        self.isPremium = Self.loadStoredPremiumStatus(store: store)
        self.scansUsed = store.loadScansUsed()

        updatesTask = observeTransactions()

        Task {
            await loadProducts()
            await refreshEntitlements()
        }
    }

    deinit {
        updatesTask?.cancel()
    }

    var canScan: Bool {
        isPremium || scansUsed < freeScanLimit
    }

    var canRegenerateRecipes: Bool {
        isPremium
    }

    var canPersistIngredients: Bool {
        isPremium
    }

    var canUseFavorites: Bool {
        isPremium
    }

    var canUseMacroAccuracy: Bool {
        isPremium
    }

    var remainingFreeScans: Int {
        max(0, freeScanLimit - scansUsed)
    }

    var planName: String {
        isPremium ? "Premium" : "Free"
    }

    var scanSummary: String {
        if isPremium {
            return "Unlimited fridge scans, regenerations, pantry access, and personalization."
        }
        if remainingFreeScans == 1 {
            return "1 free scan left. Upgrade for unlimited scans, pantry access, regenerations, and personalization."
        }
        return "\(remainingFreeScans) free scans left. Upgrade for unlimited scans, pantry access, regenerations, and personalization."
    }

    var premiumPriceLabel: String {
        premiumProduct?.displayPrice ?? "Available in App Store"
    }

    var premiumDisplayName: String {
        premiumProduct?.displayName ?? "FridgeChef Premium"
    }

    var premiumDescription: String {
        premiumProduct?.description ?? "Unlimited scans, pantry access, regenerations, macro refinement, and taste personalization."
    }

    var hasLoadedProduct: Bool {
        premiumProduct != nil
    }

    var subscriptionTermLabel: String {
        guard let period = premiumProduct?.subscription?.subscriptionPeriod else {
            return "Monthly subscription"
        }

        let unitLabel: String
        switch period.unit {
        case .day:
            unitLabel = period.value == 1 ? "day" : "days"
        case .week:
            unitLabel = period.value == 1 ? "week" : "weeks"
        case .month:
            unitLabel = period.value == 1 ? "month" : "months"
        case .year:
            unitLabel = period.value == 1 ? "year" : "years"
        @unknown default:
            unitLabel = "period"
        }

        return "\(period.value) \(unitLabel)"
    }

    var subscriptionStatusSummary: String {
        #if DEBUG
        if isDebugPremiumOverrideEnabled {
            return "Premium is forced on for this debug build."
        }
        #endif
        if isPremium {
            return "Premium is active on this Apple Account."
        }
        if premiumProduct == nil {
            return "Subscription details are unavailable right now. Check your product ID or StoreKit configuration."
        }
        return "Upgrade to unlock unlimited scans, regenerations, and pantry access."
    }

    func recordCompletedScan() {
        guard !isPremium else { return }
        scansUsed += 1
        store.saveScansUsed(scansUsed)
    }

    func purchasePremium() async {
        guard let premiumProduct else {
            purchaseState = .failed("Premium product is unavailable right now.")
            return
        }

        purchaseState = .purchasing

        do {
            let result = try await premiumProduct.purchase()

            switch result {
            case .success(let verification):
                switch verification {
                case .verified(let transaction):
                    await transaction.finish()
                    await refreshEntitlements()
                    purchaseState = .idle
                case .unverified:
                    purchaseState = .failed("Purchase verification failed.")
                }
            case .userCancelled:
                purchaseState = .idle
            case .pending:
                purchaseState = .failed("Purchase is pending approval. You will unlock Premium as soon as Apple confirms it.")
            @unknown default:
                purchaseState = .failed("Purchase could not be completed.")
            }
        } catch {
            purchaseState = .failed("Purchase failed. Please try again.")
        }
    }

    func restorePurchases() async {
        purchaseState = .restoring
        do {
            try await AppStore.sync()
            await refreshEntitlements()
            purchaseState = .idle
        } catch {
            purchaseState = .failed("Restore failed. Please try again.")
        }
    }

    func clearPurchaseMessage() {
        if case .failed = purchaseState {
            purchaseState = .idle
        }
    }

    func refreshStoreState() async {
        await loadProducts()
        await refreshEntitlements()
    }

    #if DEBUG
    var isDebugPremiumOverrideEnabled: Bool {
        UserDefaults.standard.bool(forKey: Self.debugPremiumOverrideKey)
    }

    func setDebugPremiumOverride(_ isEnabled: Bool) {
        UserDefaults.standard.set(isEnabled, forKey: Self.debugPremiumOverrideKey)
        isPremium = isEnabled || store.loadPremiumStatus()
        lastEntitlementRefresh = Date()
        if !isEnabled {
            Task { await refreshEntitlements() }
        }
    }
    #endif

    func handleSceneDidBecomeActive() async {
        await refreshEntitlements()
        if premiumProduct == nil {
            await loadProducts()
        }
    }

    private func loadProducts() async {
        if premiumProduct == nil {
            purchaseState = .loading
        }
        do {
            let products = try await Product.products(for: [premiumProductID])
            premiumProduct = products.first
            purchaseState = .idle
        } catch {
            premiumProduct = nil
            purchaseState = .failed("Could not load subscription details.")
        }
    }

    private func refreshEntitlements() async {
        #if DEBUG
        if isDebugPremiumOverrideEnabled {
            isPremium = true
            lastEntitlementRefresh = Date()
            return
        }
        #endif

        var hasPremium = false

        for await entitlement in Transaction.currentEntitlements {
            guard case .verified(let transaction) = entitlement else { continue }
            if transaction.productID == premiumProductID, isActive(transaction: transaction) {
                hasPremium = true
                break
            }
        }

        isPremium = hasPremium
        lastEntitlementRefresh = Date()
        store.savePremiumStatus(hasPremium)
    }

    private func observeTransactions() -> Task<Void, Never> {
        Task {
            for await update in Transaction.updates {
                guard case .verified(let transaction) = update else { continue }
                if transaction.productID == premiumProductID {
                    await transaction.finish()
                    await refreshEntitlements()
                }
            }
        }
    }

    private func isActive(transaction: Transaction) -> Bool {
        if transaction.revocationDate != nil {
            return false
        }
        if let expirationDate = transaction.expirationDate, expirationDate <= Date() {
            return false
        }
        if transaction.isUpgraded {
            return false
        }
        return true
    }

    private static func loadStoredPremiumStatus(store: PersistenceStore) -> Bool {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: debugPremiumOverrideKey) {
            return true
        }
        #endif
        return store.loadPremiumStatus()
    }
}
