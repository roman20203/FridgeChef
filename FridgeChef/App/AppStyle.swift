import SwiftUI

enum AppStyle {
    static let background = dynamicColor(
        light: UIColor(red: 0.96, green: 0.95, blue: 0.92, alpha: 1),
        dark: UIColor(red: 0.07, green: 0.08, blue: 0.08, alpha: 1)
    )
    static let card = dynamicColor(
        light: UIColor(red: 1.0, green: 1.0, blue: 0.99, alpha: 0.9),
        dark: UIColor(red: 0.13, green: 0.14, blue: 0.14, alpha: 0.92)
    )
    static let mutedCard = dynamicColor(
        light: UIColor(red: 0.92, green: 0.91, blue: 0.87, alpha: 1),
        dark: UIColor(red: 0.17, green: 0.18, blue: 0.18, alpha: 1)
    )
    static let accent = dynamicColor(
        light: UIColor(red: 0.16, green: 0.24, blue: 0.20, alpha: 1),
        dark: UIColor(red: 0.86, green: 0.91, blue: 0.87, alpha: 1)
    )
    static let buttonAccent = dynamicColor(
        light: UIColor(red: 0.20, green: 0.30, blue: 0.24, alpha: 1),
        dark: UIColor(red: 0.49, green: 0.61, blue: 0.52, alpha: 1)
    )
    static let secondaryAccent = dynamicColor(
        light: UIColor(red: 0.49, green: 0.61, blue: 0.52, alpha: 1),
        dark: UIColor(red: 0.63, green: 0.75, blue: 0.67, alpha: 1)
    )
    static let pillBackground = dynamicColor(
        light: UIColor(white: 1, alpha: 0.78),
        dark: UIColor(white: 1, alpha: 0.10)
    )
    static let border = dynamicColor(
        light: UIColor(white: 0, alpha: 0.06),
        dark: UIColor(white: 1, alpha: 0.08)
    )
    static let shadow = dynamicColor(
        light: UIColor(white: 0, alpha: 0.05),
        dark: UIColor(white: 0, alpha: 0.22)
    )

    private static func dynamicColor(light: UIColor, dark: UIColor) -> Color {
        Color(
            UIColor { traitCollection in
                traitCollection.userInterfaceStyle == .dark ? dark : light
            }
        )
    }
}

struct AppCardModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(18)
            .background(AppStyle.card)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(AppStyle.border, lineWidth: 1)
            )
            .shadow(color: AppStyle.shadow, radius: 12, x: 0, y: 6)
    }
}

struct AppMutedCardModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .background(AppStyle.mutedCard)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

struct AppPrimaryButtonModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.headline)
            .foregroundStyle(Color.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(AppStyle.buttonAccent)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct AppSecondaryButtonModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.headline)
            .foregroundStyle(AppStyle.accent)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(AppStyle.pillBackground)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(AppStyle.border, lineWidth: 1)
            )
    }
}

extension View {
    func appCard() -> some View {
        modifier(AppCardModifier())
    }

    func appMutedCard() -> some View {
        modifier(AppMutedCardModifier())
    }

    func appPrimaryButton() -> some View {
        modifier(AppPrimaryButtonModifier())
    }

    func appSecondaryButton() -> some View {
        modifier(AppSecondaryButtonModifier())
    }
}

struct AppStateCard<ActionContent: View>: View {
    let title: String
    let systemImage: String
    let description: String
    let actionContent: ActionContent

    init(
        title: String,
        systemImage: String,
        description: String,
        @ViewBuilder actionContent: () -> ActionContent = { EmptyView() }
    ) {
        self.title = title
        self.systemImage = systemImage
        self.description = description
        self.actionContent = actionContent()
    }

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(AppStyle.accent)
            Text(title)
                .font(.title3.weight(.bold))
                .foregroundStyle(AppStyle.accent)
            Text(description)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            actionContent
        }
        .frame(maxWidth: .infinity)
        .appCard()
    }
}

struct AppSectionHeader: View {
    let eyebrow: String
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(eyebrow.uppercased())
                .font(.caption.weight(.semibold))
                .tracking(1.1)
                .foregroundStyle(AppStyle.secondaryAccent)
            Text(title)
                .font(.title3.weight(.bold))
                .foregroundStyle(AppStyle.accent)
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}

struct AppPill: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(AppStyle.accent)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(AppStyle.pillBackground)
            .clipShape(Capsule())
    }
}
