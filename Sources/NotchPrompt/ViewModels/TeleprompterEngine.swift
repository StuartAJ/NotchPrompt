import Foundation

public final class TeleprompterEngine {
    public private(set) var sessionState: PromptSessionState = .idle
    public private(set) var scrollOffset: Double = 0

    private let pauseCoastDuration: TimeInterval = 0.28
    private let pauseCoastSpeedFactor: Double = 0.55

    private var lastTickTimestamp: TimeInterval?
    private var lastConfirmedSpeechTimestamp: TimeInterval?
    private var manuallyPaused = false

    public init() {}

    public func start(at timestamp: TimeInterval) {
        sessionState = .paused
        lastTickTimestamp = timestamp
        lastConfirmedSpeechTimestamp = nil
        manuallyPaused = false
    }

    public func stop() {
        sessionState = .idle
        scrollOffset = 0
        lastTickTimestamp = nil
        lastConfirmedSpeechTimestamp = nil
        manuallyPaused = false
    }

    public func setPermissionDenied() {
        sessionState = .permissionDenied
        lastTickTimestamp = nil
        lastConfirmedSpeechTimestamp = nil
        manuallyPaused = false
    }

    public func pause(at timestamp: TimeInterval) {
        sessionState = .paused
        lastTickTimestamp = timestamp
        lastConfirmedSpeechTimestamp = nil
        manuallyPaused = true
    }

    public func resume(at timestamp: TimeInterval) {
        guard sessionState != .idle else { return }
        sessionState = .paused
        lastTickTimestamp = timestamp
        lastConfirmedSpeechTimestamp = nil
        manuallyPaused = false
    }

    public func beginCalibration() {
        sessionState = .calibrating
    }

    public func endCalibration() {
        if sessionState == .calibrating {
            sessionState = .paused
        }
    }

    public func nudge(by distance: Double) {
        scrollOffset = max(0, scrollOffset + distance)
    }

    public func tick(at timestamp: TimeInterval, voiceState: VoiceActivityState, settings: PromptSettings) {
        guard sessionState != .idle, sessionState != .permissionDenied else {
            lastTickTimestamp = timestamp
            return
        }

        let delta = max(0, timestamp - (lastTickTimestamp ?? timestamp))
        lastTickTimestamp = timestamp

        guard !manuallyPaused, sessionState != .calibrating else {
            if sessionState != .calibrating {
                sessionState = .paused
            }
            return
        }

        if voiceState == .speaking {
            sessionState = .prompting
            lastConfirmedSpeechTimestamp = timestamp
            scrollOffset += delta * settings.scriptSpeed
            return
        }

        if voiceState == .maybeSpeaking,
           let lastConfirmedSpeechTimestamp,
           (timestamp - lastConfirmedSpeechTimestamp) <= pauseCoastDuration {
            sessionState = .prompting
            scrollOffset += delta * settings.scriptSpeed * pauseCoastSpeedFactor
        } else {
            sessionState = .paused
        }
    }
}
