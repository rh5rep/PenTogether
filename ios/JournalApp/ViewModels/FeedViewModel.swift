import Foundation

@MainActor
final class FeedViewModel: ObservableObject {
    @Published private(set) var homeEntries: [Entry] = []
    @Published private(set) var globalEntries: [Entry] = []
    @Published private(set) var groupEntries: [UUID: [Entry]] = [:]
    @Published var isLoadingHome = false
    @Published var isLoadingGlobal = false
    @Published var errorMessage: String?

    private let service: SupabaseService
    private let pageSize = 20
    private var homeOffset = 0
    private var globalOffset = 0
    private var groupOffsets: [UUID: Int] = [:]

    init(service: SupabaseService) {
        self.service = service
    }

    func loadHomeFeed(reset: Bool) async {
        if reset {
            homeOffset = 0
            homeEntries = []
        }

        isLoadingHome = true
        defer { isLoadingHome = false }

        do {
            let page = try await service.fetchHomeFeed(limit: pageSize, offset: homeOffset)
            if reset {
                homeEntries = page
            } else {
                homeEntries.append(contentsOf: page)
            }
            homeOffset += page.count
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func loadGlobalFeed(reset: Bool) async {
        if reset {
            globalOffset = 0
            globalEntries = []
        }

        isLoadingGlobal = true
        defer { isLoadingGlobal = false }

        do {
            let page = try await service.fetchGlobalFeed(limit: pageSize, offset: globalOffset)
            if reset {
                globalEntries = page
            } else {
                globalEntries.append(contentsOf: page)
            }
            globalOffset += page.count
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func loadGroupFeed(groupID: UUID, reset: Bool) async {
        let offset = reset ? 0 : (groupOffsets[groupID] ?? 0)

        do {
            let page = try await service.fetchGroupFeed(groupID: groupID, limit: pageSize, offset: offset)
            if reset {
                groupEntries[groupID] = page
            } else {
                groupEntries[groupID, default: []].append(contentsOf: page)
            }
            groupOffsets[groupID] = offset + page.count
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func preloadAttachments(for entry: Entry) async -> [EntryAttachment] {
        do {
            return try await service.fetchAttachments(entryID: entry.id)
        } catch {
            return []
        }
    }

    func report(entryID: UUID, reason: String) async {
        do {
            try await service.report(entryID: entryID, reason: reason)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func block(userID: UUID) async {
        do {
            try await service.block(userID: userID)
            await loadHomeFeed(reset: true)
            await loadGlobalFeed(reset: true)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
