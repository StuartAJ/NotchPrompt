import Foundation

@MainActor
public enum AppLaunchState {
    public static var didFinishLaunching = false
}

public extension Notification.Name {
    static let notchPromptDidFinishLaunching = Notification.Name("NotchPromptDidFinishLaunching")
}
