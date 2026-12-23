import Foundation

/// Configuration errors raised while resolving live Rigix app settings.
public enum AppConfigurationError: Error, Equatable, Sendable {
    /// The configured server URL string is malformed, lacks an `http`/`https` scheme, or omits a host.
    case invalidServerURL(String)
}

/// Runtime configuration used by the Rigix Apple app to connect to the backend.
public struct AppConfiguration: Sendable, Equatable {
    /// Default local development backend URL matching `./dev.sh`.
    public static let defaultServerURLString = "http://localhost:8977"

    /// Optional environment variable overriding ``defaultServerURLString``.
    public static let serverURLEnvKey = "RIGIX_SERVER_URL"

    /// Validated backend base URL.
    public let serverURL: URL

    /// Client session identifier sent in `x-session-id`.
    public let sessionId: String

    /// Creates a validated app configuration.
    ///
    /// - Parameters:
    ///   - serverURL: Base URL of the Rigix backend.
    ///   - sessionId: Session identifier sent on outgoing API requests.
    public init(serverURL: URL, sessionId: String) {
        self.serverURL = serverURL
        self.sessionId = sessionId
    }

    /// Resolves app configuration from the provided environment dictionary.
    ///
    /// - Parameters:
    ///   - environment: Process environment dictionary (defaults to `ProcessInfo.processInfo.environment`).
    ///   - sessionId: Session identifier for this launch (defaults to a fresh UUID string).
    /// - Returns: Validated ``AppConfiguration``.
    /// - Throws: ``AppConfigurationError/invalidServerURL(_:)`` if a non-empty override is not a valid
    ///   `http` or `https` URL with a non-empty host.
    public static func resolve(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        sessionId: String = UUID().uuidString
    ) throws(AppConfigurationError) -> AppConfiguration {
        let rawOverride = environment[serverURLEnvKey]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let candidate = rawOverride.isEmpty ? defaultServerURLString : rawOverride

        guard
            let components = URLComponents(string: candidate),
            let scheme = components.scheme?.lowercased(),
            scheme == "http" || scheme == "https",
            let host = components.host,
            !host.isEmpty,
            let url = components.url
        else {
            throw .invalidServerURL(candidate)
        }

        return AppConfiguration(serverURL: url, sessionId: sessionId)
    }
}
