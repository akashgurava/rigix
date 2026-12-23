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

    /// Renders the current ``HealthViewState`` and runs ``HealthViewModel/load()`` on appearance
    /// and whenever ``HealthViewModel/reloadToken`` changes.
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
                    Button("Refresh", action: viewModel.requestReload)
                }
            case let .error(error):
                VStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .accessibilityHidden(true)
                    Text("Health check failed")
                        .font(.headline)
                    Text(HealthViewModel.errorSummary(for: error))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button("Retry", action: viewModel.requestReload)
                }
            }
        }
        .padding()
        .task(id: viewModel.reloadToken) {
            await viewModel.load()
        }
    }
}
