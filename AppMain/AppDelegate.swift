import AppKit
import NotchPromptKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        AppLaunchState.didFinishLaunching = true
        NotificationCenter.default.post(name: .notchPromptDidFinishLaunching, object: nil)
    }
}
