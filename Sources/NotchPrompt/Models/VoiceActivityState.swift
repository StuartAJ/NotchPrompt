import Foundation

public enum VoiceActivityState: String, Codable, Equatable, Sendable {
    case silent
    case maybeSpeaking
    case speaking
}
