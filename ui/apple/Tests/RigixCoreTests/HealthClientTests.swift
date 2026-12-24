import Foundation
import HTTPTypes
import OpenAPIRuntime
import RigixCore
import Testing

@Suite(.tags(.healthClient))
struct HealthClientTests {
    @Test func sendsRequiredHeadersAndDecodesOkResponse() async throws {
        let recorder = RequestRecorder()
        let baseURL = try #require(URL(string: "https://rigix.test/rigix"))
        let client = TestFixtures.makeClient(
            serverURL: baseURL,
            transport: TestFixtures.makeOkTransport(recorder: recorder),
            sessionId: "sess-123"
        )

        let response = try await client.fetchHealth()
        #expect(response.status == .ok)
        #expect(response.timestamp == 1_700_000_000_000)

        let recorded = try #require(await recorder.last)
        #expect(recorded.operationID == "health_handler")
        #expect(recorded.baseURL == baseURL)
        #expect(TestFixtures.headerValue("x-session-id", in: recorded.request) == "sess-123")
        #expect(TestFixtures.headerValue("x-client-platform", in: recorded.request) == "apple")
        #expect(TestFixtures.headerValue("x-client-os", in: recorded.request) == "macos")
        #expect(TestFixtures.headerValue("x-client-version", in: recorded.request) == RigixCore.version)
    }

    @Test func sendsCustomClientVersionOverride() async throws {
        let recorder = RequestRecorder()
        let client = TestFixtures.makeClient(
            transport: TestFixtures.makeOkTransport(recorder: recorder),
            clientVersion: "2.3.4-beta.1"
        )

        _ = try await client.fetchHealth()
        let request = await recorder.lastRequest
        #expect(TestFixtures.headerValue("x-client-version", in: request) == "2.3.4-beta.1")
    }

    @Test(arguments: [
        Components.Schemas.ClientOs.android,
        .ios,
        .macos,
        .windows,
        .linux,
        .browser,
    ])
    func sendsAllClientOsCases(_ clientOs: Components.Schemas.ClientOs) async throws {
        let recorder = RequestRecorder()
        let client = TestFixtures.makeClient(
            transport: TestFixtures.makeOkTransport(recorder: recorder),
            clientOs: clientOs
        )

        _ = try await client.fetchHealth()
        let request = await recorder.lastRequest
        #expect(TestFixtures.headerValue("x-client-os", in: request) == clientOs.rawValue)
        #expect(TestFixtures.headerValue("x-client-platform", in: request) == "apple")
    }

    @Test func executesMiddlewaresAndInjectsHeaders() async throws {
        let recorder = RequestRecorder()
        try await confirmation("middleware runs once", expectedCount: 1) { intercepted in
            let middleware = RecordingMiddleware { request, _, _ in
                if let name = HTTPField.Name("x-test-middleware") {
                    request.headerFields[name] = "applied"
                }
                intercepted()
            }
            let client = TestFixtures.makeClient(
                transport: TestFixtures.makeOkTransport(recorder: recorder),
                middlewares: [middleware]
            )

            _ = try await client.fetchHealth()
            let request = await recorder.lastRequest
            #expect(TestFixtures.headerValue("x-test-middleware", in: request) == "applied")
        }
    }

    @Test func mapsMiddlewareErrorsWithoutResponseToTransport() async throws {
        let middleware = RecordingMiddleware { _, _, _ in
            throw StubTransportError.connectionLost
        }
        let client = TestFixtures.makeClient(
            transport: TestFixtures.makeOkTransport(),
            middlewares: [middleware]
        )

        try await TestFixtures.requireHealthError(client: client) { error in
            guard case let .transport(underlying) = error else {
                Issue.record("Expected .transport, got \(error)", severity: .error)
                return
            }
            #expect((underlying as? StubTransportError) == .connectionLost)
        }
    }

    @Test(arguments: [
        Int64(0),
        HealthClient.maxSafeInt,
        -HealthClient.maxSafeInt,
    ])
    func acceptsInclusiveSafeIntTimestampBounds(_ timestamp: Int64) async throws {
        let client = TestFixtures.makeClient(
            transport: TestFixtures.makeOkTransport(
                json: #"{"status":"ok","timestamp":\#(timestamp)}"#
            )
        )
        let response = try await client.fetchHealth()
        #expect(response.timestamp == timestamp)
    }

