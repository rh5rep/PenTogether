import Foundation

struct Profile: Identifiable, Codable, Hashable {
    var id: UUID
    var username: String?
    var displayName: String?
    var avatarPath: String?
    var createdAt: Date
}
