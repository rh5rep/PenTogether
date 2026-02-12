import Foundation
import UIKit

final class SupabaseService {
    private let urlSession: URLSession
    private let sessionStore: SessionStore

    private(set) var currentSession: AuthSession?

    init(urlSession: URLSession = .shared, sessionStore: SessionStore = SessionStore()) {
        self.urlSession = urlSession
        self.sessionStore = sessionStore
        self.currentSession = sessionStore.load()
    }

    // MARK: - Auth

    func restoreSession() async throws -> AuthUser? {
        guard let session = sessionStore.load() else {
            currentSession = nil
            return nil
        }

        currentSession = session
        return try await fetchCurrentUser()
    }

    func signUp(email: String, password: String) async throws -> AuthUser {
        let payload = ["email": email, "password": password]
        let req = try makeRequest(path: "/auth/v1/signup", method: "POST", body: payload, authenticated: false)
        _ = try await sendRaw(req)
        return try await signIn(email: email, password: password)
    }

    func signIn(email: String, password: String) async throws -> AuthUser {
        let payload = ["email": email, "password": password]
        let req = try makeRequest(path: "/auth/v1/token", method: "POST", query: [URLQueryItem(name: "grant_type", value: "password")], body: payload, authenticated: false)

        let tokenResponse: TokenResponse = try await send(req)
        let user = AuthUser(id: tokenResponse.user.id, email: tokenResponse.user.email)
        let session = AuthSession(
            accessToken: tokenResponse.accessToken,
            refreshToken: tokenResponse.refreshToken,
            expiresAt: Date().addingTimeInterval(TimeInterval(tokenResponse.expiresIn)),
            user: user
        )

        currentSession = session
        sessionStore.save(session)
        return user
    }

    func signOut() async {
        if let req = try? makeRequest(path: "/auth/v1/logout", method: "POST", body: Optional<String>.none, authenticated: false) {
            _ = try? await sendRaw(req)
        }
        currentSession = nil
        sessionStore.clear()
    }

    func fetchCurrentUser() async throws -> AuthUser {
        let req = try makeRequest(path: "/auth/v1/user")
        let dto: UserDTO = try await send(req)
        return AuthUser(id: dto.id, email: dto.email)
    }

    // MARK: - Feed

    func fetchHomeFeed(limit: Int, offset: Int) async throws -> [Entry] {
        let req = try makeRequest(path: "/rest/v1/rpc/get_home_feed", method: "POST", body: [
            "limit_count": limit,
            "offset_count": offset
        ])
        let rows: [FeedRowDTO] = try await send(req)
        return rows.map { $0.toEntry() }
    }

    func fetchGlobalFeed(limit: Int, offset: Int) async throws -> [Entry] {
        let query = [
            URLQueryItem(name: "select", value: "*"),
            URLQueryItem(name: "order", value: "created_at.desc"),
            URLQueryItem(name: "limit", value: String(limit)),
            URLQueryItem(name: "offset", value: String(offset))
        ]
        let req = try makeRequest(path: "/rest/v1/global_feed_entries", query: query)
        let rows: [FeedRowDTO] = try await send(req)
        return rows.map { $0.toEntry() }
    }

    func fetchGroupFeed(groupID: UUID, limit: Int, offset: Int) async throws -> [Entry] {
        let payload: [String: Any] = [
            "group_uuid": groupID.uuidString,
            "limit_count": limit,
            "offset_count": offset
        ]
        let req = try makeRequest(path: "/rest/v1/rpc/get_group_feed", method: "POST", bodyRaw: try JSONSerialization.data(withJSONObject: payload))
        let rows: [FeedRowDTO] = try await send(req)
        return rows.map { $0.toEntry() }
    }

    func fetchMemories(limit: Int, offset: Int) async throws -> [Entry] {
        guard let userID = currentSession?.user.id else { return [] }
        let query = [
            URLQueryItem(name: "select", value: "*"),
            URLQueryItem(name: "owner_id", value: "eq.\(userID.uuidString)"),
            URLQueryItem(name: "order", value: "created_at.desc"),
            URLQueryItem(name: "limit", value: String(limit)),
            URLQueryItem(name: "offset", value: String(offset))
        ]
        let req = try makeRequest(path: "/rest/v1/feed_entries_masked", query: query)
        let rows: [FeedRowDTO] = try await send(req)
        return rows.map { $0.toEntry() }
    }

