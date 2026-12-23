import Foundation
import HTTPTypes
import OpenAPIRuntime
import OpenAPIURLSession
import RigixCore

private enum CheckError: Error, CustomStringConvertible {
    case failed(String)

    var description: String {
        switch self {
        case let .failed(message):
            message
        }
    }
}

private enum StubTransportError: Error, Equatable {
    case connectionLost
}

private actor RequestRecorder {
    private(set) var lastRequest: HTTPRequest?

    func record(_ request: HTTPRequest) {
        lastRequest = request
    }
}

private struct MockClientTransport: ClientTransport {
    let recorder: RequestRecorder?
    let handler: @Sendable (HTTPRequest, HTTPBody?, URL, String) async throws -> (HTTPResponse, HTTPBody?)

    init(
        recorder: RequestRecorder? = nil,
        handler: @escaping @Sendable (HTTPRequest, HTTPBody?, URL, String) async throws -> (HTTPResponse, HTTPBody?)
    ) {
        self.recorder = recorder
        self.handler = handler
    }

    func send(
        _ request: HTTPRequest,
        body: HTTPBody?,
        baseURL: URL,
        operationID: String
    ) async throws -> (HTTPResponse, HTTPBody?) {
        if let recorder {
            await recorder.record(request)
        }
        return try await handler(request, body, baseURL, operationID)
    }
}

private func expect(_ condition: Bool, _ message: String) throws {
    guard condition else {
        throw CheckError.failed(message)
    }
}

private func headerValue(_ name: String, in request: HTTPRequest?) -> String? {
    guard let fieldName = HTTPField.Name(name) else {
        return nil
    }
    return request?.headerFields[fieldName]
}

private func jsonResponse(status: HTTPResponse.Status, json: String) -> (HTTPResponse, HTTPBody?) {
    var headers = HTTPFields()
    headers[.contentType] = "application/json"
    return (HTTPResponse(status: status, headerFields: headers), HTTPBody(json))
}

private let mockServerURL: URL = {
    let components = URLComponents(string: "https://rigix.test")
    guard let url = components?.url else {
        preconditionFailure("Invalid static mockServerURL")
    }
    return url
}()

private func makeClient(
    transport: any ClientTransport,
    sessionId: String = "sess-test",
    clientOs: Components.Schemas.ClientOs = .macos,
    clientVersion: String = "0.1.0"
) -> HealthClient {
    HealthClient(
        serverURL: mockServerURL,
        transport: transport,
        sessionId: sessionId,
        clientOs: clientOs,
        clientVersion: clientVersion
    )
}

private func expectHealthError(
    _ label: String,
    handler: @escaping @Sendable (HTTPRequest, HTTPBody?, URL, String) async throws -> (HTTPResponse, HTTPBody?),
    verify: (HealthClientError) throws -> Void
) async throws {
    let client = makeClient(transport: MockClientTransport(handler: handler))
    do {
        _ = try await client.fetchHealth()
        throw CheckError.failed("Expected HealthClientError for \(label)")
    } catch let error as HealthClientError {
        try verify(error)
    }
}

