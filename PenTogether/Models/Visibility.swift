import Foundation

enum Visibility: String, Codable, CaseIterable, Identifiable {
    case `private` = "private"
    case friends = "friends"
    case group = "group"
    case `public` = "public"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .private:
            return "Private"
        case .friends:
            return "Friends"
        case .group:
            return "Group"
        case .public:
            return "Public"
        }
    }
}
