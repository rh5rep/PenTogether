import Foundation
import UIKit

struct SupabaseRemoteEntry {
    let id: UUID
    let ownerID: UUID?
    let createdAt: Date
    let updatedAt: Date
    let title: String?
    let body: String
    let visibility: Visibility
    let groupId: UUID?
    let revealAt: Date?
    let attachments: [String]
    let scannedPages: [String]
}

struct SupabaseRemoteGroup {
    let id: UUID
    let name: String
    let inviteCode: String?
    let createdAt: Date
    let ownerID: UUID?
    let currentUserRole: GroupRole?
    let membershipStatus: MembershipStatus?
}

struct SupabaseGroupMember {
    let userID: UUID
    let role: GroupRole
    let status: MembershipStatus
}

struct SupabaseUserProfile {
    let userID: UUID
    let displayName: String?
    let avatarURLString: String?

    func toUserProfile() -> UserProfile {
        UserProfile(userID: userID, displayName: displayName, avatarURLString: avatarURLString)
    }
}

final class SupabaseClient {
    private struct AuthSession: Codable {
        struct SessionUser: Codable {
            let id: UUID
            let email: String
        }

        let accessToken: String
        let refreshToken: String
        let expiresAt: Date
        let user: SessionUser
    }

    private struct TokenResponse: Decodable {
        struct TokenUser: Decodable {
            let id: UUID
            let email: String
        }

        let accessToken: String
        let refreshToken: String
        let expiresIn: Int
        let user: TokenUser

        private enum CodingKeys: String, CodingKey {
            case accessToken = "access_token"
            case refreshToken = "refresh_token"
            case expiresIn = "expires_in"
            case user
        }
    }

    private struct GroupRow: Decodable {
        let id: UUID
        let name: String
        let inviteCode: String?
        let createdAt: Date
        let ownerID: UUID?
        let roleRaw: String?
        let statusRaw: String?

        private enum CodingKeys: String, CodingKey {
            case id
            case name
            case inviteCode = "invite_code"
            case createdAt = "created_at"
            case ownerID = "owner_id"
            case roleRaw = "role"
            case statusRaw = "status"
        }

        func toRemote(defaultOwnerID: UUID?) -> SupabaseRemoteGroup {
            let resolvedOwnerID = ownerID ?? defaultOwnerID
            let resolvedRole = roleRaw.flatMap(GroupRole.init(rawValue:))
            let resolvedStatus = statusRaw.flatMap(MembershipStatus.init(rawValue:))

            return SupabaseRemoteGroup(
                id: id,
                name: name,
                inviteCode: inviteCode,
                createdAt: createdAt,
                ownerID: resolvedOwnerID,
                currentUserRole: resolvedRole,
                membershipStatus: resolvedStatus
            )
        }
    }

    private struct GroupMembershipRow: Decodable {
        let userID: UUID
        let roleRaw: String
        let statusRaw: String

        private enum CodingKeys: String, CodingKey {
            case userID = "user_id"
            case roleRaw = "role"
            case statusRaw = "status"
        }

        func toMember() -> SupabaseGroupMember? {
            guard let role = GroupRole(rawValue: roleRaw),
                  let status = MembershipStatus(rawValue: statusRaw) else {
                return nil
            }
            return SupabaseGroupMember(userID: userID, role: role, status: status)
        }
    }

    private struct AttachmentRow: Decodable {
        let entryID: UUID
        let storagePath: String
        let typeRaw: String

        private enum CodingKeys: String, CodingKey {
            case entryID = "entry_id"
            case storagePath = "storage_path"
            case typeRaw = "type"
        }
    }

    private struct ProfileRow: Decodable {
        let userID: UUID
        let displayName: String?
        let avatarPath: String?

        private enum CodingKeys: String, CodingKey {
            case userID = "user_id"
            case displayName = "display_name"
            case avatarPath = "avatar_path"
        }
    }

    private struct SignedURLResponse: Decodable {
        let signedURL: String

        private enum CodingKeys: String, CodingKey {
            case signedURL = "signedURL"
        }
    }

    private struct EntryRow: Decodable {
        let id: UUID
        let ownerID: UUID?
        let title: String?
        let bodyText: String?
        let visibilityRaw: String
        let revealAt: Date?
        let createdAt: Date
        let updatedAt: Date

