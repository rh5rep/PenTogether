import CoreData
import Foundation
import SwiftUI
import UIKit

struct UserProfile: Identifiable, Hashable {
    let userID: UUID
    var displayName: String?
    var avatarURLString: String?

    var id: UUID { userID }

    var avatarURL: URL? {
        guard let avatarURLString else { return nil }
        return URL(string: avatarURLString)
    }
}

struct GroupTransferCandidate: Identifiable, Hashable {
    let id: UUID
    let role: GroupRole
}

@MainActor
final class AppStore: ObservableObject {
    @Published private(set) var entries: [Entry] = []
    @Published private(set) var groups: [Group] = []
    @Published private(set) var profilesByUserID: [UUID: UserProfile] = [:]
    @Published private(set) var reminderSettings: ReminderSettings = ReminderSettings()
    @Published private(set) var autoSyncIntervalSeconds: Int = 30
    @Published private(set) var isSupabaseConnected = false
    @Published private(set) var supabaseStatus = "Supabase not configured"
    @Published private(set) var isAuthenticated = false
    @Published private(set) var currentUserEmail: String?
    @Published var isAuthenticating = false
    @Published var authErrorMessage: String?
    @Published var groupActionMessage: String?
    @Published private(set) var transferCandidatesByGroup: [UUID: [GroupTransferCandidate]] = [:]

    private let fileManager = FileManager.default
    private let baseDirectoryURL: URL
    private let imagesDirectoryURL: URL
    private let reminderDefaultsKey = "pentogether.reminder.settings"
    private let autoSyncDefaultsKey = "pentogether.supabase.autosync.seconds"
    private let supabaseClient: SupabaseClient?
    private var pendingInviteCode: String?
    private var autoSyncTask: Task<Void, Never>?
    private var realtimeSyncDebounceTask: Task<Void, Never>?
#if DEBUG
    private var warnedNonCanonicalGroupIDs: Set<UUID> = []
#endif

    private let persistentContainer: NSPersistentContainer
    private var context: NSManagedObjectContext { persistentContainer.viewContext }

    init(inMemory: Bool = false) {
        supabaseClient = inMemory ? nil : SupabaseClient()

        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        baseDirectoryURL = appSupport.appendingPathComponent("PenTogether", isDirectory: true)
        imagesDirectoryURL = baseDirectoryURL.appendingPathComponent("Images", isDirectory: true)

        Self.prepareDirectories(fileManager: fileManager, baseDirectoryURL: baseDirectoryURL, imagesDirectoryURL: imagesDirectoryURL)

        persistentContainer = NSPersistentContainer(name: "PenTogetherModel", managedObjectModel: Self.makeModel())

        let description = NSPersistentStoreDescription()
        description.type = NSSQLiteStoreType
        description.url = inMemory ? URL(fileURLWithPath: "/dev/null") : baseDirectoryURL.appendingPathComponent("PenTogether.sqlite")
        description.shouldMigrateStoreAutomatically = true
        description.shouldInferMappingModelAutomatically = true
        persistentContainer.persistentStoreDescriptions = [description]

        var loadError: Error?
        let semaphore = DispatchSemaphore(value: 0)
        persistentContainer.loadPersistentStores { _, error in
            loadError = error
            semaphore.signal()
        }
        semaphore.wait()

        if let loadError {
            fatalError("Core Data store failed to load: \(loadError)")
        }

        persistentContainer.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        persistentContainer.viewContext.automaticallyMergesChangesFromParent = true

        loadReminderSettings()
        loadAutoSyncInterval()
        fetchGroups()
        fetchEntries()

        if supabaseClient == nil {
            isAuthenticated = true
            isSupabaseConnected = false
            supabaseStatus = "Local-only mode"
            seedIfNeeded()
        } else if let supabaseClient {
            Task {
                await connectAndSync(using: supabaseClient)
            }
        }
    }

    var usesSupabase: Bool {
        supabaseClient != nil
    }

    var shouldShowAuth: Bool {
        usesSupabase && !isAuthenticated
    }

    var recentEntries: [Entry] {
        let cutoff = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date.distantPast
        return entries
            .filter { $0.createdAt >= cutoff }
            .sorted { $0.createdAt > $1.createdAt }
    }

    var groupFeedEntries: [Entry] {
        entries
            .filter { $0.visibility == .group || $0.visibility == .friends }
            .sorted { $0.createdAt > $1.createdAt }
    }

    var publicFeedEntries: [Entry] {
        entries
            .filter { $0.visibility == .public }
            .sorted { $0.createdAt > $1.createdAt }
    }

    var privateEntries: [Entry] {
        entries
            .filter { $0.visibility == .private }
            .sorted { $0.createdAt > $1.createdAt }
    }

    func entries(on date: Date) -> [Entry] {
        entries
            .filter { Calendar.current.isDate($0.createdAt, inSameDayAs: date) }
            .sorted { $0.createdAt > $1.createdAt }
    }

    func groupName(for groupId: UUID?) -> String {
        guard let groupId else { return "No Group" }
        return groups.first(where: { $0.id == groupId })?.name ?? "Unknown Group"
    }

    func posterLabel(for entry: Entry) -> String {
        profileDisplayName(for: entry.ownerID)
    }

