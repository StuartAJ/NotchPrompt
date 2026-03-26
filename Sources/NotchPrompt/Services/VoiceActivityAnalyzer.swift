import Foundation

public final class VoiceActivityAnalyzer {
    public private(set) var state: VoiceActivityState = .silent
    public private(set) var noiseFloor: Double = 0.004

    private var settings: PromptSettings
    private var candidateSpeechStart: TimeInterval?
    private var candidateSilenceStart: TimeInterval?

    public init(settings: PromptSettings = .default) {
        self.settings = settings
    }

    public func updateSettings(_ settings: PromptSettings) {
        self.settings = settings
    }

    public func reset() {
        state = .silent
        noiseFloor = 0.004
        candidateSpeechStart = nil
        candidateSilenceStart = nil
    }

    @discardableResult
    public func process(level: Double, at timestamp: TimeInterval) -> VoiceActivityState {
        let clampedLevel = max(0, min(level, 1))
        let adaptiveThreshold = max(settings.vadThreshold, noiseFloor * 2.4)
        let silenceUpdateThreshold = adaptiveThreshold * 0.82

        if clampedLevel < silenceUpdateThreshold {
            noiseFloor = (noiseFloor * 0.92) + (clampedLevel * 0.08)
        }

        if clampedLevel >= adaptiveThreshold {
            candidateSilenceStart = nil
            if candidateSpeechStart == nil {
                candidateSpeechStart = timestamp
            }

            let elapsed = timestamp - (candidateSpeechStart ?? timestamp)
            state = elapsed >= settings.attackDuration ? .speaking : .maybeSpeaking
            return state
        }

        candidateSpeechStart = nil

        guard state != .silent else {
            state = .silent
            return state
        }

        if candidateSilenceStart == nil {
            candidateSilenceStart = timestamp
        }

        let elapsed = timestamp - (candidateSilenceStart ?? timestamp)
        state = elapsed >= settings.releaseDuration ? .silent : .maybeSpeaking
        return state
    }
}
