import Foundation

/// Configuration errors raised while resolving live Rigix app settings.
public enum AppConfigurationError: Error, Equatable, Sendable {
    /// The configured server URL string is empty, whitespace-only, malformed, lacks an `http`/`https` scheme,
    /// uses plain `http` with a non-loopback host (outside `localhost`, `127.0.0.1`, or IPv6 loopback such as
    /// `[::1]` / `[0:0:0:0:0:0:0:1]`), omits a host, or includes disallowed query, fragment, or userinfo components.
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
    ///   but empty, whitespace-only, malformed, lacks an `http`/`https` scheme, uses plain `http` with a
    ///   non-loopback host (outside `localhost`, `127.0.0.1`, or IPv6 loopback such as `[::1]` /
    ///   `[0:0:0:0:0:0:0:1]`), omits a host, or includes query, fragment, or userinfo components; or
    ///   ``AppConfigurationError/invalidSessionId(_:)`` if `sessionId` is empty, has leading/trailing whitespace,
    ///   or contains non-printable/non-ASCII characters.
    public static func resolve(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        sessionId: String = UUID().uuidString
    ) throws(AppConfigurationError) -> AppConfiguration {
        let trimmedSessionId = sessionId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard
            !trimmedSessionId.isEmpty,
            trimmedSessionId == sessionId,
            sessionId.unicodeScalars.allSatisfy({ $0.isASCII && !isASCIIControl($0) })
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

        // Enforce HTTPS everywhere, plain HTTP only on explicit loopback hosts, and no query/fragment/userinfo.
        guard
            var components = URLComponents(string: candidate),
            let scheme = components.scheme?.lowercased(),
            let host = components.host,
            !host.isEmpty,
            scheme == "https" || (scheme == "http" && isLoopbackHost(host)),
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
    /// Replaces userinfo, query strings, and fragments with `redacted` (dropping passwords). If `raw` contains
    /// ASCII control characters (`< 0x20` or `0x7F`) or case-insensitively percent-encoded URL delimiters
    /// (`%40`, `%3F`, `%23`), returns `"<redacted>"`. If `raw` cannot be parsed with a non-empty host (such as
    /// scheme-less `user:pass@host` or `http:///user:pass@host`), returns `"<redacted>"` when it contains `@`,
    /// `?`, or `#`; otherwise returns `raw`. Also returns `"<redacted>"` if re-serialization fails.
    ///
    /// - Parameter raw: Raw server URL string to sanitize.
    /// - Returns: A redacted string safe to show in error output.
    public static func redactURL(_ raw: String) -> String {
        if containsEncodedDelimiterOrControl(raw) {
            return "<redacted>"
        }
        guard var components = URLComponents(string: raw), components.host?.isEmpty == false else {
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

    /// Returns whether `host` is an explicit local-development loopback hostname or IPv4/IPv6 loopback address.
    private static func isLoopbackHost(_ host: String) -> Bool {
        let lowercased = host.lowercased()
        if lowercased == "localhost" || lowercased == "127.0.0.1" {
            return true
        }
        let bareIPv6 = if lowercased.hasPrefix("["), lowercased.hasSuffix("]") {
            String(lowercased.dropFirst().dropLast())
        } else {
            lowercased
        }
        var address = in6_addr()
        guard bareIPv6.withCString({ inet_pton(AF_INET6, $0, &address) }) == 1 else {
            return false
        }
        return withUnsafeBytes(of: address) { bytes in
            bytes.prefix(15).allSatisfy { $0 == 0 } && bytes[15] == 1
        }
    }

    /// Flags case-insensitively percent-encoded URL delimiters (`%40`, `%3F`, `%23`) and ASCII C0/DEL control
    /// characters that could disguise credentials, queries, or fragments during parsing or display.
    private static func containsEncodedDelimiterOrControl(_ raw: String) -> Bool {
        let lowercased = raw.lowercased()
        if lowercased.contains("%40") || lowercased.contains("%3f") || lowercased.contains("%23") {
            return true
        }
        return raw.unicodeScalars.contains(where: isASCIIControl)
    }

    /// Returns whether `scalar` is an ASCII C0 control character (`< 0x20`) or DEL (`0x7F`).
    private static func isASCIIControl(_ scalar: Unicode.Scalar) -> Bool {
        scalar.value < 0x20 || scalar.value == 0x7F
    }
}
