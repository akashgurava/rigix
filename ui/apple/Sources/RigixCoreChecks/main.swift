import Foundation
import HTTPTypes
import OpenAPIRuntime
import OpenAPIURLSession
import RigixCore

private func runHeaderAndSuccessChecks() async throws -> Int {
    guard !RigixCore.version.isEmpty else {
        throw CheckError.failed("RigixCore.version must not be empty")
    }

    // 1. Valid 200 GET /api/health sends mandatory Apple headers and decodes HealthResponse.
    let recorder = RequestRecorder()
    let response = try await makeClient(transport: makeOkTransport(recorder: recorder)).fetchHealth()
    let request = await recorder.lastRequest
    try expect(request?.method == .get, "Expected GET method, got \(String(describing: request?.method))")
    try expect(request?.path == "/api/health", "Expected path /api/health, got \(String(describing: request?.path))")
    try expect(headerValue("x-session-id", in: request) == "sess-test", "Expected x-session-id 'sess-test'")
    try expect(headerValue("x-client-platform", in: request) == "apple", "Expected x-client-platform 'apple'")
    try expect(headerValue("x-client-os", in: request) == "macos", "Expected x-client-os 'macos'")
    try expect(headerValue("x-client-version", in: request) == "0.1.0", "Expected x-client-version '0.1.0'")
    try expect(response.status == .ok, "Expected status .ok, got \(response.status)")
    try expect(response.timestamp == 1_700_000_000_000, "Expected timestamp 1700000000000, got \(response.timestamp)")

    // 1b. Explicit clientOs override sends the requested OpenAPI ClientOs header value.
    let overrideRecorder = RequestRecorder()
    let overrideClient = makeClient(transport: makeOkTransport(recorder: overrideRecorder), clientOs: .ios)
    _ = try await overrideClient.fetchHealth()
    let overrideRequest = await overrideRecorder.lastRequest
    try expect(headerValue("x-client-os", in: overrideRequest) == "ios", "Expected x-client-os 'ios'")

    return 2
}

private func runErrorBodyChecks() async throws -> Int {
    // 2. 400 ErrorBody surfaces as HealthClientError.serverError preserving all fields.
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
        try expect(body.message.extra == "x-session-id", "Expected 'x-session-id'")
        try expect(body.origin == "middleware", "Expected 'middleware'")
        try expect(body.repair_guide == "Send x-session-id", "Expected 'Send x-session-id'")
        try expect(body.request_id == "req-400", "Expected 'req-400'")
    })

    // 3. 500 ErrorBody surfaces as HealthClientError.serverError preserving null fields.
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
        try expect(body.message.extra == nil, "Expected nil message.extra")
        try expect(body.origin == nil, "Expected nil origin")
        try expect(body.repair_guide == nil, "Expected nil repair_guide")
        try expect(body.request_id == "req-500", "Expected 'req-500'")
    })

    return 2
}

