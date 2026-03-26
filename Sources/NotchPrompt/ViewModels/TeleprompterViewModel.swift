import AppKit
import Combine
import Foundation

@MainActor
public final class TeleprompterViewModel: ObservableObject {
    @Published public private(set) var scripts: [ScriptLibraryItem]
    @Published public private(set) var selectedScriptID: UUID
    @Published public var scriptTitle: String {
        didSet { syncSelectedScript() }
    }
    @Published public var scriptText: String {
        didSet { syncSelectedScript() }
    }
    @Published public var settings: PromptSettings {
        didSet {
            persistState()
            detector.updateSettings(settings)
            overlayController?.refresh()
        }
    }
    @Published public private(set) var sessionState: PromptSessionState = .idle
    @Published public private(set) var voiceState: VoiceActivityState = .silent
    @Published public private(set) var scrollOffset: Double = 0
    @Published public private(set) var inputLevel: Double = 0
    @Published public private(set) var overlayVisible = false

    private let store: ScriptStore
    private let detector: VoiceActivityDetector
    private let engine = TeleprompterEngine()

    private var overlayController: OverlayWindowController?
    private var cancellables = Set<AnyCancellable>()
    private var tickerTask: Task<Void, Never>?
    private var suppressScriptSync = false
    private var didPresentInitialOverlay = false

    public init(store: ScriptStore = ScriptStore(), runsTicker: Bool = true) {
        self.store = store
        let persistedState = store.loadState()
        scripts = persistedState.scripts
        selectedScriptID = persistedState.selectedScriptID
        let selectedScript = persistedState.scripts.first(where: { $0.id == persistedState.selectedScriptID }) ?? persistedState.scripts.first ?? .defaultScript
        scriptTitle = selectedScript.title
        scriptText = selectedScript.content
        settings = persistedState.settings
        self.detector = VoiceActivityDetector(settings: persistedState.settings)

        bindDetector()
        bindLaunchLifecycle()
        if runsTicker {
            startTicker()
        }
    }

    deinit {
        detector.stopMonitoring()
        tickerTask?.cancel()
    }

    public func configureAppEnvironmentIfNeeded() {
        guard overlayController == nil else { return }
        overlayController = OverlayWindowController(viewModel: self)
    }

    public func selectScript(_ scriptID: UUID) {
        guard selectedScriptID != scriptID else { return }
        selectedScriptID = scriptID
        loadSelectedScript()
        persistState()
    }

    public func createScript() {
        let script = ScriptLibraryItem(
            title: nextUntitledScriptName(),
            content: ""
        )
        scripts.insert(script, at: 0)
        selectedScriptID = script.id
        loadSelectedScript()
        persistState()
    }

    public func duplicateSelectedScript() {
        guard let selected = selectedScript else { return }
        let duplicate = ScriptLibraryItem(
            title: "\(selected.title) Copy",
            content: selected.content
        )
        scripts.insert(duplicate, at: 0)
        selectedScriptID = duplicate.id
        loadSelectedScript()
        persistState()
    }

    public func deleteSelectedScript() {
        deleteScript(id: selectedScriptID)
    }

    public func deleteScript(id scriptID: UUID) {
        guard let currentIndex = scripts.firstIndex(where: { $0.id == scriptID }) else { return }

        guard scripts.count > 1 else {
            if let onlyScript = scripts.first {
                suppressScriptSync = true
                scriptTitle = onlyScript.title
                scriptText = ""
                suppressScriptSync = false
                scripts[0].content = ""
                scripts[0].updatedAt = .now
                persistState()
            }
            return
        }

        scripts.removeAll { $0.id == scriptID }
        let fallbackIndex = min(currentIndex, max(0, scripts.count - 1))
        let fallback = scripts.indices.contains(fallbackIndex) ? scripts[fallbackIndex] : (scripts.first ?? .defaultScript)
        if scripts.isEmpty {
            scripts = [fallback]
        }
        selectedScriptID = fallback.id
        loadSelectedScript()
        persistState()
    }

    public func startPrompting() async {
        configureAppEnvironmentIfNeeded()
        NSApp.activate(ignoringOtherApps: true)

        let granted = await detector.requestPermissionIfNeeded()
        guard granted else {
            detector.stopMonitoring()
            engine.setPermissionDenied()
            syncEngine()
            return
        }

        do {
            try detector.startMonitoring(settings: settings)
            engine.start(at: now())
            syncEngine()
            showOverlay()
        } catch {
            engine.setPermissionDenied()
            syncEngine()
        }
    }

