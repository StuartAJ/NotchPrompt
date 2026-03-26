import SwiftUI
import AppKit

public struct MenuBarContentView: View {
    @ObservedObject var viewModel: TeleprompterViewModel
    @Environment(\.openWindow) private var openWindow

    private let actionColumns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
    ]

    public init(viewModel: TeleprompterViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("NotchPrompt")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                        Text(viewModel.scriptTitle)
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer()

                    statusBadge
                }

                Text(statusSummary)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            sectionCard {
                LazyVGrid(columns: actionColumns, spacing: 10) {
                    menuButton("Settings", systemImage: "slider.horizontal.3") {
                        openWindow(id: "settings")
                    }

                    menuButton(viewModel.overlayVisible ? "Hide Overlay" : "Show Overlay", systemImage: viewModel.overlayVisible ? "eye.slash" : "eye") {
                        viewModel.toggleOverlayVisibility()
                    }

                    menuButton("Start", systemImage: "play.fill") {
                        Task {
                            await viewModel.startPrompting()
                        }
                    }

                    menuButton("Pause", systemImage: "pause.fill", disabled: viewModel.sessionState == .idle) {
                        viewModel.pausePrompting()
                    }

                    menuButton("Resume", systemImage: "playpause.fill", disabled: viewModel.sessionState == .idle || viewModel.sessionState == .permissionDenied) {
                        viewModel.resumePrompting()
                    }

                    menuButton("Stop", systemImage: "stop.fill", disabled: viewModel.sessionState == .idle) {
                        viewModel.stopPrompting()
                    }

                    menuButton("Add Script", systemImage: "plus.square.on.square") {
                        viewModel.createScript()
                        openWindow(id: "settings")
                    }

                    menuButton("Delete Script", systemImage: "trash", disabled: !viewModel.canDeleteSelectedScript) {
                        viewModel.deleteSelectedScript()
                    }
                }
            }

            sectionCard {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        sectionTitle("Speed")
                        Spacer()
                        Text("\(Int(viewModel.settings.scriptSpeed)) pt/s")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                    }

                    LazyVGrid(columns: actionColumns, spacing: 10) {
                        menuButton("Slower", systemImage: "tortoise.fill") {
                            viewModel.decreaseSpeed()
                        }

                        menuButton("Faster", systemImage: "hare.fill") {
                            viewModel.increaseSpeed()
                        }
                    }
                }
            }

            sectionCard {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        sectionTitle("Microphone")
                        Spacer()
                        Text(voiceBadgeText)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(voiceAccent)
                    }

                    ProgressView(value: min(viewModel.inputLevel * 16, 1))
                        .tint(voiceAccent)

                    Text(voiceSummary)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Label("Quit NotchPrompt", systemImage: "xmark.circle")
            }
            .buttonStyle(.plain)
            .font(.system(size: 13, weight: .semibold, design: .rounded))
        }
        .padding(18)
        .frame(width: 338)
    }

    private var statusSummary: String {
        switch viewModel.sessionState {
        case .idle:
            return "Idle"
        case .prompting:
            return "Scrolling with live voice activity"
        case .paused:
            return "Paused or waiting for speech"
        case .calibrating:
            return "Calibrating overlay placement"
        case .permissionDenied:
            return "Microphone permission denied"
        }
    }

    private var voiceSummary: String {
        switch viewModel.voiceState {
        case .silent:
            return "Silence detected"
        case .maybeSpeaking:
            return "Listening for stable speech"
        case .speaking:
            return "Speaking detected"
        }
    }

    private var voiceBadgeText: String {
        switch viewModel.voiceState {
        case .silent:
            return "Idle"
        case .maybeSpeaking:
            return "Tracking"
        case .speaking:
            return "Live"
        }
    }

    private var voiceAccent: Color {
        switch viewModel.voiceState {
        case .silent:
            return Color.secondary
        case .maybeSpeaking:
            return Color.orange
        case .speaking:
            return Color.green
        }
    }

    private var statusBadge: some View {
        Text(statusBadgeText)
            .font(.system(size: 11, weight: .bold, design: .rounded))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(statusBadgeColor.opacity(0.14))
            .foregroundStyle(statusBadgeColor)
            .clipShape(Capsule(style: .continuous))
    }

    private var statusBadgeText: String {
        switch viewModel.sessionState {
        case .idle:
            return "IDLE"
        case .prompting:
            return "LIVE"
        case .paused:
            return "PAUSED"
        case .calibrating:
            return "TUNING"
        case .permissionDenied:
            return "BLOCKED"
        }
    }

    private var statusBadgeColor: Color {
        switch viewModel.sessionState {
        case .idle:
            return .secondary
        case .prompting:
            return .green
        case .paused, .calibrating:
            return .orange
        case .permissionDenied:
            return .red
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 13, weight: .bold, design: .rounded))
    }

    private func sectionCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12, content: content)
            .padding(12)
            .background(Color.primary.opacity(0.045))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func menuButton(_ title: String, systemImage: String, disabled: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.system(size: 12, weight: .bold))
                Text(title)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .disabled(disabled)
    }
}
