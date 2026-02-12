import SwiftUI

@main
struct JournalApp: App {
    @StateObject private var appViewModel = AppViewModel()

    init() {
        AppTheme.applyGlobalAppearance()
    }

    var body: some Scene {
        WindowGroup {
            ContentRootView()
                .environmentObject(appViewModel)
                .tint(AppTheme.primary)
        }
    }
}
