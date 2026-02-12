import Foundation

protocol SocialFeedService {
    func fetchEntries() -> [Entry]
    @discardableResult func addEntry(_ entry: Entry) -> Bool
    @discardableResult func updateEntry(_ entry: Entry) -> Bool
    @discardableResult func deleteEntry(withId id: UUID) -> Bool
    func fetchPublicFeed() -> [Entry]
    func fetchGroupFeed(groupId: UUID) -> [Entry]
}
