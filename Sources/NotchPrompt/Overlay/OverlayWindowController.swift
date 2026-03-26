@preconcurrency import AppKit
import SwiftUI

private final class OverlayPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

private final class OverlayHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }
}

@MainActor
final class OverlayWindowController {
    private weak var viewModel: TeleprompterViewModel?
    private var panel: NSPanel?
    private var notificationObservers: [NSObjectProtocol] = []

    init(viewModel: TeleprompterViewModel) {
        self.viewModel = viewModel
        registerForScreenChanges()
    }

    deinit {
        MainActor.assumeIsolated {
            notificationObservers.forEach(NotificationCenter.default.removeObserver)
        }
    }

    func show() {
        ensurePanel()
        updateFrame()
        panel?.orderFrontRegardless()
    }

    func hide() {
        panel?.orderOut(nil)
    }

    func refresh() {
        guard panel != nil else { return }
        updateFrame()
    }

    private func ensurePanel() {
        guard panel == nil, let viewModel else { return }

        let panel = OverlayPanel(
            contentRect: CGRect(x: 0, y: 0, width: 820, height: 152),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.isMovable = false
        panel.isMovableByWindowBackground = false
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.sharingType = .none
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.contentView = OverlayHostingView(rootView: TeleprompterOverlayView(viewModel: viewModel))

        self.panel = panel
    }

    private func registerForScreenChanges() {
        let center = NotificationCenter.default

        notificationObservers.append(
            center.addObserver(
                forName: NSApplication.didChangeScreenParametersNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.updateFrame()
                }
            }
        )

        notificationObservers.append(
            center.addObserver(
                forName: NSWindow.didChangeScreenNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.updateFrame()
                }
            }
        )
    }

    private func updateFrame() {
        guard let panel, let viewModel else { return }
        let screen = targetScreen()
        let input = OverlayPositioning.placementInput(for: screen, settings: viewModel.settings)
        panel.setFrame(OverlayPositioning.panelFrame(for: input), display: true)
    }

    private func targetScreen() -> NSScreen {
        if let builtInScreen = NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 }) {
            return builtInScreen
        }

        if let mainScreen = NSScreen.main {
            return mainScreen
        }

        if let firstScreen = NSScreen.screens.first {
            return firstScreen
        }

        fatalError("No screen available for overlay positioning")
    }
}
