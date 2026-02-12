import Foundation

enum AttachmentType: String, Codable {
    case photo
    case scan
}

struct EntryAttachment: Identifiable, Codable, Hashable {
    var id: UUID
    var entryID: UUID
    var ownerID: UUID
    var storagePath: String
    var type: AttachmentType
    var extractedText: String?
    var signedURL: URL?
    var createdAt: Date
}
