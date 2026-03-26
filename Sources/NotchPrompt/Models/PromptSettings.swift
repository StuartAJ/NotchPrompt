import Foundation

public struct PromptSettings: Codable, Equatable, Sendable {
    public var scriptSpeed: Double
    public var fontSize: Double
    public var overlayOpacity: Double
    public var overlayWidth: Double
    public var overlayHeight: Double
    public var verticalOffset: Double
    public var vadThreshold: Double
    public var attackDuration: Double
    public var releaseDuration: Double
    public var manualNudgeDistance: Double

    public init(
        scriptSpeed: Double,
        fontSize: Double,
        overlayOpacity: Double,
        overlayWidth: Double,
        overlayHeight: Double,
        verticalOffset: Double,
        vadThreshold: Double,
        attackDuration: Double,
        releaseDuration: Double,
        manualNudgeDistance: Double
    ) {
        self.scriptSpeed = scriptSpeed
        self.fontSize = fontSize
        self.overlayOpacity = overlayOpacity
        self.overlayWidth = overlayWidth
        self.overlayHeight = overlayHeight
        self.verticalOffset = verticalOffset
        self.vadThreshold = vadThreshold
        self.attackDuration = attackDuration
        self.releaseDuration = releaseDuration
        self.manualNudgeDistance = manualNudgeDistance
    }

    public static let `default` = PromptSettings(
        scriptSpeed: 52,
        fontSize: 30,
        overlayOpacity: 0.92,
        overlayWidth: 820,
        overlayHeight: 152,
        verticalOffset: 4,
        vadThreshold: 0.018,
        attackDuration: 0.12,
        releaseDuration: 0.42,
        manualNudgeDistance: 72
    )
}
