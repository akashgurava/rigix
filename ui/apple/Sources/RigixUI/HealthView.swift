import RigixCore
import SwiftUI

/// SwiftUI screen presenting backend health status across loading, loaded, and error states.
public struct HealthView: View {
    private let viewModel: HealthViewModel

    /// Creates a health screen bound to the given ``HealthViewModel``.
    ///
    /// - Parameter viewModel: Observable view-model supplying ``HealthViewState``.
    public init(viewModel: HealthViewModel) {
        self.viewModel = viewModel
    }

    /// Renders the current ``HealthViewState`` and triggers an initial health load on appearance.
    public var body: some View {
        VStack(spacing: 12) {
            switch viewModel.state {
            case .loading:
                ProgressView("Checking backend health...")
            case let .loaded(status, formattedTimestamp):
                VStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .accessibilityHidden(true)
                    Text("Status: \(status.rawValue)")
                        .font(.headline)
                    Text("Timestamp: \(formattedTimestamp)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Button("Refresh") {
                        Task { await viewModel.load() }
                    }
                }
            case let .error(error):
                VStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .accessibilityHidden(true)
                    Text("Health check failed")
                        .font(.headline)
                    Text(Self.errorSummary(for: error))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button("Retry") {
                        Task { await viewModel.load() }
                    }
                }
            }
        }
        .padding()
        .task {
            await viewModel.load()
        }
    }

    private static func errorSummary(for error: HealthClientError) -> String {
        switch error {
        case let .serverError(statusCode, body):
            "HTTP \(statusCode) (\(body.code.rawValue)): \(body.message.short)"
        case let .unexpectedStatus(statusCode):
            "Unexpected HTTP status: \(statusCode)"
        case let .transport(underlying):
            "Network error: \(underlying.localizedDescription)"
        case let .decoding(underlying):
            "Response decoding error: \(underlying.localizedDescription)"
        }
    }
}
