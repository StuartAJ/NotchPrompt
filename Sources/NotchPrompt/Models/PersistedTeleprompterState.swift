import Foundation

public struct PersistedTeleprompterState: Codable, Equatable, Sendable {
    public var scripts: [ScriptLibraryItem]
    public var selectedScriptID: UUID
    public var settings: PromptSettings

    public init(scripts: [ScriptLibraryItem], selectedScriptID: UUID, settings: PromptSettings) {
        self.scripts = scripts
        self.selectedScriptID = selectedScriptID
        self.settings = settings
    }

    public static let empty = PersistedTeleprompterState(
        scripts: [ScriptLibraryItem.defaultScript],
        selectedScriptID: ScriptLibraryItem.defaultScript.id,
        settings: .default
    )
}
