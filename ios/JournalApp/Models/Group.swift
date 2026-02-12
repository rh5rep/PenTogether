import Foundation

struct Group: Identifiable, Codable, Hashable {
    enum Role: String, Codable {
        case owner
        case admin
        case member
    }

    var id: UUID
    var name: String
    var description: String?
    var inviteCode: String
    var role: Role
    var memberCount: Int
    var createdAt: Date
}