    @Test(arguments: [
        HealthClient.maxSafeInt + 1,
        -(HealthClient.maxSafeInt + 1),
    ])
    func rejectsOutOfBoundsSafeIntTimestamps(_ timestamp: Int64) async throws {
        try await TestFixtures.requireHealthError(
            handler: { _, _, _, _ in
                TestFixtures.jsonResponse(
                    status: .ok,
                    json: #"{"status":"ok","timestamp":\#(timestamp)}"#
                )
            },
            verify: { error in
                guard case .decoding = error else {
                    Issue.record("Expected .decoding, got \(error)", severity: .error)
                    return
                }
            }
        )
    }

    @Test func acceptsContentTypeWithCharset() async throws {
        let client = TestFixtures.makeClient(
            transport: MockClientTransport { _, _, _, _ in
                TestFixtures.jsonResponse(
                    status: .ok,
                    json: #"{"status":"ok","timestamp":1700000000000}"#,
                    contentType: "application/json; charset=utf-8"
                )
            }
        )
        let response = try await client.fetchHealth()
        #expect(response.status == .ok)
    }

    @Test func decodesBadRequestAndServerErrorBodies() async throws {
        try await TestFixtures.requireHealthError(
            handler: { _, _, _, _ in
                TestFixtures.jsonResponse(
                    status: .badRequest,
                    json: """
                    {
                      "code": "INVALID_REQUEST_HEADER",
                      "message": { "short": "Bad header" },
                      "request_id": "req-400"
                    }
                    """
                )
            },
            verify: { error in
                guard case let .serverError(statusCode, body) = error else {
                    Issue.record("Expected .serverError, got \(error)", severity: .error)
                    return
                }
                #expect(statusCode == 400)
                #expect(body.code == .INVALID_REQUEST_HEADER)
                #expect(body.message.short == "Bad header")
                #expect(body.request_id == "req-400")
            }
        )

        try await TestFixtures.requireHealthError(
            handler: { _, _, _, _ in
                TestFixtures.jsonResponse(
                    status: .badRequest,
                    json: """
                    {
                      "code": "TIMESTAMP_OVERFLOW",
                      "message": { "short": "Overflow" }
                    }
                    """
                )
            },
            verify: { error in
                guard case let .serverError(statusCode, body) = error else {
                    Issue.record("Expected .serverError, got \(error)", severity: .error)
                    return
                }
                #expect(statusCode == 400)
                #expect(body.code == .TIMESTAMP_OVERFLOW)
                #expect(body.request_id == nil)
            }
        )

        try await TestFixtures.requireHealthError(
            handler: { _, _, _, _ in
                TestFixtures.jsonResponse(
                    status: .internalServerError,
                    json: """
                    {
                      "code": "SYSTEM_TIME_ERROR",
                      "message": { "short": "Clock error" },
                      "request_id": "req-500"
                    }
                    """
                )
            },
            verify: { error in
                guard case let .serverError(statusCode, body) = error else {
                    Issue.record("Expected .serverError, got \(error)", severity: .error)
                    return
                }
                #expect(statusCode == 500)
                #expect(body.code == .SYSTEM_TIME_ERROR)
                #expect(body.request_id == "req-500")
            }
        )
    }