    // MARK: - Entry lifecycle

    @discardableResult
    func createEntry(_ draft: EntryDraft) async throws -> Entry {
        guard let ownerID = currentSession?.user.id else { throw SupabaseError.unauthorized }

        let entryPayload: [String: Any] = [
            "owner_id": ownerID.uuidString,
            "title": draft.title.isEmpty ? NSNull() : draft.title,
            "body_text": draft.bodyText,
            "visibility": draft.visibility.rawValue,
            "reveal_at": draft.revealAt?.iso8601String ?? NSNull()
        ]

        var req = try makeRequest(path: "/rest/v1/entries", method: "POST", bodyRaw: try JSONSerialization.data(withJSONObject: entryPayload))
        req.setValue("return=representation", forHTTPHeaderField: "Prefer")

        let createdRows: [EntryInsertDTO] = try await send(req)
        guard let created = createdRows.first else { throw SupabaseError.invalidResponse }

        if draft.visibility == .group {
            for groupID in draft.groupIDs {
                let targetReq = try makeRequest(path: "/rest/v1/entry_targets", method: "POST", body: [
                    "entry_id": created.id.uuidString,
                    "group_id": groupID.uuidString
                ])
                _ = try await sendRaw(targetReq)
            }
        }

        return Entry(
            id: created.id,
            ownerID: created.ownerID,
            ownerDisplayName: nil,
            title: created.title,
            bodyText: created.bodyText,
            visibility: created.visibility,
            revealAt: created.revealAt,
            createdAt: created.createdAt,
            updatedAt: created.updatedAt,
            isRevealed: true,
            canViewContent: true,
            groupIDs: draft.groupIDs,
            attachments: []
        )
    }

    func uploadAttachment(entryID: UUID, imageData: Data, type: AttachmentType, extractedText: String?) async throws -> EntryAttachment {
        guard let userID = currentSession?.user.id else { throw SupabaseError.unauthorized }
        let filename = "\(UUID().uuidString).jpg"
        let storagePath = "\(userID.uuidString)/\(entryID.uuidString)/\(filename)"

        var uploadReq = try makeRequest(path: "/storage/v1/object/entry-media/\(storagePath)", method: "POST", bodyRaw: imageData)
        uploadReq.setValue("image/jpeg", forHTTPHeaderField: "Content-Type")
        _ = try await sendRaw(uploadReq)

        let attachmentBody: [String: Any] = [
            "entry_id": entryID.uuidString,
            "owner_id": userID.uuidString,
            "storage_path": storagePath,
            "type": type.rawValue,
            "extracted_text": extractedText ?? NSNull()
        ]

        var req = try makeRequest(path: "/rest/v1/entry_attachments", method: "POST", bodyRaw: try JSONSerialization.data(withJSONObject: attachmentBody))
        req.setValue("return=representation", forHTTPHeaderField: "Prefer")

        let rows: [AttachmentInsertDTO] = try await send(req)
        guard let row = rows.first else { throw SupabaseError.invalidResponse }

        let signed = try? await signedURL(for: storagePath)

        return EntryAttachment(
            id: row.id,
            entryID: row.entryID,
            ownerID: row.ownerID,
            storagePath: row.storagePath,
            type: row.type,
            extractedText: row.extractedText,
            signedURL: signed,
            createdAt: row.createdAt
        )
    }

    func signedURL(for storagePath: String, expiresIn: Int = 3600) async throws -> URL {
        let req = try makeRequest(path: "/storage/v1/object/sign/entry-media/\(storagePath)", method: "POST", body: ["expiresIn": expiresIn])
        let dto: SignedURLDTO = try await send(req)
        guard let signedPath = dto.signedURL ?? dto.signedUrl else {
            throw SupabaseError.invalidResponse
        }
        let url = AppConfig.supabaseURL.appendingPathComponent(signedPath.trimmingCharacters(in: CharacterSet(charactersIn: "/")))
        return url
    }

