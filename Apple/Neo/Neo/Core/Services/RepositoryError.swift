import Foundation

enum RepositoryError: LocalizedError, Equatable {
    case notFound
    case invalidPhoto
    case remote

    var errorDescription: String? {
        switch self {
        case .notFound:
            "That record is no longer available."
        case .invalidPhoto:
            "Choose a photo from your library and try again."
        case .remote:
            "We couldn't reach your scrapbook. Check your connection and try again."
        }
    }
}

enum AuthErrorMessage {
    /// Signup reached Auth, but Auth did not return a session. The account is not treated as signed in.
    static let sessionMissingAfterSignUp = "The account was created, but Neo did not receive a session. Hosted email confirmation is still required, so you are not signed in. Turn off email confirmation for this project, then sign in with the same email and password."

    static func message(for error: Error, creatingAccount: Bool) -> String {
        let text = String(describing: error).lowercased()
        if text.contains("email not confirmed") || text.contains("not confirmed") {
            return sessionMissingAfterSignUp
        }
        if text.contains("already registered") || text.contains("already been registered") || text.contains("user already exists") {
            return "An account with that email already exists. Sign in instead."
        }
        if text.contains("over_email_send_rate_limit") || text.contains("rate limit") || text.contains("too many requests") {
            return rateLimit
        }
        if text.contains("password") && (text.contains("weak") || text.contains("short") || text.contains("at least") || text.contains("pwned")) {
            return "Choose a stronger password, then try again."
        }
        if text.contains("invalid") && text.contains("email") {
            return "Enter a valid email address."
        }
        if text.contains("network") || text.contains("offline") || text.contains("timed out") || text.contains("hostname") || text.contains("connection") {
            return "We couldn't reach Neo. Check your connection and try again."
        }
        if creatingAccount {
            return "We couldn't create the account. Check the email and try again."
        }
        return "That email and password didn't match."
    }

    static func recoveryMessage(for error: Error) -> String {
        let text = String(describing: error).lowercased()
        if text.contains("over_email_send_rate_limit") || text.contains("rate limit") || text.contains("too many requests") {
            return rateLimit
        }
        if text.contains("user not found") || text.contains("email not found") {
            return neutralRecovery
        }
        return "We couldn't send the email. Check the address and try again."
    }

    static let rateLimit = "Too many emails were sent. Wait a few minutes, then try once more."
    static let neutralRecovery = "If an account exists for that email, we sent a link. Open it on this iPhone."
    static let expiredLink = "That link has expired or was already used. Request a new one."
}
