import Foundation

struct EntryReport: Codable {
    var entryID: UUID
    var reason: String
}

struct BlockRequest: Codable {
    var blockedUserID: UUID
}
