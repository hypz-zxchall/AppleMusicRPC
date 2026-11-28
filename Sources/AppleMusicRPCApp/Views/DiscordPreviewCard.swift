import AppKit
import SwiftUI
import AppleMusicRPCCore

public struct DiscordPreviewCard: View {
    public let track: TrackInfo?
    public let artworkImage: NSImage?
    public let remoteArtworkSource: ArtworkSource
    public let listenURL: URL?
    public let isDemo: Bool
    public let settings: RPCPreferences
    public let now: Date
    public let onToggleTheme: () -> Void
    public let onToggleDemo: () -> Void

    public init(
        track: TrackInfo?,
        artworkImage: NSImage?,
        remoteArtworkSource: ArtworkSource,
        listenURL: URL?,
        isDemo: Bool,
        settings: RPCPreferences,
        now: Date,
        onToggleTheme: @escaping () -> Void,
        onToggleDemo: @escaping () -> Void
    ) {
        self.track = track
        self.artworkImage = artworkImage
        self.remoteArtworkSource = remoteArtworkSource
        self.listenURL = listenURL
        self.isDemo = isDemo
        self.settings = settings
        self.now = now
        self.onToggleTheme = onToggleTheme
        self.onToggleDemo = onToggleDemo
    }

    private var strings: AppStrings {
        settings.strings
    }

    private var isDark: Bool {
        settings.discordPreviewTheme == .dark
    }

    private var cardBackground: Color {
        isDark ? Color(red: 0.067, green: 0.071, blue: 0.078) : Color.white
    }

