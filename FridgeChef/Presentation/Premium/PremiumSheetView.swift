//
//  PremiumSheetView.swift
//  FridgeChef
//
//  Created by Codex on 2026-03-10.
//
import SwiftUI

struct PremiumSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var env: AppEnvironment

    private let entryPoint: AccessManager.PremiumFeatureContext

    init(entryPoint: AccessManager.PremiumFeatureContext = .general) {
        self.entryPoint = entryPoint
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    heroCard
                    featureRows()

                    if case .failed(let message) = env.accessManager.purchaseState {
                        AppStateCard(
                            title: "Purchase Issue",
                            systemImage: "exclamationmark.triangle",
                            description: message
                        )
                    }

                    if !env.accessManager.hasLoadedProduct && !isBusy {
                        AppStateCard(
                            title: "Subscription Unavailable",
                            systemImage: "wifi.exclamationmark",
                            description: "Attach `FridgeChef.storekit` in Xcode for local testing."
                        )
                    }

                    VStack(spacing: 12) {
                        Button(primaryButtonTitle) {
                            Task {
                                await env.accessManager.purchasePremium()
                                if env.accessManager.isPremium {
                                    dismiss()
                                }
                            }
                        }
                        .appPrimaryButton()
                        .disabled(!canStartPurchase)

                        Button("Restore Purchases") {
                            Task {
                                await env.accessManager.restorePurchases()
                                if env.accessManager.isPremium {
                                    dismiss()
                                }
                            }
                        }
                        .appSecondaryButton()
                        .disabled(isBusy)

                        if env.accessManager.premiumProduct == nil && !isBusy {
                            Button("Retry Loading Subscription") {
                                Task {
                                    await env.accessManager.refreshStoreState()
                                }
                            }
                            .buttonStyle(.plain)
                        }

                        if let manageSubscriptionsURL = URL(string: "https://apps.apple.com/account/subscriptions") {
                            Link("Manage Subscriptions", destination: manageSubscriptionsURL)
                                .font(.footnote)
                        }
                    }
                    .appCard()

                    #if DEBUG
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Debug Testing")
                            .font(.headline)
                            .foregroundStyle(AppStyle.accent)

                        Text("Force premium on this build without StoreKit.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        Button(env.accessManager.isDebugPremiumOverrideEnabled ? "Disable Debug Premium" : "Enable Debug Premium") {
                            env.accessManager.setDebugPremiumOverride(!env.accessManager.isDebugPremiumOverrideEnabled)
                            if env.accessManager.isPremium {
                                dismiss()
                            }
                        }
                        .appSecondaryButton()
                    }
                    .appCard()
                    #endif

                    Text("Subscriptions renew automatically unless cancelled at least 24 hours before the end of the current period.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .appMutedCard()
                }
                .padding(24)
            }
            .background(AppStyle.background.ignoresSafeArea())
            .navigationTitle("Premium")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(AppStyle.background, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .presentationDragIndicator(.visible)
        .onDisappear {
            env.accessManager.clearPurchaseMessage()
        }
    }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(entryPoint.title)
                .font(.largeTitle.bold())
                .foregroundStyle(AppStyle.accent)

            Text(entryPoint.message)
                .foregroundStyle(.secondary)

            HStack(spacing: 8) {
                AppPill(text: env.accessManager.premiumPriceLabel)
                AppPill(text: env.accessManager.subscriptionTermLabel)
            }

            Text(env.accessManager.subscriptionStatusSummary)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .appCard()
    }

    private func featureRow(title: String, detail: String, icon: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.headline)
                .foregroundStyle(AppStyle.accent)
                .frame(width: 36, height: 36)
                .background(AppStyle.pillBackground)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(AppStyle.accent)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    private func featureRows() -> some View {
        VStack(alignment: .leading, spacing: 18) {
            featureRow(
                title: "Unlimited scans",
                detail: "Use FridgeChef whenever you are stuck without worrying about scan limits.",
                icon: "camera.viewfinder"
            )
            featureRow(
                title: "Unlimited regenerations",
                detail: "Keep exploring recipe directions until something actually sounds worth making.",
                icon: "arrow.triangle.2.circlepath"
            )
            featureRow(
                title: "Pantry",
                detail: "Reuse what you already have on hand without starting over every time.",
                icon: "square.stack.3d.up"
            )
            featureRow(
                title: "Saved recipes",
                detail: "Keep the meals you would genuinely make again.",
                icon: "heart"
            )
            featureRow(
                title: "Macro accuracy mode",
                detail: "Dial in ingredient amounts when you want more trustworthy macro estimates.",
                icon: "chart.bar.doc.horizontal"
            )
            featureRow(
                title: "Adaptive taste profile",
                detail: "Quietly steer suggestions toward the kinds of meals you tend to enjoy most.",
                icon: "sparkles"
            )
        }
    }

    private var isBusy: Bool {
        switch env.accessManager.purchaseState {
        case .loading, .purchasing, .restoring:
            return true
        case .idle, .failed:
            return false
        }
    }

    private var canStartPurchase: Bool {
        !isBusy && !env.accessManager.isPremium && env.accessManager.premiumProduct != nil
    }

    private var primaryButtonTitle: String {
        switch env.accessManager.purchaseState {
        case .loading:
            return "Loading…"
        case .purchasing:
            return "Purchasing…"
        case .restoring:
            return "Restoring…"
        case .idle, .failed:
            if env.accessManager.isPremium {
                return "Premium Active"
            }
            return "Unlock \(entryPoint.primaryFeature) \(env.accessManager.premiumPriceLabel)"
        }
    }
}