private func runDecodingChecks() async throws -> Int {
    // 4. Schema-invalid JSON payload surfaces as HealthClientError.decoding.
    try await expectHealthError("schema-invalid JSON", handler: { _, _, _, _ in
        jsonResponse(status: .ok, json: #"{"status":"invalid","timestamp":"not-a-number"}"#)
    }, verify: { error in
        guard case .decoding = error else {
            throw CheckError.failed("Expected .decoding for schema-invalid JSON, got \(error)")
        }
    })

    // 5. Undocumented HTTP status surfaces as HealthClientError.unexpectedStatus.
    try await expectHealthError("undocumented status", handler: { _, _, _, _ in
        (HTTPResponse(status: .serviceUnavailable), nil)
    }, verify: { error in
        guard case let .unexpectedStatus(statusCode) = error else {
            throw CheckError.failed("Expected .unexpectedStatus, got \(error)")
        }
        try expect(statusCode == 503, "Expected statusCode 503, got \(statusCode)")
    })

    // 6. 200 with nil body surfaces as HealthClientError.decoding.
    try await expectHealthError("nil 200 body", handler: { _, _, _, _ in
        var headers = HTTPFields()
        headers[.contentType] = "application/json"
        return (HTTPResponse(status: .ok, headerFields: headers), nil)
    }, verify: { error in
        guard case .decoding = error else {
            throw CheckError.failed("Expected .decoding for nil 200 body, got \(error)")
        }
    })

    // 7. 200 with non-JSON Content-Type surfaces as HealthClientError.decoding.
    try await expectHealthError("text/plain 200 body", handler: { _, _, _, _ in
        var headers = HTTPFields()
        headers[.contentType] = "text/plain"
        return (HTTPResponse(status: .ok, headerFields: headers), HTTPBody("ok"))
    }, verify: { error in
        guard case .decoding = error else {
            throw CheckError.failed("Expected .decoding for text/plain 200 body, got \(error)")
        }
    })

    return 4
}

private func runSchemaBoundsChecks() async throws -> Int {
    // 8. Unknown extra JSON property is rejected on top-level HealthResponse.
    try await expectHealthError("unknown extra property", handler: { _, _, _, _ in
        jsonResponse(status: .ok, json: #"{"status":"ok","timestamp":1700000000000,"unexpected":true}"#)
    }, verify: { error in
        guard case .decoding = error else {
            throw CheckError.failed("Expected .decoding for unknown extra property, got \(error)")
        }
    })

    // 9. Unknown extra JSON property is rejected recursively on nested ErrorBody.message.
    let nestedExtraErrorJSON = """
    {
      "code": "INVALID_REQUEST_HEADER",
      "message": { "short": "Missing header", "extra": null, "nestedUnexpected": true },
      "origin": null,
      "repair_guide": null,
      "request_id": "req-nested"
    }
    """
    try await expectHealthError("nested unknown extra property", handler: { _, _, _, _ in
        jsonResponse(status: .badRequest, json: nestedExtraErrorJSON)
    }, verify: { error in
        guard case .decoding = error else {
            throw CheckError.failed("Expected .decoding for nested extra property, got \(error)")
        }
    })

    // 10. Out-of-bounds SafeInt timestamps (above max and below min) surface as .decoding.
    let outOfBounds: [Int64] = [HealthClient.maxSafeInt + 1, -(HealthClient.maxSafeInt + 1)]
    for timestamp in outOfBounds {
        try await expectHealthError("SafeInt overflow \(timestamp)", handler: { _, _, _, _ in
            jsonResponse(status: .ok, json: #"{"status":"ok","timestamp":\#(timestamp)}"#)
        }, verify: { error in
            guard case .decoding = error else {
                throw CheckError.failed("Expected .decoding for timestamp \(timestamp), got \(error)")
            }
        })
    }

    return 4
}

private func runTransportChecks() async throws -> Int {
    // 11. Transport failure surfaces as HealthClientError.transport.
    try await expectHealthError("transport failure", handler: { _, _, _, _ in
        throw StubTransportError.connectionLost
    }, verify: { error in
        guard case let .transport(underlying) = error else {
            throw CheckError.failed("Expected .transport, got \(error)")
        }
        try expect(underlying as? StubTransportError == .connectionLost, "Expected StubTransportError.connectionLost")
    })

    // 12. Mid-stream body URLError with HTTP response headers surfaces as .transport.
    try await expectHealthError("mid-stream body URLError", handler: { _, _, _, _ in
        var headers = HTTPFields()
        headers[.contentType] = "application/json"
        let stream = FailingBodyStream(error: URLError(.networkConnectionLost))
        let body = HTTPBody(stream, length: .unknown, iterationBehavior: .single)
        return (HTTPResponse(status: .ok, headerFields: headers), body)
    }, verify: { error in
        guard case let .transport(underlying) = error else {
            throw CheckError.failed("Expected .transport for mid-stream URLError, got \(error)")
        }
        try expect((underlying as? URLError)?.code == .networkConnectionLost, "Expected .networkConnectionLost")
    })

    // 13. Mid-stream body CancellationError with HTTP response headers surfaces as .transport.
    try await expectHealthError("mid-stream body CancellationError", handler: { _, _, _, _ in
        var headers = HTTPFields()
        headers[.contentType] = "application/json"
        let stream = FailingBodyStream(error: CancellationError())
        let body = HTTPBody(stream, length: .unknown, iterationBehavior: .single)
        return (HTTPResponse(status: .ok, headerFields: headers), body)
    }, verify: { error in
        guard case let .transport(underlying) = error else {
            throw CheckError.failed("Expected .transport for mid-stream CancellationError, got \(error)")
        }
        try expect(underlying is CancellationError, "Expected CancellationError, got \(type(of: underlying))")
    })

    return 3
}

private func runUnreachableCheck() async throws -> Int {
    // 14. Live check (server not running): unreachable server surfaces URLError via .transport.
    let unreachableRaw = ProcessInfo.processInfo.environment["RIGIX_UNREACHABLE_SERVER_URL"] ?? "http://127.0.0.1:1"
    guard let unreachableURL = URL(string: unreachableRaw) else {
        throw CheckError.failed("Invalid RIGIX_UNREACHABLE_SERVER_URL: \(unreachableRaw)")
    }
    let client = HealthClient(
        serverURL: unreachableURL,
        transport: URLSessionTransport(),
        sessionId: "sess-unreachable-check",
        clientVersion: RigixCore.version
    )
    try await expectHealthError("unreachable server", client: client) { error in
        guard case let .transport(underlying) = error else {
            throw CheckError.failed("Expected .transport for unreachable server, got \(error)")
        }
        guard let urlError = underlying as? URLError else {
            throw CheckError.failed("Expected URLError, got \(type(of: underlying))")
        }
        try expect(
            urlError.code == .cannotConnectToHost || urlError.code == .timedOut,
            "Expected unreachable URLError code (.cannotConnectToHost or .timedOut), got \(urlError.code)"
        )
        try expect(!urlError.localizedDescription.isEmpty, "Expected non-empty transport error description")
    }
    return 1
}

private func runLiveServerChecks(serverURL: URL) async throws -> Int {
    let transport = URLSessionTransport()

    // 15. Live check (server running): 200 OK decodes exact OpenAPI HealthResponse struct.
    let validClient = HealthClient(
        serverURL: serverURL,
        transport: transport,
        sessionId: "sess-live-check",
        clientVersion: RigixCore.version
    )
    let health: Components.Schemas.HealthResponse = try await validClient.fetchHealth()
    try expect(health.status == .ok, "Expected live status .ok, got \(health.status)")
    try expect(
        health.timestamp > 0 && health.timestamp <= HealthClient.maxSafeInt,
        "Expected live timestamp within SafeInt positive bounds, got \(health.timestamp)"
    )

    // 16. Live check (server running): invalid header returns 400 ErrorBody parsed cleanly.
    let invalidClient = HealthClient(
        serverURL: serverURL,
        transport: transport,
        sessionId: "",
        clientVersion: RigixCore.version
    )
    try await expectHealthError("empty x-session-id", client: invalidClient) { error in
        guard case let .serverError(statusCode, body) = error else {
            throw CheckError.failed("Expected .serverError for empty x-session-id, got \(error)")
        }
        try expect(statusCode == 400, "Expected live statusCode 400, got \(statusCode)")
        try expect(body.code == .INVALID_REQUEST_HEADER, "Expected INVALID_REQUEST_HEADER, got \(body.code)")
        try expect(!body.message.short.isEmpty, "Expected non-empty live ErrorBody.message.short")
        if let requestId = body.request_id {
            try expect(!requestId.isEmpty, "Expected live ErrorBody.request_id to be nil or non-empty")
        }
    }

    return 2
}

private struct MockHealthClient: HealthClientProtocol {
    let result: Result<Components.Schemas.HealthResponse, HealthClientError>

    func fetchHealth() async throws(HealthClientError) -> Components.Schemas.HealthResponse {
        try result.get()
    }
}

private actor GatedHealthClient: HealthClientProtocol {
    private var startContinuations: [(count: Int, continuation: CheckedContinuation<Void, Never>)] = []
    private var gateContinuations: [Int: CheckedContinuation<Void, Never>] = [:]
    private let results: [Result<Components.Schemas.HealthResponse, HealthClientError>]
    private var startedCount = 0

    init(results: [Result<Components.Schemas.HealthResponse, HealthClientError>]) {
        self.results = results
    }

    func waitUntilStarted(count: Int) async {
        if startedCount >= count {
            return
        }
        await withCheckedContinuation { continuation in
            startContinuations.append((count: count, continuation: continuation))
        }
    }

    func release(call: Int) {
        gateContinuations.removeValue(forKey: call)?.resume()
    }

    /// Signals start waiters on entry, then suspends until `release(call:)` resumes this call index.
    func fetchHealth() async throws(HealthClientError) -> Components.Schemas.HealthResponse {
        startedCount += 1
        let callIndex = startedCount
        var remaining: [(count: Int, continuation: CheckedContinuation<Void, Never>)] = []
        for waiter in startContinuations {
            if startedCount >= waiter.count {
                waiter.continuation.resume()
            } else {
                remaining.append(waiter)
            }
        }
        startContinuations = remaining
        await withCheckedContinuation { continuation in
            gateContinuations[callIndex] = continuation
        }
        let resultIndex = callIndex - 1
        guard resultIndex >= 0, resultIndex < results.count else {
            preconditionFailure("GatedHealthClient received call \(callIndex) with only \(results.count) results")
        }
        return try results[resultIndex].get()
    }
}

@MainActor
private func runHealthViewModelChecks() async throws -> Int {
    let sampleTimestamp: Int64 = 1_700_000_000_000
    let expectedFormatted = "2023-11-14T22:13:20Z"
    let okResponse = Components.Schemas.HealthResponse(status: .ok, timestamp: sampleTimestamp)

    try expect(
        HealthViewModel.formatTimestamp(0) == "1970-01-01T00:00:00Z",
        "Expected epoch 0 to format as '1970-01-01T00:00:00Z'"
    )
    try expect(
        HealthViewModel.formatTimestamp(1_700_000_000_999) == expectedFormatted,
        "Expected sub-second timestamp to truncate to '\(expectedFormatted)'"
    )

    // 17. Initial state is .loading and protocol-injected load transitions loading -> loaded.
    let loadedVM = HealthViewModel(client: MockHealthClient(result: .success(okResponse)))
    guard case .loading = loadedVM.state else {
        throw CheckError.failed("Expected initial HealthViewState.loading, got \(loadedVM.state)")
    }
    await loadedVM.load()
    guard case let .loaded(status, formattedTimestamp) = loadedVM.state else {
        throw CheckError.failed("Expected .loaded after successful fetch, got \(loadedVM.state)")
    }
    try expect(status == .ok, "Expected loaded status .ok, got \(status)")
    try expect(
        formattedTimestamp == expectedFormatted,
        "Expected formatted timestamp '\(expectedFormatted)', got '\(formattedTimestamp)'"
    )

    // 18. Closure-injected load transitions loading -> loaded deterministically.
    let closureVM = HealthViewModel { () async throws(HealthClientError) in
        okResponse
    }
    guard case .loading = closureVM.state else {
        throw CheckError.failed("Expected initial closure HealthViewState.loading, got \(closureVM.state)")
    }
    await closureVM.load()
    guard case let .loaded(closureStatus, closureTimestamp) = closureVM.state else {
        throw CheckError.failed("Expected .loaded from closure init, got \(closureVM.state)")
    }
    try expect(closureStatus == .ok, "Expected closure status .ok, got \(closureStatus)")
    try expect(closureTimestamp == expectedFormatted, "Expected '\(expectedFormatted)', got '\(closureTimestamp)'")

    // 19. serverError preserves status code and typed ErrorBody.
    let errorBody = Components.Schemas.ErrorBody(
        code: .INVALID_REQUEST_HEADER,
        message: .init(extra: "x-session-id", short: "Missing header"),
        origin: "middleware",
        repair_guide: "Send x-session-id",
        request_id: "req-vm-400"
    )
    let serverErrorVM = HealthViewModel(
        client: MockHealthClient(result: .failure(.serverError(statusCode: 400, body: errorBody)))
    )
    guard case .loading = serverErrorVM.state else {
        throw CheckError.failed("Expected initial .loading for serverErrorVM, got \(serverErrorVM.state)")
    }
    await serverErrorVM.load()
    guard case let .error(.serverError(statusCode, body)) = serverErrorVM.state else {
        throw CheckError.failed("Expected .error(.serverError), got \(serverErrorVM.state)")
    }
    try expect(statusCode == 400, "Expected statusCode 400, got \(statusCode)")
    try expect(body.code == .INVALID_REQUEST_HEADER, "Expected INVALID_REQUEST_HEADER, got \(body.code)")
    try expect(body.request_id == "req-vm-400", "Expected 'req-vm-400'")

    // 20. transport error transitions loading -> error(.transport).
    let transportVM = HealthViewModel(
        client: MockHealthClient(result: .failure(.transport(StubTransportError.connectionLost)))
    )
    guard case .loading = transportVM.state else {
        throw CheckError.failed("Expected initial .loading for transportVM, got \(transportVM.state)")
    }
    await transportVM.load()
    guard case let .error(.transport(underlying as StubTransportError)) = transportVM.state else {
        throw CheckError.failed("Expected .error(.transport(StubTransportError)), got \(transportVM.state)")
    }
    try expect(underlying == .connectionLost, "Expected StubTransportError.connectionLost")

    // 21. decoding and unexpectedStatus errors transition loading -> error cleanly.
    let decodingVM = HealthViewModel(
        client: MockHealthClient(result: .failure(.decoding(StubTransportError.connectionLost)))
    )
    guard case .loading = decodingVM.state else {
        throw CheckError.failed("Expected initial .loading for decodingVM, got \(decodingVM.state)")
    }
    await decodingVM.load()
    guard case .error(.decoding) = decodingVM.state else {
        throw CheckError.failed("Expected .error(.decoding), got \(decodingVM.state)")
    }

    let unexpectedVM = HealthViewModel(
        client: MockHealthClient(result: .failure(.unexpectedStatus(statusCode: 503)))
    )
    guard case .loading = unexpectedVM.state else {
        throw CheckError.failed("Expected initial .loading for unexpectedVM, got \(unexpectedVM.state)")
    }
    await unexpectedVM.load()
    guard case let .error(.unexpectedStatus(unexpectedCode)) = unexpectedVM.state else {
        throw CheckError.failed("Expected .error(.unexpectedStatus), got \(unexpectedVM.state)")
    }
    try expect(unexpectedCode == 503, "Expected statusCode 503, got \(unexpectedCode)")

    // 22. Retry/reload transitions error -> loading -> loaded and clears previous error.
    let retryClient = GatedHealthClient(results: [
        .failure(.unexpectedStatus(statusCode: 500)),
        .success(okResponse),
    ])
    let retryVM = HealthViewModel(client: retryClient)
    let firstLoad = Task { await retryVM.load() }
    await retryClient.waitUntilStarted(count: 1)
    await retryClient.release(call: 1)
    await firstLoad.value
    guard case .error(.unexpectedStatus(500)) = retryVM.state else {
        throw CheckError.failed("Expected initial retry error .unexpectedStatus(500), got \(retryVM.state)")
    }
    let secondLoad = Task { await retryVM.load() }
    await retryClient.waitUntilStarted(count: 2)
    guard case .loading = retryVM.state else {
        throw CheckError.failed("Expected intermediate .loading during retry, got \(retryVM.state)")
    }
    await retryClient.release(call: 2)
    await secondLoad.value
    guard case let .loaded(retryStatus, retryTimestamp) = retryVM.state else {
        throw CheckError.failed("Expected .loaded after retry, got \(retryVM.state)")
    }
    try expect(retryStatus == .ok, "Expected retry status .ok, got \(retryStatus)")
    try expect(retryTimestamp == expectedFormatted, "Expected '\(expectedFormatted)', got '\(retryTimestamp)'")

    // 23. Overlapping load ignores stale completion; task cancellation stays at .loading; requestReload increments.
    let overlapClient = GatedHealthClient(results: [
        .success(Components.Schemas.HealthResponse(status: .ok, timestamp: 0)),
        .success(okResponse),
    ])
    let overlapVM = HealthViewModel(client: overlapClient)
    let staleLoad = Task { await overlapVM.load() }
    await overlapClient.waitUntilStarted(count: 1)
    let freshLoad = Task { await overlapVM.load() }
    await overlapClient.waitUntilStarted(count: 2)
    await overlapClient.release(call: 2)
    await freshLoad.value
    await overlapClient.release(call: 1)
    await staleLoad.value
    guard case let .loaded(_, overlapTimestamp) = overlapVM.state else {
        throw CheckError.failed("Expected .loaded after overlapping load, got \(overlapVM.state)")
    }
    try expect(
        overlapTimestamp == expectedFormatted,
        "Expected newer load timestamp '\(expectedFormatted)', got '\(overlapTimestamp)'"
    )

    let cancelClient = GatedHealthClient(results: [.success(okResponse)])
    let cancelledVM = HealthViewModel(client: cancelClient)
    let cancelledLoad = Task { await cancelledVM.load() }
    await cancelClient.waitUntilStarted(count: 1)
    cancelledLoad.cancel()
    await cancelClient.release(call: 1)
    await cancelledLoad.value
    guard case .loading = cancelledVM.state else {
        throw CheckError.failed("Expected cancelled load to remain .loading, got \(cancelledVM.state)")
    }
    try expect(cancelledVM.reloadToken == 0, "Expected initial reloadToken 0, got \(cancelledVM.reloadToken)")
    cancelledVM.requestReload()
    try expect(cancelledVM.reloadToken == 1, "Expected reloadToken 1 after requestReload()")

    // 24. errorSummary formats all HealthClientError variants, including optional request_id.
    let withReqId = HealthViewModel.errorSummary(for: .serverError(statusCode: 400, body: errorBody))
    try expect(
        withReqId == "HTTP 400 (INVALID_REQUEST_HEADER) [req-vm-400]: Missing header",
        "Unexpected serverError summary with request_id: '\(withReqId)'"
    )
    let noReqBody = Components.Schemas.ErrorBody(
        code: .SYSTEM_TIME_ERROR,
        message: .init(extra: "clock", short: "Clock before epoch"),
        origin: "health",
        repair_guide: "Check system clock"
    )
    let withoutReqId = HealthViewModel.errorSummary(for: .serverError(statusCode: 500, body: noReqBody))
    try expect(
        withoutReqId == "HTTP 500 (SYSTEM_TIME_ERROR): Clock before epoch",
        "Unexpected serverError summary without request_id: '\(withoutReqId)'"
    )
    let emptyReqBody = Components.Schemas.ErrorBody(
        code: .TIMESTAMP_OVERFLOW,
        message: .init(extra: "clock", short: "Timestamp overflow"),
        origin: "health",
        repair_guide: "Check system clock",
        request_id: ""
    )
    let withEmptyReqId = HealthViewModel.errorSummary(for: .serverError(statusCode: 500, body: emptyReqBody))
    try expect(
        withEmptyReqId == "HTTP 500 (TIMESTAMP_OVERFLOW): Timestamp overflow",
        "Unexpected serverError summary with empty request_id: '\(withEmptyReqId)'"
    )
    let unexpectedSummary = HealthViewModel.errorSummary(for: .unexpectedStatus(statusCode: 503))
    try expect(unexpectedSummary == "Unexpected HTTP status: 503", "Unexpected status summary: '\(unexpectedSummary)'")
    let transportSummary = HealthViewModel.errorSummary(for: .transport(StubTransportError.connectionLost))
    try expect(transportSummary.hasPrefix("Network error: "), "Unexpected transport summary: '\(transportSummary)'")
    let decodingSummary = HealthViewModel.errorSummary(for: .decoding(StubTransportError.connectionLost))
    try expect(
        decodingSummary.hasPrefix("Response decoding error: "),
        "Unexpected decoding summary: '\(decodingSummary)'"
    )

    return 8
}

private func runAppConfigurationChecks() throws -> Int {
    // Default resolution (key absent) uses http://localhost:8977 and generates a unique session ID.
    let first = try AppConfiguration.resolve(environment: [:])
    let second = try AppConfiguration.resolve(environment: [:])
    try expect(
        first.serverURL.absoluteString == AppConfiguration.defaultServerURLString,
        "Expected default serverURL \(AppConfiguration.defaultServerURLString), got \(first.serverURL.absoluteString)"
    )
    try expect(
        first.serverURL.absoluteString == "http://localhost:8977",
        "Expected literal http://localhost:8977 default serverURL, got \(first.serverURL.absoluteString)"
    )
    try expect(!first.sessionId.isEmpty, "Expected non-empty generated sessionId")
    try expect(first.sessionId != second.sessionId, "Expected unique generated sessionId per resolve call")

    // Custom overrides accept http/https, trim whitespace, lowercase the scheme, and keep trailing slashes.
    let custom = try AppConfiguration.resolve(
        environment: [AppConfiguration.serverURLEnvKey: "http://127.0.0.1:9000"],
        sessionId: "sess-custom"
    )
    try expect(
        custom.serverURL.absoluteString == "http://127.0.0.1:9000",
        "Expected custom serverURL http://127.0.0.1:9000, got \(custom.serverURL.absoluteString)"
    )
    try expect(custom.sessionId == "sess-custom", "Expected explicit sessionId 'sess-custom', got \(custom.sessionId)")

    let httpsCustom = try AppConfiguration.resolve(
        environment: [AppConfiguration.serverURLEnvKey: "  https://rigix.example:8443  "],
        sessionId: "sess-https"
    )
    try expect(
        httpsCustom.serverURL.absoluteString == "https://rigix.example:8443",
        "Expected trimmed HTTPS serverURL https://rigix.example:8443, got \(httpsCustom.serverURL.absoluteString)"
    )

    let uppercaseScheme = try AppConfiguration.resolve(
        environment: [AppConfiguration.serverURLEnvKey: "HTTP://localhost:8977"],
        sessionId: "sess-upper"
    )
    try expect(
        uppercaseScheme.serverURL.scheme == "http",
        "Expected lowercased scheme 'http', got \(String(describing: uppercaseScheme.serverURL.scheme))"
    )

    let trailingSlash = try AppConfiguration.resolve(
        environment: [AppConfiguration.serverURLEnvKey: "http://localhost:8977/"],
        sessionId: "sess-slash"
    )
    try expect(
        trailingSlash.serverURL.absoluteString == "http://localhost:8977/",
        "Expected trailing-slash URL http://localhost:8977/, got \(trailingSlash.serverURL.absoluteString)"
    )

    func expectConfigError(
        _ expected: AppConfigurationError,
        environment: [String: String] = [:],
        sessionId: String = "sess-valid"
    ) throws {
        let caughtError: AppConfigurationError?
        do throws(AppConfigurationError) {
            _ = try AppConfiguration.resolve(environment: environment, sessionId: sessionId)
            caughtError = nil
        } catch {
            caughtError = error
        }
        try expect(
            caughtError == expected,
            "Expected \(expected), got \(String(describing: caughtError))"
        )
    }

    // Verify invalid overrides preserve the exact raw input in the thrown error.
    let invalidInputs = [
        "",
        "   ",
        "not a url",
        "ftp://localhost:8977",
        "http://",
        "http://localhost:8977?",
        "http://localhost:8977?foo=bar",
        "http://localhost:8977#",
        "http://localhost:8977#frag",
        "http://@localhost:8977",
        "http://user:pass@localhost:8977",
    ]
    for invalid in invalidInputs {
        try expectConfigError(
            .invalidServerURL(invalid),
            environment: [AppConfiguration.serverURLEnvKey: invalid]
        )
    }

    // Invalid session IDs (empty, whitespace-only, surrounding whitespace, non-printable, non-ASCII).
    let invalidSessions = [
        "",
        "   ",
        " sess ",
        "sess\r\n",
        "sess\t1",
        "sess\u{0000}",
        "sess\u{007F}",
        "sess-\u{00E9}",
    ]
    for invalidSession in invalidSessions {
        try expectConfigError(.invalidSessionId(invalidSession), sessionId: invalidSession)
    }

    return 28
}

do {
    var totalChecks = 0
    totalChecks += try runAppConfigurationChecks()
    totalChecks += try await runHeaderAndSuccessChecks()
    totalChecks += try await runErrorBodyChecks()
    totalChecks += try await runDecodingChecks()
    totalChecks += try await runSchemaBoundsChecks()
    totalChecks += try await runTransportChecks()
    totalChecks += try await runHealthViewModelChecks()
    totalChecks += try await runUnreachableCheck()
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
