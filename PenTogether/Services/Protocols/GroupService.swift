import Foundation

protocol GroupService {
    func fetchGroups() -> [Group]
    @discardableResult func addGroup(name: String, memberDisplayNames: [String]) -> Group
    func leaveGroup(groupId: UUID)
    func deleteGroup(groupId: UUID)
    func transferGroupOwnership(groupId: UUID, newOwnerID: UUID)
    @discardableResult func updateGroup(group: Group) -> Group
}
