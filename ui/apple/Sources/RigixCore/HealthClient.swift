import Foundation
import OpenAPIRuntime

/// Errors surfaced by ``HealthClient/fetchHealth()``.
public enum HealthClientError: Error, Sendable {
    /// Server returned a documented HTTP error status (`400` or `500`) with a typed `ErrorBody`.
    case serverError(statusCode: Int, body: Components.Schemas.ErrorBody)

    /// Server returned an HTTP status code not documented in the OpenAPI spec.
    case unexpectedStatus(statusCode: Int)

    /// Request failed due to a transport, middleware, or other non-decoding client error.
    case transport(any Error)

    /// Response payload could not be decoded into the expected OpenAPI schema.
    case decoding(any Error)
}

/// Typed client wrapper around the generated OpenAPI `GET /api/health` operation.
public struct HealthClient: Sendable {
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
    ///   - clientOs: Host operating system sent in `x-client-os` (defaults to `.ios` on iOS, `.macos` otherwise).
    ///   - clientVersion: Client version string sent in `x-client-version`.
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

    private static var defaultClientOs: Components.Schemas.ClientOs {
        #if os(iOS)
            .ios
        #else
            .macos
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
            do {
                return try response.body.json
            } catch {
                throw .decoding(error)
            }
        case let .badRequest(response):
            let body: Components.Schemas.ErrorBody
            do {
                body = try response.body.json
            } catch {
                throw .decoding(error)
            }
            throw .serverError(statusCode: 400, body: body)
        case let .internalServerError(response):
            let body: Components.Schemas.ErrorBody
            do {
                body = try response.body.json
            } catch {
                throw .decoding(error)
            }
            throw .serverError(statusCode: 500, body: body)
        case let .undocumented(statusCode, _):
            throw .unexpectedStatus(statusCode: statusCode)
        }
    }

    private static func mapClientError(_ error: ClientError) -> HealthClientError {
        if error.response != nil {
            return .decoding(error.underlyingError)
        }
        return .transport(error.underlyingError)
    }
}