        private enum CodingKeys: String, CodingKey {
            case id
            case ownerID = "owner_id"
            case title
            case bodyText = "body_text"
            case visibilityRaw = "visibility"
            case revealAt = "reveal_at"
            case createdAt = "created_at"
            case updatedAt = "updated_at"
        }

        func toRemote() -> SupabaseRemoteEntry {
            SupabaseRemoteEntry(
                id: id,
                ownerID: ownerID,
                createdAt: createdAt,
                updatedAt: updatedAt,
                title: title,
                body: bodyText ?? "",
                visibility: Visibility(rawValue: visibilityRaw) ?? .private,
                groupId: nil,
                revealAt: revealAt,
                attachments: [],
                scannedPages: []
            )
        }
    }

    private struct GroupTargetRow: Decodable {
        let entryID: UUID
        let groupID: UUID

        private enum CodingKeys: String, CodingKey {
            case entryID = "entry_id"
            case groupID = "group_id"
        }
    }

    private let config: SupabaseConfig
    private let urlSession: URLSession
    private let storage = UserDefaults.standard
    private let sessionStorageKey = "pentogether.supabase.session"

    private var currentSession: AuthSession?
    private var realtimeService: SupabaseRealtimeService?

    init?(bundle: Bundle = .main, urlSession: URLSession = .shared) {
        guard let config = SupabaseConfig.load(from: bundle) else {
            return nil
        }

        self.config = config
        self.urlSession = urlSession

        if let data = storage.data(forKey: sessionStorageKey),
           let decoded = try? JSONDecoder().decode(AuthSession.self, from: data) {
            self.currentSession = decoded
        }
    }

    var isConfigured: Bool {
        true
    }

    var hasSession: Bool {
        currentSession != nil
    }

    var currentUserEmail: String? {
        currentSession?.user.email
    }

    var currentUserID: UUID? {
        currentSession?.user.id
    }

    func bootstrap() async -> Bool {
        if let session = currentSession, session.expiresAt > Date().addingTimeInterval(60) {
            return true
        }

        guard config.hasDevCredentials,
              let email = config.devEmail,
              let password = config.devPassword else {
            currentSession = nil
            return false
        }

        do {
            try await signInInternal(email: email, password: password)
            return true
        } catch {
            currentSession = nil
            return false
        }
    }

    func signIn(email: String, password: String) async throws {
        try await signInInternal(email: email, password: password)
    }

    func signUp(email: String, password: String) async throws {
        let payload = ["email": email, "password": password]
        let request = try makeRequest(
            path: "/auth/v1/signup",
            method: "POST",
            bodyRaw: try JSONSerialization.data(withJSONObject: payload),
            authenticated: false
        )
        _ = try await sendRaw(request)
        try await signInInternal(email: email, password: password)
    }

    func signOut() {
        stopRealtime()
        currentSession = nil
        storage.removeObject(forKey: sessionStorageKey)
    }

