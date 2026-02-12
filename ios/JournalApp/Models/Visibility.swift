import Foundation

enum Visibility: String, Codable, CaseIterable, Identifiable {
    case `private`
    case friends
    case group
    case `public`

    var id: String { rawValue }

    var title: String {
        switch self {
        case .private: return "Private"
        case .friends: return "Friends"
        case .group: return "Group"
        case .public: return "Public"
        }
    }
}
