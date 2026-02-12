import Foundation

struct VisibilityRules {
    static func canViewMetadata(viewerID: UUID, entryOwnerID: UUID, visibility: Visibility, isConnected: Bool, isGroupMember: Bool, isBlocked: Bool) -> Bool {
        if isBlocked { return false }
        if viewerID == entryOwnerID { return true }

        switch visibility {
        case .private:
            return false
        case .friends:
            return isConnected
        case .group:
            return isGroupMember
        case .public:
            return true
        }
    }

    static func canViewContent(viewerID: UUID, entryOwnerID: UUID, canViewMetadata: Bool, revealAt: Date?, now: Date = Date()) -> Bool {
        guard canViewMetadata else { return false }
        if viewerID == entryOwnerID { return true }
        guard let revealAt else { return true }
        return now >= revealAt
    }
}
