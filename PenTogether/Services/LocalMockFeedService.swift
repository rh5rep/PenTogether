import Foundation

final class LocalMockFeedService: SocialFeedService {
    private var entries: [Entry] = []

    init() {
        let now = Date()
        entries = [
            Entry(
                createdAt: now.addingTimeInterval(-86_400),
                updatedAt: now.addingTimeInterval(-86_400),
                title: "First Entry",
                body: "This is my first journal entry.",
                visibility: .private
            ),
            Entry(
                createdAt: now.addingTimeInterval(-18_000),
                updatedAt: now.addingTimeInterval(-18_000),
                title: "Group Entry",
                body: "This entry is for my group.",
                visibility: .group,
                groupId: UUID()
            ),
            Entry(
                createdAt: now.addingTimeInterval(-7_200),
                updatedAt: now.addingTimeInterval(-7_200),
                title: "Public Entry",
                body: "This is a public entry.",
                visibility: .public
            )
        ]
    }

    func fetchEntries() -> [Entry] {
        entries.sorted { $0.createdAt > $1.createdAt }
    }

    @discardableResult
    func addEntry(_ entry: Entry) -> Bool {
        entries.append(entry)
        return true
    }

    @discardableResult
    func updateEntry(_ entry: Entry) -> Bool {
        guard let index = entries.firstIndex(where: { $0.id == entry.id }) else { return false }
        entries[index] = entry
        return true
    }

    @discardableResult
    func deleteEntry(withId id: UUID) -> Bool {
        let before = entries.count
        entries.removeAll { $0.id == id }
        return entries.count != before
    }

    func fetchPublicFeed() -> [Entry] {
        entries
            .filter { $0.visibility == .public }
            .sorted { $0.createdAt > $1.createdAt }
    }

    func fetchGroupFeed(groupId: UUID) -> [Entry] {
        entries
            .filter { $0.visibility == .group && $0.groupId == groupId }
            .sorted { $0.createdAt > $1.createdAt }
    }

    func fetchRecentEntries(limit: Int = 7) -> [Entry] {
        Array(fetchEntries().prefix(limit))
    }

    var groupEntries: [Entry] {
        entries
            .filter { $0.visibility == .group }
            .sorted { $0.createdAt > $1.createdAt }
    }

    var publicEntries: [Entry] {
        fetchPublicFeed()
    }
}