    func fetchEntries() async throws -> [SupabaseRemoteEntry] {
        let query = [
            URLQueryItem(name: "select", value: "id,owner_id,title,body_text,visibility,reveal_at,created_at,updated_at"),
            URLQueryItem(name: "order", value: "created_at.desc"),
            URLQueryItem(name: "limit", value: "300")
        ]

        let rows: [EntryRow]
        do {
            let entriesRequest = try makeRequest(path: "/rest/v1/feed_entries_masked", query: query)
            rows = try await send(entriesRequest)
        } catch {
            let fallbackRequest = try makeRequest(path: "/rest/v1/entries", query: query)
            rows = try await send(fallbackRequest)
        }

        var mapped = rows.map { $0.toRemote() }

        let entryIDs = mapped
            .filter { $0.visibility == .group }
            .map(\.id)

        if !entryIDs.isEmpty {
            let idList = entryIDs.map(\.uuidString).joined(separator: ",")
            let targetQuery = [
                URLQueryItem(name: "select", value: "entry_id,group_id"),
                URLQueryItem(name: "entry_id", value: "in.(\(idList))")
            ]
            let targetsRequest = try makeRequest(path: "/rest/v1/entry_targets", query: targetQuery)
            let targetRows: [GroupTargetRow] = (try? await send(targetsRequest)) ?? []
            let groupMap = Dictionary(uniqueKeysWithValues: targetRows.map { ($0.entryID, $0.groupID) })

            mapped = mapped.map { entry in
                var mutable = entry
                mutable = SupabaseRemoteEntry(
                    id: mutable.id,
                    ownerID: mutable.ownerID,
                    createdAt: mutable.createdAt,
                    updatedAt: mutable.updatedAt,
                    title: mutable.title,
                    body: mutable.body,
                    visibility: mutable.visibility,
                    groupId: groupMap[mutable.id],
                    revealAt: mutable.revealAt,
                    attachments: mutable.attachments,
                    scannedPages: mutable.scannedPages
                )
                return mutable
            }
        }

        let viewerID = currentSession?.user.id
        let attachmentVisibleIDs = mapped.compactMap { entry -> UUID? in
            if let revealAt = entry.revealAt, revealAt > Date(), entry.ownerID != viewerID {
                return nil
            }
            return entry.id
        }

        if !attachmentVisibleIDs.isEmpty {
            let idList = attachmentVisibleIDs.map(\.uuidString).joined(separator: ",")
            let attachmentsQuery = [
                URLQueryItem(name: "select", value: "entry_id,storage_path,type"),
                URLQueryItem(name: "entry_id", value: "in.(\(idList))")
            ]
            let request = try makeRequest(path: "/rest/v1/entry_attachments", query: attachmentsQuery)
            let rows: [AttachmentRow] = (try? await send(request)) ?? []

            let uniquePaths = Array(Set(rows.map(\.storagePath)))
            var signedURLsByPath: [String: String] = [:]
            for storagePath in uniquePaths {
                if let signed = try? await signedStorageURL(bucket: "entry-media", path: storagePath, expiresIn: 3600) {
                    signedURLsByPath[storagePath] = signed
                }
            }

            var attachmentsByEntry: [UUID: (photos: [String], scans: [String])] = [:]
            for row in rows {
                guard let signedURL = signedURLsByPath[row.storagePath] else { continue }
                var existing = attachmentsByEntry[row.entryID] ?? ([], [])
                if row.typeRaw == "scan" {
                    existing.scans.append(signedURL)
                } else {
                    existing.photos.append(signedURL)
                }
                attachmentsByEntry[row.entryID] = existing
            }

            mapped = mapped.map { entry in
                let media = attachmentsByEntry[entry.id]
                return SupabaseRemoteEntry(
                    id: entry.id,
                    ownerID: entry.ownerID,
                    createdAt: entry.createdAt,
                    updatedAt: entry.updatedAt,
                    title: entry.title,
                    body: entry.body,
                    visibility: entry.visibility,
                    groupId: entry.groupId,
                    revealAt: entry.revealAt,
                    attachments: media?.photos ?? [],
                    scannedPages: media?.scans ?? []
                )
            }
        }

        return mapped
    }

    func fetchGroups() async throws -> [SupabaseRemoteGroup] {
        let rows: [GroupRow]
        do {
            let request = try makeRequest(path: "/rest/v1/rpc/get_my_groups", method: "POST", bodyRaw: Data("{}".utf8))
            rows = try await send(request)
        } catch {
            let fallbackQuery = [
                URLQueryItem(name: "select", value: "id,name,invite_code,owner_id,created_at"),
                URLQueryItem(name: "order", value: "created_at.asc")
            ]
            let fallbackRequest = try makeRequest(path: "/rest/v1/groups", query: fallbackQuery)
            rows = try await send(fallbackRequest)
        }

        let userID = currentSession?.user.id
        return rows.map { row in
            var mapped = row.toRemote(defaultOwnerID: nil)
            if mapped.ownerID == nil, mapped.currentUserRole == .owner {
                mapped = SupabaseRemoteGroup(
                    id: mapped.id,
                    name: mapped.name,
                    inviteCode: mapped.inviteCode,
                    createdAt: mapped.createdAt,
                    ownerID: userID,
                    currentUserRole: mapped.currentUserRole,
                    membershipStatus: mapped.membershipStatus
                )
            }
            if let ownerID = mapped.ownerID,
               ownerID == userID,
               mapped.currentUserRole != .owner {
                mapped = SupabaseRemoteGroup(
                    id: mapped.id,
                    name: mapped.name,
                    inviteCode: mapped.inviteCode,
                    createdAt: mapped.createdAt,
                    ownerID: mapped.ownerID,
                    currentUserRole: .owner,
                    membershipStatus: mapped.membershipStatus ?? .active
                )
            }
            return mapped
        }
    }

