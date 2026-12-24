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
        #expect(recorded.request.method == .get)
        #expect(recorded.request.path == "/api/health")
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

    struct ErrorBodyCase: CustomTestStringConvertible, Sendable {
        let name: String
        let status: HTTPResponse.Status
        let json: String
        let expectedCode: Components.Schemas.ErrorBody.codePayload
        let expectedShort: String
        let expectedExtra: String?
        let expectedOrigin: String?
        let expectedRepairGuide: String?
        let expectedRequestId: String?

        var testDescription: String { name }
    }

    @Test(arguments: [
        ErrorBodyCase(
            name: "400 with all optional fields populated",
            status: .badRequest,
            json: """
            {
              "code": "INVALID_REQUEST_HEADER",
              "message": { "short": "Bad header", "extra": "Header must be printable ASCII" },
              "origin": "http::middleware",
              "repair_guide": "Remove control characters from x-session-id",
              "request_id": "req-400"
            }
            """,
            expectedCode: .INVALID_REQUEST_HEADER,
            expectedShort: "Bad header",
            expectedExtra: "Header must be printable ASCII",
            expectedOrigin: "http::middleware",
            expectedRepairGuide: "Remove control characters from x-session-id",
            expectedRequestId: "req-400"
        ),
        ErrorBodyCase(
            name: "400 with optional fields omitted",
            status: .badRequest,
            json: """
            {
              "code": "TIMESTAMP_OVERFLOW",
              "message": { "short": "Overflow" }
            }
            """,
            expectedCode: .TIMESTAMP_OVERFLOW,
            expectedShort: "Overflow",
            expectedExtra: nil,
            expectedOrigin: nil,
            expectedRepairGuide: nil,
            expectedRequestId: nil
        ),
        ErrorBodyCase(
            name: "500 with explicit JSON nulls",
            status: .internalServerError,
            json: """
            {
              "code": "SYSTEM_TIME_ERROR",
              "message": { "short": "Clock error", "extra": null },
              "origin": null,
              "repair_guide": null,
              "request_id": null
            }
            """,
            expectedCode: .SYSTEM_TIME_ERROR,
            expectedShort: "Clock error",
            expectedExtra: nil,
            expectedOrigin: nil,
            expectedRepairGuide: nil,
            expectedRequestId: nil
        ),
    ])
    func decodesBadRequestAndServerErrorBodies(_ testCase: ErrorBodyCase) async throws {
        try await TestFixtures.requireHealthError(
            handler: { _, _, _, _ in
                TestFixtures.jsonResponse(status: testCase.status, json: testCase.json)
            },
            verify: { error in
                guard case let .serverError(statusCode, body) = error else {
                    Issue.record("Expected .serverError, got \(error)", severity: .error)
                    return
                }
                #expect(statusCode == testCase.status.code)
                #expect(body.code == testCase.expectedCode)
                #expect(body.message.short == testCase.expectedShort)
                #expect(body.message.extra == testCase.expectedExtra)
                #expect(body.origin == testCase.expectedOrigin)
                #expect(body.repair_guide == testCase.expectedRepairGuide)
                #expect(body.request_id == testCase.expectedRequestId)
            }
        )
    }

    @Test func rejectsNilOkBodyAsDecodingError() async throws {
        try await TestFixtures.requireHealthError(
            handler: { _, _, _, _ in
                var headers = HTTPFields()
                headers[.contentType] = "application/json"
                return (HTTPResponse(status: .ok, headerFields: headers), nil)
            },
            verify: { error in
                guard case .decoding = error else {
                    Issue.record("Expected .decoding for nil 200 body, got \(error)", severity: .error)
                    return
                }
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
        (.ok, #"{"status":"invalid","timestamp":"not-a-number"}"#, "application/json"),
        (.ok, "ok", "text/plain"),
        (.badRequest, "{invalid", "application/json"),
        (
            .badRequest,
            #"{"code":"INVALID_REQUEST_HEADER","message":{"short":"Bad","unexpected":true}}"#,
            "application/json"
        ),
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
        try await TestFixtures.requireTransportError(
            handler: { _, _, _, _ in
                TestFixtures.failingStreamResponse(error: URLError(.networkConnectionLost))
            },
            verify: { underlying in
                #expect((underlying as? URLError)?.code == .networkConnectionLost)
            }
        )

        try await TestFixtures.requireTransportError(
            handler: { _, _, _, _ in
                TestFixtures.failingStreamResponse(error: CancellationError())
            },
            verify: { underlying in
                #expect(underlying is CancellationError)
            }
        )

        try await TestFixtures.requireHealthError(
            handler: { _, _, _, _ in
                TestFixtures.failingStreamResponse(error: StubTransportError.connectionLost)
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
        try await TestFixtures.requireTransportError(
            handler: { _, _, _, _ in
                throw URLError(.timedOut)
            },
            verify: { underlying in
                #expect((underlying as? URLError)?.code == .timedOut)
            }
        )

        try await TestFixtures.requireTransportError(
            handler: { _, _, _, _ in
                throw CancellationError()
            },
            verify: { underlying in
                #expect(underlying is CancellationError)
            }
        )

        try await TestFixtures.requireTransportError(
            handler: { _, _, _, _ in
                throw StubTransportError.connectionLost
            },
            verify: { underlying in
                #expect((underlying as? StubTransportError) == .connectionLost)
            }
        )
    }
}
