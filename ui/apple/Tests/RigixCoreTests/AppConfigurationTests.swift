import Foundation
import RigixCore
import Testing

@Suite(.tags(.configuration))
struct AppConfigurationTests {
    struct InvalidURLCase: CustomTestStringConvertible, Sendable {
        let raw: String
        var testDescription: String { "invalidURL(\(String(reflecting: raw)))" }
    }

    struct InvalidSessionIdCase: CustomTestStringConvertible, Sendable {
        let raw: String
        var testDescription: String { "invalidSessionId(\(String(reflecting: raw)))" }
    }

    struct RedactURLCase: CustomTestStringConvertible, Sendable {
        let input: String
        let expected: String
        var testDescription: String { "redact(\(String(reflecting: input)))" }
    }

    @Test func coreVersionIsSemVer() {
        #expect(RigixCore.version == "0.1.0")
        let pattern = /^\d+\.\d+\.\d+(-[0-9A-Za-z.-]+)?$/
        #expect(RigixCore.version.wholeMatch(of: pattern) != nil)
    }

    @Test func defaultsToLocalhostWithValidUUIDSessionId() throws {
        #expect(AppConfiguration.defaultServerURLString == "http://localhost:8977")
        let config = try AppConfiguration.resolve(environment: [:])
        #expect(config.serverURL.absoluteString == AppConfiguration.defaultServerURLString)
        #expect(UUID(uuidString: config.sessionId) != nil)

        let second = try AppConfiguration.resolve(environment: [:])
        #expect(config.sessionId != second.sessionId)
    }

    @Test func unrelatedEnvironmentKeysUseDefaultURL() throws {
        let config = try AppConfiguration.resolve(
            environment: ["OTHER_KEY": "https://ignored.example"],
            sessionId: "sess-1"
        )
        #expect(config.serverURL.absoluteString == AppConfiguration.defaultServerURLString)
        #expect(config.sessionId == "sess-1")
    }

    @Test(arguments: [
        ("http://localhost:8977", "http://localhost:8977"),
        ("http://LOCALHOST:8977", "http://LOCALHOST:8977"),
        ("http://127.0.0.1:8977", "http://127.0.0.1:8977"),
        ("  https://rigix.example:8443  ", "https://rigix.example:8443"),
        ("HTTPS://rigix.example:8443", "https://rigix.example:8443"),
        ("HtTpS://rigix.example:8443", "https://rigix.example:8443"),
        ("https://rigix.example", "https://rigix.example"),
        ("http://localhost:8977/", "http://localhost:8977/"),
        ("http://localhost:8977/rigix", "http://localhost:8977/rigix"),
        ("http://[::1]:8977", "http://[::1]:8977"),
        ("http://[0:0:0:0:0:0:0:1]:8977", "http://[0:0:0:0:0:0:0:1]:8977"),
    ])
    func acceptsValidServerURLOverrides(raw: String, expected: String) throws {
        let config = try AppConfiguration.resolve(
            environment: [AppConfiguration.serverURLEnvKey: raw],
            sessionId: "sess-ok"
        )
        #expect(config.serverURL.absoluteString == expected)
        #expect(config.sessionId == "sess-ok")
    }

