import Foundation

struct SupabaseConfig {
    let projectURL: URL
    let anonKey: String
    let devEmail: String?
    let devPassword: String?

    static func load(from bundle: Bundle = .main) -> SupabaseConfig? {
        guard let rawURL = bundle.object(forInfoDictionaryKey: "SUPABASE_URL") as? String,
              let rawKey = bundle.object(forInfoDictionaryKey: "SUPABASE_ANON_KEY") as? String else {
            return nil
        }

        let urlString = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let keyString = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)

        guard let projectURL = URL(string: urlString),
              !keyString.isEmpty,
              !urlString.contains("YOUR-") && !keyString.contains("YOUR_") else {
            return nil
        }

        let email = (bundle.object(forInfoDictionaryKey: "SUPABASE_EMAIL") as? String)?.trimmedNilIfEmpty
        let password = (bundle.object(forInfoDictionaryKey: "SUPABASE_PASSWORD") as? String)?.trimmedNilIfEmpty

        return SupabaseConfig(
            projectURL: projectURL,
            anonKey: keyString,
            devEmail: email,
            devPassword: password
        )
    }

    var hasDevCredentials: Bool {
        devEmail != nil && devPassword != nil
    }

    var realtimeWebSocketURL: URL? {
        guard var components = URLComponents(url: projectURL, resolvingAgainstBaseURL: false) else {
            return nil
        }
        components.scheme = components.scheme == "https" ? "wss" : "ws"
        components.path = "/realtime/v1/websocket"
        components.queryItems = [
            URLQueryItem(name: "apikey", value: anonKey),
            URLQueryItem(name: "vsn", value: "1.0.0")
        ]
        return components.url
    }
}

private extension String {
    var trimmedNilIfEmpty: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
