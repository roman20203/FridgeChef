import SwiftUI

struct TasteProfileView: View {
    @EnvironmentObject private var env: AppEnvironment
    @State private var showResetConfirmation = false

    private let columns = [GridItem(.adaptive(minimum: 120), spacing: 10, alignment: .leading)]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                heroCard
                controlCard

                if env.preferenceProfileManager.hasSignals {
                    learnedFlavorCard

                    if !env.preferenceProfileManager.topGuidancePhrases.isEmpty {
                        learnedGuidanceCard
                    }
                } else {
                    AppStateCard(
                        title: "Still Learning Your Taste",
                        systemImage: "sparkles",
                        description: "Save recipes you like, open details, and regenerate ideas. Premium will start steering toward your flavor preferences over time."
                    )
                }
            }
            .padding()
        }
        .background(AppStyle.background.ignoresSafeArea())
        .navigationTitle("Taste Profile")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(AppStyle.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .confirmationDialog(
            "Reset Taste Profile?",
            isPresented: $showResetConfirmation,
            titleVisibility: .visible
        ) {
            Button("Reset Profile", role: .destructive) {
                env.preferenceProfileManager.resetProfile()
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This clears the learned flavor signals and past style cues FridgeChef uses for premium personalization.")
        }
    }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            AppSectionHeader(
                eyebrow: "Premium",
                title: "FridgeChef learns your taste",
                detail: "Guidance tells the app what you want right now. Taste Profile nudges generations toward the flavors you usually enjoy."
            )

            if !env.preferenceProfileManager.isEnabled {
                Text("Taste-based personalization is currently paused. Recipe generation will use your guidance prompt without learned flavor steering.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .appMutedCard()
            }

            if let summary = env.preferenceProfileManager.promptSummary {
                Text(summary)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .appMutedCard()
            }
        }
        .appCard()
    }

    private var controlCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Toggle(isOn: personalizationBinding) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Use Taste Profile")
                        .font(.headline)
                        .foregroundStyle(AppStyle.accent)
                    Text("Turn learned flavor steering on or off without deleting your saved signals.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .tint(AppStyle.buttonAccent)

            Button("Reset Learned Taste") {
                showResetConfirmation = true
            }
            .appSecondaryButton()
            .disabled(!env.preferenceProfileManager.hasSignals)
        }
        .appCard()
    }

    private var learnedFlavorCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            AppSectionHeader(
                eyebrow: "Flavors",
                title: "What the app thinks you like",
                detail: "These come from recipes you save, open, and regenerate."
            )

            LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                ForEach(env.preferenceProfileManager.topTags, id: \.self) { tag in
                    Text(tag.capitalized)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppStyle.accent)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(AppStyle.pillBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(AppStyle.border, lineWidth: 1)
                        )
                }
            }
        }
        .appCard()
    }

    private var learnedGuidanceCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            AppSectionHeader(
                eyebrow: "Patterns",
                title: "Recurring requests",
                detail: "These are prompt styles FridgeChef has seen you ask for more than once."
            )

            VStack(spacing: 10) {
                ForEach(env.preferenceProfileManager.topGuidancePhrases, id: \.self) { phrase in
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "quote.bubble")
                            .foregroundStyle(AppStyle.secondaryAccent)
                        Text(phrase)
                            .font(.subheadline)
                            .foregroundStyle(AppStyle.accent)
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .appMutedCard()
                }
            }
        }
        .appCard()
    }

    private var personalizationBinding: Binding<Bool> {
        Binding(
            get: { env.preferenceProfileManager.isEnabled },
            set: { env.preferenceProfileManager.setPersonalizationEnabled($0) }
        )
    }
}
