import SwiftUI

@main
struct PenTogetherApp: App {
    @StateObject private var store = AppStore()
    @AppStorage("appearanceMode") private var appearanceMode = AppAppearanceMode.system.rawValue

    init() {
        AppTheme.configureGlobalAppearance()
        NotificationService.shared.requestAuthorization { _ in }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .tint(AppTheme.primary)
                .preferredColorScheme(AppAppearanceMode(rawValue: appearanceMode)?.colorScheme)
                .background(Color(uiColor: .systemGroupedBackground))
                .onOpenURL { url in
                    store.handleIncomingURL(url)
                }
        }
    }
}
