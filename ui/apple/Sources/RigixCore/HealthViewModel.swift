import Foundation
import Observation

/// Immutable UI state rendered by the Apple Health screen.
public enum HealthViewState: Sendable {
    /// A health request is currently in flight or has not yet completed.
    case loading

    /// The backend responded with a valid health payload and formatted UTC timestamp.
    case loaded(status: Components.Schemas.HealthResponse.statusPayload, formattedTimestamp: String)

    /// The health request failed with a typed ``HealthClientError``.
    case error(HealthClientError)
}

/// Observable view-model managing `GET /api/health` state transitions for SwiftUI views.
@MainActor
@Observable
public final class HealthViewModel {
    private let fetcher: @Sendable () async throws(HealthClientError) -> Components.Schemas.HealthResponse
    private var loadGeneration: UInt64 = 0

    /// Current health screen state. Defaults to ``HealthViewState/loading``.
    public private(set) var state: HealthViewState = .loading

    /// Monotonic token incremented by ``requestReload()`` to drive `.task(id:)` reloads in SwiftUI.
    public private(set) var reloadToken: UInt64 = 0

    /// Creates a view-model backed by an injected health-fetching closure.
    ///
    /// - Parameter fetchHealth: Asynchronous closure returning a typed health response
    ///   or throwing ``HealthClientError``.
    public init(
        fetchHealth: @escaping @Sendable () async throws(HealthClientError) -> Components.Schemas.HealthResponse
    ) {
        fetcher = fetchHealth
    }

    /// Creates a view-model backed by an injected ``HealthClientProtocol`` implementation.
    ///
    /// - Parameter client: Client conforming to ``HealthClientProtocol``.
    public convenience init(client: some HealthClientProtocol) {
        self.init { () async throws(HealthClientError) in
            try await client.fetchHealth()
        }
    }

    /// Formats an epoch-millisecond timestamp as a deterministic whole-second UTC ISO-8601 string.
    ///
    /// - Parameter timestampMillis: Unix timestamp in milliseconds (fractional seconds are dropped
    ///   to whole-second UTC; non-negative timestamps truncate toward zero).
    /// - Returns: Whole-second UTC ISO-8601 formatted timestamp string.
    public static func formatTimestamp(_ timestampMillis: Int64) -> String {
        let date = Date(timeIntervalSince1970: Double(timestampMillis) / 1000.0)
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.string(from: date)
    }

    /// Increments ``reloadToken`` so SwiftUI `.task(id:)` cancels any in-flight request and starts a new load.
    public func requestReload() {
        reloadToken &+= 1
    }

    /// Formats a typed ``HealthClientError`` into a concise, user-facing summary string.
    ///
    /// - Parameter error: Typed error returned by ``HealthClientProtocol/fetchHealth()``.
    /// - Returns: Human-readable summary including status code, error code, and optional `request_id`
    ///   for server errors.
    public static func errorSummary(for error: HealthClientError) -> String {
        switch error {
        case let .serverError(statusCode, body):
            if let requestId = body.request_id, !requestId.isEmpty {
                "HTTP \(statusCode) (\(body.code.rawValue)) [\(requestId)]: \(body.message.short)"
            } else {
                "HTTP \(statusCode) (\(body.code.rawValue)): \(body.message.short)"
            }
        case let .unexpectedStatus(statusCode):
            "Unexpected HTTP status: \(statusCode)"
        case let .transport(underlying):
            "Network error: \(underlying.localizedDescription)"
        case let .decoding(underlying):
            "Response decoding error: \(underlying.localizedDescription)"
        }
    }

    /// Transitions to ``HealthViewState/loading``, fetches health, and updates ``state`` to
    /// ``HealthViewState/loaded(status:formattedTimestamp:)`` or ``HealthViewState/error(_:)``.
    ///
    /// Overlapping calls supersede earlier requests so stale completions cannot overwrite newer state.
    /// Cancellations after entering ``HealthViewState/loading`` do not transition to
    /// ``HealthViewState/loaded(status:formattedTimestamp:)`` or ``HealthViewState/error(_:)``.
    public func load() async {
        loadGeneration &+= 1
        let generation = loadGeneration
        state = .loading
        do {
            let response = try await fetcher()
            guard generation == loadGeneration, !Task.isCancelled else {
                return
            }
            state = .loaded(
                status: response.status,
                formattedTimestamp: Self.formatTimestamp(response.timestamp)
            )
        } catch {
            guard generation == loadGeneration, !Task.isCancelled else {
                return
            }
            state = .error(error)
        }
    }
}
