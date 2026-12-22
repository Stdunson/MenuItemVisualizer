import Foundation

/// Development configuration for connecting MenuLens to the Railway dev backend.
///
/// To avoid committing secrets to GitHub:
/// - Either set `API_BASE_URL` and `DEV_AUTH_TOKEN` in Xcode's Scheme -> Run -> Arguments -> Environment Variables,
/// - Or temporarily replace the placeholder strings locally without committing them.
enum APIConfig: Sendable {
    nonisolated static let defaultBaseURLString = "https://your-railway-dev-url.up.railway.app"
    nonisolated static let defaultDevTokenPlaceholder = "YOUR_DEV_AUTH_TOKEN_PLACEHOLDER"

    nonisolated static var baseURL: URL {
        if let raw = ProcessInfo.processInfo.environment["API_BASE_URL"]?.trimmingCharacters(in: .whitespacesAndNewlines),
           !raw.isEmpty {
            let withScheme = raw.contains("://") ? raw : "https://\(raw)"
            if let url = URL(string: withScheme) {
                return url
            }
        }
        return URL(string: defaultBaseURLString)!
    }

    nonisolated static var devToken: String? {
        let token = ProcessInfo.processInfo.environment["DEV_AUTH_TOKEN"]?.trimmingCharacters(in: .whitespacesAndNewlines)
            ?? defaultDevTokenPlaceholder
        return token.isEmpty ? nil : token
    }
}