private func runChecks() async throws {
    guard !RigixCore.version.isEmpty else {
        throw CheckError.failed("RigixCore.version must not be empty")
    }

    // 1. Valid 200 GET /api/health sends mandatory Apple headers and decodes HealthResponse.
    do {
        let recorder = RequestRecorder()
        let transport = MockClientTransport(recorder: recorder) { _, _, _, _ in
            jsonResponse(
                status: .ok,
                json: #"{"status":"ok","timestamp":1700000000000}"#
            )
        }
        let client = makeClient(transport: transport)
        let response = try await client.fetchHealth()
        let request = await recorder.lastRequest
        try expect(request?.method == .get, "Expected GET method, got \(String(describing: request?.method))")
        try expect(
            request?.path == "/api/health",
            "Expected path /api/health, got \(String(describing: request?.path))"
        )
        try expect(
            headerValue("x-session-id", in: request) == "sess-test",
            "Expected x-session-id header 'sess-test'"
        )
        try expect(
            headerValue("x-client-platform", in: request) == "apple",
            "Expected x-client-platform header 'apple'"
        )
        try expect(
            headerValue("x-client-os", in: request) == "macos",
            "Expected x-client-os header 'macos'"
        )
        try expect(
            headerValue("x-client-version", in: request) == "0.1.0",
            "Expected x-client-version header '0.1.0'"
        )
        try expect(response.status == .ok, "Expected status .ok, got \(response.status)")
        try expect(
            response.timestamp == 1_700_000_000_000,
            "Expected timestamp 1700000000000, got \(response.timestamp)"
        )
    }

    // 2. 400 ErrorBody surfaces as HealthClientError.serverError preserving fields.
    let error400JSON = """
    {
      "code": "INVALID_REQUEST_HEADER",
      "message": { "short": "Missing header", "extra": "x-session-id" },
      "origin": "middleware",
      "repair_guide": "Send x-session-id",
      "request_id": "req-400"
    }
    """
    try await expectHealthError("400 response", handler: { _, _, _, _ in
        jsonResponse(status: .badRequest, json: error400JSON)
    }, verify: { error in
        guard case let .serverError(statusCode, body) = error else {
            throw CheckError.failed("Expected .serverError for 400, got \(error)")
        }
        try expect(statusCode == 400, "Expected statusCode 400, got \(statusCode)")
        try expect(body.code == .INVALID_REQUEST_HEADER, "Expected INVALID_REQUEST_HEADER, got \(body.code)")
        try expect(body.message.short == "Missing header", "Expected 'Missing header', got \(body.message.short)")
        try expect(body.request_id == "req-400", "Expected 'req-400', got \(String(describing: body.request_id))")
    })

    // 3. 500 ErrorBody surfaces as HealthClientError.serverError preserving fields.
    let error500JSON = """
    {
      "code": "SYSTEM_TIME_ERROR",
      "message": { "short": "Clock failure", "extra": null },
      "origin": null,
      "repair_guide": null,
      "request_id": "req-500"
    }
    """
    try await expectHealthError("500 response", handler: { _, _, _, _ in
        jsonResponse(status: .internalServerError, json: error500JSON)
    }, verify: { error in
        guard case let .serverError(statusCode, body) = error else {
            throw CheckError.failed("Expected .serverError for 500, got \(error)")
        }
        try expect(statusCode == 500, "Expected statusCode 500, got \(statusCode)")
        try expect(body.code == .SYSTEM_TIME_ERROR, "Expected SYSTEM_TIME_ERROR, got \(body.code)")
        try expect(body.message.short == "Clock failure", "Expected 'Clock failure', got \(body.message.short)")
        try expect(body.request_id == "req-500", "Expected 'req-500', got \(String(describing: body.request_id))")
    })

    // 4. Transport failure surfaces as HealthClientError.transport.
    try await expectHealthError("transport failure", handler: { _, _, _, _ in
        throw StubTransportError.connectionLost
    }, verify: { error in
        guard case let .transport(underlying) = error else {
            throw CheckError.failed("Expected .transport, got \(error)")
        }
        let stub = underlying as? StubTransportError
        try expect(stub == .connectionLost, "Expected StubTransportError.connectionLost, got \(underlying)")
    })

    // 5. Schema-invalid JSON payload surfaces as HealthClientError.decoding.
    try await expectHealthError("schema-invalid JSON", handler: { _, _, _, _ in
        jsonResponse(
            status: .ok,
            json: #"{"status":"invalid","timestamp":"not-a-number"}"#
        )
    }, verify: { error in
        guard case .decoding = error else {
            throw CheckError.failed("Expected .decoding for schema-invalid JSON, got \(error)")
        }
    })

    // 6. Undocumented HTTP status surfaces as HealthClientError.unexpectedStatus.
    try await expectHealthError("undocumented status", handler: { _, _, _, _ in
        (HTTPResponse(status: .serviceUnavailable), nil)
    }, verify: { error in
        guard case let .unexpectedStatus(statusCode) = error else {
            throw CheckError.failed("Expected .unexpectedStatus, got \(error)")
        }
        try expect(statusCode == 503, "Expected statusCode 503, got \(statusCode)")
    })

    // 7. 200 with nil body surfaces as HealthClientError.decoding.
    try await expectHealthError("nil 200 body", handler: { _, _, _, _ in
        var headers = HTTPFields()
        headers[.contentType] = "application/json"
        return (HTTPResponse(status: .ok, headerFields: headers), nil)
    }, verify: { error in
        guard case .decoding = error else {
            throw CheckError.failed("Expected .decoding for nil 200 body, got \(error)")
        }
    })

    // 8. 200 with non-JSON Content-Type surfaces as HealthClientError.decoding.
    try await expectHealthError("text/plain 200 body", handler: { _, _, _, _ in
        var headers = HTTPFields()
        headers[.contentType] = "text/plain"
        return (HTTPResponse(status: .ok, headerFields: headers), HTTPBody("ok"))
    }, verify: { error in
        guard case .decoding = error else {
            throw CheckError.failed("Expected .decoding for text/plain 200 body, got \(error)")
        }
    })

    // 9. Unknown extra JSON property is rejected (additionalProperties: false).
    try await expectHealthError("unknown extra property", handler: { _, _, _, _ in
        jsonResponse(
            status: .ok,
            json: #"{"status":"ok","timestamp":1700000000000,"unexpected":true}"#
        )
    }, verify: { error in
        guard case .decoding = error else {
            throw CheckError.failed("Expected .decoding for unknown extra property, got \(error)")
        }
    })

    // 10. Live check (server not running): unreachable server surfaces URLError via .transport.
    let unreachableRaw = ProcessInfo.processInfo.environment["RIGIX_UNREACHABLE_SERVER_URL"] ?? "http://127.0.0.1:1"
    guard let unreachableURL = URL(string: unreachableRaw) else {
        throw CheckError.failed("Invalid RIGIX_UNREACHABLE_SERVER_URL: \(unreachableRaw)")
    }
    let unreachableClient = HealthClient(
        serverURL: unreachableURL,
        transport: URLSessionTransport(),
        sessionId: "sess-unreachable-check",
        clientVersion: RigixCore.version
    )
    do {
        _ = try await unreachableClient.fetchHealth()
        throw CheckError.failed("Expected HealthClientError.transport for unreachable server")
    } catch let error as HealthClientError {
        guard case let .transport(underlying) = error else {
            throw CheckError.failed("Expected .transport for unreachable server, got \(error)")
        }
        try expect(
            !underlying.localizedDescription.isEmpty,
            "Expected non-empty transport error description"
        )
    }
}

