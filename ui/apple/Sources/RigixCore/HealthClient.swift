import Foundation
import OpenAPIRuntime

/// Errors surfaced by ``HealthClient/fetchHealth()``.
public enum HealthClientError: Error, Sendable {
    /// Server returned a documented HTTP error status (`400` or `500`) with a typed
    /// ``Components/Schemas/ErrorBody``.
    case serverError(statusCode: Int, body: Components.Schemas.ErrorBody)

    /// Server returned an HTTP status code not documented in the OpenAPI spec.
    case unexpectedStatus(statusCode: Int)

    /// Request failed due to a transport, middleware, or other non-decoding client error.
    case transport(any Error)

    /// Response payload was missing, had an unexpected content type, or failed OpenAPI schema decoding.
    case decoding(any Error)
}

/// Protocol abstracting the `GET /api/health` fetch operation for deterministic testing.
public protocol HealthClientProtocol: Sendable {
    /// Calls `GET /api/health` and returns the typed server health payload.
    ///
    /// - Returns: The decoded ``Components/Schemas/HealthResponse``.
    /// - Throws: ``HealthClientError`` for documented server errors, unexpected statuses,
    ///   transport/middleware failures, or payload decoding failures.
    func fetchHealth() async throws(HealthClientError) -> Components.Schemas.HealthResponse
}

/// Typed client wrapper around the generated OpenAPI `GET /api/health` operation.
public struct HealthClient: HealthClientProtocol, Sendable {
    private let client: Client
    private let sessionId: String
    private let clientOs: Components.Schemas.ClientOs
    private let clientVersion: String

    /// Creates a health client that sends the required Apple request headers via the OpenAPI contract.
    ///
    /// - Parameters:
    ///   - serverURL: Base URL of the Rigix server.
    ///   - transport: HTTP transport implementation (for example, `URLSessionTransport` or a test mock).
    ///   - sessionId: Client session identifier sent in `x-session-id`.
    ///   - clientOs: Host operating system sent in `x-client-os`
    ///     (defaults to `.ios` on iOS and `.macos` on macOS; other platforms fail to compile).
    ///   - clientVersion: Client version string sent in `x-client-version` (defaults to `RigixCore.version`).
    ///   - middlewares: Optional OpenAPI client middlewares applied to outgoing requests.
    public init(
        serverURL: URL,
        transport: any ClientTransport,
        sessionId: String,
        clientOs: Components.Schemas.ClientOs? = nil,
        clientVersion: String = RigixCore.version,
        middlewares: [any ClientMiddleware] = []
    ) {
        client = Client(
            serverURL: serverURL,
            transport: transport,
            middlewares: middlewares
        )
        self.sessionId = sessionId
        self.clientOs = clientOs ?? Self.defaultClientOs
        self.clientVersion = clientVersion
    }

    /// Maximum safe integer bound enforced for OpenAPI `SafeInt` timestamps.
    public static let maxSafeInt: Int64 = 9_007_199_254_740_991

    private static var defaultClientOs: Components.Schemas.ClientOs {
        #if os(iOS)
            .ios
        #elseif os(macOS)
            .macos
        #else
            #error("Unsupported platform for HealthClient.defaultClientOs; only iOS and macOS are supported")
        #endif
    }

    /// Calls `GET /api/health` and returns the typed server health payload.
    ///
    /// - Returns: The decoded ``Components/Schemas/HealthResponse``.
    /// - Throws: ``HealthClientError`` for documented server errors, unexpected statuses,
    ///   transport/middleware failures, or payload decoding failures.
    public func fetchHealth() async throws(HealthClientError) -> Components.Schemas.HealthResponse {
        let input = Operations.health_handler.Input(
            headers: Operations.health_handler.Input.Headers(
                x_hyphen_session_hyphen_id: sessionId,
                x_hyphen_client_hyphen_platform: .apple,
                x_hyphen_client_hyphen_os: clientOs,
                x_hyphen_client_hyphen_version: clientVersion
            )
        )
        let output: Operations.health_handler.Output
        do {
            output = try await client.health_handler(input)
        } catch let error as ClientError {
            throw Self.mapClientError(error)
        } catch {
            throw .transport(error)
        }

        switch output {
        case let .ok(response):
            let payload = try Self.decodeResponse { try response.body.json }
            guard (-Self.maxSafeInt ... Self.maxSafeInt).contains(payload.timestamp) else {
                throw .decoding(
                    DecodingError.dataCorrupted(
                        DecodingError.Context(
                            codingPath: [],
                            debugDescription: "HealthResponse.timestamp \(payload.timestamp) exceeds SafeInt bounds"
                        )
                    )
                )
            }
            return payload
        case let .badRequest(response):
            let body = try Self.decodeResponse { try response.body.json }
            throw .serverError(statusCode: 400, body: body)
        case let .internalServerError(response):
            let body = try Self.decodeResponse { try response.body.json }
            throw .serverError(statusCode: 500, body: body)
        case let .undocumented(statusCode, _):
            throw .unexpectedStatus(statusCode: statusCode)
        }
    }

    private static func decodeResponse<T>(_ body: () throws -> T) throws(HealthClientError) -> T {
        do {
            return try body()
        } catch {
            throw .decoding(error)
        }
    }

    private static func mapClientError(_ error: ClientError) -> HealthClientError {
        // Mid-stream body failures can carry a `response` alongside a `URLError` or `CancellationError`;
        // classify those as transport failures before checking response-stage errors.
        if error.underlyingError is URLError || error.underlyingError is CancellationError {
            return .transport(error.underlyingError)
        }
        // OpenAPIRuntime sets `error.response` for response-stage failures (missing body,
        // unexpected content type, or decoding errors) and leaves it nil for transport, request, or middleware errors.
        if error.response != nil {
            return .decoding(error.underlyingError)
        }
        return .transport(error.underlyingError)
    }
}
