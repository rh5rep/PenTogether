import Foundation

@MainActor
final class SettingsViewModel: ObservableObject {
    @Published var settings: NotificationSettingsModel = .default
    @Published var isLoading = false
    @Published var isSaving = false
    @Published var errorMessage: String?

    private let service: SupabaseService

    init(service: SupabaseService) {
        self.service = service
    }

    func loadSettings() async {
        isLoading = true
        defer { isLoading = false }

        do {
            settings = try await service.fetchNotificationSettings()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func saveSettings() async {
        isSaving = true
        defer { isSaving = false }

        do {
            try await service.upsertNotificationSettings(settings)
            await NotificationScheduler.scheduleReminderNotifications(settings: settings)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
