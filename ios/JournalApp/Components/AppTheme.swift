import SwiftUI
import UIKit

enum AppTheme {
    static let primary = Color(red: 76.0 / 255.0, green: 47.0 / 255.0, blue: 111.0 / 255.0)
    static let secondary = Color(red: 82.0 / 255.0, green: 72.0 / 255.0, blue: 159.0 / 255.0)
    static let accent = Color(red: 193.0 / 255.0, green: 183.0 / 255.0, blue: 211.0 / 255.0)
    static let background = Color(red: 186.0 / 255.0, green: 229.0 / 255.0, blue: 238.0 / 255.0)
    static let neutral = Color(red: 192.0 / 255.0, green: 192.0 / 255.0, blue: 192.0 / 255.0)

    static let cardBackground = Color.white.opacity(0.88)

    static func applyGlobalAppearance() {
        let nav = UINavigationBarAppearance()
        nav.configureWithOpaqueBackground()
        nav.backgroundColor = UIColor(primary)
        nav.titleTextAttributes = [.foregroundColor: UIColor.white]
        nav.largeTitleTextAttributes = [.foregroundColor: UIColor.white]

        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav
        UINavigationBar.appearance().tintColor = .white

        UITabBar.appearance().backgroundColor = UIColor(background)
        UITabBar.appearance().unselectedItemTintColor = UIColor(neutral)
    }
}

struct AppBackgroundModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(
                LinearGradient(
                    colors: [AppTheme.background, AppTheme.accent.opacity(0.35)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
            )
    }
}

extension View {
    func appBackground() -> some View {
        modifier(AppBackgroundModifier())
    }
}
