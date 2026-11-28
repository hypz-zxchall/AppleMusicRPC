import AppKit
import SwiftUI
import AppleMusicRPCCore

public struct MainPopoverView: View {
    @Bindable public var coordinator: RichPresenceCoordinator
    public let onQuit: () -> Void

    public init(coordinator: RichPresenceCoordinator, onQuit: @escaping () -> Void) {
        self.coordinator = coordinator
        self.onQuit = onQuit
    }

    private let appleMusicPink = Color(red: 0.98, green: 0.14, blue: 0.24)
    private let appleMusicCoral = Color(red: 0.99, green: 0.36, blue: 0.45)

    private var strings: AppStrings {
        coordinator.strings
    }

    public var body: some View {
        ZStack(alignment: .top) {
            VisualEffectBackground(material: .underWindowBackground, blendingMode: .behindWindow)
                .ignoresSafeArea()

            // Subtle ambient album artwork glow inspired by Apple Music mini-player
            if let artImage = coordinator.effectiveArtworkImage {
                Image(nsImage: artImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 400, height: 220)
                    .blur(radius: 55)
                    .opacity(0.24)
                    .mask(
                        LinearGradient(
                            colors: [.black, .black.opacity(0.45), .clear],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            } else {
                RadialGradient(
                    colors: [appleMusicPink.opacity(0.14), .clear],
                    center: .topLeading,
                    startRadius: 10,
                    endRadius: 280
                )
                .frame(height: 220)
                .ignoresSafeArea()
                .allowsHitTesting(false)
            }

            VStack(spacing: 14) {
                headerBar
                richPresenceControlCard
                appleMusicNowPlayingCard
                DiscordPreviewCard(
                    track: coordinator.effectivePreviewTrack,
                    artworkImage: coordinator.effectiveArtworkImage,
                    remoteArtworkSource: coordinator.remoteArtworkSource,
                    listenURL: coordinator.effectiveListenURL,
                    isDemo: coordinator.isDemoPreviewActive && coordinator.track == nil,
                    settings: coordinator.settings,
                    now: coordinator.now,
                    onToggleTheme: { coordinator.toggleDiscordPreviewTheme() },
                    onToggleDemo: { coordinator.setDemoPreview(!coordinator.isDemoPreviewActive) }
                )
                footerBar
            }
            .padding(.horizontal, 16)
            .padding(.top, 30)
            .padding(.bottom, 14)
        }
        .frame(width: 394)
        .fixedSize(horizontal: false, vertical: true)
        .sheet(isPresented: $coordinator.isPresentingSettings) {
            SettingsView(initialSettings: coordinator.settings) { updated in
                coordinator.updateSettings(updated)
            }
        }
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [appleMusicCoral, appleMusicPink],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 32, height: 32)
                    .shadow(color: appleMusicPink.opacity(0.32), radius: 6, x: 0, y: 2)

                Image(systemName: "music.note")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(strings.appTitle)
                    .font(.system(size: 14.5, weight: .semibold))
                statusPill
            }

            Spacer()

            Button {
                coordinator.isPresentingSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 28)
                    .background(.regularMaterial, in: Circle())
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.14), lineWidth: 0.7))
            }
            .buttonStyle(.plain)
            .help(strings.settingsButton)
        }
    }

    private var statusPill: some View {
        let summary = coordinator.statusSummary
        let dotColor: Color = switch summary.tone {
        case .green: Color(red: 0.19, green: 0.82, blue: 0.35)
        case .amber: Color(red: 1.0, green: 0.62, blue: 0.04)
        case .red: appleMusicPink
        case .neutral: Color.secondary.opacity(0.6)
        }

        return HStack(spacing: 5) {
            Circle()
                .fill(dotColor)
                .frame(width: 6.5, height: 6.5)
            Text(summary.title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    // MARK: - Rich Presence Control Card

    private var richPresenceControlCard: some View {
        let summary = coordinator.statusSummary

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2.5) {
                    Text(strings.enableRichPresenceTitle)
                        .font(.system(size: 13.5, weight: .semibold))
                    Text(summary.subtitle)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 8)

                Toggle(
                    "",
                    isOn: Binding(
                        get: { coordinator.settings.isEnabled },
                        set: { coordinator.setRichPresenceEnabled($0) }
                    )
                )
                .toggleStyle(.switch)
                .tint(appleMusicPink)
                .labelsHidden()
            }

            if coordinator.isAutomationDenied {
                Button {
                    coordinator.openAutomationPrivacySettings()
                } label: {
                    Label(strings.grantAutomationAccessButton, systemImage: "lock.open")
                        .font(.system(size: 11.5, weight: .medium))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(appleMusicPink)
                .controlSize(.small)
            } else if coordinator.settings.isEnabled && !coordinator.settings.hasValidClientIDFormat {
                Button {
                    coordinator.isPresentingSettings = true
                } label: {
                    Label(strings.setClientIDButton, systemImage: "key.fill")
                        .font(.system(size: 11.5, weight: .medium))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(appleMusicPink)
                .controlSize(.small)
            } else if coordinator.settings.isEnabled,
                      case .waitingForDiscord = coordinator.discordState {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Text(strings.autoReconnectHint)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(strings.retryButton) {
                        coordinator.retryConnectionNow()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
            } else if coordinator.settings.isEnabled,
                      case .error = coordinator.discordState {
                HStack(spacing: 8) {
                    Button(strings.openSettingsShort) {
                        coordinator.isPresentingSettings = true
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)

                    Button(strings.retryButton) {
                        coordinator.retryConnectionNow()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
            }
        }
        .padding(13)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(Color.white.opacity(0.16), lineWidth: 0.75)
        )
    }

    // MARK: - Apple Music Now Playing Card

    private var appleMusicNowPlayingCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(strings.appleMusicSectionHeader)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .tracking(0.5)
                Spacer()
                if let track = coordinator.track, track.hasTrackMetadata {
                    Text(track.state == .playing ? strings.playbackPlaying : strings.playbackPaused)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(track.state == .playing ? appleMusicPink : .secondary)
                }
            }

            if let track = coordinator.track, track.hasTrackMetadata {
                VStack(spacing: 9) {
                    HStack(spacing: 11) {
                        Group {
                            if let artImage = coordinator.effectiveArtworkImage {
                                Image(nsImage: artImage)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                            } else {
                                ZStack {
                                    LinearGradient(
                                        colors: [appleMusicCoral, appleMusicPink],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                    Image(systemName: "music.note")
                                        .font(.system(size: 20, weight: .semibold))
                                        .foregroundStyle(.white)
                                }
                            }
                        }
                        .frame(width: 50, height: 50)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.6)
                        )
                        .shadow(color: .black.opacity(0.16), radius: 5, x: 0, y: 2)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(track.title)
                                .font(.system(size: 13.5, weight: .semibold))
                                .lineLimit(1)

                            let subline = [track.artist, track.album]
                                .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                                .joined(separator: " — ")

                            Text(subline.isEmpty ? strings.unknownArtist : subline)
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }

                        Spacer(minLength: 4)

                        EqualizerBarsView(isPlaying: track.state == .playing, color: appleMusicPink)
                    }

                    if track.duration > 0 {
                        let current = track.estimatedPosition(at: coordinator.now)
                        let fraction = track.progressFraction(at: coordinator.now)

                        HStack(spacing: 7) {
                            Text(TrackInfo.formatTime(current))
                                .font(.system(size: 10, weight: .medium).monospacedDigit())
                                .foregroundStyle(.secondary)

                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(Color.primary.opacity(0.12))
                                        .frame(height: 3.5)
                                    Capsule()
                                        .fill(appleMusicPink)
                                        .frame(width: max(3.5, geo.size.width * fraction), height: 3.5)
                                }
                                .frame(maxHeight: .infinity, alignment: .center)
                            }
                            .frame(height: 8)

                            Text(TrackInfo.formatTime(track.duration))
                                .font(.system(size: 10, weight: .medium).monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(12)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.16), lineWidth: 0.75)
                )
            } else {
                HStack(spacing: 11) {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.primary.opacity(0.06))
                        .frame(width: 46, height: 46)
                        .overlay {
                            Image(systemName: "music.note.list")
                                .font(.system(size: 18))
                                .foregroundStyle(.secondary)
                        }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(coordinator.isMusicRunning ? strings.nothingPlayingTitle : strings.musicNotRunningTitle)
                            .font(.system(size: 13, weight: .medium))
                        Text(strings.openMusicSubtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    if !coordinator.isMusicRunning {
                        Button(strings.openButton) {
                            coordinator.openAppleMusic()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
                .padding(12)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.16), lineWidth: 0.75)
                )
            }
        }
    }

    // MARK: - Footer

    private var footerBar: some View {
        HStack {
            Button {
                coordinator.isPresentingSettings = true
            } label: {
                Label(strings.settingsButton, systemImage: "slider.horizontal.3")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(.regularMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.6))
            }
            .buttonStyle(.plain)

            Spacer()

            Button(action: onQuit) {
                Label(strings.quitButton, systemImage: "power")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(appleMusicPink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(appleMusicPink.opacity(0.12), in: Capsule())
                    .overlay(Capsule().strokeBorder(appleMusicPink.opacity(0.24), lineWidth: 0.6))
            }
            .buttonStyle(.plain)
            .keyboardShortcut("q", modifiers: [.command])
        }
        .padding(.top, 2)
    }
}