    @Test(arguments: [
        (HTTPResponse.Status.ok, "", Optional("application/json")),
        (.ok, "{invalid", "application/json"),
        (.ok, #"{"status":"ok"}"#, "application/json"),
        (.ok, #"{"timestamp":1700000000000}"#, "application/json"),
        (.ok, #"{"status":"ok","timestamp":1700000000.5}"#, "application/json"),
        (.ok, #"{"status":"ok","timestamp":9223372036854775808}"#, "application/json"),
        (.ok, #"{"status":"ok","timestamp":1700000000000,"extra":true}"#, "application/json"),
        (.ok, "ok", "text/plain"),
        (.badRequest, "{invalid", "application/json"),
        (.badRequest, "bad", "text/plain"),
        (.internalServerError, "{invalid", "application/json"),
        (.internalServerError, "err", "text/plain"),
    ])
    func rejectsMalformedPayloadsAsDecodingError(
        status: HTTPResponse.Status,
        body: String,
        contentType: String?
    ) async throws {
        try await TestFixtures.requireHealthError(
            handler: { _, _, _, _ in
                TestFixtures.jsonResponse(status: status, json: body, contentType: contentType)
            },
            verify: { error in
                guard case .decoding = error else {
                    Issue.record("Expected .decoding for \(status.code), got \(error)", severity: .error)
                    return
                }
            }
        )
    }

    @Test(arguments: [201, 204, 301, 401, 404, 429, 502, 503])
    func mapsUndocumentedStatusesToUnexpectedStatus(_ statusCode: Int) async throws {
        try await TestFixtures.requireHealthError(
            handler: { _, _, _, _ in
                TestFixtures.jsonResponse(
                    status: HTTPResponse.Status(code: statusCode),
                    json: #"{"status":"ok","timestamp":1700000000000}"#
                )
            },
            verify: { error in
                guard case let .unexpectedStatus(code) = error else {
                    Issue.record("Expected .unexpectedStatus(\(statusCode)), got \(error)", severity: .error)
                    return
                }
                #expect(code == statusCode)
            }
        )
    }

    @Test func mapsMidStreamTransportAndDecodingErrors() async throws {
        try await TestFixtures.requireHealthError(
            handler: { _, _, _, _ in
                var headers = HTTPFields()
                headers[.contentType] = "application/json"
                return (
                    HTTPResponse(status: .ok, headerFields: headers),
                    HTTPBody(
                        FailingBodyStream(error: URLError(.networkConnectionLost)),
                        length: .unknown,
                        iterationBehavior: .single
                    )
                )
            },
            verify: { error in
                guard case let .transport(underlying) = error else {
                    Issue.record("Expected .transport, got \(error)", severity: .error)
                    return
                }
                #expect((underlying as? URLError)?.code == .networkConnectionLost)
            }
        )

        try await TestFixtures.requireHealthError(
            handler: { _, _, _, _ in
                var headers = HTTPFields()
                headers[.contentType] = "application/json"
                return (
                    HTTPResponse(status: .ok, headerFields: headers),
                    HTTPBody(
                        FailingBodyStream(error: CancellationError()),
                        length: .unknown,
                        iterationBehavior: .single
                    )
                )
            },
            verify: { error in
                guard case let .transport(underlying) = error else {
                    Issue.record("Expected .transport, got \(error)", severity: .error)
                    return
                }
                #expect(underlying is CancellationError)
            }
        )

        try await TestFixtures.requireHealthError(
            handler: { _, _, _, _ in
                var headers = HTTPFields()
                headers[.contentType] = "application/json"
                return (
                    HTTPResponse(status: .ok, headerFields: headers),
                    HTTPBody(
                        FailingBodyStream(error: StubTransportError.connectionLost),
                        length: .unknown,
                        iterationBehavior: .single
                    )
                )
            },
            verify: { error in
                guard case .decoding = error else {
                    Issue.record("Expected .decoding, got \(error)", severity: .error)
                    return
                }
            }
        )
    }

    @Test func mapsDirectTransportErrorsToTransport() async throws {
        try await TestFixtures.requireHealthError(
            handler: { _, _, _, _ in
                throw URLError(.timedOut)
            },
            verify: { error in
                guard case let .transport(underlying) = error else {
                    Issue.record("Expected .transport, got \(error)", severity: .error)
                    return
                }
                #expect((underlying as? URLError)?.code == .timedOut)
            }
        )

        try await TestFixtures.requireHealthError(
            handler: { _, _, _, _ in
                throw CancellationError()
            },
            verify: { error in
                guard case let .transport(underlying) = error else {
                    Issue.record("Expected .transport, got \(error)", severity: .error)
                    return
                }
                #expect(underlying is CancellationError)
            }
        )
    }
}