    // MARK: - Groups

    func fetchGroups() async throws -> [Group] {
        let req = try makeRequest(path: "/rest/v1/rpc/get_my_groups", method: "POST", body: Optional<String>.none)
        let rows: [GroupDTO] = try await send(req)
        return rows.map { $0.toGroup() }
    }

    func createGroup(name: String, description: String?) async throws {
        guard let ownerID = currentSession?.user.id else { throw SupabaseError.unauthorized }

        let payload: [String: Any] = [
            "owner_id": ownerID.uuidString,
            "name": name,
            "description": description ?? NSNull()
        ]
        var req = try makeRequest(path: "/rest/v1/groups", method: "POST", bodyRaw: try JSONSerialization.data(withJSONObject: payload))
        req.setValue("return=representation", forHTTPHeaderField: "Prefer")

        let rows: [GroupInsertDTO] = try await send(req)
        guard let group = rows.first else { throw SupabaseError.invalidResponse }

        let membershipReq = try makeRequest(path: "/rest/v1/group_memberships", method: "POST", body: [
            "group_id": group.id.uuidString,
            "user_id": ownerID.uuidString,
            "role": "owner",
            "status": "active",
            "invited_by": ownerID.uuidString
        ])

        _ = try await sendRaw(membershipReq)
    }

    func joinGroup(inviteCode: String) async throws {
        let req = try makeRequest(path: "/rest/v1/rpc/join_group_by_code", method: "POST", body: [
            "invite_code_input": inviteCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        ])
        _ = try await sendRaw(req)
    }

    // MARK: - Moderation

    func report(entryID: UUID, reason: String) async throws {
        guard let reporterID = currentSession?.user.id else { throw SupabaseError.unauthorized }
        let req = try makeRequest(path: "/rest/v1/reports", method: "POST", body: [
            "reporter_id": reporterID.uuidString,
            "entry_id": entryID.uuidString,
            "reason": reason
        ])
        _ = try await sendRaw(req)
    }

    func block(userID: UUID) async throws {
        guard let blockerID = currentSession?.user.id else { throw SupabaseError.unauthorized }
        let req = try makeRequest(path: "/rest/v1/blocks", method: "POST", body: [
            "blocker_id": blockerID.uuidString,
            "blocked_user_id": userID.uuidString
        ])
        _ = try await sendRaw(req)
    }

    // MARK: - Settings

    func fetchNotificationSettings() async throws -> NotificationSettingsModel {
        guard let userID = currentSession?.user.id else { throw SupabaseError.unauthorized }

        let query = [
            URLQueryItem(name: "select", value: "*"),
            URLQueryItem(name: "user_id", value: "eq.\(userID.uuidString)"),
            URLQueryItem(name: "limit", value: "1")
        ]

        let req = try makeRequest(path: "/rest/v1/notification_settings", query: query)
        let rows: [NotificationSettingsDTO] = try await send(req)

        guard let row = rows.first else {
            return .default
        }

        return row.toModel()
    }

    func upsertNotificationSettings(_ settings: NotificationSettingsModel) async throws {
        guard let userID = currentSession?.user.id else { throw SupabaseError.unauthorized }
        let timeFormatter = DateFormatter()
        timeFormatter.locale = Locale(identifier: "en_US_POSIX")
        timeFormatter.dateFormat = "HH:mm:ss"

        let payload: [String: Any] = [
            "user_id": userID.uuidString,
            "enabled": settings.enabled,
            "reminder_days": settings.reminderDays,
            "reminder_time": timeFormatter.string(from: settings.reminderTime),
            "quiet_start": settings.quietStart.map { timeFormatter.string(from: $0) } ?? NSNull(),
            "quiet_end": settings.quietEnd.map { timeFormatter.string(from: $0) } ?? NSNull(),
            "timezone": settings.timezone
        ]
        var req = try makeRequest(path: "/rest/v1/notification_settings", method: "POST", bodyRaw: try JSONSerialization.data(withJSONObject: payload))
        req.setValue("resolution=merge-duplicates", forHTTPHeaderField: "Prefer")
        _ = try await sendRaw(req)
    }

