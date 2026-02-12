import SwiftUI

struct RootTabView: View {
    @EnvironmentObject private var appViewModel: AppViewModel

    var body: some View {
        TabView {
            NavigationStack {
                HomeFeedScreen(viewModel: appViewModel.feedViewModel)
            }
            .tabItem {
                Label("Home", systemImage: "house.fill")
            }

            NavigationStack {
                CreateEntryScreen(
                    viewModel: appViewModel.createEntryViewModel,
                    groupsViewModel: appViewModel.groupsViewModel,
                    onboardingViewModel: appViewModel.onboardingViewModel
                ) {
                    await appViewModel.refreshAll()
                }
            }
            .tabItem {
                Label("Create", systemImage: "square.and.pencil")
            }

            NavigationStack {
                GroupsListScreen(viewModel: appViewModel.groupsViewModel, feedViewModel: appViewModel.feedViewModel)
            }
            .tabItem {
                Label("Groups", systemImage: "person.3.fill")
            }

            NavigationStack {
                GlobalFeedScreen(viewModel: appViewModel.feedViewModel)
            }
            .tabItem {
                Label("Global", systemImage: "globe")
            }

            NavigationStack {
                MemoriesScreen(viewModel: appViewModel.memoriesViewModel)
            }
            .tabItem {
                Label("Memories", systemImage: "calendar")
            }

            NavigationStack {
                SettingsScreen(viewModel: appViewModel.settingsViewModel, authViewModel: appViewModel.authViewModel)
            }
            .tabItem {
                Label("Settings", systemImage: "gearshape.fill")
            }
        }
    }
}
