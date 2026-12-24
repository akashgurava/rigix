import Foundation
import OpenAPIURLSession
import RigixCore
import Testing

private enum LiveServerConfig {
    static let rawURL = ProcessInfo.processInfo.environment["RIGIX_LIVE_SERVER_URL"]

    static var isConfigured: Bool {
        guard let rawURL else {
            return false
        }
        return !rawURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

@Suite(.tags(.network), .timeLimit(.minutes(1)))
struct UnreachableServerTests {
    @Test func unreachableServerMapsToTransportError() async throws {
        let rawURL = ProcessInfo.processInfo.environment["RIGIX_UNREACHABLE_SERVER_URL"] ?? "http://127.0.0.1:1"
        let serverURL = try #require(URL(string: rawURL), "Invalid RIGIX_UNREACHABLE_SERVER_URL: \(rawURL)")
        let client = HealthClient(
            serverURL: serverURL,
            transport: URLSessionTransport(),
            sessionId: "sess-unreachable",
            clientVersion: RigixCore.version
        )

        try await TestFixtures.requireHealthError(client: client) { error in
            guard case let .transport(underlying) = error else {
                Issue.record("Expected .transport for unreachable server, got \(error)", severity: .error)
                return
            }
            let urlError = try #require(underlying as? URLError, "Expected URLError, got \(underlying)")
            #expect(urlError.code == .cannotConnectToHost || urlError.code == .timedOut)
            #expect(!urlError.localizedDescription.isEmpty)
        }
    }
}

@Suite(.tags(.liveServer), .timeLimit(.minutes(1)), .enabled(if: LiveServerConfig.isConfigured))
struct LiveServerTests {
    @Test func liveHealthReturnsOkWithPositiveTimestamp() async throws {
        let rawURL = try #require(LiveServerConfig.rawURL)
        let serverURL = try #require(URL(string: rawURL), "Invalid RIGIX_LIVE_SERVER_URL: \(rawURL)")
        let client = HealthClient(
            serverURL: serverURL,
            transport: URLSessionTransport(),
            sessionId: "sess-live-\(UUID().uuidString)",
            clientVersion: RigixCore.version
        )

        let response = try await client.fetchHealth()
        #expect(response.status == .ok)
        #expect(response.timestamp > 0)
        #expect(response.timestamp <= HealthClient.maxSafeInt)
    }

    @Test func liveEmptySessionIdReturnsInvalidRequestHeader() async throws {
        let rawURL = try #require(LiveServerConfig.rawURL)
        let serverURL = try #require(URL(string: rawURL), "Invalid RIGIX_LIVE_SERVER_URL: \(rawURL)")
        let client = HealthClient(
            serverURL: serverURL,
            transport: URLSessionTransport(),
            sessionId: "",
            clientVersion: RigixCore.version
        )

        try await TestFixtures.requireHealthError(client: client) { error in
            guard case let .serverError(statusCode, body) = error else {
                Issue.record("Expected .serverError for empty x-session-id, got \(error)", severity: .error)
                return
            }
            #expect(statusCode == 400)
            #expect(body.code == .INVALID_REQUEST_HEADER)
            #expect(!body.message.short.isEmpty)
            if let requestId = body.request_id {
                #expect(!requestId.isEmpty)
            }
        }
    }
}