    func createGroup(id: UUID, name: String) async throws -> SupabaseRemoteGroup {
        guard let ownerID = currentSession?.user.id else { throw SupabaseClientError.notAuthenticated }

        let rpcPayload: [String: Any] = [
            "group_id_input": id.uuidString,
            "group_name_input": name
        ]
        let rpcRequest = try makeRequest(
            path: "/rest/v1/rpc/create_group_with_owner_membership",
            method: "POST",
            bodyRaw: try JSONSerialization.data(withJSONObject: rpcPayload)
        )

        do {
            let rows: [GroupRow] = try await send(rpcRequest)
            guard let created = rows.first else {
                throw SupabaseClientError.decoding
            }

            let resolved = created.toRemote(defaultOwnerID: ownerID)
            return SupabaseRemoteGroup(
                id: resolved.id,
                name: resolved.name,
                inviteCode: resolved.inviteCode,
                createdAt: resolved.createdAt,
                ownerID: resolved.ownerID ?? ownerID,
                currentUserRole: resolved.currentUserRole ?? .owner,
                membershipStatus: resolved.membershipStatus ?? .active
            )
        } catch let error as SupabaseClientError {
            if case let .server(message) = error {
                if message.localizedCaseInsensitiveContains("create_group_with_owner_membership"),
                   message.localizedCaseInsensitiveContains("function") {
                    throw SupabaseClientError.server("Supabase migration missing: run 007_group_membership_actions.sql, then retry.")
                }

                if message.localizedCaseInsensitiveContains("row-level security"),
                   message.localizedCaseInsensitiveContains("group_memberships") {
                    // Fallback path: still create canonical group row so invite_code is server-generated.
                    return try await createGroupDirectly(id: id, name: name, ownerID: ownerID)
                }
            }
            throw error
        }
    }

    func deleteGroup(id: UUID) async throws {
        let query = [URLQueryItem(name: "id", value: "eq.\(id.uuidString)")]
        let request = try makeRequest(path: "/rest/v1/groups", method: "DELETE", query: query)
        _ = try await sendRaw(request)
    }

    func leaveGroup(id: UUID) async throws {
        let payload: [String: Any] = ["group_id_input": id.uuidString]
        let request = try makeRequest(
            path: "/rest/v1/rpc/leave_group",
            method: "POST",
            bodyRaw: try JSONSerialization.data(withJSONObject: payload)
        )
        _ = try await sendRaw(request)
    }

    func transferGroupOwnership(groupID: UUID, newOwnerID: UUID) async throws {
        let payload: [String: Any] = [
            "group_id_input": groupID.uuidString,
            "new_owner_input": newOwnerID.uuidString
        ]
        let request = try makeRequest(
            path: "/rest/v1/rpc/transfer_group_ownership",
            method: "POST",
            bodyRaw: try JSONSerialization.data(withJSONObject: payload)
        )
        _ = try await sendRaw(request)
    }

    func fetchGroupMembers(groupID: UUID) async throws -> [SupabaseGroupMember] {
        let query = [
            URLQueryItem(name: "select", value: "user_id,role,status"),
            URLQueryItem(name: "group_id", value: "eq.\(groupID.uuidString)"),
            URLQueryItem(name: "status", value: "eq.active"),
            URLQueryItem(name: "order", value: "role.asc")
        ]
        let request = try makeRequest(path: "/rest/v1/group_memberships", query: query)
        let rows: [GroupMembershipRow] = try await send(request)
        return rows.compactMap { $0.toMember() }
    }

    private func fetchGroupByID(_ groupID: UUID, defaultOwnerID: UUID?) async throws -> SupabaseRemoteGroup {
        if let rpcMatch = try? await fetchGroups().first(where: { $0.id == groupID }) {
            return rpcMatch
        }

        let fetchQuery = [
            URLQueryItem(name: "select", value: "id,name,invite_code,owner_id,created_at"),
            URLQueryItem(name: "id", value: "eq.\(groupID.uuidString)"),
            URLQueryItem(name: "limit", value: "1")
        ]
        let fetchRequest = try makeRequest(path: "/rest/v1/groups", query: fetchQuery)
        let rows: [GroupRow] = try await send(fetchRequest)
        guard let created = rows.first else {
            throw SupabaseClientError.decoding
        }
        return created.toRemote(defaultOwnerID: defaultOwnerID)
    }

