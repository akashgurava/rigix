import Foundation
import HTTPTypes
import OpenAPIRuntime
import RigixCore

enum CheckError: Error, CustomStringConvertible {
    case failed(String)

    var description: String {
        switch self {
        case let .failed(message):
            message
        }
    }
}

enum StubTransportError: Error, Equatable {
    case connectionLost
}

actor RequestRecorder {
    private(set) var lastRequest: HTTPRequest?

    func record(_ request: HTTPRequest) {
        lastRequest = request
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
            await recorder.record(request)
        }
        return try await handler(request, body, baseURL, operationID)
    }
}

struct FailingBodyStream: AsyncSequence, Sendable {
    typealias Element = ArraySlice<UInt8>

    let error: any Error

    struct AsyncIterator: AsyncIteratorProtocol {
        let error: any Error

        mutating func next() async throws -> ArraySlice<UInt8>? {
            throw error
        }
    }

    func makeAsyncIterator() -> AsyncIterator {
        AsyncIterator(error: error)
    }
}

let mockServerURL: URL = {
    let components = URLComponents(string: "https://rigix.test")
    guard let url = components?.url else {
        preconditionFailure("Invalid static mockServerURL")
    }
    return url
}()

func expect(_ condition: Bool, _ message: String) throws {
    guard condition else {
        throw CheckError.failed(message)
    }
}

func headerValue(_ name: String, in request: HTTPRequest?) -> String? {
    guard let fieldName = HTTPField.Name(name) else {
        return nil
    }
    return request?.headerFields[fieldName]
}

func jsonResponse(status: HTTPResponse.Status, json: String) -> (HTTPResponse, HTTPBody?) {
    var headers = HTTPFields()
    headers[.contentType] = "application/json"
    return (HTTPResponse(status: status, headerFields: headers), HTTPBody(json))
}

func makeOkTransport(
    recorder: RequestRecorder,
    json: String = #"{"status":"ok","timestamp":1700000000000}"#
) -> MockClientTransport {
    MockClientTransport(recorder: recorder) { _, _, _, _ in
        jsonResponse(status: .ok, json: json)
    }
}

func makeClient(
    transport: any ClientTransport,
    sessionId: String = "sess-test",
    clientOs: Components.Schemas.ClientOs? = nil,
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

func expectHealthError(
    _ label: String,
    client: HealthClient,
    verify: (HealthClientError) throws -> Void
) async throws {
    do {
        _ = try await client.fetchHealth()
        throw CheckError.failed("Expected HealthClientError for \(label)")
    } catch let error as HealthClientError {
        try verify(error)
    }
}

func expectHealthError(
    _ label: String,
    handler: @escaping @Sendable (HTTPRequest, HTTPBody?, URL, String) async throws -> (HTTPResponse, HTTPBody?),
    verify: (HealthClientError) throws -> Void
) async throws {
    try await expectHealthError(
        label,
        client: makeClient(transport: MockClientTransport(handler: handler)),
        verify: verify
    )
}
