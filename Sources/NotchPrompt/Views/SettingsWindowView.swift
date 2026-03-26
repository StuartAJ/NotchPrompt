import AppKit
import SwiftUI

public struct SettingsWindowView: View {
    @ObservedObject var viewModel: TeleprompterViewModel
    @State private var pendingDeletionScript: ScriptLibraryItem?

    public init(viewModel: TeleprompterViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        HSplitView {
            sidebar
            mainPanel
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
        .alert("Delete Script?", isPresented: pendingDeletionAlertBinding, presenting: pendingDeletionScript) { script in
            Button("Delete", role: .destructive) {
                viewModel.deleteScript(id: script.id)
            }

            Button("Cancel", role: .cancel) {}
        } message: { script in
            Text("\"\(script.title)\" will be removed from the local script library.")
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Scripts")
                        .font(.title3.weight(.semibold))

                    Spacer()

                    Button {
                        viewModel.createScript()
                    } label: {
                        Image(systemName: "plus")
                    }
                    .help("Add Script")

                    Button {
                        pendingDeletionScript = viewModel.scripts.first(where: { $0.id == viewModel.selectedScriptID })
                    } label: {
                        Image(systemName: "minus")
                    }
                    .disabled(!viewModel.canDeleteSelectedScript)
                    .help("Delete Selected Script")
                }

                Text("\(viewModel.scripts.count) saved locally")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 10)

            List(selection: selectedScriptBinding) {
                ForEach(viewModel.scripts) { script in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(script.title)
                            .font(.body.weight(.semibold))
                            .lineLimit(1)

                        Text(scriptPreview(for: script))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                    .padding(.vertical, 4)
                    .tag(Optional(script.id))
                    .contextMenu {
                        Button("Duplicate") {
                            viewModel.selectScript(script.id)
                            viewModel.duplicateSelectedScript()
                        }

                        Button("Delete", role: .destructive) {
                            pendingDeletionScript = script
                        }
                        .disabled(!viewModel.canDeleteSelectedScript)
                    }
                }
            }
            .listStyle(.sidebar)

            Divider()

            HStack {
                Button("Duplicate") {
                    viewModel.duplicateSelectedScript()
                }

                Spacer()

                Text(viewModel.scriptTitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(18)
        }
        .frame(minWidth: 250, idealWidth: 260, maxWidth: 280, maxHeight: .infinity)
        .background(Color(nsColor: .controlBackgroundColor))
    }

    private var mainPanel: some View {
        VStack(spacing: 0) {
            header
            Divider()

            HSplitView {
                editorPane
                inspectorPane
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Settings")
                    .font(.title2.weight(.semibold))

                Text("Manage your scripts and tune the overlay behavior.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button("Show Overlay") {
                viewModel.showOverlay()
            }
            .buttonStyle(.bordered)

            Button("Start Listening") {
                Task {
                    await viewModel.startPrompting()
                }
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 18)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var editorPane: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text("Script")
                    .font(.title3.weight(.semibold))

                Spacer()

                Text("Autosaved")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            TextField("Script title", text: $viewModel.scriptTitle)
                .textFieldStyle(.roundedBorder)

            TextEditor(text: $viewModel.scriptText)
                .font(.system(size: 16))
                .scrollContentBackground(.hidden)
                .padding(10)
                .background(Color(nsColor: .textBackgroundColor))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(24)
        .frame(minWidth: 480, maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var inspectorPane: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                GroupBox("Playback") {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 10) {
                            Button("Pause") {
                                viewModel.pausePrompting()
                            }

                            Button("Resume") {
                                viewModel.resumePrompting()
                            }
                        }

                        HStack(spacing: 10) {
                            Button("Line Up") {
                                viewModel.nudgeBackward()
                            }
                            .disabled(!viewModel.canNudgeBackward)

                            Button("Line Down") {
                                viewModel.nudgeForward()
                            }
                        }

                        LabeledContent("Manual step") {
                            Text(String(format: "%.0f px", viewModel.lineScrollStep))
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                GroupBox("Appearance") {
                    VStack(alignment: .leading, spacing: 14) {
                        sliderRow(title: "Scroll Speed", value: $viewModel.settings.scriptSpeed, range: 6...200, format: "%.0f pt/s")
                        sliderRow(title: "Font Size", value: $viewModel.settings.fontSize, range: 18...54, format: "%.0f")
                        sliderRow(title: "Width", value: $viewModel.settings.overlayWidth, range: 520...1_120, format: "%.0f px")
                        sliderRow(title: "Height", value: $viewModel.settings.overlayHeight, range: 96...220, format: "%.0f px")
                        sliderRow(title: "Opacity", value: $viewModel.settings.overlayOpacity, range: 0.35...1, format: "%.2f")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                GroupBox("Voice Activity") {
                    VStack(alignment: .leading, spacing: 14) {
                        LabeledContent("Input") {
                            Text(voiceSummary)
                                .foregroundStyle(.secondary)
                        }

                        ProgressView(value: min(viewModel.inputLevel * 16, 1))

                        sliderRow(title: "Threshold", value: $viewModel.settings.vadThreshold, range: 0.005...0.08, format: "%.3f")
                        sliderRow(title: "Attack", value: $viewModel.settings.attackDuration, range: 0.05...0.6, format: "%.2fs")
                        sliderRow(title: "Release", value: $viewModel.settings.releaseDuration, range: 0.1...1.4, format: "%.2fs")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                GroupBox("Placement") {
                    VStack(alignment: .leading, spacing: 14) {
                        sliderRow(title: "Notch Gap", value: $viewModel.settings.verticalOffset, range: -20...60, format: "%.0f px")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(24)
        }
        .frame(minWidth: 320, idealWidth: 320, maxWidth: 320, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(nsColor: .underPageBackgroundColor))
    }

    private func sliderRow(title: String, value: Binding<Double>, range: ClosedRange<Double>, format: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                Spacer()
                Text(String(format: format, value.wrappedValue))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            Slider(value: value, in: range)
        }
    }

    private var selectedScriptBinding: Binding<UUID?> {
        Binding(
            get: { viewModel.selectedScriptID },
            set: { scriptID in
                if let scriptID {
                    viewModel.selectScript(scriptID)
                }
            }
        )
    }

    private var pendingDeletionAlertBinding: Binding<Bool> {
        Binding(
            get: { pendingDeletionScript != nil },
            set: { isPresented in
                if !isPresented {
                    pendingDeletionScript = nil
                }
            }
        )
    }

    private func scriptPreview(for script: ScriptLibraryItem) -> String {
        let trimmed = script.content.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return "Empty script"
        }

        return trimmed.replacingOccurrences(of: "\n", with: " ")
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
}
