import Foundation

final class LocalMockGroupService: GroupService {
    private var groups: [Group] = [
        Group(name: "Friends", memberDisplayNames: ["Alice", "Bob", "Charlie"]),
        Group(name: "Family", memberDisplayNames: ["Mom", "Dad"]),
        Group(name: "Work", memberDisplayNames: ["Eve", "Mallory"])
    ]

    func fetchGroups() -> [Group] {
        groups
    }

    @discardableResult
    func addGroup(name: String, memberDisplayNames: [String]) -> Group {
        let newGroup = Group(name: name, memberDisplayNames: memberDisplayNames)
        groups.append(newGroup)
        return newGroup
    }

    func leaveGroup(groupId: UUID) {
        groups.removeAll { $0.id == groupId }
    }

    func deleteGroup(groupId: UUID) {
        groups.removeAll { $0.id == groupId }
    }

    func transferGroupOwnership(groupId: UUID, newOwnerID: UUID) {
        guard let index = groups.firstIndex(where: { $0.id == groupId }) else { return }
        groups[index].ownerID = newOwnerID
        groups[index].currentUserRole = .member
    }

    @discardableResult
    func updateGroup(group: Group) -> Group {
        if let index = groups.firstIndex(where: { $0.id == group.id }) {
            groups[index] = group
            return groups[index]
        }
        groups.append(group)
        return group
    }
}
