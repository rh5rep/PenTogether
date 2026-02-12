import Foundation

struct AuthUser: Codable, Hashable {
    var id: UUID
    var email: String
}

struct AuthSession: Codable, Hashable {
    var accessToken: String
    var refreshToken: String
    var expiresAt: Date
    var user: AuthUser
}