    func joinGroupByCode(_ inviteCode: String) async throws -> UUID {
        let payload: [String: Any] = [
            "invite_code_input": inviteCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        ]
        let request = try makeRequest(
            path: "/rest/v1/rpc/join_group_by_code",
            method: "POST",
            bodyRaw: try JSONSerialization.data(withJSONObject: payload)
        )

        let data = try await sendRaw(request)

        if let decoded = try? JSONDecoder().decode(UUID.self, from: data) {
            return decoded
        }

        if let idString = String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: CharacterSet(charactersIn: "\" \n\r\t")),
           let parsed = UUID(uuidString: idString) {
            return parsed
        }

        throw SupabaseClientError.decoding
    }

    private func createGroupDirectly(id: UUID, name: String, ownerID: UUID) async throws -> SupabaseRemoteGroup {
        let payload: [String: Any] = [
            "id": id.uuidString,
            "owner_id": ownerID.uuidString,
            "name": name
        ]

        var request = try makeRequest(
            path: "/rest/v1/groups",
            method: "POST",
            bodyRaw: try JSONSerialization.data(withJSONObject: payload)
        )
        request.setValue("return=representation", forHTTPHeaderField: "Prefer")
        let rows: [GroupRow] = try await send(request)

        guard let row = rows.first else {
            let fetched = try await fetchGroupByID(id, defaultOwnerID: ownerID)
            return SupabaseRemoteGroup(
                id: fetched.id,
                name: fetched.name,
                inviteCode: fetched.inviteCode,
                createdAt: fetched.createdAt,
                ownerID: ownerID,
                currentUserRole: .owner,
                membershipStatus: .active
            )
        }

        let mapped = row.toRemote(defaultOwnerID: ownerID)
        return SupabaseRemoteGroup(
            id: mapped.id,
            name: mapped.name,
            inviteCode: mapped.inviteCode,
            createdAt: mapped.createdAt,
            ownerID: mapped.ownerID ?? ownerID,
            currentUserRole: mapped.currentUserRole ?? .owner,
            membershipStatus: mapped.membershipStatus ?? .active
        )
    }

    func createEntry(
        id: UUID,
        title: String?,
        body: String,
        visibility: Visibility,
        groupId: UUID?,
        revealAt: Date?,
        attachmentLocalPaths: [String] = [],
        scannedLocalPaths: [String] = []
    ) async throws {
        guard let ownerID = currentSession?.user.id else { throw SupabaseClientError.notAuthenticated }

        let payload: [String: Any] = [
            "id": id.uuidString,
            "owner_id": ownerID.uuidString,
            "title": title ?? NSNull(),
            "body_text": body,
            "visibility": visibility.rawValue,
            "reveal_at": revealAt?.iso8601String ?? NSNull()
        ]

        var request = try makeRequest(
            path: "/rest/v1/entries",
            method: "POST",
            bodyRaw: try JSONSerialization.data(withJSONObject: payload)
        )
        request.setValue("return=minimal", forHTTPHeaderField: "Prefer")
        _ = try await sendRaw(request)

        if visibility == .group, let groupId {
            let targetPayload: [String: Any] = [
                "entry_id": id.uuidString,
                "group_id": groupId.uuidString
            ]
            let targetRequest = try makeRequest(
                path: "/rest/v1/entry_targets",
                method: "POST",
                bodyRaw: try JSONSerialization.data(withJSONObject: targetPayload)
            )
            _ = try await sendRaw(targetRequest)
        }

        try await uploadEntryMedia(
            entryID: id,
            ownerID: ownerID,
            localPaths: attachmentLocalPaths,
            type: "photo"
        )
        try await uploadEntryMedia(
            entryID: id,
            ownerID: ownerID,
            localPaths: scannedLocalPaths,
            type: "scan"
        )
    }

    func deleteEntry(id: UUID) async throws {
        let query = [URLQueryItem(name: "id", value: "eq.\(id.uuidString)")]
        let request = try makeRequest(path: "/rest/v1/entries", method: "DELETE", query: query)
        _ = try await sendRaw(request)
    }

    func resetAllData() async throws {
        let request = try makeRequest(
            path: "/rest/v1/rpc/reset_all_data",
            method: "POST",
            bodyRaw: Data("{}".utf8)
        )
        _ = try await sendRaw(request)
    }

    func ensureProfile() async throws {
        guard let userID = currentSession?.user.id else { throw SupabaseClientError.notAuthenticated }
        let email = currentSession?.user.email ?? ""
        let defaultName = email.split(separator: "@").first.map(String.init) ?? "Pen Together User"
        let payload: [String: Any] = [
            "user_id": userID.uuidString,
            "display_name": defaultName
        ]
        var request = try makeRequest(
            path: "/rest/v1/profiles",
            method: "POST",
            bodyRaw: try JSONSerialization.data(withJSONObject: payload)
        )
        request.setValue("resolution=merge-duplicates,return=minimal", forHTTPHeaderField: "Prefer")
        _ = try await sendRaw(request)
    }

    func fetchProfiles(userIDs: [UUID]) async throws -> [SupabaseUserProfile] {
        guard !userIDs.isEmpty else { return [] }
        let idList = userIDs.map(\.uuidString).joined(separator: ",")
        let query = [
            URLQueryItem(name: "select", value: "user_id,display_name,avatar_path"),
            URLQueryItem(name: "user_id", value: "in.(\(idList))")
        ]
        let request = try makeRequest(path: "/rest/v1/profiles", query: query)
        let rows: [ProfileRow] = try await send(request)
        return rows.map { row in
            SupabaseUserProfile(
                userID: row.userID,
                displayName: row.displayName,
                avatarURLString: row.avatarPath.flatMap { publicStorageURL(bucket: "profile-avatars", path: $0)?.absoluteString }
            )
        }
    }

    func updateProfile(displayName: String, avatarImage: UIImage?) async throws -> UserProfile {
        guard let userID = currentSession?.user.id else { throw SupabaseClientError.notAuthenticated }
        var payload: [String: Any] = [
            "user_id": userID.uuidString,
            "display_name": displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        ]

        if let avatarImage,
           let data = avatarImage.jpegData(compressionQuality: 0.85) {
            let avatarPath = "\(userID.uuidString.lowercased())/avatar.jpg"
            try await uploadStorageObject(
                bucket: "profile-avatars",
                path: avatarPath,
                data: data,
                contentType: "image/jpeg",
                upsert: true
            )
            payload["avatar_path"] = avatarPath
        }

        var request = try makeRequest(
            path: "/rest/v1/profiles",
            method: "POST",
            bodyRaw: try JSONSerialization.data(withJSONObject: payload)
        )
        request.setValue("resolution=merge-duplicates,return=representation", forHTTPHeaderField: "Prefer")
        let rows: [ProfileRow] = try await send(request)
        guard let row = rows.first else { throw SupabaseClientError.decoding }
        return SupabaseUserProfile(
            userID: row.userID,
            displayName: row.displayName,
            avatarURLString: row.avatarPath.flatMap { publicStorageURL(bucket: "profile-avatars", path: $0)?.absoluteString }
        ).toUserProfile()
    }

    func startRealtime(onDatabaseChange: @escaping () -> Void) {
        guard currentSession != nil else { return }
        if realtimeService == nil {
            realtimeService = SupabaseRealtimeService(
                config: config,
                accessTokenProvider: { [weak self] in self?.currentSession?.accessToken }
            )
        }
        realtimeService?.onDatabaseChange = onDatabaseChange
        realtimeService?.start()
    }

    func stopRealtime() {
        realtimeService?.stop()
    }

    private func uploadEntryMedia(
        entryID: UUID,
        ownerID: UUID,
        localPaths: [String],
        type: String
    ) async throws {
        for (index, localPath) in localPaths.enumerated() {
            let sourceURL = URL(fileURLWithPath: localPath)
            guard FileManager.default.fileExists(atPath: sourceURL.path) else { continue }
            let data = try Data(contentsOf: sourceURL)
            let remotePath = "\(ownerID.uuidString.lowercased())/\(entryID.uuidString.lowercased())/\(type)-\(index)-\(UUID().uuidString.lowercased()).jpg"

            try await uploadStorageObject(
                bucket: "entry-media",
                path: remotePath,
                data: data,
                contentType: "image/jpeg",
                upsert: false
            )

            let payload: [String: Any] = [
                "entry_id": entryID.uuidString,
                "owner_id": ownerID.uuidString,
                "storage_path": remotePath,
                "type": type
            ]
            var attachmentRequest = try makeRequest(
                path: "/rest/v1/entry_attachments",
                method: "POST",
                bodyRaw: try JSONSerialization.data(withJSONObject: payload)
            )
            attachmentRequest.setValue("return=minimal", forHTTPHeaderField: "Prefer")
            _ = try await sendRaw(attachmentRequest)
        }
    }

    private func uploadStorageObject(
        bucket: String,
        path: String,
        data: Data,
        contentType: String,
        upsert: Bool
    ) async throws {
        var request = try makeRequest(
            path: "/storage/v1/object/\(bucket)/\(path)",
            method: "POST",
            bodyRaw: data
        )
        request.setValue(contentType, forHTTPHeaderField: "Content-Type")
        request.setValue(upsert ? "true" : "false", forHTTPHeaderField: "x-upsert")
        _ = try await sendRaw(request)
    }

    private func signedStorageURL(bucket: String, path: String, expiresIn: Int) async throws -> String {
        let payload: [String: Any] = ["expiresIn": expiresIn]
        let request = try makeRequest(
            path: "/storage/v1/object/sign/\(bucket)/\(path)",
            method: "POST",
            bodyRaw: try JSONSerialization.data(withJSONObject: payload)
        )
        let response: SignedURLResponse = try await send(request)
        if response.signedURL.hasPrefix("http") {
            return response.signedURL
        }
        if response.signedURL.hasPrefix("/object/"),
           let fullURL = URL(string: "/storage/v1\(response.signedURL)", relativeTo: config.projectURL) {
            return fullURL.absoluteString
        }
        if let fullURL = URL(string: response.signedURL, relativeTo: config.projectURL) {
            return fullURL.absoluteString
        }
        throw SupabaseClientError.decoding
    }

    private func publicStorageURL(bucket: String, path: String) -> URL? {
        URL(string: "/storage/v1/object/public/\(bucket)/\(path)", relativeTo: config.projectURL)
    }

    private func signInInternal(email: String, password: String) async throws {
        let payload = ["email": email, "password": password]
        let query = [URLQueryItem(name: "grant_type", value: "password")]

        let request = try makeRequest(
            path: "/auth/v1/token",
            method: "POST",
            query: query,
            bodyRaw: try JSONSerialization.data(withJSONObject: payload),
            authenticated: false
        )

        let response: TokenResponse = try await send(request)
        let session = AuthSession(
            accessToken: response.accessToken,
            refreshToken: response.refreshToken,
            expiresAt: Date().addingTimeInterval(TimeInterval(response.expiresIn)),
            user: .init(id: response.user.id, email: response.user.email)
        )

        currentSession = session
        let encoded = try JSONEncoder().encode(session)
        storage.set(encoded, forKey: sessionStorageKey)
    }

    private func makeRequest(
        path: String,
        method: String = "GET",
        query: [URLQueryItem] = [],
        bodyRaw: Data? = nil,
        authenticated: Bool = true
    ) throws -> URLRequest {
        var components = URLComponents(url: config.projectURL, resolvingAgainstBaseURL: false)
        components?.path = path
        components?.queryItems = query.isEmpty ? nil : query

        guard let url = components?.url else {
            throw SupabaseClientError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue(config.anonKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        if let bodyRaw {
            request.httpBody = bodyRaw
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        if authenticated {
            guard let token = currentSession?.accessToken else {
                throw SupabaseClientError.notAuthenticated
            }
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        return request
    }

    private func send<T: Decodable>(_ request: URLRequest) async throws -> T {
        let (data, response) = try await urlSession.data(for: request)
        guard let status = (response as? HTTPURLResponse)?.statusCode else {
            throw SupabaseClientError.invalidResponse
        }
        guard 200 ..< 300 ~= status else {
            throw decodeError(data: data, statusCode: status)
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let value = try container.decode(String.self)
            if let date = ISO8601DateFormatter.fractional.date(from: value) ?? ISO8601DateFormatter().date(from: value) {
                return date
            }
            throw SupabaseClientError.decoding
        }

        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw SupabaseClientError.decoding
        }
    }

    private func sendRaw(_ request: URLRequest) async throws -> Data {
        let (data, response) = try await urlSession.data(for: request)
        guard let status = (response as? HTTPURLResponse)?.statusCode else {
            throw SupabaseClientError.invalidResponse
        }
        guard 200 ..< 300 ~= status else {
            throw decodeError(data: data, statusCode: status)
        }
        return data
    }

    private func decodeError(data: Data, statusCode: Int) -> SupabaseClientError {
        if statusCode == 401 {
            return .notAuthenticated
        }

        if let payload = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let message = payload["message"] as? String ?? payload["msg"] as? String ?? payload["error_description"] as? String {
            return .server(message)
        }

        return .server("Server error \(statusCode)")
    }
}

private final class SupabaseRealtimeService {
    private let config: SupabaseConfig
    private let accessTokenProvider: () -> String?
    private let urlSession: URLSession

    private var socket: URLSessionWebSocketTask?
    private var heartbeatTask: Task<Void, Never>?
    private var receiveTask: Task<Void, Never>?
    private var refCounter: Int = 0

    var onDatabaseChange: (() -> Void)?

    init(
        config: SupabaseConfig,
        accessTokenProvider: @escaping () -> String?,
        urlSession: URLSession = .shared
    ) {
        self.config = config
        self.accessTokenProvider = accessTokenProvider
        self.urlSession = urlSession
    }

    func start() {
        guard socket == nil, let realtimeURL = config.realtimeWebSocketURL else { return }
        let task = urlSession.webSocketTask(with: realtimeURL)
        socket = task
        task.resume()

        join(topic: "realtime:public:entries", table: "entries")
        join(topic: "realtime:public:groups", table: "groups")
        join(topic: "realtime:public:group_memberships", table: "group_memberships")
        join(topic: "realtime:public:entry_attachments", table: "entry_attachments")
        join(topic: "realtime:public:profiles", table: "profiles")

        receiveTask = Task { [weak self] in
            await self?.receiveLoop()
        }

        heartbeatTask = Task { [weak self] in
            while !(self?.socket == nil) && !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 25_000_000_000)
                self?.send(event: "heartbeat", topic: "phoenix", payload: [:])
            }
        }
    }

    func stop() {
        heartbeatTask?.cancel()
        receiveTask?.cancel()
        heartbeatTask = nil
        receiveTask = nil
        socket?.cancel(with: .goingAway, reason: nil)
        socket = nil
    }

    private func receiveLoop() async {
        while let socket {
            do {
                let message = try await socket.receive()
                switch message {
                case let .string(text):
                    handle(text: text)
                case let .data(data):
                    if let text = String(data: data, encoding: .utf8) {
                        handle(text: text)
                    }
                @unknown default:
                    break
                }
            } catch {
                stop()
                break
            }
        }
    }

    private func handle(text: String) {
        guard let data = text.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let event = object["event"] as? String else {
            return
        }

        if event == "postgres_changes" || event == "INSERT" || event == "UPDATE" || event == "DELETE" {
            onDatabaseChange?()
        }
    }

    private func join(topic: String, table: String) {
        var payload: [String: Any] = [
            "config": [
                "broadcast": ["ack": false, "self": false],
                "presence": ["key": ""],
                "postgres_changes": [
                    ["event": "*", "schema": "public", "table": table]
                ]
            ]
        ]
        if let token = accessTokenProvider() {
            payload["access_token"] = token
        }
        send(event: "phx_join", topic: topic, payload: payload)
    }

    private func send(event: String, topic: String, payload: [String: Any]) {
        guard let socket else { return }
        refCounter += 1
        let envelope: [String: Any] = [
            "topic": topic,
            "event": event,
            "payload": payload,
            "ref": "\(refCounter)"
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: envelope),
              let text = String(data: data, encoding: .utf8) else {
            return
        }
        socket.send(.string(text)) { _ in }
    }
}

enum SupabaseClientError: LocalizedError {
    case invalidURL
    case invalidResponse
    case notAuthenticated
    case decoding
    case server(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid Supabase URL configuration."
        case .invalidResponse:
            return "Invalid response from Supabase."
        case .notAuthenticated:
            return "Supabase user session not available."
        case .decoding:
            return "Could not decode Supabase response."
        case let .server(message):
            return message
        }
    }
}

private extension ISO8601DateFormatter {
    static let fractional: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
}

private extension Date {
    var iso8601String: String {
        ISO8601DateFormatter.fractional.string(from: self)
    }
}
