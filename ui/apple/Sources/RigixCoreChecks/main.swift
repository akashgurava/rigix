import Foundation
import HTTPTypes
import OpenAPIRuntime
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
    let recorder: RequestRecorder
    let handler: @Sendable (HTTPRequest, HTTPBody?, URL, String) async throws -> (HTTPResponse, HTTPBody?)

    func send(
        _ request: HTTPRequest,
        body: HTTPBody?,
        baseURL: URL,
        operationID: String
    ) async throws -> (HTTPResponse, HTTPBody?) {
        await recorder.record(request)
        return try await handler(request, body, baseURL, operationID)
    }
}

private func expect(_ condition: Bool, _ message: String) throws {
    guard condition else {
        throw CheckError.failed(message)
    }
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

private func runChecks() async throws {
    guard !RigixCore.version.isEmpty else {
        throw CheckError.failed("RigixCore.version must not be empty")
    }

    // 1. Valid 200 GET /api/health payload decodes to typed HealthResponse.
    do {
        let recorder = RequestRecorder()
        let transport = MockClientTransport(recorder: recorder) { _, _, _, _ in
            jsonResponse(
                status: .ok,
                json: #"{"status":"ok","timestamp":1700000000000}"#
            )
        }
        let client = HealthClient(serverURL: mockServerURL, transport: transport)
        let response = try await client.fetchHealth()
        let request = await recorder.lastRequest
        try expect(request?.method == .get, "Expected GET method, got \(String(describing: request?.method))")
        try expect(
            request?.path == "/api/health",
            "Expected path /api/health, got \(String(describing: request?.path))"
        )
        try expect(response.status == .ok, "Expected status .ok, got \(response.status)")
        try expect(
            response.timestamp == 1_700_000_000_000,
            "Expected timestamp 1700000000000, got \(response.timestamp)"
        )
    }

    // 2. 400 ErrorBody surfaces as HealthClientError.serverError preserving fields.
    do {
        let recorder = RequestRecorder()
        let errorJSON = """
        {
          "code": "INVALID_REQUEST_HEADER",
          "message": { "short": "Missing header", "extra": "x-session-id" },
          "origin": "middleware",
          "repair_guide": "Send x-session-id",
          "request_id": "req-400"
        }
        """
        let transport = MockClientTransport(recorder: recorder) { _, _, _, _ in
            jsonResponse(status: .badRequest, json: errorJSON)
        }
        let client = HealthClient(serverURL: mockServerURL, transport: transport)
        do {
            _ = try await client.fetchHealth()
            throw CheckError.failed("Expected HealthClientError.serverError for 400 response")
        } catch let error as HealthClientError {
            guard case let .serverError(statusCode, body) = error else {
                throw CheckError.failed("Expected .serverError for 400, got \(error)")
            }
            try expect(statusCode == 400, "Expected statusCode 400, got \(statusCode)")
            try expect(body.code == .INVALID_REQUEST_HEADER, "Expected INVALID_REQUEST_HEADER, got \(body.code)")
            try expect(body.message.short == "Missing header", "Expected 'Missing header', got \(body.message.short)")
            try expect(body.request_id == "req-400", "Expected 'req-400', got \(String(describing: body.request_id))")
        }
    }

    // 3. 500 ErrorBody surfaces as HealthClientError.serverError preserving fields.
    do {
        let recorder = RequestRecorder()
        let errorJSON = """
        {
          "code": "SYSTEM_TIME_ERROR",
          "message": { "short": "Clock failure", "extra": null },
          "origin": null,
          "repair_guide": null,
          "request_id": "req-500"
        }
        """
        let transport = MockClientTransport(recorder: recorder) { _, _, _, _ in
            jsonResponse(status: .internalServerError, json: errorJSON)
        }
        let client = HealthClient(serverURL: mockServerURL, transport: transport)
        do {
            _ = try await client.fetchHealth()
            throw CheckError.failed("Expected HealthClientError.serverError for 500 response")
        } catch let error as HealthClientError {
            guard case let .serverError(statusCode, body) = error else {
                throw CheckError.failed("Expected .serverError for 500, got \(error)")
            }
            try expect(statusCode == 500, "Expected statusCode 500, got \(statusCode)")
            try expect(body.code == .SYSTEM_TIME_ERROR, "Expected SYSTEM_TIME_ERROR, got \(body.code)")
            try expect(body.message.short == "Clock failure", "Expected 'Clock failure', got \(body.message.short)")
            try expect(body.request_id == "req-500", "Expected 'req-500', got \(String(describing: body.request_id))")
        }
    }

    // 4. Transport failure surfaces as HealthClientError.transport.
    do {
        let recorder = RequestRecorder()
        let transport = MockClientTransport(recorder: recorder) { _, _, _, _ in
            throw StubTransportError.connectionLost
        }
        let client = HealthClient(serverURL: mockServerURL, transport: transport)
        do {
            _ = try await client.fetchHealth()
            throw CheckError.failed("Expected HealthClientError.transport")
        } catch let error as HealthClientError {
            guard case let .transport(underlying) = error else {
                throw CheckError.failed("Expected .transport, got \(error)")
            }
            let stub = underlying as? StubTransportError
            try expect(stub == .connectionLost, "Expected StubTransportError.connectionLost, got \(underlying)")
        }
    }

    // 5. Malformed JSON payload surfaces as HealthClientError.decoding.
    do {
        let recorder = RequestRecorder()
        let transport = MockClientTransport(recorder: recorder) { _, _, _, _ in
            jsonResponse(
                status: .ok,
                json: #"{"status":"invalid","timestamp":"not-a-number"}"#
            )
        }
        let client = HealthClient(serverURL: mockServerURL, transport: transport)
        do {
            _ = try await client.fetchHealth()
            throw CheckError.failed("Expected HealthClientError.decoding")
        } catch let error as HealthClientError {
            guard case .decoding = error else {
                throw CheckError.failed("Expected .decoding, got \(error)")
            }
        }
    }

    // 6. Undocumented HTTP status surfaces as HealthClientError.unexpectedStatus.
    do {
        let recorder = RequestRecorder()
        let transport = MockClientTransport(recorder: recorder) { _, _, _, _ in
            (HTTPResponse(status: .serviceUnavailable), nil)
        }
        let client = HealthClient(serverURL: mockServerURL, transport: transport)
        do {
            _ = try await client.fetchHealth()
            throw CheckError.failed("Expected HealthClientError.unexpectedStatus")
        } catch let error as HealthClientError {
            guard case let .unexpectedStatus(statusCode) = error else {
                throw CheckError.failed("Expected .unexpectedStatus, got \(error)")
            }
            try expect(statusCode == 503, "Expected statusCode 503, got \(statusCode)")
        }
    }
}

do {
    try await runChecks()
    print("PASS: RigixCoreChecks (version \(RigixCore.version), 6 checks)")
} catch {
    fputs("FAIL: \(error)\n", stderr)
    exit(1)
}
