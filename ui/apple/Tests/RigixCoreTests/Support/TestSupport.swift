import Foundation
import HTTPTypes
import OpenAPIRuntime
import RigixCore
import Testing

extension Tag {
    @Tag static var configuration: Self
    @Tag static var healthClient: Self
    @Tag static var viewModel: Self
    @Tag static var network: Self
    @Tag static var liveServer: Self
}

enum StubTransportError: Error, Equatable, Sendable {
    case connectionLost
}

struct RecordedRequest: Sendable {
    let request: HTTPRequest
    let baseURL: URL
    let operationID: String
}

actor RequestRecorder {
    private(set) var last: RecordedRequest?

    var lastRequest: HTTPRequest? {
        last?.request
    }

    func record(request: HTTPRequest, baseURL: URL, operationID: String) {
        last = RecordedRequest(request: request, baseURL: baseURL, operationID: operationID)
    }
}

struct MockClientTransport: ClientTransport {
    var recorder: RequestRecorder?
    let handler: @Sendable (HTTPRequest, HTTPBody?, URL, String) async throws -> (HTTPResponse, HTTPBody?)

    func send(
        _ request: HTTPRequest,
        body: HTTPBody?,
        baseURL: URL,
        operationID: String
    ) async throws -> (HTTPResponse, HTTPBody?) {
        if let recorder {
            await recorder.record(request: request, baseURL: baseURL, operationID: operationID)
        }
        return try await handler(request, body, baseURL, operationID)
    }
}

struct RecordingMiddleware: ClientMiddleware {
    let onIntercept: @Sendable (inout HTTPRequest, URL, String) async throws -> Void

    func intercept(
        _ request: HTTPRequest,
        body: HTTPBody?,
        baseURL: URL,
        operationID: String,
        next: @Sendable (HTTPRequest, HTTPBody?, URL) async throws -> (HTTPResponse, HTTPBody?)
    ) async throws -> (HTTPResponse, HTTPBody?) {
        var mutableRequest = request
        try await onIntercept(&mutableRequest, baseURL, operationID)
        return try await next(mutableRequest, body, baseURL)
    }
}

struct FailingBodyStream: AsyncSequence, Sendable {
    typealias Element = ArraySlice<UInt8>

    let error: any Error & Sendable

    struct AsyncIterator: AsyncIteratorProtocol {
        let error: any Error & Sendable

        mutating func next() async throws -> ArraySlice<UInt8>? {
            throw error
        }
    }

    func makeAsyncIterator() -> AsyncIterator {
        AsyncIterator(error: error)
    }
}

actor MockHealthClient: HealthClientProtocol {
    private var results: [Result<Components.Schemas.HealthResponse, HealthClientError>]
    private(set) var callCount = 0

    init(_ results: [Result<Components.Schemas.HealthResponse, HealthClientError>]) {
        self.results = results
    }

    func fetchHealth() async throws(HealthClientError) -> Components.Schemas.HealthResponse {
        callCount += 1
        guard !results.isEmpty else {
            preconditionFailure("MockHealthClient results exhausted")
        }
        return try results.removeFirst().get()
    }
}

/// Pauses each `fetchHealth()` call until `resume(call:with:)` releases it by 0-based arrival index
/// (after `waitForCalls(_:)` confirms the call has suspended). Actor isolation guarantees the continuation
/// is appended before any woken waiter can re-enter `resume(call:with:)`.
actor GatedHealthClient: HealthClientProtocol {
    private var pending: [CheckedContinuation<Result<Components.Schemas.HealthResponse, HealthClientError>, Never>] = []
    private var started: [CheckedContinuation<Void, Never>] = []
    private(set) var callCount = 0

    func waitForCalls(_ target: Int) async {
        while callCount < target {
            await withCheckedContinuation { continuation in
                started.append(continuation)
            }
        }
    }

    func resume(call index: Int, with result: Result<Components.Schemas.HealthResponse, HealthClientError>) {
        guard pending.indices.contains(index) else {
            preconditionFailure("GatedHealthClient call index \(index) out of range (pending: \(pending.count))")
        }
        pending[index].resume(returning: result)
    }

    func fetchHealth() async throws(HealthClientError) -> Components.Schemas.HealthResponse {
        callCount += 1
        let waiters = started
        started.removeAll()
        for waiter in waiters {
            waiter.resume()
        }
        let result = await withCheckedContinuation { continuation in
            pending.append(continuation)
        }
        return try result.get()
    }
}