    func profileDisplayName(for userID: UUID?) -> String {
        guard let userID else { return supabaseClient == nil ? "You" : "Unknown" }
        if userID == supabaseClient?.currentUserID {
            return "You"
        }
        if let displayName = profilesByUserID[userID]?.displayName,
           !displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return displayName
        }
        return String(userID.uuidString.prefix(8))
    }

    func profileAvatarURL(for userID: UUID?) -> URL? {
        guard let userID else { return nil }
        return profilesByUserID[userID]?.avatarURL
    }

    var currentUserProfile: UserProfile? {
        guard let currentUserID = supabaseClient?.currentUserID else { return nil }
        return profilesByUserID[currentUserID]
    }

    func inviteCode(for group: Group) -> String {
        group.inviteCode ?? "Syncing from server..."
    }

    func inviteMessage(for group: Group) -> String {
        let code = inviteCode(for: group)
        if let link = inviteURL(forCode: code), group.inviteCode != nil {
            return "Join my Pen Together group \"\(group.name)\".\nInvite code: \(code)\n\(link.absoluteString)"
        }
        return "Join my Pen Together group \"\(group.name)\".\nInvite code: \(code)"
    }

    func isOwner(of group: Group) -> Bool {
        if group.currentUserRole == .owner {
            return true
        }
        guard let currentUserID = supabaseClient?.currentUserID else { return false }
        return group.ownerID == currentUserID
    }

    func transferCandidates(for groupID: UUID) -> [GroupTransferCandidate] {
        transferCandidatesByGroup[groupID] ?? []
    }

    func inviteURL(forCode code: String) -> URL? {
        guard !code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        var components = URLComponents()
        components.scheme = "pentogether"
        components.host = "join"
        components.queryItems = [URLQueryItem(name: "code", value: code)]
        return components.url
    }

    func handleIncomingURL(_ url: URL) {
        guard url.scheme?.lowercased() == "pentogether",
              url.host?.lowercased() == "join",
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let code = components.queryItems?.first(where: { $0.name == "code" })?.value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !code.isEmpty else { return }

        if !isAuthenticated {
            pendingInviteCode = code
            groupActionMessage = "Sign in to join invite code \(code)."
            return
        }

        Task { await joinGroup(withInviteCode: code) }
    }

    func joinGroup(using inviteCode: String) {
        Task {
            await joinGroup(withInviteCode: inviteCode)
        }
    }

    func clearGroupActionMessage() {
        groupActionMessage = nil
    }

    func refreshFromSupabase() {
        guard let supabaseClient else { return }
        Task {
            await syncFromSupabase(using: supabaseClient)
        }
    }

    func signIn(email: String, password: String, createAccount: Bool) async {
        guard let supabaseClient else { return }
        isAuthenticating = true
        authErrorMessage = nil
        defer { isAuthenticating = false }

        do {
            if createAccount {
                try await supabaseClient.signUp(email: email, password: password)
            } else {
                try await supabaseClient.signIn(email: email, password: password)
            }

            isAuthenticated = true
            currentUserEmail = supabaseClient.currentUserEmail
            try? await supabaseClient.ensureProfile()
            await syncFromSupabase(using: supabaseClient)
            configureAutoSync()
            configureRealtime()
            await processPendingInviteIfNeeded()
        } catch {
            authErrorMessage = error.localizedDescription
            isAuthenticated = false
        }
    }

    func signOut() {
        guard let supabaseClient else { return }
        supabaseClient.stopRealtime()
        supabaseClient.signOut()
        isAuthenticated = false
        isSupabaseConnected = false
        currentUserEmail = nil
        supabaseStatus = "Signed out"
        pendingInviteCode = nil
        groupActionMessage = nil
        transferCandidatesByGroup = [:]
        profilesByUserID = [:]
        stopAutoSync()
        realtimeSyncDebounceTask?.cancel()
        realtimeSyncDebounceTask = nil
    }

    @discardableResult
    func addGroup(name: String, memberDisplayNames: [String]) -> Group {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let members = memberDisplayNames
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let localInviteCode = supabaseClient == nil ? generateInviteCode() : nil

        let groupID = UUID()
        let object = NSEntityDescription.insertNewObject(forEntityName: "GroupEntity", into: context)
        object.setValue(groupID, forKey: "id")
        object.setValue(cleanName, forKey: "name")
        object.setValue(localInviteCode, forKey: "inviteCode")
        object.setValue(Date(), forKey: "createdAt")
        object.setValue(encodeArray(members), forKey: "membersData")
        object.setValue(supabaseClient?.currentUserID, forKey: "ownerId")
        object.setValue(GroupRole.owner.rawValue, forKey: "currentUserRoleRaw")
        object.setValue(MembershipStatus.active.rawValue, forKey: "membershipStatusRaw")

        saveContext()
        fetchGroups()

        if let supabaseClient {
            Task {
                do {
                    logGroupCreate(
                        stage: "local_create",
                        localGroupID: groupID,
                        localInviteCode: localInviteCode,
                        serverGroupID: nil,
                        serverInviteCode: nil
                    )

                    let createdRemoteGroup = try await supabaseClient.createGroup(id: groupID, name: cleanName)
                    mergeRemoteGroups([createdRemoteGroup])
                    logGroupCreate(
                        stage: "server_create",
                        localGroupID: groupID,
                        localInviteCode: localInviteCode,
                        serverGroupID: createdRemoteGroup.id,
                        serverInviteCode: createdRemoteGroup.inviteCode
                    )

                    await syncFromSupabase(using: supabaseClient)
                } catch {
                    let message = error.localizedDescription
                    removeLocalGroup(groupID: groupID)
                    groupActionMessage = "Create group failed: \(message)"
                    if message.localizedCaseInsensitiveContains("row-level security"),
                       message.localizedCaseInsensitiveContains("group_memberships") {
                        supabaseStatus = "Supabase group sync failed: RLS policy blocked owner membership insert. Run migration 007_group_membership_actions.sql."
                    } else if message.localizedCaseInsensitiveContains("007_group_membership_actions.sql") {
                        supabaseStatus = "Supabase group sync failed: migration 007_group_membership_actions.sql is required."
                    } else {
                        supabaseStatus = "Supabase group sync failed: \(message)"
                    }
                }
            }
        }

        return Group(
            id: groupID,
            name: cleanName,
            memberDisplayNames: members,
            inviteCode: localInviteCode,
            ownerID: supabaseClient?.currentUserID,
            currentUserRole: .owner,
            membershipStatus: .active
        )
    }

    func inviteMembers(to groupID: UUID, names: [String]) {
        guard let object = fetchGroupObject(id: groupID) else { return }

        let existing = decodeArray(object.value(forKey: "membersData") as? Data)
        let merged = Array(Set(existing + names
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty })).sorted()

        object.setValue(encodeArray(merged), forKey: "membersData")
        saveContext()
        fetchGroups()
    }

    func loadTransferCandidates(for groupID: UUID) {
        guard let supabaseClient else {
            transferCandidatesByGroup[groupID] = []
            return
        }

        Task {
            do {
                let currentUserID = supabaseClient.currentUserID
                let members = try await supabaseClient.fetchGroupMembers(groupID: groupID)
                let candidates = members
                    .filter { $0.status == .active && $0.userID != currentUserID }
                    .map { GroupTransferCandidate(id: $0.userID, role: $0.role) }
                transferCandidatesByGroup[groupID] = candidates
            } catch {
                transferCandidatesByGroup[groupID] = []
                groupActionMessage = "Could not load members: \(error.localizedDescription)"
            }
        }
    }

    func leaveGroup(groupId: UUID) {
        if let supabaseClient {
            Task {
                do {
                    if let group = groups.first(where: { $0.id == groupId }),
                       isOwner(of: group) {
                        let members = try await supabaseClient.fetchGroupMembers(groupID: groupId)
                        if members.count <= 1 {
                            try await supabaseClient.deleteGroup(id: groupId)
                            await syncFromSupabase(using: supabaseClient)
                            groupActionMessage = "Group deleted because you were the only member."
                            return
                        }
                    }

                    try await supabaseClient.leaveGroup(id: groupId)
                    await syncFromSupabase(using: supabaseClient)
                    groupActionMessage = "You left the group."
                } catch {
                    groupActionMessage = "Leave failed: \(error.localizedDescription)"
                }
            }
            return
        }

        removeLocalGroup(groupID: groupId)
        groupActionMessage = "Group left locally."
    }

    func deleteGroup(groupId: UUID) {
        if let supabaseClient {
            Task {
                do {
                    try await supabaseClient.deleteGroup(id: groupId)
                    await syncFromSupabase(using: supabaseClient)
                    groupActionMessage = "Group deleted."
                } catch {
                    groupActionMessage = "Delete failed: \(error.localizedDescription)"
                }
            }
            return
        }

        removeLocalGroup(groupID: groupId)
        groupActionMessage = "Group deleted locally."
    }

    func transferGroupOwnership(groupId: UUID, newOwnerID: UUID) {
        guard let supabaseClient else {
            groupActionMessage = "Ownership transfer requires Supabase sign-in."
            return
        }

        Task {
            do {
                try await supabaseClient.transferGroupOwnership(groupID: groupId, newOwnerID: newOwnerID)
                await syncFromSupabase(using: supabaseClient)
                groupActionMessage = "Ownership transferred."
            } catch {
                groupActionMessage = "Transfer failed: \(error.localizedDescription)"
            }
        }
    }

    func addEntry(
        title: String?,
        body: String,
        visibility: Visibility,
        groupId: UUID?,
        revealAt: Date?,
        attachments: [UIImage],
        scannedPages: [UIImage]
    ) {
        if visibility == .group, groupId == nil {
            groupActionMessage = "Select a group before saving a group entry."
            return
        }

        let entryID = UUID()
        let now = Date()

        let attachmentPaths = persistImages(attachments, prefix: "attachment", entryId: entryID)
        let scannedPaths = persistImages(scannedPages, prefix: "scan", entryId: entryID)

        let object = NSEntityDescription.insertNewObject(forEntityName: "EntryEntity", into: context)
        object.setValue(entryID, forKey: "id")
        object.setValue(supabaseClient?.currentUserID, forKey: "ownerId")
        object.setValue(now, forKey: "createdAt")
        object.setValue(now, forKey: "updatedAt")
        object.setValue(title?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty, forKey: "title")
        object.setValue(body.trimmingCharacters(in: .whitespacesAndNewlines), forKey: "body")
        object.setValue(visibility.rawValue, forKey: "visibilityRaw")
        object.setValue(visibility == .group ? groupId : nil, forKey: "groupId")
        object.setValue(revealAt, forKey: "revealAt")
        object.setValue(encodeArray(attachmentPaths), forKey: "attachmentsData")
        object.setValue(encodeArray(scannedPaths), forKey: "scannedData")

        saveContext()
        fetchEntries()

        if let newEntry = entries.first(where: { $0.id == entryID }) {
            NotificationService.shared.scheduleRevealNotification(for: newEntry)
        }

        if let supabaseClient {
            let cleanTitle = title?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
            let cleanBody = body.trimmingCharacters(in: .whitespacesAndNewlines)

            Task {
                do {
                    try await supabaseClient.createEntry(
                        id: entryID,
                        title: cleanTitle,
                        body: cleanBody,
                        visibility: visibility,
                        groupId: visibility == .group ? groupId : nil,
                        revealAt: revealAt,
                        attachmentLocalPaths: attachmentPaths,
                        scannedLocalPaths: scannedPaths
                    )
                    await syncFromSupabase(using: supabaseClient)
                } catch {
                    supabaseStatus = "Supabase entry sync failed: \(error.localizedDescription)"
                }
            }
        }
    }

    func deleteEntry(_ entry: Entry) {
        let request = NSFetchRequest<NSManagedObject>(entityName: "EntryEntity")
        request.predicate = NSPredicate(format: "id == %@", entry.id as CVarArg)

        if let object = try? context.fetch(request).first {
            context.delete(object)
        }

        for path in entry.attachments + entry.scannedPages {
            try? fileManager.removeItem(atPath: path)
        }

        saveContext()
        fetchEntries()

        if let supabaseClient {
            Task {
                do {
                    try await supabaseClient.deleteEntry(id: entry.id)
                } catch {
                    supabaseStatus = "Supabase entry delete failed: \(error.localizedDescription)"
                }
            }
        }
    }

    func updateReminderSettings(_ newSettings: ReminderSettings) {
        reminderSettings = newSettings
        persistReminderSettings()
    }

    func updateCurrentUserProfile(displayName: String, avatarImage: UIImage?) {
        guard let supabaseClient else {
            groupActionMessage = "Supabase is not configured."
            return
        }

        Task {
            do {
                let profile = try await supabaseClient.updateProfile(
                    displayName: displayName,
                    avatarImage: avatarImage
                )
                profilesByUserID[profile.userID] = profile
                supabaseStatus = "Profile updated."
            } catch {
                supabaseStatus = "Profile update failed: \(error.localizedDescription)"
            }
        }
    }

    func updateAutoSyncInterval(seconds: Int) {
        autoSyncIntervalSeconds = seconds
        UserDefaults.standard.set(seconds, forKey: autoSyncDefaultsKey)
        configureAutoSync()
    }

    func resetAllSupabaseData() {
        guard let supabaseClient else {
            groupActionMessage = "Supabase is not configured."
            return
        }

        Task {
            do {
                try await supabaseClient.resetAllData()
                await syncFromSupabase(using: supabaseClient)
                supabaseStatus = "Supabase prototype data reset complete."
            } catch {
                supabaseStatus = "Reset failed: \(error.localizedDescription)"
            }
        }
    }

    func clearAllEntries() {
        for path in entries.flatMap({ $0.attachments + $0.scannedPages }) {
            try? fileManager.removeItem(atPath: path)
        }

        let request = NSFetchRequest<NSFetchRequestResult>(entityName: "EntryEntity")
        let deleteRequest = NSBatchDeleteRequest(fetchRequest: request)
        _ = try? context.execute(deleteRequest)

        saveContext()
        fetchEntries()
    }

    private func connectAndSync(using client: SupabaseClient) async {
        let connected = await client.bootstrap()
        isSupabaseConnected = connected
        isAuthenticated = connected
        currentUserEmail = connected ? client.currentUserEmail : nil
        supabaseStatus = connected ? "Supabase connected" : "Supabase configured but not authenticated"

        guard connected else { return }
        try? await client.ensureProfile()
        await syncFromSupabase(using: client)
        configureAutoSync()
        configureRealtime()
    }

    private func syncFromSupabase(using client: SupabaseClient) async {
        do {
            let remoteGroups = try await client.fetchGroups()
            let remoteEntries = try await client.fetchEntries()
            pruneLocalGroups(keeping: Set(remoteGroups.map(\.id)))
            pruneLocalEntries(keeping: Set(remoteEntries.map(\.id)))
            mergeRemoteGroups(remoteGroups)
            mergeRemoteEntries(remoteEntries)
            let profileIDs = Set(remoteEntries.compactMap(\.ownerID)).union([client.currentUserID].compactMap { $0 })
            await refreshProfiles(using: client, userIDs: profileIDs)
            supabaseStatus = "Supabase synced \(Date().formatted(date: .omitted, time: .shortened))"
            isSupabaseConnected = true
            isAuthenticated = true
            currentUserEmail = client.currentUserEmail
        } catch {
            supabaseStatus = "Supabase sync failed: \(error.localizedDescription)"
            isSupabaseConnected = false
        }
    }

    private func joinGroup(withInviteCode code: String) async {
        let normalizedCode = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !normalizedCode.isEmpty else {
            groupActionMessage = "Enter a valid invite code."
            return
        }

        guard let supabaseClient else {
            groupActionMessage = "Invite code joins require Supabase sign-in."
            return
        }

        guard isAuthenticated else {
            pendingInviteCode = normalizedCode
            groupActionMessage = "Sign in to join invite code \(normalizedCode)."
            return
        }

        do {
            let groupID = try await supabaseClient.joinGroupByCode(normalizedCode)
            await syncFromSupabase(using: supabaseClient)
            if let group = groups.first(where: { $0.id == groupID }) {
                groupActionMessage = "Joined \(group.name)."
            } else {
                groupActionMessage = "Group joined successfully."
            }
        } catch {
            groupActionMessage = "Join failed: \(error.localizedDescription)"
        }
    }

    private func processPendingInviteIfNeeded() async {
        guard let code = pendingInviteCode else { return }
        pendingInviteCode = nil
        await joinGroup(withInviteCode: code)
    }

    private func refreshProfiles(using client: SupabaseClient, userIDs: Set<UUID>) async {
        guard !userIDs.isEmpty else { return }
        do {
            let profiles = try await client.fetchProfiles(userIDs: Array(userIDs))
            var merged = profilesByUserID
            for profile in profiles {
                merged[profile.userID] = profile.toUserProfile()
            }
            profilesByUserID = merged
        } catch {
            supabaseStatus = "Profile sync failed: \(error.localizedDescription)"
        }
    }

    private func mergeRemoteGroups(_ remoteGroups: [SupabaseRemoteGroup]) {
        for remote in remoteGroups {
            let currentUserID = supabaseClient?.currentUserID
            if let object = fetchGroupObject(id: remote.id) {
                let existingOwnerID = object.value(forKey: "ownerId") as? UUID
                let existingRoleRaw = object.value(forKey: "currentUserRoleRaw") as? String
                let existingStatusRaw = object.value(forKey: "membershipStatusRaw") as? String
                var resolvedOwnerID = remote.ownerID ?? existingOwnerID
                let resolvedRoleRaw = remote.currentUserRole?.rawValue
                    ?? existingRoleRaw
                    ?? ((resolvedOwnerID == currentUserID) ? GroupRole.owner.rawValue : nil)
                if resolvedOwnerID == nil, resolvedRoleRaw == GroupRole.owner.rawValue {
                    resolvedOwnerID = currentUserID
                }
                let resolvedStatusRaw = remote.membershipStatus?.rawValue
                    ?? existingStatusRaw
                    ?? ((resolvedRoleRaw == GroupRole.owner.rawValue) ? MembershipStatus.active.rawValue : nil)

                object.setValue(remote.name, forKey: "name")
                object.setValue(remote.inviteCode, forKey: "inviteCode")
                object.setValue(remote.createdAt, forKey: "createdAt")
                object.setValue(resolvedOwnerID, forKey: "ownerId")
                object.setValue(resolvedRoleRaw, forKey: "currentUserRoleRaw")
                object.setValue(resolvedStatusRaw, forKey: "membershipStatusRaw")
            } else {
                var resolvedOwnerID = remote.ownerID
                let resolvedRoleRaw = remote.currentUserRole?.rawValue
                    ?? ((resolvedOwnerID == currentUserID) ? GroupRole.owner.rawValue : nil)
                if resolvedOwnerID == nil, resolvedRoleRaw == GroupRole.owner.rawValue {
                    resolvedOwnerID = currentUserID
                }
                let resolvedStatusRaw = remote.membershipStatus?.rawValue
                    ?? ((resolvedRoleRaw == GroupRole.owner.rawValue) ? MembershipStatus.active.rawValue : nil)

                let object = NSEntityDescription.insertNewObject(forEntityName: "GroupEntity", into: context)
                object.setValue(remote.id, forKey: "id")
                object.setValue(remote.name, forKey: "name")
                object.setValue(remote.inviteCode, forKey: "inviteCode")
                object.setValue(remote.createdAt, forKey: "createdAt")
                object.setValue(resolvedOwnerID, forKey: "ownerId")
                object.setValue(resolvedRoleRaw, forKey: "currentUserRoleRaw")
                object.setValue(resolvedStatusRaw, forKey: "membershipStatusRaw")
                object.setValue(encodeArray([]), forKey: "membersData")
            }

            warnIfInviteCodeIsNonCanonical(groupID: remote.id, inviteCode: remote.inviteCode, source: "Supabase merge")
        }

        saveContext()
        fetchGroups()
    }

    private func mergeRemoteEntries(_ remoteEntries: [SupabaseRemoteEntry]) {
        for remote in remoteEntries {
            let object = fetchEntryObject(id: remote.id) ?? NSEntityDescription.insertNewObject(forEntityName: "EntryEntity", into: context)

            let existingAttachmentData = object.value(forKey: "attachmentsData") as? Data
            let existingScannedData = object.value(forKey: "scannedData") as? Data
            let existingAttachments = decodeArray(existingAttachmentData)
            let existingScans = decodeArray(existingScannedData)
            let keepLocalMedia = remote.ownerID != nil && remote.ownerID == supabaseClient?.currentUserID
            let mergedAttachments = mergeMediaReferences(
                existing: existingAttachments,
                remote: remote.attachments,
                keepExistingLocal: keepLocalMedia
            )
            let mergedScans = mergeMediaReferences(
                existing: existingScans,
                remote: remote.scannedPages,
                keepExistingLocal: keepLocalMedia
            )

            object.setValue(remote.id, forKey: "id")
            object.setValue(remote.ownerID, forKey: "ownerId")
            object.setValue(remote.createdAt, forKey: "createdAt")
            object.setValue(remote.updatedAt, forKey: "updatedAt")
            object.setValue(remote.title, forKey: "title")
            object.setValue(remote.body, forKey: "body")
            object.setValue(remote.visibility.rawValue, forKey: "visibilityRaw")
            object.setValue(remote.groupId, forKey: "groupId")
            object.setValue(remote.revealAt, forKey: "revealAt")
            object.setValue(encodeArray(mergedAttachments), forKey: "attachmentsData")
            object.setValue(encodeArray(mergedScans), forKey: "scannedData")
        }

        saveContext()
        fetchEntries()
    }

    private func fetchEntries() {
        let request = NSFetchRequest<NSManagedObject>(entityName: "EntryEntity")
        request.sortDescriptors = [NSSortDescriptor(key: "createdAt", ascending: false)]

        guard let results = try? context.fetch(request) else {
            entries = []
            return
        }

        entries = results.map { object in
            Entry(
                id: object.value(forKey: "id") as? UUID ?? UUID(),
                ownerID: object.value(forKey: "ownerId") as? UUID,
                createdAt: object.value(forKey: "createdAt") as? Date ?? Date(),
                updatedAt: object.value(forKey: "updatedAt") as? Date ?? Date(),
                title: object.value(forKey: "title") as? String,
                body: object.value(forKey: "body") as? String ?? "",
                visibility: Visibility(rawValue: object.value(forKey: "visibilityRaw") as? String ?? "private") ?? .private,
                groupId: object.value(forKey: "groupId") as? UUID,
                revealAt: object.value(forKey: "revealAt") as? Date,
                attachments: decodeArray(object.value(forKey: "attachmentsData") as? Data),
                scannedPages: decodeArray(object.value(forKey: "scannedData") as? Data),
                tags: nil
            )
        }
    }

    private func fetchGroups() {
        let request = NSFetchRequest<NSManagedObject>(entityName: "GroupEntity")
        request.sortDescriptors = [NSSortDescriptor(key: "createdAt", ascending: true)]

        guard let results = try? context.fetch(request) else {
            groups = []
            return
        }

        groups = results.map { object in
            Group(
                id: object.value(forKey: "id") as? UUID ?? UUID(),
                name: object.value(forKey: "name") as? String ?? "Untitled Group",
                memberDisplayNames: decodeArray(object.value(forKey: "membersData") as? Data),
                inviteCode: object.value(forKey: "inviteCode") as? String,
                createdAt: object.value(forKey: "createdAt") as? Date ?? Date(),
                ownerID: object.value(forKey: "ownerId") as? UUID,
                currentUserRole: GroupRole(rawValue: object.value(forKey: "currentUserRoleRaw") as? String ?? ""),
                membershipStatus: MembershipStatus(rawValue: object.value(forKey: "membershipStatusRaw") as? String ?? "")
            )
        }

        for group in groups {
            warnIfInviteCodeIsNonCanonical(groupID: group.id, inviteCode: group.inviteCode, source: "Local cache")
        }
    }

    private func fetchGroupObject(id: UUID) -> NSManagedObject? {
        let request = NSFetchRequest<NSManagedObject>(entityName: "GroupEntity")
        request.fetchLimit = 1
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        return try? context.fetch(request).first
    }

    private func fetchEntryObject(id: UUID) -> NSManagedObject? {
        let request = NSFetchRequest<NSManagedObject>(entityName: "EntryEntity")
        request.fetchLimit = 1
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        return try? context.fetch(request).first
    }

    private func removeLocalGroup(groupID: UUID) {
        if let object = fetchGroupObject(id: groupID) {
            context.delete(object)
        }

        let request = NSFetchRequest<NSManagedObject>(entityName: "EntryEntity")
        request.predicate = NSPredicate(format: "groupId == %@", groupID as CVarArg)

        if let matches = try? context.fetch(request) {
            for entry in matches {
                entry.setValue(nil, forKey: "groupId")
                entry.setValue(Visibility.private.rawValue, forKey: "visibilityRaw")
            }
        }

        transferCandidatesByGroup[groupID] = nil
        saveContext()
        fetchGroups()
        fetchEntries()
    }

    private func pruneLocalGroups(keeping remoteIDs: Set<UUID>) {
        let request = NSFetchRequest<NSManagedObject>(entityName: "GroupEntity")
        if let localGroups = try? context.fetch(request) {
            for object in localGroups {
                guard let id = object.value(forKey: "id") as? UUID else { continue }
                if !remoteIDs.contains(id) {
                    context.delete(object)
                    transferCandidatesByGroup[id] = nil
                }
            }
        }
    }

    private func pruneLocalEntries(keeping remoteIDs: Set<UUID>) {
        let request = NSFetchRequest<NSManagedObject>(entityName: "EntryEntity")
        if let localEntries = try? context.fetch(request) {
            for object in localEntries {
                guard let id = object.value(forKey: "id") as? UUID else { continue }
                if !remoteIDs.contains(id) {
                    context.delete(object)
                }
            }
        }
    }

    private static func prepareDirectories(fileManager: FileManager, baseDirectoryURL: URL, imagesDirectoryURL: URL) {
        do {
            try fileManager.createDirectory(at: baseDirectoryURL, withIntermediateDirectories: true)
            try fileManager.createDirectory(at: imagesDirectoryURL, withIntermediateDirectories: true)
        } catch {
            print("Failed to create storage directories: \(error)")
        }
    }

    private func seedIfNeeded() {
        let groupCount = count(for: "GroupEntity")
        let entryCount = count(for: "EntryEntity")
        var seeded = false

        if groupCount == 0 {
            let groupObjects: [(String, [String])] = [
                ("Family", ["Mom", "Dad", "Mia"]),
                ("Friends", ["Alex", "Jordan", "Taylor"])
            ]

            for group in groupObjects {
                let object = NSEntityDescription.insertNewObject(forEntityName: "GroupEntity", into: context)
                object.setValue(UUID(), forKey: "id")
                object.setValue(group.0, forKey: "name")
                object.setValue(generateInviteCode(), forKey: "inviteCode")
                object.setValue(Date(), forKey: "createdAt")
                object.setValue(nil, forKey: "ownerId")
                object.setValue(GroupRole.owner.rawValue, forKey: "currentUserRoleRaw")
                object.setValue(MembershipStatus.active.rawValue, forKey: "membershipStatusRaw")
                object.setValue(encodeArray(group.1), forKey: "membersData")
            }
            seeded = true
        }

        if entryCount == 0 {
            let firstGroupID = fetchGroupObjectList().first?.value(forKey: "id") as? UUID
            let now = Date()

            let samples: [Entry] = [
                Entry(
                    createdAt: now.addingTimeInterval(-86_400),
                    updatedAt: now.addingTimeInterval(-86_400),
                    title: "Welcome to Pen Together",
                    body: "Write private thoughts, share with groups, or publish to the global feed.",
                    visibility: .private
                ),
                Entry(
                    createdAt: now.addingTimeInterval(-18_000),
                    updatedAt: now.addingTimeInterval(-18_000),
                    title: "Family update",
                    body: "Game night this weekend?",
                    visibility: .group,
                    groupId: firstGroupID
                ),
                Entry(
                    createdAt: now.addingTimeInterval(-7_200),
                    updatedAt: now.addingTimeInterval(-7_200),
                    title: "Global reflection",
                    body: "A calm note for everyone in the Pen Together community.",
                    visibility: .public,
                    revealAt: now.addingTimeInterval(3_600)
                )
            ]

            for sample in samples {
                let object = NSEntityDescription.insertNewObject(forEntityName: "EntryEntity", into: context)
                object.setValue(sample.id, forKey: "id")
                object.setValue(nil, forKey: "ownerId")
                object.setValue(sample.createdAt, forKey: "createdAt")
                object.setValue(sample.updatedAt, forKey: "updatedAt")
                object.setValue(sample.title, forKey: "title")
                object.setValue(sample.body, forKey: "body")
                object.setValue(sample.visibility.rawValue, forKey: "visibilityRaw")
                object.setValue(sample.groupId, forKey: "groupId")
                object.setValue(sample.revealAt, forKey: "revealAt")
                object.setValue(encodeArray(sample.attachments), forKey: "attachmentsData")
                object.setValue(encodeArray(sample.scannedPages), forKey: "scannedData")
            }
            seeded = true
        }

        if seeded {
            saveContext()
            fetchGroups()
            fetchEntries()
        }
    }

    private func fetchGroupObjectList() -> [NSManagedObject] {
        let request = NSFetchRequest<NSManagedObject>(entityName: "GroupEntity")
        request.sortDescriptors = [NSSortDescriptor(key: "createdAt", ascending: true)]
        return (try? context.fetch(request)) ?? []
    }

    private func count(for entityName: String) -> Int {
        let request = NSFetchRequest<NSFetchRequestResult>(entityName: entityName)
        return (try? context.count(for: request)) ?? 0
    }

    private func saveContext() {
        guard context.hasChanges else { return }
        do {
            try context.save()
        } catch {
            print("Failed to save context: \(error)")
        }
    }

    private func encodeArray(_ array: [String]) -> Data? {
        try? JSONEncoder().encode(array)
    }

    private func decodeArray(_ data: Data?) -> [String] {
        guard let data else { return [] }
        return (try? JSONDecoder().decode([String].self, from: data)) ?? []
    }

    private func mergeMediaReferences(existing: [String], remote: [String], keepExistingLocal: Bool) -> [String] {
        if keepExistingLocal {
            return uniquePreservingOrder(existing + remote)
        }
        if remote.isEmpty {
            return existing
        }
        return uniquePreservingOrder(remote)
    }

    private func uniquePreservingOrder(_ values: [String]) -> [String] {
        var seen: Set<String> = []
        var ordered: [String] = []
        for value in values {
            if seen.insert(value).inserted {
                ordered.append(value)
            }
        }
        return ordered
    }

    private func persistImages(_ images: [UIImage], prefix: String, entryId: UUID) -> [String] {
        var paths: [String] = []

        for (index, image) in images.enumerated() {
            guard let data = image.jpegData(compressionQuality: 0.85) else { continue }
            let fileURL = imagesDirectoryURL.appendingPathComponent("\(prefix)-\(entryId.uuidString)-\(index).jpg")
            do {
                try data.write(to: fileURL)
                paths.append(fileURL.path)
            } catch {
                print("Failed to save image: \(error)")
            }
        }

        return paths
    }

    private func loadReminderSettings() {
        guard let data = UserDefaults.standard.data(forKey: reminderDefaultsKey),
              let settings = try? JSONDecoder().decode(ReminderSettings.self, from: data) else {
            return
        }
        reminderSettings = settings
    }

    private func loadAutoSyncInterval() {
        if UserDefaults.standard.object(forKey: autoSyncDefaultsKey) == nil {
            autoSyncIntervalSeconds = 30
        } else {
            autoSyncIntervalSeconds = UserDefaults.standard.integer(forKey: autoSyncDefaultsKey)
        }
    }

    private func persistReminderSettings() {
        guard let data = try? JSONEncoder().encode(reminderSettings) else { return }
        UserDefaults.standard.set(data, forKey: reminderDefaultsKey)
    }

    private func configureAutoSync() {
        stopAutoSync()

        guard autoSyncIntervalSeconds > 0,
              let supabaseClient,
              isAuthenticated else { return }

        let interval = UInt64(autoSyncIntervalSeconds)
        autoSyncTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: interval * 1_000_000_000)
                guard let self else { return }
                await self.syncFromSupabase(using: supabaseClient)
            }
        }
    }

    private func configureRealtime() {
        guard let supabaseClient, isAuthenticated else { return }
        supabaseClient.startRealtime { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.realtimeSyncDebounceTask?.cancel()
                self.realtimeSyncDebounceTask = Task { [weak self] in
                    try? await Task.sleep(nanoseconds: 1_200_000_000)
                    guard let self else { return }
                    await self.syncFromSupabase(using: supabaseClient)
                }
            }
        }
    }

    private func stopAutoSync() {
        autoSyncTask?.cancel()
        autoSyncTask = nil
    }

    private func generateInviteCode(length: Int = 10) -> String {
        let charset = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        return String((0..<length).compactMap { _ in charset.randomElement() })
    }

    private func logGroupCreate(
        stage: String,
        localGroupID: UUID,
        localInviteCode: String?,
        serverGroupID: UUID?,
        serverInviteCode: String?
    ) {
#if DEBUG
        print(
            """
            [GroupInviteDebug][\(stage)] local.id=\(localGroupID.uuidString) local.invite=\(localInviteCode ?? "nil") \
            server.id=\(serverGroupID?.uuidString ?? "nil") server.invite=\(serverInviteCode ?? "nil")
            """
        )
#endif
    }

    private func warnIfInviteCodeIsNonCanonical(groupID: UUID, inviteCode: String?, source: String) {
#if DEBUG
        guard supabaseClient != nil else { return }
        guard let inviteCode else { return }
        let normalized = inviteCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let isHexLike = normalized.range(of: "^[A-F0-9]{10}$", options: .regularExpression) != nil
        guard !isHexLike else { return }
        guard !warnedNonCanonicalGroupIDs.contains(groupID) else { return }
        warnedNonCanonicalGroupIDs.insert(groupID)
        groupActionMessage = "Debug warning: group code '\(normalized)' is non-hex (\(source))."
        print("[GroupInviteDebug][warning] non-canonical invite code \(normalized) group.id=\(groupID.uuidString) source=\(source)")
#endif
    }

    private static func makeModel() -> NSManagedObjectModel {
        let model = NSManagedObjectModel()

        let entryEntity = NSEntityDescription()
        entryEntity.name = "EntryEntity"
        entryEntity.managedObjectClassName = "NSManagedObject"

        entryEntity.properties = [
            attribute(name: "id", type: .UUIDAttributeType),
            attribute(name: "ownerId", type: .UUIDAttributeType, isOptional: true),
            attribute(name: "createdAt", type: .dateAttributeType),
            attribute(name: "updatedAt", type: .dateAttributeType),
            attribute(name: "title", type: .stringAttributeType, isOptional: true),
            attribute(name: "body", type: .stringAttributeType),
            attribute(name: "visibilityRaw", type: .stringAttributeType),
            attribute(name: "groupId", type: .UUIDAttributeType, isOptional: true),
            attribute(name: "revealAt", type: .dateAttributeType, isOptional: true),
            attribute(name: "attachmentsData", type: .binaryDataAttributeType, isOptional: true),
            attribute(name: "scannedData", type: .binaryDataAttributeType, isOptional: true)
        ]

        let groupEntity = NSEntityDescription()
        groupEntity.name = "GroupEntity"
        groupEntity.managedObjectClassName = "NSManagedObject"
        groupEntity.properties = [
            attribute(name: "id", type: .UUIDAttributeType),
            attribute(name: "name", type: .stringAttributeType),
            attribute(name: "inviteCode", type: .stringAttributeType, isOptional: true),
            attribute(name: "createdAt", type: .dateAttributeType),
            attribute(name: "ownerId", type: .UUIDAttributeType, isOptional: true),
            attribute(name: "currentUserRoleRaw", type: .stringAttributeType, isOptional: true),
            attribute(name: "membershipStatusRaw", type: .stringAttributeType, isOptional: true),
            attribute(name: "membersData", type: .binaryDataAttributeType, isOptional: true)
        ]

        model.entities = [entryEntity, groupEntity]
        return model
    }

    private static func attribute(name: String, type: NSAttributeType, isOptional: Bool = false) -> NSAttributeDescription {
        let attribute = NSAttributeDescription()
        attribute.name = name
        attribute.attributeType = type
        attribute.isOptional = isOptional
        return attribute
    }
}

private extension String {
    var nilIfEmpty: String? {
        isEmpty ? nil : self
    }
}
