import Foundation
import NotchPromptKit

@main
struct NotchPromptSelfCheck {
    static func main() async {
        do {
            try verifyVoiceActivityAnalyzer()
            try verifyTeleprompterEngine()
            try verifyScriptStore()
            try verifyOverlayPositioning()
            try await MainActor.run {
                try verifyViewModelScriptLibrary()
            }
            print("All NotchPrompt self-checks passed.")
        } catch {
            fputs("Self-check failed: \(error)\n", stderr)
            exit(1)
        }
    }

    private static func verifyVoiceActivityAnalyzer() throws {
        let analyzer = VoiceActivityAnalyzer(settings: .default)
        let start = 100.0

        guard analyzer.process(level: 0.03, at: start) == .maybeSpeaking else {
            throw SelfCheckError("Voice analyzer should enter maybeSpeaking during attack.")
        }

        guard analyzer.process(level: 0.03, at: start + 0.13) == .speaking else {
            throw SelfCheckError("Voice analyzer should reach speaking after attack duration.")
        }

        guard analyzer.process(level: 0.001, at: start + 0.2) == .maybeSpeaking else {
            throw SelfCheckError("Voice analyzer should hold during release window.")
        }

        guard analyzer.process(level: 0.001, at: start + 0.7) == .silent else {
            throw SelfCheckError("Voice analyzer should return to silent after release duration.")
        }
    }

    private static func verifyTeleprompterEngine() throws {
        let engine = TeleprompterEngine()
        let settings = PromptSettings.default

        engine.start(at: 0)
        engine.tick(at: 1, voiceState: .silent, settings: settings)
        guard abs(engine.scrollOffset) < 0.001 else {
            throw SelfCheckError("Engine should not scroll during silence.")
        }

        engine.tick(at: 2, voiceState: .speaking, settings: settings)
        guard abs(engine.scrollOffset - settings.scriptSpeed) < 0.001 else {
            throw SelfCheckError("Engine should scroll while speaking.")
        }

        let offsetAfterSpeech = engine.scrollOffset
        engine.tick(at: 2.15, voiceState: .maybeSpeaking, settings: settings)
        guard engine.scrollOffset > offsetAfterSpeech else {
            throw SelfCheckError("Engine should coast briefly through short pauses after confirmed speech.")
        }

        let offsetAfterCoast = engine.scrollOffset
        engine.tick(at: 2.5, voiceState: .silent, settings: settings)
        guard abs(engine.scrollOffset - offsetAfterCoast) < 0.001 else {
            throw SelfCheckError("Engine should stop once the pause exceeds the coast window.")
        }

        engine.pause(at: 3)
        engine.tick(at: 4, voiceState: .speaking, settings: settings)
        guard engine.sessionState == .paused else {
            throw SelfCheckError("Manual pause should prevent automatic resume.")
        }
    }

    private static func verifyScriptStore() throws {
        let suiteName = "NotchPromptSelfCheck.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            throw SelfCheckError("Unable to create isolated UserDefaults suite.")
        }

        defaults.removePersistentDomain(forName: suiteName)
        let store = ScriptStore(userDefaults: defaults)
        var settings = PromptSettings.default
        settings.fontSize = 40
        let script = ScriptLibraryItem(title: "Hello", content: "Hello NotchPrompt")
        store.saveState(scripts: [script], selectedScriptID: script.id, settings: settings)
        let loaded = store.loadState()

        guard loaded.scripts == [script], loaded.selectedScriptID == script.id, loaded.settings == settings else {
            throw SelfCheckError("Script store failed round-trip persistence.")
        }
    }

    private static func verifyOverlayPositioning() throws {
        let frame = OverlayPositioning.panelFrame(for: OverlayPlacementInput(
            visibleFrame: CGRect(x: 0, y: 0, width: 1512, height: 944),
            safeAreaTopInset: 24,
            overlayWidth: 820,
            overlayHeight: 152,
            verticalOffset: 12
        ))

        guard abs(frame.midX - 756) < 0.5 else {
            throw SelfCheckError("Overlay should remain horizontally centered.")
        }

        guard abs(frame.maxY - 952) < 0.5 else {
            throw SelfCheckError("Overlay should hug the top visible edge with only the configured notch gap.")
        }
    }

    @MainActor
    private static func verifyViewModelScriptLibrary() throws {
        let suiteName = "NotchPromptSelfCheck.ViewModel.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            throw SelfCheckError("Unable to create isolated UserDefaults suite for view model checks.")
        }

        defaults.removePersistentDomain(forName: suiteName)
        let store = ScriptStore(userDefaults: defaults)
        let viewModel = TeleprompterViewModel(store: store, runsTicker: false)

        guard !viewModel.canDeleteSelectedScript else {
            throw SelfCheckError("Single-script library should not allow deletion.")
        }

        let initialStep = viewModel.lineScrollStep
        guard abs(initialStep - (viewModel.settings.fontSize + OverlayTypography.lineSpacing)) < 0.001 else {
            throw SelfCheckError("Line-step nudge should match overlay typography.")
        }

        viewModel.createScript()
        guard viewModel.scripts.count == 2, viewModel.canDeleteSelectedScript else {
            throw SelfCheckError("Creating a script should expand the library and enable deletion.")
        }

        let selectedID = viewModel.selectedScriptID
        viewModel.deleteScript(id: selectedID)
        guard viewModel.scripts.count == 1 else {
            throw SelfCheckError("Deleting the selected script should shrink the library.")
        }

        viewModel.nudgeForward()
        guard abs(viewModel.scrollOffset - viewModel.lineScrollStep) < 0.001 else {
            throw SelfCheckError("Manual forward nudge should move by exactly one rendered line.")
        }

        viewModel.nudgeBackward()
        guard abs(viewModel.scrollOffset) < 0.001 else {
            throw SelfCheckError("Manual backward nudge should return by exactly one rendered line.")
        }
    }
}

private struct SelfCheckError: Error, CustomStringConvertible {
    let description: String

    init(_ description: String) {
        self.description = description
    }
}
