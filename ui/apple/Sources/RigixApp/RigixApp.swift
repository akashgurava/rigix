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
            switch startupState {
            case let .ready(viewModel):
                HealthView(viewModel: viewModel)
                    .frame(minWidth: 360, minHeight: 220)
            case let .invalidConfiguration(error):
                ConfigurationErrorView(error: error)
                    .frame(minWidth: 360, minHeight: 220)
            }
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
            "Invalid \(AppConfiguration.serverURLEnvKey): '\(raw)'"
        }
    }
}

private final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}
