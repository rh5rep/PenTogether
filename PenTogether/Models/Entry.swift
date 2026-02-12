import Foundation

struct Entry: Identifiable, Codable, Hashable {
    var id: UUID
    var ownerID: UUID?
    var createdAt: Date
    var updatedAt: Date
    var title: String?
    var body: String
    var visibility: Visibility
    var groupId: UUID?
    var revealAt: Date?
    var attachments: [String]
    var scannedPages: [String]
    var tags: [String]?

    init(
        id: UUID = UUID(),
        ownerID: UUID? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        title: String? = nil,
        body: String,
        visibility: Visibility,
        groupId: UUID? = nil,
        revealAt: Date? = nil,
        attachments: [String] = [],
        scannedPages: [String] = [],
        tags: [String]? = nil
    ) {
        self.id = id
        self.ownerID = ownerID
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.title = title
        self.body = body
        self.visibility = visibility
        self.groupId = groupId
        self.revealAt = revealAt
        self.attachments = attachments
        self.scannedPages = scannedPages
        self.tags = tags
    }

    var isRevealed: Bool {
        guard let revealAt else { return true }
        return revealAt <= Date()
    }
}
