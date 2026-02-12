import SwiftUI
import UIKit

enum AppTheme {
    static let primary = Color(hex: 0x4C2F6F)
    static let secondary = Color(hex: 0x52489F)
    static let accent = Color(hex: 0xC1B7D3)
    static let background = Color(hex: 0xBAE5EE)
    static let neutral = Color(hex: 0xC0C0C0)
    static let textPrimary = Color.primary
    static let textSecondary = Color.secondary
    static let cardBackground = Color(uiColor: .secondarySystemBackground)
    static let fieldBackground = Color(uiColor: .tertiarySystemBackground)
    static let fieldBorder = Color(uiColor: .separator).opacity(0.65)
    static let cardBorder = Color(uiColor: .separator).opacity(0.5)
    static let compactRadius: CGFloat = 12
    static let cardRadius: CGFloat = 16
    static let contentSpacing: CGFloat = 14
    static let contentPadding: CGFloat = 18
    static let buttonHeight: CGFloat = 48

    static let uiPrimary = UIColor(red: 76.0 / 255.0, green: 47.0 / 255.0, blue: 111.0 / 255.0, alpha: 1)
    static let uiSecondary = UIColor(red: 82.0 / 255.0, green: 72.0 / 255.0, blue: 159.0 / 255.0, alpha: 1)
    static let uiAccent = UIColor(red: 193.0 / 255.0, green: 183.0 / 255.0, blue: 211.0 / 255.0, alpha: 1)
    static let uiBackground = UIColor(red: 186.0 / 255.0, green: 229.0 / 255.0, blue: 238.0 / 255.0, alpha: 1)
    static let uiNeutral = UIColor(red: 192.0 / 255.0, green: 192.0 / 255.0, blue: 192.0 / 255.0, alpha: 1)

    static var screenBackgroundGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(uiColor: .systemGroupedBackground),
                Color(uiColor: .secondarySystemGroupedBackground),
                background.opacity(0.12)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static func configureGlobalAppearance() {
        let navAppearance = UINavigationBarAppearance()
        navAppearance.configureWithOpaqueBackground()
        navAppearance.backgroundColor = uiPrimary.withAlphaComponent(0.98)
        navAppearance.titleTextAttributes = [.foregroundColor: UIColor.white]
        navAppearance.largeTitleTextAttributes = [.foregroundColor: UIColor.white]
        UINavigationBar.appearance().standardAppearance = navAppearance
        UINavigationBar.appearance().compactAppearance = navAppearance
        UINavigationBar.appearance().scrollEdgeAppearance = navAppearance
        UINavigationBar.appearance().tintColor = .white

        let tabAppearance = UITabBarAppearance()
        tabAppearance.configureWithDefaultBackground()
        tabAppearance.backgroundColor = UIColor.secondarySystemBackground
        tabAppearance.stackedLayoutAppearance.selected.iconColor = uiPrimary
        tabAppearance.stackedLayoutAppearance.selected.titleTextAttributes = [.foregroundColor: uiPrimary]
        tabAppearance.stackedLayoutAppearance.normal.iconColor = uiSecondary
        tabAppearance.stackedLayoutAppearance.normal.titleTextAttributes = [.foregroundColor: uiSecondary]
        UITabBar.appearance().standardAppearance = tabAppearance
        UITabBar.appearance().scrollEdgeAppearance = tabAppearance

        UIView.appearance(whenContainedInInstancesOf: [UIAlertController.self]).tintColor = uiPrimary
    }
}

extension Color {
    init(hex: Int, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

struct AppHeaderView: View {
    let subtitle: String

    var body: some View {
        HStack(spacing: 10) {
            Image("penapplogo")
                .resizable()
                .scaledToFill()
                .frame(width: 34, height: 34)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(AppTheme.accent, lineWidth: 1)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text("Pen Together")
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .foregroundStyle(AppTheme.primary)
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }

            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
                .stroke(AppTheme.cardBorder, lineWidth: 1)
        )
    }
}

struct BrandedCardModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(14)
            .background(AppTheme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
                    .stroke(AppTheme.cardBorder, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.06), radius: 8, y: 2)
    }
}

extension View {
    func brandedCard() -> some View {
        modifier(BrandedCardModifier())
    }

    func appScreenBackground() -> some View {
        background(AppTheme.screenBackgroundGradient.ignoresSafeArea())
    }

    func brandedInputContainer() -> some View {
        modifier(BrandedInputModifier())
    }
}

struct BrandedInputModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(AppTheme.fieldBackground)
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.compactRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.compactRadius, style: .continuous)
                    .stroke(AppTheme.fieldBorder, lineWidth: 1.2)
            )
    }
}

struct BrandedTextField: View {
    let placeholder: String
    @Binding var text: String

    var body: some View {
        TextField(
            "",
            text: $text,
            prompt: Text(placeholder).foregroundStyle(AppTheme.textSecondary.opacity(0.85))
        )
            .textFieldStyle(.plain)
            .font(.body)
            .foregroundStyle(AppTheme.textPrimary)
            .tint(AppTheme.primary)
            .brandedInputContainer()
    }
}

struct BrandedSecureField: View {
    let placeholder: String
    @Binding var text: String

    var body: some View {
        SecureField(
            "",
            text: $text,
            prompt: Text(placeholder).foregroundStyle(AppTheme.textSecondary.opacity(0.85))
        )
            .textFieldStyle(.plain)
            .font(.body)
            .foregroundStyle(AppTheme.textPrimary)
            .tint(AppTheme.primary)
            .brandedInputContainer()
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    let fullWidth: Bool

    init(fullWidth: Bool = true) {
        self.fullWidth = fullWidth
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.body, design: .rounded, weight: .semibold))
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: AppTheme.buttonHeight)
            .padding(.horizontal, fullWidth ? 0 : 16)
            .foregroundStyle(.white)
            .background(
                LinearGradient(
                    colors: [
                        AppTheme.primary.opacity(configuration.isPressed ? 0.82 : 1),
                        AppTheme.secondary.opacity(configuration.isPressed ? 0.72 : 0.97)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.compactRadius, style: .continuous))
            .shadow(color: AppTheme.primary.opacity(0.16), radius: 8, y: 3)
    }
}

enum AppAppearanceMode: Int, CaseIterable, Identifiable {
    case system = 0
    case light = 1
    case dark = 2

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .system:
            return "System"
        case .light:
            return "Light"
        case .dark:
            return "Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system:
            return nil
        case .light:
            return .light
        case .dark:
            return .dark
        }
    }
}

struct EmptyStateCardView: View {
    let title: String
    let systemImage: String
    let message: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.title2)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.secondary)

            Text(title)
                .font(.headline)
                .foregroundStyle(.primary)

            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .brandedCard()
        .accessibilityElement(children: .combine)
    }
}
