import Foundation

public struct ScriptLibraryItem: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    public var content: String
    public var updatedAt: Date

    public init(id: UUID = UUID(), title: String, content: String, updatedAt: Date = .now) {
        self.id = id
        self.title = title
        self.content = content
        self.updatedAt = updatedAt
    }

    public static let defaultScript = ScriptLibraryItem(
        title: "Quick Notes",
        content: ""
    )
}
