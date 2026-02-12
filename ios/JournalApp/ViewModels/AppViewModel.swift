import Foundation

@MainActor
final class AppViewModel: ObservableObject {
    @Published var isLoading = true

    var authViewModel: AuthViewModel
    var feedViewModel: FeedViewModel
    var createEntryViewModel: CreateEntryViewModel
    var groupsViewModel: GroupsViewModel
    var memoriesViewModel: MemoriesViewModel
    var settingsViewModel: SettingsViewModel
    var onboardingViewModel: OnboardingViewModel

    init(service: SupabaseService = SupabaseService()) {
        self.authViewModel = AuthViewModel(service: service)
        self.feedViewModel = FeedViewModel(service: service)
        self.createEntryViewModel = CreateEntryViewModel(service: service)
        self.groupsViewModel = GroupsViewModel(service: service)
        self.memoriesViewModel = MemoriesViewModel(service: service)
        self.settingsViewModel = SettingsViewModel(service: service)
        self.onboardingViewModel = OnboardingViewModel()
    }

    func bootstrap() async {
        defer { isLoading = false }
        await authViewModel.restoreSession()

        guard authViewModel.currentUser != nil else { return }
        await refreshAll()
    }

    func refreshAll() async {
        async let home: Void = feedViewModel.loadHomeFeed(reset: true)
        async let global: Void = feedViewModel.loadGlobalFeed(reset: true)
        async let groups: Void = groupsViewModel.loadGroups()
        async let memories: Void = memoriesViewModel.loadMemories(reset: true)
        async let settings: Void = settingsViewModel.loadSettings()

        _ = await (home, global, groups, memories, settings)
    }
}
