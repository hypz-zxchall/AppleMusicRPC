import AppKit
import SwiftUI
import AppleMusicRPCCore

public struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var draft: RPCPreferences
    private let onSave: (RPCPreferences) -> Void

    public init(initialSettings: RPCPreferences, onSave: @escaping (RPCPreferences) -> Void) {
        self._draft = State(initialValue: initialSettings)
        self.onSave = onSave
    }

    private let appleMusicPink = Color(red: 0.98, green: 0.14, blue: 0.24)

    private var strings: AppStrings {
        draft.strings
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text(strings.settingsWindowTitle)
                    .font(.system(size: 15, weight: .semibold))
                Spacer()
                Button(strings.doneButton) {
                    onSave(draft)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
                .tint(appleMusicPink)
                .controlSize(.small)
            }
            .padding(.horizontal, 18)
            .padding(.top, 16)
            .padding(.bottom, 12)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    clientIDSection
                    behaviorSection
                    systemSection
                }
                .padding(16)
            }
        }
        .frame(width: 400, height: 540)
        .background(VisualEffectBackground(material: .underWindowBackground, blendingMode: .behindWindow))
    }

    private var clientIDSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(strings.clientIDSectionHeader)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .tracking(0.5)

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    TextField(strings.clientIDPlaceholder, text: $draft.clientID)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12.5).monospaced())

                    Button {
                        if let clip = NSPasteboard.general.string(forType: .string) {
                            draft.clientID = clip.trimmingCharacters(in: .whitespacesAndNewlines)
                        }
                    } label: {
                        Image(systemName: "doc.on.clipboard")
                            .font(.system(size: 12))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help(strings.pasteFromClipboardHelp)
                }

                HStack(spacing: 6) {
                    if draft.normalizedClientID.isEmpty {
                        Image(systemName: "info.circle.fill")
                            .foregroundStyle(.secondary)
                        Text(strings.clientIDEmptyHint)
                            .foregroundStyle(.secondary)
                    } else if draft.hasValidClientIDFormat {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        Text(strings.clientIDValidHint)
                            .foregroundStyle(.green)
                    } else {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Text(strings.clientIDInvalidHint)
                            .foregroundStyle(.orange)
                    }
                }
                .font(.system(size: 11))

                Divider()

                VStack(alignment: .leading, spacing: 5) {
                    Text(strings.guideTitle)
                        .font(.system(size: 11.5, weight: .semibold))
                    Text(LocalizedStringKey(strings.guideStep1))
                    Text(LocalizedStringKey(strings.guideStep2))
                    Text(LocalizedStringKey(strings.guideStep3))
                }
                .font(.system(size: 11))
                .foregroundStyle(.secondary)

                Button {
                    if let url = URL(string: "https://discord.com/developers/applications") {
                        NSWorkspace.shared.open(url)
                    }
                } label: {
                    Label(strings.openDeveloperPortalButton, systemImage: "arrow.up.right.square")
                        .font(.system(size: 12, weight: .medium))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.regular)
            }
            .padding(12)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.7)
            )
        }
    }

    private var behaviorSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(strings.displaySectionHeader)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .tracking(0.5)

            VStack(alignment: .leading, spacing: 12) {
                Toggle(isOn: $draft.showListenButton) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(strings.showListenButtonTitle)
                            .font(.system(size: 12.5, weight: .medium))
                        Text(strings.showListenButtonSubtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)
                .tint(appleMusicPink)

                Divider()

                Toggle(isOn: $draft.hideOnPause) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(strings.hideOnPauseTitle)
                            .font(.system(size: 12.5, weight: .medium))
                        Text(strings.hideOnPauseSubtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)
                .tint(appleMusicPink)

                Divider()

                VStack(alignment: .leading, spacing: 6) {
                    Text(strings.memberListDisplayLabel)
                        .font(.system(size: 12, weight: .medium))
                    Picker("", selection: $draft.statusDisplayType) {
                        ForEach(StatusDisplayType.allCases) { option in
                            Text(strings.statusDisplayTypeTitle(option)).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }

                Divider()

                VStack(alignment: .leading, spacing: 5) {
                    Text(strings.smallImageTitle)
                        .font(.system(size: 12, weight: .medium))
                    TextField(strings.smallImagePlaceholder, text: $draft.smallImageKey)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12))
                    Text(strings.smallImageHint)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(12)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.7)
            )
        }
    }

    private var systemSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(strings.systemSectionHeader)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .tracking(0.5)

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(strings.languagePickerLabel)
                        .font(.system(size: 12.5, weight: .medium))
                    Spacer()
                    Picker("", selection: $draft.language) {
                        ForEach(AppLanguage.allCases) { option in
                            Text(strings.languageOptionName(option)).tag(option)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .frame(maxWidth: 195)
                }

                Divider()

                Toggle(isOn: $draft.launchAtLogin) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(strings.launchAtLoginTitle)
                            .font(.system(size: 12.5, weight: .medium))
                        Text(strings.launchAtLoginSubtitle(isAppBundle: LaunchAtLoginManager.isSupportedBundle))
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)
                .tint(appleMusicPink)
                .disabled(!LaunchAtLoginManager.isSupportedBundle)
            }
            .padding(12)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.7)
            )
        }
    }
}
