import Foundation

enum AuthCallback {
    static let scheme = "com.neo.petcompanion"
    static let url = URL(string: "com.neo.petcompanion://auth/callback")!
    /// The reset email opens this page. The page then opens the app. A custom-scheme address in the email itself does not return to Neo.
    static let passwordResetRedirect = URL(string: "https://www.neochronicles.com/auth/confirm")!
    static let pendingRecoveryKey = "neo.pendingPasswordRecovery"

    static func matches(_ url: URL) -> Bool {
        url.scheme?.caseInsensitiveCompare(scheme) == .orderedSame
    }

    static func isRecovery(_ url: URL) -> Bool {
        value("type", in: url) == "recovery"
    }

    static func tokenHash(in url: URL) -> String? {
        value("token_hash", in: url)
    }

    static func value(_ name: String, in url: URL) -> String? {
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        if let found = components?.queryItems?.first(where: { $0.name == name })?.value, !found.isEmpty {
            return found
        }
        guard let fragment = components?.fragment else { return nil }
        for item in fragment.split(separator: "&") {
            let parts = item.split(separator: "=", maxSplits: 1)
            guard parts.count == 2, parts[0] == Substring(name) else { continue }
            let raw = String(parts[1])
            let decoded = raw.removingPercentEncoding ?? raw
            if !decoded.isEmpty { return decoded }
        }
        return nil
    }
}
