import Foundation

/// Configuration errors raised while resolving live Rigix app settings.
public enum AppConfigurationError: Error, Equatable, Sendable {
    /// The configured server URL string is empty, whitespace-only, malformed, lacks an `http`/`https` scheme,
    /// omits a host, or includes disallowed query, fragment, or userinfo components.
    case invalidServerURL(String)

    /// The configured session identifier is empty, has leading/trailing whitespace, or contains
    /// non-printable/non-ASCII characters.
    case invalidSessionId(String)
}

/// Runtime configuration used by the Rigix Apple app to connect to the backend.
public struct AppConfiguration: Sendable, Equatable {
    /// Default local development backend URL matching `./dev.sh`.
    public static let defaultServerURLString = "http://localhost:8977"

    /// Optional environment variable overriding ``defaultServerURLString``.
    public static let serverURLEnvKey = "RIGIX_SERVER_URL"

    /// Backend base URL (validated when constructed via ``resolve(environment:sessionId:)``).
    public let serverURL: URL

    /// Client session identifier sent in `x-session-id` (non-empty printable ASCII without leading/trailing
    /// whitespace, validated via ``resolve(environment:sessionId:)``).
    public let sessionId: String

    /// Creates an app configuration with a pre-validated server URL and session identifier.
    ///
    /// Kept `internal` so external callers construct instances via ``resolve(environment:sessionId:)``.
    init(serverURL: URL, sessionId: String) {
        self.serverURL = serverURL
        self.sessionId = sessionId
    }

    /// Resolves app configuration from the provided environment dictionary.
    ///
    /// - Parameters:
    ///   - environment: Process environment dictionary (defaults to `ProcessInfo.processInfo.environment`).
    ///   - sessionId: Non-empty printable ASCII session identifier without leading/trailing whitespace for this launch
    ///     (defaults to a fresh UUID string).
    /// - Returns: Validated ``AppConfiguration``.
    /// - Throws: ``AppConfigurationError/invalidServerURL(_:)`` if the `RIGIX_SERVER_URL` override is present
    ///   but empty, whitespace-only, malformed, lacks an `http`/`https` scheme, omits a host, or includes
    ///   query, fragment, or userinfo components; or ``AppConfigurationError/invalidSessionId(_:)`` if
    ///   `sessionId` is empty, has leading/trailing whitespace, or contains non-printable/non-ASCII characters.
    public static func resolve(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        sessionId: String = UUID().uuidString
    ) throws(AppConfigurationError) -> AppConfiguration {
        let trimmedSessionId = sessionId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard
            !trimmedSessionId.isEmpty,
            trimmedSessionId == sessionId,
            sessionId.unicodeScalars.allSatisfy({ $0.isASCII && $0.value >= 0x20 && $0.value != 0x7F })
        else {
            throw .invalidSessionId(sessionId)
        }
        let candidate: String
        let errorInput: String
        if let rawOverride = environment[serverURLEnvKey] {
            errorInput = rawOverride
            let trimmed = rawOverride.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                throw .invalidServerURL(rawOverride)
            }
            candidate = trimmed
        } else {
            errorInput = defaultServerURLString
            candidate = defaultServerURLString
        }

        guard
            var components = URLComponents(string: candidate),
            let scheme = components.scheme?.lowercased(),
            scheme == "http" || scheme == "https",
            let host = components.host,
            !host.isEmpty,
            components.query == nil,
            components.fragment == nil,
            components.user == nil,
            components.password == nil
        else {
            throw .invalidServerURL(errorInput)
        }

        components.scheme = scheme
        guard let url = components.url else {
            throw .invalidServerURL(errorInput)
        }

        return AppConfiguration(serverURL: url, sessionId: sessionId)
    }

    /// Redacts userinfo credentials, query strings, and fragments from a raw server URL string for safe display.
    ///
    /// Replaces userinfo with `redacted` (dropping passwords), query strings with `redacted`, and fragments with
    /// `redacted`. If `raw` cannot be parsed as URL components, returns `"<redacted>"` when it contains `@`, `?`,
    /// or `#`, otherwise `raw`. Also returns `"<redacted>"` if re-serialization fails.
    ///
    /// - Parameter raw: Raw server URL string to sanitize.
    /// - Returns: A redacted string safe to show in error output.
    public static func redactURL(_ raw: String) -> String {
        guard var components = URLComponents(string: raw) else {
            return raw.contains("@") || raw.contains("?") || raw.contains("#") ? "<redacted>" : raw
        }
        if components.user != nil || components.password != nil {
            components.user = "redacted"
            components.password = nil
        }
        if components.query != nil {
            components.query = "redacted"
        }
        if components.fragment != nil {
            components.fragment = "redacted"
        }
        return components.string ?? "<redacted>"
    }
}
