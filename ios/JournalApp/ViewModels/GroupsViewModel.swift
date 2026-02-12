import Foundation

@MainActor
final class GroupsViewModel: ObservableObject {
    @Published private(set) var groups: [Group] = []
    @Published var groupName = ""
    @Published var groupDescription = ""
    @Published var inviteCodeInput = ""
    @Published var isLoading = false
    @Published var errorMessage: String?

    private let service: SupabaseService

    init(service: SupabaseService) {
        self.service = service
    }

    func loadGroups() async {
        isLoading = true
        defer { isLoading = false }

        do {
            groups = try await service.fetchGroups()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func createGroup() async {
        guard !groupName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = "Group name is required."
            return
        }

        do {
            try await service.createGroup(name: groupName, description: groupDescription.isEmpty ? nil : groupDescription)
            groupName = ""
            groupDescription = ""
            await loadGroups()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func joinGroup() async {
        guard !inviteCodeInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = "Invite code is required."
            return
        }

        do {
            try await service.joinGroup(inviteCode: inviteCodeInput)
            inviteCodeInput = ""
            await loadGroups()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