private func runLiveServerChecks(serverURL: URL) async throws -> Int {
    let transport = URLSessionTransport()

    // 11. Live check (server running): 200 OK decodes exact OpenAPI HealthResponse struct.
    let validClient = HealthClient(
        serverURL: serverURL,
        transport: transport,
        sessionId: "sess-live-check",
        clientVersion: RigixCore.version
    )
    let health: Components.Schemas.HealthResponse = try await validClient.fetchHealth()
    try expect(health.status == .ok, "Expected live status .ok, got \(health.status)")
    try expect(health.timestamp > 0, "Expected live timestamp > 0, got \(health.timestamp)")

    // 12. Live check (server running): invalid header returns 400 ErrorBody parsed cleanly.
    let invalidHeaderClient = HealthClient(
        serverURL: serverURL,
        transport: transport,
        sessionId: "",
        clientVersion: RigixCore.version
    )
    do {
        _ = try await invalidHeaderClient.fetchHealth()
        throw CheckError.failed("Expected HealthClientError.serverError for empty x-session-id")
    } catch let error as HealthClientError {
        guard case let .serverError(statusCode, body) = error else {
            throw CheckError.failed("Expected .serverError for empty x-session-id, got \(error)")
        }
        try expect(statusCode == 400, "Expected live statusCode 400, got \(statusCode)")
        try expect(
            body.code == .INVALID_REQUEST_HEADER,
            "Expected INVALID_REQUEST_HEADER, got \(body.code)"
        )
        try expect(!body.message.short.isEmpty, "Expected non-empty live ErrorBody.message.short")
        if let requestId = body.request_id {
            try expect(!requestId.isEmpty, "Expected live ErrorBody.request_id to be nil or non-empty")
        }
    }

    return 2
}

do {
    try await runChecks()
    var totalChecks = 10
    if let liveRaw = ProcessInfo.processInfo.environment["RIGIX_LIVE_SERVER_URL"], !liveRaw.isEmpty {
        guard let liveURL = URL(string: liveRaw) else {
            throw CheckError.failed("Invalid RIGIX_LIVE_SERVER_URL: \(liveRaw)")
        }
        totalChecks += try await runLiveServerChecks(serverURL: liveURL)
        print("PASS: RigixCoreChecks (version \(RigixCore.version), \(totalChecks) checks, live server verified)")
    } else {
        print("PASS: RigixCoreChecks (version \(RigixCore.version), \(totalChecks) checks, live server skipped)")
    }
} catch {
    fputs("FAIL: \(error)\n", stderr)
    exit(1)
}
