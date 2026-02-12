import SwiftUI

struct ContentRootView: View {
    @EnvironmentObject private var appViewModel: AppViewModel

    var body: some View {
        ZStack {
            if appViewModel.isLoading {
                ProgressView("Loading...")
            } else if appViewModel.authViewModel.currentUser == nil {
                AuthScreen()
            } else {
                RootTabView()
                    .overlay {
                        if appViewModel.onboardingViewModel.shouldShowTutorial {
                            OnboardingTutorialOverlay(viewModel: appViewModel.onboardingViewModel)
                        }
                    }
            }
        }
        .background(AppTheme.background.ignoresSafeArea())
        .task {
            await appViewModel.bootstrap()
        }
    }
}
