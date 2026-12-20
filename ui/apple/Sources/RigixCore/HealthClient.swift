import Foundation
import HTTPTypes
import OpenAPIRuntime

/// Supported `x-client-platform` values accepted by the Rigix server.
public enum RigixClientPlatform: String, Sendable, Equatable {
    /// Browser web client.
    case web
    /// Desktop application client.
    case desktop
    /// iOS mobile client.
    case ios
    /// Android mobile client.
    case android
    /// Command-line interface client.
    case cli
    /// Docker container healthcheck or CLI client.
    case docker
}

/// OpenAPI client middleware that attaches mandatory Rigix request headers to every request.
public struct ClientHeadersMiddleware: ClientMiddleware, Sendable {
    private static let sessionIDHeader = HTTPField.Name("x-session-id")
    private static let clientPlatformHeader = HTTPField.Name("x-client-platform")
    private static let clientVersionHeader = HTTPField.Name("x-client-version")

    /// Client session identifier sent in `x-session-id`.
    public let sessionId: String

    /// Client platform identifier sent in `x-client-platform`.
    public let platform: RigixClientPlatform

    /// Client version string sent in `x-client-version`.
    public let clientVersion: String

    /// Creates a middleware instance for the mandatory Rigix request headers.
    ///
    /// - Parameters:
    ///   - sessionId: Non-empty ASCII session identifier for `x-session-id`.
    ///   - platform: Client platform value for `x-client-platform`.
    ///   - clientVersion: Non-empty ASCII client version string for `x-client-version`.
    public init(
        sessionId: String,
        platform: RigixClientPlatform,
        clientVersion: String = RigixCore.version
    ) {
        self.sessionId = sessionId
        self.platform = platform
        self.clientVersion = clientVersion
    }

    /// Injects `x-session-id`, `x-client-platform`, and `x-client-version` before forwarding the request.
    public func intercept(
        _ request: HTTPRequest,
        body: HTTPBody?,
        baseURL: URL,
        operationID: String,
        next: @Sendable (HTTPRequest, HTTPBody?, URL) async throws -> (HTTPResponse, HTTPBody?)
    ) async throws -> (HTTPResponse, HTTPBody?) {
        var request = request
        if let name = Self.sessionIDHeader {
            request.headerFields[name] = sessionId
        }
        if let name = Self.clientPlatformHeader {
            request.headerFields[name] = platform.rawValue
        }
        if let name = Self.clientVersionHeader {
            request.headerFields[name] = clientVersion
        }
        return try await next(request, body, baseURL)
    }
}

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

    /// Creates a health client that automatically sends mandatory Rigix client headers.
    ///
    /// - Parameters:
    ///   - serverURL: Base URL of the Rigix server.
    ///   - transport: HTTP transport implementation (for example, `URLSessionTransport` or a test mock).
    ///   - sessionId: Client session identifier sent in `x-session-id`.
    ///   - platform: Client platform identifier sent in `x-client-platform`.
    ///   - clientVersion: Client version string sent in `x-client-version`.
    ///   - middlewares: Optional additional OpenAPI client middlewares applied after header injection.
    public init(
        serverURL: URL,
        transport: any ClientTransport,
        sessionId: String,
        platform: RigixClientPlatform,
        clientVersion: String = RigixCore.version,
        middlewares: [any ClientMiddleware] = []
    ) {
        let headerMiddleware = ClientHeadersMiddleware(
            sessionId: sessionId,
            platform: platform,
            clientVersion: clientVersion
        )
        client = Client(
            serverURL: serverURL,
            transport: transport,
            middlewares: [headerMiddleware] + middlewares
        )
    }

    /// Calls `GET /api/health` and returns the typed server health payload.
    ///
    /// - Returns: The decoded ``Components/Schemas/HealthResponse``.
    /// - Throws: ``HealthClientError`` for documented server errors, unexpected statuses,
    ///   transport/middleware failures, or payload decoding failures.
    public func fetchHealth() async throws(HealthClientError) -> Components.Schemas.HealthResponse {
        let output: Operations.health_handler.Output
        do {
            output = try await client.health_handler(Operations.health_handler.Input())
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
