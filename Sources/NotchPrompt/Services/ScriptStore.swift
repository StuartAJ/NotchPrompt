import Foundation

public final class ScriptStore {
    private let userDefaults: UserDefaults
    private let stateKey = "notchprompt.persistedTeleprompterState"

    public init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
    }

    public convenience init(suiteName: String) {
        self.init(userDefaults: UserDefaults(suiteName: suiteName) ?? .standard)
    }

    public func loadState() -> PersistedTeleprompterState {
        guard let data = userDefaults.data(forKey: stateKey) else {
            return .empty
        }

        do {
            return try JSONDecoder().decode(PersistedTeleprompterState.self, from: data)
        } catch {
            return loadLegacyState(from: data)
        }
    }

    public func saveState(scripts: [ScriptLibraryItem], selectedScriptID: UUID, settings: PromptSettings) {
        let state = PersistedTeleprompterState(
            scripts: scripts,
            selectedScriptID: selectedScriptID,
            settings: settings
        )

        guard let data = try? JSONEncoder().encode(state) else {
            return
        }

        userDefaults.set(data, forKey: stateKey)
    }

    private func loadLegacyState(from data: Data) -> PersistedTeleprompterState {
        struct LegacyState: Codable {
            let scriptText: String
            let settings: PromptSettings
        }

        guard let legacy = try? JSONDecoder().decode(LegacyState.self, from: data) else {
            return .empty
        }

        let migratedScript = ScriptLibraryItem(title: "Imported Script", content: legacy.scriptText)
        return PersistedTeleprompterState(
            scripts: [migratedScript],
            selectedScriptID: migratedScript.id,
            settings: legacy.settings
        )
    }
}
