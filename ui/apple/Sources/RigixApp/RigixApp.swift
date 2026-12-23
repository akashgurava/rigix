import AppKit
import OpenAPIURLSession
import RigixCore
import RigixUI
import SwiftUI

/// macOS SwiftUI entry point for the Rigix desktop client.
@main
struct RigixApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    private let startupState: StartupState

    init() {
        // Capture configuration errors for GUI display because App.init() cannot throw and .app bundles hide stderr.
        do {
            let configuration = try AppConfiguration.resolve()
            let client = HealthClient(
                serverURL: configuration.serverURL,
                transport: URLSessionTransport(),
                sessionId: configuration.sessionId
            )
            startupState = .ready(HealthViewModel(client: client))
        } catch {
            startupState = .invalidConfiguration(error)
        }
    }

    var body: some Scene {
        WindowGroup("Rigix") {
            Group {
                switch startupState {
                case let .ready(viewModel):
                    HealthView(viewModel: viewModel)
                case let .invalidConfiguration(error):
                    ConfigurationErrorView(error: error)
                }
            }
            .frame(minWidth: 360, minHeight: 220)
        }
    }
}

@MainActor
private enum StartupState {
    case ready(HealthViewModel)
    case invalidConfiguration(AppConfigurationError)
}

private struct ConfigurationErrorView: View {
    let error: AppConfigurationError

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
                .accessibilityHidden(true)
            Text("Invalid configuration")
                .font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
    }

    private var message: String {
        switch error {
        case let .invalidServerURL(raw):
            "Invalid \(AppConfiguration.serverURLEnvKey): '\(Self.redactURL(raw))'"
        case .invalidSessionId:
            "Invalid session identifier: must be non-empty printable ASCII without surrounding whitespace"
        }
    }

    private static func redactURL(_ raw: String) -> String {
        guard var components = URLComponents(string: raw) else {
            return raw.contains("@") || raw.contains("?") ? "<redacted>" : raw
        }
        if components.user != nil || components.password != nil {
            components.user = "redacted"
            components.password = nil
        }
        if components.query != nil {
            components.query = "redacted"
        }
        return components.string ?? "<redacted>"
    }
}

private final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Direct SwiftPM binary launches need explicit regular activation to show a Dock icon and take focus.
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Exit when the last window closes so `./dev.sh apple` triggers its cleanup trap and stops Axum.
        true
    }
}
