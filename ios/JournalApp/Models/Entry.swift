import Foundation

struct Entry: Identifiable, Codable, Hashable {
    var id: UUID
    var ownerID: UUID
    var ownerDisplayName: String?
    var title: String?
    var bodyText: String?
    var visibility: Visibility
    var revealAt: Date?
    var createdAt: Date
    var updatedAt: Date
    var isRevealed: Bool
    var canViewContent: Bool
    var groupIDs: [UUID]
    var attachments: [EntryAttachment]

    var revealLabel: String {
        guard let revealAt else { return "Reveals immediately" }
        return "Reveals on \(revealAt.formatted(date: .abbreviated, time: .shortened))"
    }
}
