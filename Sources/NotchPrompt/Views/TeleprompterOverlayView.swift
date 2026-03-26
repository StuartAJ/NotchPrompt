import SwiftUI

struct TeleprompterOverlayView: View {
    @ObservedObject var viewModel: TeleprompterViewModel

    var body: some View {
        ZStack {
            AttachedOverlayShape(bottomCornerRadius: 24)
                .fill(shellBackground)
                .overlay(
                    AttachedOverlayShape(bottomCornerRadius: 24)
                        .stroke(Color.white.opacity(0.05), lineWidth: 1)
                )

            VStack(spacing: 0) {
                notchSeal
                VStack(spacing: 10) {
                    header
                    textTrack
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 14)
            }
        }
        .frame(width: viewModel.settings.overlayWidth, height: viewModel.settings.overlayHeight)
        .shadow(color: .black.opacity(0.16), radius: 12, x: 0, y: 8)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(statusColor)
                .frame(width: 8, height: 8)

            Text(headerText)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.8))

            Spacer()

            overlayChromeButton(systemName: viewModel.sessionState == .prompting ? "pause.fill" : "play.fill") {
                if viewModel.sessionState == .prompting {
                    viewModel.pausePrompting()
                } else {
                    viewModel.resumePrompting()
                }
            }

            overlayChromeButton(systemName: "chevron.up", disabled: !viewModel.canNudgeBackward) {
                viewModel.nudgeBackward()
            }

            overlayChromeButton(systemName: "chevron.down") {
                viewModel.nudgeForward()
            }

            overlayChromeButton(systemName: "tortoise.fill") {
                viewModel.decreaseSpeed()
            }

            overlayChromeButton(systemName: "hare.fill") {
                viewModel.increaseSpeed()
            }

            overlayChromeButton(systemName: "eye.slash.fill") {
                viewModel.hideOverlay()
            }
        }
        .foregroundStyle(.white)
    }

    private var notchSeal: some View {
        ZStack {
            Rectangle()
                .fill(Color.black.opacity(min(1, viewModel.settings.overlayOpacity + 0.06)))
                .frame(height: 16)

            Capsule(style: .continuous)
                .fill(Color.black)
                .frame(width: min(viewModel.settings.overlayWidth * 0.34, 220), height: 18)
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(Color.white.opacity(0.03), lineWidth: 1)
                )
                .offset(y: -1)
        }
    }

    private var textTrack: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                Text(viewModel.scriptText.isEmpty ? placeholderText : viewModel.scriptText)
                    .font(.system(size: viewModel.settings.fontSize, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.leading)
                    .lineSpacing(OverlayTypography.lineSpacing)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(width: proxy.size.width, alignment: .leading)
                    .offset(y: -viewModel.scrollOffset)
                    .padding(.top, 12)
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
            .clipped()
        }
    }

    private var statusColor: Color {
        switch viewModel.sessionState {
        case .idle, .permissionDenied:
            return .red
        case .prompting:
            return .green
        case .paused, .calibrating:
            return .yellow
        }
    }

    private var headerText: String {
        switch viewModel.sessionState {
        case .idle:
            return "Ready"
        case .prompting:
            return "Speaking detected"
        case .paused:
            return "Paused for silence"
        case .calibrating:
            return "Calibrating"
        case .permissionDenied:
            return "Microphone permission denied"
        }
    }

    private var placeholderText: String {
        "Paste your script in the settings window. The text will scroll only while you speak."
    }

    private var shellBackground: some ShapeStyle {
        LinearGradient(
            colors: [
                Color.black.opacity(min(1, viewModel.settings.overlayOpacity + 0.08)),
                Color.black.opacity(viewModel.settings.overlayOpacity),
                Color.black.opacity(max(0.82, viewModel.settings.overlayOpacity - 0.08)),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    @ViewBuilder
    private func overlayChromeButton(systemName: String, disabled: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.white.opacity(disabled ? 0.32 : 0.92))
                .frame(width: 28, height: 28)
                .background(
                    Circle()
                        .fill(Color.white.opacity(disabled ? 0.03 : 0.08))
                )
                .overlay(
                    Circle()
                        .stroke(Color.white.opacity(disabled ? 0.04 : 0.09), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }
}

private struct AttachedOverlayShape: Shape {
    var bottomCornerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let radius = min(bottomCornerRadius, rect.width * 0.18, rect.height * 0.35)

        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - radius))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - radius, y: rect.maxY),
            control: CGPoint(x: rect.maxX, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.minX + radius, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX, y: rect.maxY - radius),
            control: CGPoint(x: rect.minX, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.closeSubpath()

        return path
    }
}