    public func stopPrompting() {
        detector.stopMonitoring()
        engine.stop()
        syncEngine()
    }

    public func pausePrompting() {
        engine.pause(at: now())
        syncEngine()
    }

    public func resumePrompting() {
        engine.resume(at: now())
        syncEngine()
    }

    public func handlePrimaryPlaybackAction() async {
        switch sessionState {
        case .prompting:
            pausePrompting()
        case .paused, .calibrating:
            resumePrompting()
        case .idle, .permissionDenied:
            await startPrompting()
        }
    }

    public func toggleOverlayVisibility() {
        overlayVisible ? hideOverlay() : showOverlay()
    }

    public func showOverlay() {
        configureAppEnvironmentIfNeeded()
        overlayController?.show()
        overlayVisible = true
    }

    public func hideOverlay() {
        overlayController?.hide()
        overlayVisible = false
    }

    public func nudgeForward() {
        engine.nudge(by: lineScrollStep)
        syncEngine()
    }

    public func nudgeBackward() {
        engine.nudge(by: -lineScrollStep)
        syncEngine()
    }

    public func increaseSpeed() {
        settings.scriptSpeed = min(200, settings.scriptSpeed + 6)
    }

    public func decreaseSpeed() {
        settings.scriptSpeed = max(6, settings.scriptSpeed - 6)
    }

    public func beginCalibration() {
        engine.beginCalibration()
        syncEngine()
    }

    public func endCalibration() {
        engine.endCalibration()
        syncEngine()
    }

    private func bindDetector() {
        detector.onMonitoringInterrupted = { [weak self] _ in
            guard let self else { return }
            self.engine.pause(at: self.now())
            self.syncEngine()
        }

        detector.$activityState
            .receive(on: RunLoop.main)
            .sink { [weak self] state in
                self?.voiceState = state
            }
            .store(in: &cancellables)

        detector.$inputLevel
            .receive(on: RunLoop.main)
            .sink { [weak self] level in
                self?.inputLevel = level
            }
            .store(in: &cancellables)
    }

    private func bindLaunchLifecycle() {
        NotificationCenter.default.publisher(for: .notchPromptDidFinishLaunching)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.presentInitialOverlayIfNeeded()
            }
            .store(in: &cancellables)

        if AppLaunchState.didFinishLaunching {
            presentInitialOverlayIfNeeded()
        }
    }

    private func startTicker() {
        tickerTask = Task { [weak self] in
            guard let self else { return }

            while !Task.isCancelled {
                self.engine.tick(at: self.now(), voiceState: self.voiceState, settings: self.settings)
                self.syncEngine()
                try? await Task.sleep(for: .milliseconds(16))
            }
        }
    }

    private func syncEngine() {
        scrollOffset = engine.scrollOffset
        sessionState = engine.sessionState
    }

    private func persistState() {
        store.saveState(scripts: scripts, selectedScriptID: selectedScriptID, settings: settings)
    }

    private func now() -> TimeInterval {
        ProcessInfo.processInfo.systemUptime
    }

    private var selectedScript: ScriptLibraryItem? {
        scripts.first(where: { $0.id == selectedScriptID })
    }

    public var lineScrollStep: Double {
        settings.fontSize + OverlayTypography.lineSpacing
    }

    public var canDeleteSelectedScript: Bool {
        scripts.count > 1
    }

    public var canNudgeBackward: Bool {
        scrollOffset > 0.5
    }

    private func presentInitialOverlayIfNeeded() {
        guard !didPresentInitialOverlay else { return }
        didPresentInitialOverlay = true
        showOverlay()
    }

    private func syncSelectedScript() {
        guard !suppressScriptSync else { return }
        guard let index = scripts.firstIndex(where: { $0.id == selectedScriptID }) else { return }

        scripts[index].title = sanitizedTitle(from: scriptTitle)
        scripts[index].content = scriptText
        scripts[index].updatedAt = .now
        persistState()
    }

    private func loadSelectedScript() {
        guard let selected = selectedScript else { return }
        suppressScriptSync = true
        scriptTitle = selected.title
        scriptText = selected.content
        suppressScriptSync = false
    }

    private func sanitizedTitle(from value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nextUntitledScriptName() : trimmed
    }

    private func nextUntitledScriptName() -> String {
        let base = "Untitled Script"
        let existingTitles = Set(scripts.map(\.title))
        if !existingTitles.contains(base) {
            return base
        }

        var index = 2
        while existingTitles.contains("\(base) \(index)") {
            index += 1
        }

        return "\(base) \(index)"
    }
}