    func fetchAttachments(entryID: UUID) async throws -> [EntryAttachment] {
        let query = [
            URLQueryItem(name: "select", value: "*"),
            URLQueryItem(name: "entry_id", value: "eq.\(entryID.uuidString)"),
            URLQueryItem(name: "order", value: "created_at.asc")
        ]
        let req = try makeRequest(path: "/rest/v1/entry_attachments_allowed", query: query)
        let rows: [AttachmentInsertDTO] = try await send(req)
        return try await rows.asyncMap { row in
            let signed = try? await signedURL(for: row.storagePath)
            return EntryAttachment(
                id: row.id,
                entryID: row.entryID,
                ownerID: row.ownerID,
                storagePath: row.storagePath,
                type: row.type,
                extractedText: row.extractedText,
                signedURL: signed,
                createdAt: row.createdAt
            )
        }
    }

    // MARK: - Request helpers

    private func makeRequest(path: String, method: String = "GET", query: [URLQueryItem] = [], authenticated: Bool = true) throws -> URLRequest {
        try makeRequest(path: path, method: method, query: query, bodyRaw: nil, authenticated: authenticated)
    }

    private func makeRequest(path: String, method: String = "GET", query: [URLQueryItem] = [], body: Encodable?, authenticated: Bool = true) throws -> URLRequest {
        if let body {
            let encoded = try JSONEncoder().encode(AnyEncodable(body))
            return try makeRequest(path: path, method: method, query: query, bodyRaw: encoded, authenticated: authenticated)
        }
        return try makeRequest(path: path, method: method, query: query, bodyRaw: nil, authenticated: authenticated)
    }

    private func makeRequest(path: String, method: String = "GET", query: [URLQueryItem] = [], bodyRaw: Data?, authenticated: Bool = true) throws -> URLRequest {
        var components = URLComponents(url: AppConfig.supabaseURL, resolvingAgainstBaseURL: false)
        components?.path = path
        components?.queryItems = query.isEmpty ? nil : query

        guard let url = components?.url else {
            throw SupabaseError.invalidResponse
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue(AppConfig.supabaseAnonKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        if bodyRaw != nil {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = bodyRaw
        }

        if authenticated {
            guard let token = currentSession?.accessToken else { throw SupabaseError.unauthorized }
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        return request
    }

    private func send<T: Decodable>(_ request: URLRequest) async throws -> T {
        let (data, response) = try await urlSession.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw SupabaseError.invalidResponse }

        guard 200..<300 ~= http.statusCode else {
            throw decodeServerError(from: data, statusCode: http.statusCode)
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let string = try container.decode(String.self)
            if let date = ISO8601DateFormatter.fractional.date(from: string) ?? ISO8601DateFormatter().date(from: string) {
                return date
            }
            throw SupabaseError.decoding
        }

        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw SupabaseError.decoding
        }
    }

    private func sendRaw(_ request: URLRequest) async throws -> Data {
        let (data, response) = try await urlSession.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw SupabaseError.invalidResponse }
        guard 200..<300 ~= http.statusCode else {
            throw decodeServerError(from: data, statusCode: http.statusCode)
        }
        return data
    }

