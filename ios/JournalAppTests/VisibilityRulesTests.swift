import XCTest
@testable import JournalApp

final class VisibilityRulesTests: XCTestCase {
    func testOwnerCanAlwaysViewContentBeforeReveal() {
        let owner = UUID()
        let reveal = Date().addingTimeInterval(3600)

        let canMetadata = VisibilityRules.canViewMetadata(
            viewerID: owner,
            entryOwnerID: owner,
            visibility: .private,
            isConnected: false,
            isGroupMember: false,
            isBlocked: false
        )

        let canContent = VisibilityRules.canViewContent(
            viewerID: owner,
            entryOwnerID: owner,
            canViewMetadata: canMetadata,
            revealAt: reveal,
            now: Date()
        )

        XCTAssertTrue(canMetadata)
        XCTAssertTrue(canContent)
    }

    func testFriendSeesPlaceholderBeforeReveal() {
        let owner = UUID()
        let friend = UUID()
        let now = Date()
        let reveal = now.addingTimeInterval(7200)

        let canMetadata = VisibilityRules.canViewMetadata(
            viewerID: friend,
            entryOwnerID: owner,
            visibility: .friends,
            isConnected: true,
            isGroupMember: false,
            isBlocked: false
        )

        let canContent = VisibilityRules.canViewContent(
            viewerID: friend,
            entryOwnerID: owner,
            canViewMetadata: canMetadata,
            revealAt: reveal,
            now: now
        )

        XCTAssertTrue(canMetadata)
        XCTAssertFalse(canContent)
    }

    func testPublicContentVisibleAfterReveal() {
        let owner = UUID()
        let viewer = UUID()
        let now = Date()
        let reveal = now.addingTimeInterval(-60)

        let canMetadata = VisibilityRules.canViewMetadata(
            viewerID: viewer,
            entryOwnerID: owner,
            visibility: .public,
            isConnected: false,
            isGroupMember: false,
            isBlocked: false
        )

        let canContent = VisibilityRules.canViewContent(
            viewerID: viewer,
            entryOwnerID: owner,
            canViewMetadata: canMetadata,
            revealAt: reveal,
            now: now
        )

        XCTAssertTrue(canMetadata)
        XCTAssertTrue(canContent)
    }

    func testBlockedUserCannotViewMetadata() {
        let owner = UUID()
        let viewer = UUID()

        let canMetadata = VisibilityRules.canViewMetadata(
            viewerID: viewer,
            entryOwnerID: owner,
            visibility: .public,
            isConnected: false,
            isGroupMember: false,
            isBlocked: true
        )

        XCTAssertFalse(canMetadata)
    }
}
