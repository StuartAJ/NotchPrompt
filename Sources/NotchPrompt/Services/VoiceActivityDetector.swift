import AVFoundation
import Combine
import Foundation

final class VoiceActivityDetector: ObservableObject, @unchecked Sendable {
    @Published private(set) var activityState: VoiceActivityState = .silent
    @Published private(set) var inputLevel: Double = 0

    var onMonitoringInterrupted: (@MainActor (VoiceActivityDetectorError) -> Void)?

    private let audioEngine = AVAudioEngine()
    private let analyzer: VoiceActivityAnalyzer
    private var configurationObserver: NSObjectProtocol?
    private var isMonitoring = false
    private var isRestarting = false
    private var lastSettings: PromptSettings

    init(settings: PromptSettings = .default) {
        lastSettings = settings
        analyzer = VoiceActivityAnalyzer(settings: settings)
        configurationObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: audioEngine,
            queue: nil
        ) { [weak self] _ in
            self?.handleAudioConfigurationChange()
        }
    }

    deinit {
        stopMonitoring()
        if let configurationObserver {
            NotificationCenter.default.removeObserver(configurationObserver)
        }
    }

    func updateSettings(_ settings: PromptSettings) {
        lastSettings = settings
        analyzer.updateSettings(settings)
    }

    func requestPermissionIfNeeded() async -> Bool {
        await withCheckedContinuation { continuation in
            AVCaptureDevice.requestAccess(for: .audio) { granted in
                continuation.resume(returning: granted)
            }
        }
    }

    func startMonitoring(settings: PromptSettings) throws {
        guard !isMonitoring else {
            updateSettings(settings)
            return
        }

        updateSettings(settings)
        analyzer.reset()
        inputLevel = 0
        activityState = .silent

        let inputNode = audioEngine.inputNode
        let format = inputNode.inputFormat(forBus: 0)
        guard format.channelCount > 0 else {
            throw VoiceActivityDetectorError.noInputChannel
        }

        audioEngine.stop()
        audioEngine.reset()
        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 2_048, format: format) { [weak self] buffer, _ in
            guard let self else { return }

            let level = Self.calculateRMSLevel(buffer: buffer)
            let timestamp = ProcessInfo.processInfo.systemUptime

            DispatchQueue.main.async {
                self.consumeAudioLevel(level, timestamp: timestamp)
            }
        }

        audioEngine.prepare()
        do {
            try audioEngine.start()
            isMonitoring = true
        } catch {
            inputNode.removeTap(onBus: 0)
            audioEngine.stop()
            audioEngine.reset()
            throw error
        }
    }

    func stopMonitoring(resetPublishedState: Bool = true) {
        guard isMonitoring else { return }

        audioEngine.inputNode.removeTap(onBus: 0)
        audioEngine.stop()
        audioEngine.reset()
        analyzer.reset()
        if resetPublishedState {
            inputLevel = 0
            activityState = .silent
        }
        isMonitoring = false
    }

    private func handleAudioConfigurationChange() {
        guard isMonitoring, !isRestarting else { return }

        isRestarting = true
        let settings = lastSettings

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            defer { self.isRestarting = false }

            self.stopMonitoring(resetPublishedState: false)

            do {
                try self.startMonitoring(settings: settings)
            } catch {
                self.inputLevel = 0
                self.activityState = .silent
                Task { @MainActor [weak self] in
                    self?.onMonitoringInterrupted?(.monitoringRestartFailed)
                }
            }
        }
    }

    private func consumeAudioLevel(_ level: Double, timestamp: TimeInterval) {
        inputLevel = level
        activityState = analyzer.process(level: level, at: timestamp)
    }

    private static func calculateRMSLevel(buffer: AVAudioPCMBuffer) -> Double {
        guard let channelData = buffer.floatChannelData else {
            return 0
        }

        let channel = channelData[0]
        let frameLength = Int(buffer.frameLength)
        guard frameLength > 0 else {
            return 0
        }

        var sum: Float = 0
        for index in 0..<frameLength {
            let sample = channel[index]
            sum += sample * sample
        }

        let meanSquare = sum / Float(frameLength)
        return Double(sqrt(meanSquare))
    }
}

enum VoiceActivityDetectorError: Error {
    case noInputChannel
    case monitoringRestartFailed
}