enum TestFixtures {
    static let mockServerURL: URL = {
        guard let url = URLComponents(string: "https://rigix.test")?.url else {
            preconditionFailure("Invalid static mockServerURL")
        }
        return url
    }()

    static func headerValue(_ name: String, in request: HTTPRequest?) -> String? {
        guard let fieldName = HTTPField.Name(name) else {
            return nil
        }
        return request?.headerFields[fieldName]
    }

    static func jsonResponse(
        status: HTTPResponse.Status,
        json: String,
        contentType: String? = "application/json"
    ) -> (HTTPResponse, HTTPBody?) {
        var headers = HTTPFields()
        if let contentType {
            headers[.contentType] = contentType
        }
        return (HTTPResponse(status: status, headerFields: headers), HTTPBody(json))
    }

    static func failingStreamResponse(error: any Error & Sendable) -> (HTTPResponse, HTTPBody?) {
        var headers = HTTPFields()
        headers[.contentType] = "application/json"
        return (
            HTTPResponse(status: .ok, headerFields: headers),
            HTTPBody(
                FailingBodyStream(error: error),
                length: .unknown,
                iterationBehavior: .single
            )
        )
    }

    static func makeOkTransport(
        recorder: RequestRecorder? = nil,
        json: String = #"{"status":"ok","timestamp":1700000000000}"#
    ) -> MockClientTransport {
        MockClientTransport(recorder: recorder) { _, _, _, _ in
            jsonResponse(status: .ok, json: json)
        }
    }

    static func makeClient(
        serverURL: URL = mockServerURL,
        transport: any ClientTransport,
        sessionId: String = "sess-test",
        clientOs: Components.Schemas.ClientOs? = nil,
        clientVersion: String = RigixCore.version,
        middlewares: [any ClientMiddleware] = []
    ) -> HealthClient {
        HealthClient(
            serverURL: serverURL,
            transport: transport,
            sessionId: sessionId,
            clientOs: clientOs,
            clientVersion: clientVersion,
            middlewares: middlewares
        )
    }

    static func requireHealthError(
        client: HealthClient,
        sourceLocation: SourceLocation = #_sourceLocation,
        verify: (HealthClientError) throws -> Void
    ) async throws {
        let error = try await #require(throws: HealthClientError.self, sourceLocation: sourceLocation) {
            _ = try await client.fetchHealth()
        }
        try verify(error)
    }

    static func requireHealthError(
        serverURL: URL = mockServerURL,
        sourceLocation: SourceLocation = #_sourceLocation,
        handler: @escaping @Sendable (HTTPRequest, HTTPBody?, URL, String) async throws -> (HTTPResponse, HTTPBody?),
        verify: (HealthClientError) throws -> Void
    ) async throws {
        try await requireHealthError(
            client: makeClient(serverURL: serverURL, transport: MockClientTransport(handler: handler)),
            sourceLocation: sourceLocation,
            verify: verify
        )
    }

    static func requireTransportError(
        sourceLocation: SourceLocation = #_sourceLocation,
        handler: @escaping @Sendable (HTTPRequest, HTTPBody?, URL, String) async throws -> (HTTPResponse, HTTPBody?),
        verify: (any Error) throws -> Void
    ) async throws {
        try await requireHealthError(sourceLocation: sourceLocation, handler: handler) { error in
            guard case let .transport(underlying) = error else {
                Issue.record("Expected .transport, got \(error)", severity: .error, sourceLocation: sourceLocation)
                return
            }
            try verify(underlying)
        }
    }
}
