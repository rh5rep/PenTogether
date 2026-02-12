import Foundation

struct EntryDraft {
    var title: String
    var bodyText: String
    var visibility: Visibility
    var revealAt: Date?
    var groupIDs: [UUID]
}
