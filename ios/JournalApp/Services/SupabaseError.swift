import Foundation

enum SupabaseError: Error, LocalizedError {
    case invalidResponse
    case unauthorized
    case server(String)
    case decoding

    var errorDescription: String? {
        switch self {
        case .invalidResponse: return "Invalid response from server."
        case .unauthorized: return "You are not authenticated."
        case .server(let message): return message
        case .decoding: return "Unable to decode server payload."
        }
    }
}
