import Foundation
import OpenAPIRuntime

/// Errors surfaced by ``HealthClient/fetchHealth()``.
public enum HealthClientError: Error, Sendable {
    /// Server returned a documented HTTP error status (`400` or `500`) with a typed `ErrorBody`.
    case serverError(statusCode: Int, body: Components.Schemas.ErrorBody)

    /// Server returned an HTTP status code not documented in the OpenAPI spec.
    case unexpectedStatus(statusCode: Int)

    /// Underlying transport failed before a valid HTTP response was received.
    case transport(any Error)

    /// Response payload could not be decoded into the expected OpenAPI schema.
    case decoding(any Error)
}

/// Typed client wrapper around the generated OpenAPI `GET /api/health` operation.
public struct HealthClient: Sendable {
    private let client: Client

    /// Creates a health client backed by the provided server URL, transport, and middlewares.
    ///
    /// - Parameters:
    ///   - serverURL: Base URL of the Rigix server.
    ///   - transport: HTTP transport implementation (for example, `URLSessionTransport` or a test mock).
    ///   - middlewares: Optional OpenAPI client middlewares applied to outgoing requests.
    public init(
        serverURL: URL,
        transport: any ClientTransport,
        middlewares: [any ClientMiddleware] = []
    ) {
        client = Client(
            serverURL: serverURL,
            transport: transport,
            middlewares: middlewares
        )
    }

    /// Calls `GET /api/health` and returns the typed server health payload.
    ///
    /// - Throws: ``HealthClientError`` for documented server errors, unexpected statuses,
    ///   transport failures, or payload decoding failures.
    public func fetchHealth() async throws -> Components.Schemas.HealthResponse {
        let output: Operations.health_handler.Output
        do {
            output = try await client.health_handler(Operations.health_handler.Input())
        } catch let error as ClientError {
            throw Self.mapClientError(error)
        } catch let error as DecodingError {
            throw HealthClientError.decoding(error)
        } catch {
            throw HealthClientError.transport(error)
        }

        switch output {
        case let .ok(response):
            return try response.body.json
        case let .badRequest(response):
            throw try HealthClientError.serverError(statusCode: 400, body: response.body.json)
        case let .internalServerError(response):
            throw try HealthClientError.serverError(statusCode: 500, body: response.body.json)
        case let .undocumented(statusCode, _):
            throw HealthClientError.unexpectedStatus(statusCode: statusCode)
        }
    }

    private static func mapClientError(_ error: ClientError) -> HealthClientError {
        if error.underlyingError is DecodingError
            || error.causeDescription.localizedCaseInsensitiveContains("decoding")
            || error.causeDescription.localizedCaseInsensitiveContains("converting")
        {
            return .decoding(error.underlyingError)
        }
        return .transport(error.underlyingError)
    }
}
