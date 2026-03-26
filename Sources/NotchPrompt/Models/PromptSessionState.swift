import Foundation

public enum PromptSessionState: String, Codable, Equatable, Sendable {
    case idle
    case prompting
    case paused
    case calibrating
    case permissionDenied
}