    private var cardBorder: Color {
        isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.08)
    }

    private var titleColor: Color {
        isDark ? Color(red: 0.949, green: 0.953, blue: 0.961) : Color(red: 0.024, green: 0.024, blue: 0.027)
    }

    private var secondaryColor: Color {
        isDark ? Color(red: 0.859, green: 0.871, blue: 0.882) : Color(red: 0.306, green: 0.314, blue: 0.345)
    }

    private var mutedColor: Color {
        isDark ? Color(red: 0.580, green: 0.608, blue: 0.643) : Color(red: 0.361, green: 0.373, blue: 0.400)
    }

    private var progressTrackColor: Color {
        isDark ? Color(red: 0.306, green: 0.314, blue: 0.345) : Color(red: 0.831, green: 0.843, blue: 0.863)
    }

    private var progressFillColor: Color {
        isDark ? Color.white : Color(red: 0.118, green: 0.122, blue: 0.133)
    }

    private var discordButtonBg: Color {
        isDark ? Color(red: 0.192, green: 0.200, blue: 0.220) : Color(red: 0.890, green: 0.898, blue: 0.910)
    }

    private var discordGreen: Color {
        Color(red: 0.137, green: 0.647, blue: 0.353)
    }

    private var isHiddenBecausePaused: Bool {
        guard let track else { return false }
        return !isDemo && track.state == .paused && settings.hideOnPause
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(strings.discordPreviewHeader)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .tracking(0.5)

                if isDemo {
                    Text(strings.demoBadge)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Color(red: 0.98, green: 0.14, blue: 0.24))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color(red: 0.98, green: 0.14, blue: 0.24).opacity(0.14), in: Capsule())
                } else if track != nil {
                    artworkSourceBadge
                }

                Spacer()

                if isDemo {
                    Button(action: onToggleDemo) {
                        Text(strings.hideDemoButton)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }

                Button(action: onToggleTheme) {
                    Image(systemName: isDark ? "moon.fill" : "sun.max.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 22, height: 22)
                        .background(.quaternary.opacity(0.6), in: Circle())
                }
                .buttonStyle(.plain)
                .help(isDark ? strings.togglePreviewThemeHelpDark : strings.togglePreviewThemeHelpLight)
            }

            if let track {
                VStack(alignment: .leading, spacing: 10) {
                    // Activity header
                    HStack(spacing: 6) {
                        Image(systemName: "headphones")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(isHiddenBecausePaused ? mutedColor : discordGreen)

                        Text(LocalizedStringKey(strings.discordListeningHeaderMarkdown))
                            .font(.system(size: 11.5))
                            .foregroundStyle(secondaryColor)

                        Spacer()

                        if isHiddenBecausePaused {
                            Text(strings.hiddenOnPauseBadge)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(.orange)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.orange.opacity(0.16), in: Capsule())
                        } else if !settings.isEnabled && !isDemo {
                            Text(strings.offBadge)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(mutedColor)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(progressTrackColor.opacity(0.45), in: Capsule())
                        }
                    }

                    HStack(alignment: .center, spacing: 12) {
                        artworkView(for: track)

                        VStack(alignment: .leading, spacing: 2.5) {
                            Text(track.title)
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(titleColor)
                                .lineLimit(1)

                            let artistLine = track.state == .paused
                                ? "\(displayArtist(for: track)) • \(strings.discordPausedTag)"
                                : displayArtist(for: track)

                            Text(artistLine)
                                .font(.system(size: 12))
                                .foregroundStyle(secondaryColor)
                                .lineLimit(1)

                            if !track.album.isEmpty {
                                Text(track.album)
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(mutedColor)
                                    .lineLimit(1)
                            }

                            if track.state == .playing && track.duration > 0 {
                                progressBar(for: track)
                                    .padding(.top, 5)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .opacity(isHiddenBecausePaused ? 0.55 : 1.0)

                    if settings.showListenButton, let listenURL {
                        Button {
                            NSWorkspace.shared.open(listenURL)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.up.right.square")
                                    .font(.system(size: 11, weight: .semibold))
                                Text(strings.discordListenButtonLabel)
                                    .font(.system(size: 12, weight: .semibold))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(titleColor)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6.5)
                            .background(discordButtonBg, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .opacity(isHiddenBecausePaused ? 0.55 : 1.0)
                        .help(strings.openAppleMusicButtonHelp)
                    }

                    if settings.statusDisplayType != .appName {
                        HStack(spacing: 5) {
                            Text(strings.memberListPrefix)
                                .foregroundStyle(mutedColor)
                            Text("\(strings.discordCompactListeningPrefix) \(compactStatusPreview(for: track))")
                                .foregroundStyle(secondaryColor)
                                .fontWeight(.medium)
                                .lineLimit(1)
                        }
                        .font(.system(size: 10.5))
                        .padding(.top, 1)
                    }
                }
                .padding(13)
                .background(cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(cardBorder, lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(isDark ? 0.28 : 0.08), radius: 10, x: 0, y: 4)
            } else {
                emptyPreviewCard
            }
        }
    }

    @ViewBuilder
    private var artworkSourceBadge: some View {
        switch remoteArtworkSource {
        case .itunes:
            Label(strings.artworkITunesBadge, systemImage: "checkmark.circle.fill")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.green)
                .labelStyle(.titleAndIcon)
        case .deezer:
            Label(strings.artworkFoundBadge, systemImage: "checkmark.circle.fill")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.green)
                .labelStyle(.titleAndIcon)
        case .none:
            Label(strings.artworkNoURLBadge, systemImage: "photo")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
                .labelStyle(.titleAndIcon)
        }
    }

    @ViewBuilder
    private func artworkView(for track: TrackInfo) -> some View {
        ZStack(alignment: .bottomTrailing) {
            Group {
                if let artworkImage {
                    Image(nsImage: artworkImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    ZStack {
                        LinearGradient(
                            colors: isDemo
                                ? [Color(red: 0.25, green: 0.14, blue: 0.58), Color(red: 0.94, green: 0.20, blue: 0.36)]
                                : [Color(red: 0.98, green: 0.14, blue: 0.24), Color(red: 0.80, green: 0.12, blue: 0.35)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        Image(systemName: "music.note")
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.92))
                    }
                }
            }
            .frame(width: 66, height: 66)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            if !settings.smallImageKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isDemo {
                ZStack {
                    Circle()
                        .fill(cardBackground)
                        .frame(width: 24, height: 24)
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color(red: 0.98, green: 0.16, blue: 0.28), Color(red: 0.92, green: 0.08, blue: 0.24)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 19, height: 19)
                    Image(systemName: "music.note")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(.white)
                }
                .offset(x: 4, y: 4)
            }
        }
        .frame(width: 66, height: 66)
    }

    private func progressBar(for track: TrackInfo) -> some View {
        let currentPos = track.estimatedPosition(at: now)
        let fraction = track.progressFraction(at: now)

        return HStack(spacing: 6) {
            Text(TrackInfo.formatTime(currentPos))
                .font(.system(size: 10, weight: .medium).monospacedDigit())
                .foregroundStyle(mutedColor)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(progressTrackColor)
                        .frame(height: 4)
                    Capsule()
                        .fill(progressFillColor)
                        .frame(width: max(4, geo.size.width * fraction), height: 4)
                }
                .frame(maxHeight: .infinity, alignment: .center)
            }
            .frame(height: 10)

            Text(TrackInfo.formatTime(track.duration))
                .font(.system(size: 10, weight: .medium).monospacedDigit())
                .foregroundStyle(mutedColor)
        }
    }

    private var emptyPreviewCard: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(progressTrackColor.opacity(0.45))
                    .frame(width: 56, height: 56)
                    .overlay {
                        Image(systemName: "music.quarternote.3")
                            .font(.system(size: 20))
                            .foregroundStyle(mutedColor)
                    }

                VStack(alignment: .leading, spacing: 4) {
                    Text(strings.waitingForTrackTitle)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(titleColor)
                    Text(strings.waitingForTrackSubtitle)
                        .font(.system(size: 11.5))
                        .foregroundStyle(mutedColor)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }

            HStack {
                Spacer()
                Button(action: onToggleDemo) {
                    Label(strings.showDemoButton, systemImage: "eye")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(isDark ? Color.white : Color.primary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(progressTrackColor.opacity(0.5), in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(13)
        .background(cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(cardBorder, lineWidth: 1)
        )
    }

    private func displayArtist(for track: TrackInfo) -> String {
        if !track.artist.isEmpty { return track.artist }
        if !track.albumArtist.isEmpty { return track.albumArtist }
        return strings.unknownArtist
    }

    private func compactStatusPreview(for track: TrackInfo) -> String {
        switch settings.statusDisplayType {
        case .appName: return "Apple Music"
        case .artist: return displayArtist(for: track)
        case .track: return track.title
        }
    }
}
