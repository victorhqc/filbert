import Core
import Foundation

enum AntigravityError: String, DiagnosticError, LocalizedError {
    case launchFailed = "launch-failed"
    case timeout
    case failed = "usage-failed"
    case invalidReport = "invalid-report"
    case signedOut = "signed-out"
    case apiKey = "unsupported-api-key"
    case unsupported = "unsupported-cli"
    case rateLimited = "rate-limited"
    case network

    var diagnosticCode: String {
        rawValue
    }

    var errorDescription: String? {
        switch self {
        case .launchFailed:
            String(displayLocalized: "Install Antigravity CLI", bundle: .module)
        case .timeout:
            String(displayLocalized: "Antigravity CLI usage request timed out. Try again later.", bundle: .module)
        case .failed:
            String(
                displayLocalized: "Antigravity CLI stopped before usage limits could be read. Try again.",
                bundle: .module
            )
        case .invalidReport:
            String(
                displayLocalized: "Antigravity CLI returned data Filbert could not read. Update Filbert and try again.",
                bundle: .module
            )
        case .signedOut:
            String(
                displayLocalized: "Antigravity CLI is signed out. Open Antigravity CLI and sign in with Google.",
                bundle: .module
            )
        case .apiKey:
            String(displayLocalized: "Sign in to Antigravity CLI with Google instead of an API key.", bundle: .module)
        case .unsupported:
            String(displayLocalized: "Update Antigravity CLI to a version that supports usage limits.", bundle: .module)
        case .rateLimited:
            String(displayLocalized: "Antigravity CLI is rate limited. Try again later.", bundle: .module)
        case .network:
            String(
                displayLocalized: "Could not reach Antigravity CLI usage service. Check your connection and try again.",
                bundle: .module
            )
        }
    }

    static func reported(in data: Data) -> Self? {
        struct Failure: Decodable {
            let status: String
            let error: String?
        }
        guard let failure = try? JSONDecoder().decode(Failure.self, from: data),
              failure.status == "ERROR" else { return nil }
        return classify(failure.error ?? "") ?? .failed
    }

    static func classify(_ message: String) -> Self? {
        let text = message.lowercased()
        if text.contains("api key") || text.contains("api-key") {
            return .apiKey
        }
        if text.contains("sign in") || text.contains("not logged in") || text.contains("invalid_grant") {
            return .signedOut
        }
        if text.contains("usage"), text.contains("unexpected argument") || text.contains("unknown command") {
            return .unsupported
        }
        if text.contains("too many requests") || text.contains("rate limit") || text.contains("http 429") {
            return .rateLimited
        }
        if text.contains("network unreachable") || text.contains("no such host") || text.contains("dial tcp") {
            return .network
        }
        return nil
    }
}