    @Test(arguments: [
        InvalidURLCase(raw: ""),
        InvalidURLCase(raw: "   "),
        InvalidURLCase(raw: "\t\n"),
        InvalidURLCase(raw: "http://"),
        InvalidURLCase(raw: "https://"),
        InvalidURLCase(raw: "http://:8977"),
        InvalidURLCase(raw: "ftp://localhost:8977"),
        InvalidURLCase(raw: "ws://localhost:8977"),
        InvalidURLCase(raw: "file:///etc/hosts"),
        InvalidURLCase(raw: "localhost:8977"),
        InvalidURLCase(raw: "//localhost:8977"),
        InvalidURLCase(raw: "http://localhost:8977?"),
        InvalidURLCase(raw: "http://localhost:8977?foo=bar"),
        InvalidURLCase(raw: "http://localhost:8977#"),
        InvalidURLCase(raw: "http://localhost:8977#frag"),
        InvalidURLCase(raw: "http://user:pass@localhost:8977"),
        InvalidURLCase(raw: "http://user@localhost:8977"),
        InvalidURLCase(raw: "http://:pass@localhost:8977"),
        InvalidURLCase(raw: "http://@localhost:8977"),
        InvalidURLCase(raw: "http://rigix.example:8977"),
        InvalidURLCase(raw: "http://192.168.1.10:8977"),
        InvalidURLCase(raw: "http://10.0.0.1:8977"),
        InvalidURLCase(raw: "http://localhost.evil.example:8977"),
        InvalidURLCase(raw: "http://0.0.0.0:8977"),
        InvalidURLCase(raw: "http://127.0.0.2:8977"),
        InvalidURLCase(raw: "http://localhost.:8977"),
        InvalidURLCase(raw: "not a url"),
    ])
    func rejectsInvalidServerURLOverrides(_ testCase: InvalidURLCase) throws {
        let error = try #require(throws: AppConfigurationError.self) {
            try AppConfiguration.resolve(
                environment: [AppConfiguration.serverURLEnvKey: testCase.raw],
                sessionId: "sess-ok"
            )
        }
        #expect(error == .invalidServerURL(testCase.raw))
    }

    @Test(arguments: ["a", "a b", "!", "~", "sess-123_ABC"])
    func acceptsValidSessionIdBoundaries(_ sessionId: String) throws {
        let config = try AppConfiguration.resolve(environment: [:], sessionId: sessionId)
        #expect(config.sessionId == sessionId)
    }

    @Test(arguments: [
        InvalidSessionIdCase(raw: ""),
        InvalidSessionIdCase(raw: "   "),
        InvalidSessionIdCase(raw: "\n"),
        InvalidSessionIdCase(raw: "\t"),
        InvalidSessionIdCase(raw: " sess"),
        InvalidSessionIdCase(raw: "sess "),
        InvalidSessionIdCase(raw: " sess "),
        InvalidSessionIdCase(raw: "sess\n1"),
        InvalidSessionIdCase(raw: "sess\t1"),
        InvalidSessionIdCase(raw: "sess\u{001F}1"),
        InvalidSessionIdCase(raw: "sess\u{007F}1"),
        InvalidSessionIdCase(raw: "sess-🚀"),
    ])
    func rejectsInvalidSessionIds(_ testCase: InvalidSessionIdCase) throws {
        let error = try #require(throws: AppConfigurationError.self) {
            try AppConfiguration.resolve(environment: [:], sessionId: testCase.raw)
        }
        #expect(error == .invalidSessionId(testCase.raw))
    }

    @Test func configurationEquatable() throws {
        let first = try AppConfiguration.resolve(environment: [:], sessionId: "same")
        let second = try AppConfiguration.resolve(environment: [:], sessionId: "same")
        let different = try AppConfiguration.resolve(environment: [:], sessionId: "other")
        #expect(first == second)
        #expect(first != different)
    }

    @Test(arguments: [
        RedactURLCase(
            input: "http://localhost:8977",
            expected: "http://localhost:8977"
        ),
        RedactURLCase(
            input: "http://user:secret@localhost:8977",
            expected: "http://redacted@localhost:8977"
        ),
        RedactURLCase(
            input: "http://user@localhost:8977",
            expected: "http://redacted@localhost:8977"
        ),
        RedactURLCase(
            input: "http://:secret@localhost:8977",
            expected: "http://redacted@localhost:8977"
        ),
        RedactURLCase(
            input: "https://rigix.example:8443/api?token=secret",
            expected: "https://rigix.example:8443/api?redacted"
        ),
        RedactURLCase(
            input: "https://rigix.example:8443/api#secret",
            expected: "https://rigix.example:8443/api#redacted"
        ),
        RedactURLCase(
            input: "https://user:pass@rigix.example?token=secret#frag",
            expected: "https://redacted@rigix.example?redacted#redacted"
        ),
        RedactURLCase(
            input: "http://[bad host/user@secret",
            expected: "<redacted>"
        ),
        RedactURLCase(
            input: "http://[bad host/?token=secret",
            expected: "<redacted>"
        ),
        RedactURLCase(
            input: "http://[bad host/#secret",
            expected: "<redacted>"
        ),
        RedactURLCase(
            input: "user:secret@rigix.example",
            expected: "<redacted>"
        ),
        RedactURLCase(
            input: "user:pass@host/path",
            expected: "<redacted>"
        ),
        RedactURLCase(
            input: "http:///user:pass@host",
            expected: "<redacted>"
        ),
        RedactURLCase(
            input: "http://localhost:8977/user%40secret",
            expected: "<redacted>"
        ),
        RedactURLCase(
            input: "http://localhost:8977/a\nb",
            expected: "<redacted>"
        ),
        RedactURLCase(
            input: "http://[bad host/user%40secret",
            expected: "<redacted>"
        ),
        RedactURLCase(
            input: "http://[bad host/%3ftoken=secret",
            expected: "<redacted>"
        ),
        RedactURLCase(
            input: "http://[bad host/%3Ftoken=secret",
            expected: "<redacted>"
        ),
        RedactURLCase(
            input: "http://[bad host/%23frag",
            expected: "<redacted>"
        ),
        RedactURLCase(
            input: "http://[bad host/\nsecret",
            expected: "<redacted>"
        ),
        RedactURLCase(
            input: "http://[bad host/\u{007F}secret",
            expected: "<redacted>"
        ),
        RedactURLCase(
            input: "http://[bad host",
            expected: "http://[bad host"
        ),
    ])
    func redactsSensitiveURLComponents(_ testCase: RedactURLCase) {
        #expect(AppConfiguration.redactURL(testCase.input) == testCase.expected)
    }
}
