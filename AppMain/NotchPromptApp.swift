import NotchPromptKit
import SwiftUI

@main
struct NotchPromptApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var viewModel = TeleprompterViewModel()

    var body: some Scene {
        MenuBarExtra("NotchPrompt", systemImage: "text.viewfinder") {
            MenuBarContentView(viewModel: viewModel)
                .task {
                    viewModel.configureAppEnvironmentIfNeeded()
                }
        }
        .menuBarExtraStyle(.window)

        Window("Settings", id: "settings") {
            SettingsWindowView(viewModel: viewModel)
                .frame(minWidth: 1120, minHeight: 720)
                .task {
                    viewModel.configureAppEnvironmentIfNeeded()
                }
        }
    }
}
