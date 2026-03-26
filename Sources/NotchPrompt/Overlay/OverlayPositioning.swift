import AppKit

public struct OverlayPlacementInput: Equatable, Sendable {
    public var visibleFrame: CGRect
    public var safeAreaTopInset: CGFloat
    public var overlayWidth: CGFloat
    public var overlayHeight: CGFloat
    public var verticalOffset: CGFloat

    public init(
        visibleFrame: CGRect,
        safeAreaTopInset: CGFloat,
        overlayWidth: CGFloat,
        overlayHeight: CGFloat,
        verticalOffset: CGFloat
    ) {
        self.visibleFrame = visibleFrame
        self.safeAreaTopInset = safeAreaTopInset
        self.overlayWidth = overlayWidth
        self.overlayHeight = overlayHeight
        self.verticalOffset = verticalOffset
    }
}

public enum OverlayPositioning {
    // Lift the panel a few pixels into the top edge so it visually connects to the notch.
    private static let topAttachmentLift: CGFloat = 20

    public static func panelFrame(for input: OverlayPlacementInput) -> CGRect {
        let width = min(input.overlayWidth, input.visibleFrame.width - 32)
        let x = input.visibleFrame.midX - (width / 2)
        let y = input.visibleFrame.maxY - input.overlayHeight - input.verticalOffset + topAttachmentLift

        return CGRect(
            x: round(x),
            y: round(y),
            width: round(width),
            height: round(input.overlayHeight)
        )
    }

    static func placementInput(for screen: NSScreen, settings: PromptSettings) -> OverlayPlacementInput {
        OverlayPlacementInput(
            visibleFrame: screen.frame,
            safeAreaTopInset: screen.safeAreaInsets.top,
            overlayWidth: settings.overlayWidth,
            overlayHeight: settings.overlayHeight,
            verticalOffset: settings.verticalOffset
        )
    }
}