    private func decodeServerError(from data: Data, statusCode: Int) -> SupabaseError {
        if statusCode == 401 {
            return .unauthorized
        }

        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let message = json["msg"] as? String ?? json["message"] as? String ?? json["error_description"] as? String {
            return .server(message)
        }

        return .server("Server error: \(statusCode)")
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

private struct AnyEncodable: Encodable {
    private let encodeClosure: (Encoder) throws -> Void

    init(_ wrapped: Encodable) {
        self.encodeClosure = wrapped.encode
    }

    func encode(to encoder: Encoder) throws {
        try encodeClosure(encoder)
    }
}

private extension Array {
    func asyncMap<T>(_ transform: (Element) async throws -> T) async throws -> [T] {
        var values: [T] = []
        values.reserveCapacity(count)
        for element in self {
            let value = try await transform(element)
            values.append(value)
        }
        return values
    }
}

// MARK: - DTOs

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

private struct UserDTO: Decodable {
    let id: UUID
    let email: String
}

private struct FeedRowDTO: Decodable {
    let id: UUID
    let ownerID: UUID
    let title: String?
    let bodyText: String?
    let visibility: Visibility
    let revealAt: Date?
    let createdAt: Date
    let updatedAt: Date
    let isRevealed: Bool
    let canViewContent: Bool

    private enum CodingKeys: String, CodingKey {
        case id
        case ownerID = "owner_id"
        case title
        case bodyText = "body_text"
        case visibility
        case revealAt = "reveal_at"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case isRevealed = "is_revealed"
        case canViewContent = "can_view_content"
    }

    func toEntry() -> Entry {
        Entry(
            id: id,
            ownerID: ownerID,
            ownerDisplayName: nil,
            title: title,
            bodyText: bodyText,
            visibility: visibility,
            revealAt: revealAt,
            createdAt: createdAt,
            updatedAt: updatedAt,
            isRevealed: isRevealed,
            canViewContent: canViewContent,
            groupIDs: [],
            attachments: []
        )
    }
}

private struct EntryInsertDTO: Decodable {
    let id: UUID
    let ownerID: UUID
    let title: String?
    let bodyText: String?
    let visibility: Visibility
    let revealAt: Date?
    let createdAt: Date
    let updatedAt: Date

    private enum CodingKeys: String, CodingKey {
        case id
        case ownerID = "owner_id"
        case title
        case bodyText = "body_text"
        case visibility
        case revealAt = "reveal_at"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}

private struct AttachmentInsertDTO: Decodable {
    let id: UUID
    let entryID: UUID
    let ownerID: UUID
    let storagePath: String
    let type: AttachmentType
    let extractedText: String?
    let createdAt: Date

    private enum CodingKeys: String, CodingKey {
        case id
        case entryID = "entry_id"
        case ownerID = "owner_id"
        case storagePath = "storage_path"
        case type
        case extractedText = "extracted_text"
        case createdAt = "created_at"
    }
}

private struct SignedURLDTO: Decodable {
    let signedURL: String?
    let signedUrl: String?

    private enum CodingKeys: String, CodingKey {
        case signedURL
        case signedUrl
    }
}

private struct GroupDTO: Decodable {
    let id: UUID
    let name: String
    let description: String?
    let inviteCode: String
    let role: Group.Role
    let memberCount: Int
    let createdAt: Date

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case description
        case inviteCode = "invite_code"
        case role
        case memberCount = "member_count"
        case createdAt = "created_at"
    }

    func toGroup() -> Group {
        Group(
            id: id,
            name: name,
            description: description,
            inviteCode: inviteCode,
            role: role,
            memberCount: memberCount,
            createdAt: createdAt
        )
    }
}

private struct GroupInsertDTO: Decodable {
    let id: UUID
    let name: String
}

private struct NotificationSettingsDTO: Decodable {
    let enabled: Bool
    let reminderDays: [Int]
    let reminderTime: String
    let quietStart: String?
    let quietEnd: String?
    let timezone: String

    private enum CodingKeys: String, CodingKey {
        case enabled
        case reminderDays = "reminder_days"
        case reminderTime = "reminder_time"
        case quietStart = "quiet_start"
        case quietEnd = "quiet_end"
        case timezone
    }

    func toModel() -> NotificationSettingsModel {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"

        let reminder = formatter.date(from: reminderTime) ?? Date()
        let quietStartDate = quietStart.flatMap { formatter.date(from: $0) }
        let quietEndDate = quietEnd.flatMap { formatter.date(from: $0) }

        return NotificationSettingsModel(
            enabled: enabled,
            reminderDays: reminderDays,
            reminderTime: reminder,
            quietStart: quietStartDate,
            quietEnd: quietEndDate,
            timezone: timezone
        )
    }
}
