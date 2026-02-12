import Foundation

enum GroupRole: String, Codable, CaseIterable, Identifiable {
    case owner
    case admin
    case member

    var id: String { rawValue }
}

enum MembershipStatus: String, Codable, CaseIterable, Identifiable {
    case invited
    case active

    var id: String { rawValue }
}

struct Group: Identifiable, Codable, Hashable {
    var id: UUID
    var name: String
    var memberDisplayNames: [String]
    var inviteCode: String?
    var createdAt: Date
    var ownerID: UUID?
    var currentUserRole: GroupRole?
    var membershipStatus: MembershipStatus?

    init(
        id: UUID = UUID(),
        name: String,
        memberDisplayNames: [String],
        inviteCode: String? = nil,
        createdAt: Date = Date(),
        ownerID: UUID? = nil,
        currentUserRole: GroupRole? = nil,
        membershipStatus: MembershipStatus? = nil
    ) {
        self.id = id
        self.name = name
        self.memberDisplayNames = memberDisplayNames
        self.inviteCode = inviteCode
        self.createdAt = createdAt
        self.ownerID = ownerID
        self.currentUserRole = currentUserRole
        self.membershipStatus = membershipStatus
    }

    var isOwnedByCurrentUser: Bool {
        currentUserRole == .owner
    }
}
