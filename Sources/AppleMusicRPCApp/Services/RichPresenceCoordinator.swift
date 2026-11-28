import AppKit
import Foundation
import Observation
import AppleMusicRPCCore

public enum StatusTone: Sendable, Equatable {
    case green
    case amber
    case red
    case neutral
}

public struct StatusSummary: Sendable, Equatable {
    public let title: String
    public let subtitle: String
    public let tone: StatusTone
}

@MainActor
@Observable
public final class RichPresenceCoordinator: DiscordIPCClientDelegate {
    public private(set) var settings: RPCPreferences
    public private(set) var track: TrackInfo?
    public private(set) var localArtworkImage: NSImage?
    public private(set) var remoteArtworkURL: URL?
    public private(set) var remoteAppleMusicURL: URL?
    public private(set) var remoteArtworkSource: ArtworkSource = .none
    public private(set) var remoteArtworkImage: NSImage?
    public private(set) var discordState: DiscordConnectionState = .disconnected
    public private(set) var isMusicRunning: Bool = false
    public private(set) var isAutomationDenied: Bool = false
    public private(set) var musicScriptError: String?
    public private(set) var isDemoPreviewActive: Bool = false
    public private(set) var isLookingUpArtwork: Bool = false
    public private(set) var now: Date = Date()

    public var isPresentingSettings: Bool = false
    public var onLanguageChanged: (() -> Void)?

    public var strings: AppStrings {
        settings.strings
    }

    private let musicMonitor = AppleMusicMonitor()
    private let artworkService = ArtworkLookupService()
    private let discordClient = DiscordIPCClient()

    private var uiTimer: Timer?
    private var reconnectTask: Task<Void, Never>?
    private var artworkLookupTask: Task<Void, Never>?
    private var artworkGraceTask: Task<Void, Never>?
    private var lastArtworkTrackKey: String?
    private var lastLookupTrackKey: String?
    private var lastSentSnapshot: SentActivitySnapshot?
    private var reconnectAttempts: Int = 0
    private var demoStartedAt: Date = Date()

    public init() {
        var loaded = RPCPreferencesStorage.load()
        if LaunchAtLoginManager.isSupportedBundle {
            loaded.launchAtLogin = LaunchAtLoginManager.currentStatusEnabled()
        }
        self.settings = loaded
        self.discordClient.delegate = self

        musicMonitor.onUpdate = { [weak self] snapshot in
            self?.handleMusicSnapshot(snapshot)
        }
    }

    public func start() {
        musicMonitor.start()
        startUITimer()

        if settings.isEnabled && settings.hasValidClientIDFormat {
            connectToDiscord()
        }
    }

    public func prepareForTermination() {
        uiTimer?.invalidate()
        uiTimer = nil
        reconnectTask?.cancel()
        artworkLookupTask?.cancel()
        artworkGraceTask?.cancel()
        musicMonitor.stop()
        discordClient.clearAndCloseSynchronously(timeoutSeconds: 0.6)
    }

    public func setRichPresenceEnabled(_ enabled: Bool) {
        guard settings.isEnabled != enabled else { return }
        settings.isEnabled = enabled
        RPCPreferencesStorage.save(settings)

        if enabled {
            if settings.hasValidClientIDFormat {
                reconnectAttempts = 0
                connectToDiscord()
            } else {
                isPresentingSettings = true
            }
        } else {
            reconnectTask?.cancel()
            reconnectTask = nil
            lastSentSnapshot = nil
            discordClient.disconnect(clearPresenceFirst: true)
        }
    }

    public func updateSettings(_ updated: RPCPreferences) {
        let previous = settings
        var normalized = updated
        normalized.clientID = updated.normalizedClientID
        normalized.smallImageKey = updated.smallImageKey.trimmingCharacters(in: .whitespacesAndNewlines)

        if previous.launchAtLogin != normalized.launchAtLogin {
            _ = LaunchAtLoginManager.setEnabled(normalized.launchAtLogin)
            if LaunchAtLoginManager.isSupportedBundle {
                normalized.launchAtLogin = LaunchAtLoginManager.currentStatusEnabled()
            }
        }

        settings = normalized
        RPCPreferencesStorage.save(normalized)

        if previous.language != normalized.language {
            onLanguageChanged?()
        }

        if normalized.isEnabled {
            if previous.normalizedClientID != normalized.normalizedClientID || !discordState.isConnected {
                reconnectAttempts = 0
                if normalized.hasValidClientIDFormat {
                    connectToDiscord()
                } else {
                    discordClient.disconnect(clearPresenceFirst: true)
                }
            } else {
                syncDiscordPresence(force: true)
            }
        } else if previous.isEnabled {
            reconnectTask?.cancel()
            lastSentSnapshot = nil
            discordClient.disconnect(clearPresenceFirst: true)
        }
    }

    public func toggleDiscordPreviewTheme() {
        var copy = settings
        copy.discordPreviewTheme = (settings.discordPreviewTheme == .dark) ? .light : .dark
        settings = copy
        RPCPreferencesStorage.save(copy)
    }

    public func setDemoPreview(_ active: Bool) {
        isDemoPreviewActive = active
        if active {
            demoStartedAt = Date()
        }
    }

    public func openAppleMusic() {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Music") {
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        }
    }

    public func openAutomationPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") {
            NSWorkspace.shared.open(url)
        }
    }

    public func retryConnectionNow() {
        guard settings.isEnabled, settings.hasValidClientIDFormat else { return }
        reconnectAttempts = 0
        connectToDiscord()
    }

    // MARK: - Computed Display Helpers

    public var effectivePreviewTrack: TrackInfo? {
        if let track, track.hasTrackMetadata {
            return track
        }
        if isDemoPreviewActive {
            let elapsed = now.timeIntervalSince(demoStartedAt)
            var sample = TrackInfo.demoSample(now: demoStartedAt)
            let cycleDuration = max(sample.duration, 1)
            sample.position = (84 + elapsed).truncatingRemainder(dividingBy: cycleDuration)
            sample.sampledAt = now
            return sample
        }
        return nil
    }

    public var effectiveArtworkImage: NSImage? {
        if track?.hasTrackMetadata == true {
            return localArtworkImage ?? remoteArtworkImage
        }
        return nil
    }

    public var effectiveListenURL: URL? {
        guard settings.showListenButton, let previewTrack = effectivePreviewTrack else { return nil }
        if track?.hasTrackMetadata == true {
            return remoteAppleMusicURL ?? ArtworkQueryHelper.appleMusicSearchURL(for: previewTrack)
        }
        return ArtworkQueryHelper.appleMusicSearchURL(for: previewTrack)
    }

    public var statusSummary: StatusSummary {
        let s = strings
        if !settings.isEnabled {
            return StatusSummary(
                title: s.statusDisabledTitle,
                subtitle: s.statusDisabledSubtitle,
                tone: .neutral
            )
        }
        if !settings.hasValidClientIDFormat {
            return StatusSummary(
                title: s.statusNeedsClientIDTitle,
                subtitle: s.statusNeedsClientIDSubtitle,
                tone: .red
            )
        }
        if isAutomationDenied {
            return StatusSummary(
                title: s.statusAutomationDeniedTitle,
                subtitle: s.statusAutomationDeniedSubtitle,
                tone: .red
            )
        }
        if let musicScriptError, track == nil {
            return StatusSummary(
                title: s.statusMusicReadErrorTitle,
                subtitle: musicScriptError,
                tone: .red
            )
        }

        switch discordState {
        case .disconnected, .connecting:
            return StatusSummary(
                title: s.statusConnectingTitle,
                subtitle: s.statusConnectingSubtitle,
                tone: .amber
            )
        case .waitingForDiscord:
            return StatusSummary(
                title: s.statusWaitingDiscordTitle,
                subtitle: s.statusWaitingDiscordSubtitle,
                tone: .amber
            )
        case .error(let msg):
            return StatusSummary(
                title: s.statusDiscordErrorTitle,
                subtitle: msg,
                tone: .red
            )
        case .connected(let username):
            guard let track, track.hasTrackMetadata else {
                return StatusSummary(
                    title: s.statusConnectedIdleTitle(username: username),
                    subtitle: s.statusConnectedIdleSubtitle(isMusicRunning: isMusicRunning),
                    tone: .amber
                )
            }
            if track.state == .paused && settings.hideOnPause {
                return StatusSummary(
                    title: s.statusPausedHiddenTitle,
                    subtitle: s.statusPausedHiddenSubtitle,
                    tone: .amber
                )
            }
            return StatusSummary(
                title: s.statusActiveTitle(username: username),
                subtitle: s.statusActiveSubtitle(isPaused: track.state == .paused),
                tone: .green
            )
        }
    }

    // MARK: - DiscordIPCClientDelegate

    nonisolated public func discordClient(_ client: DiscordIPCClient, didChangeState state: DiscordConnectionState) {
        Task { @MainActor [weak self] in
            self?.handleDiscordStateChange(state)
        }
    }

    private func handleDiscordStateChange(_ state: DiscordConnectionState) {
        discordState = state

        switch state {
        case .connected:
            reconnectTask?.cancel()
            reconnectTask = nil
            reconnectAttempts = 0
            lastSentSnapshot = nil
            syncDiscordPresence(force: true)

        case .waitingForDiscord:
            lastSentSnapshot = nil
            if settings.isEnabled && settings.hasValidClientIDFormat {
                scheduleReconnect()
            }

        case .error(let message):
            lastSentSnapshot = nil
            let isClientIDError = message.localizedCaseInsensitiveContains("Application ID")
                || message.localizedCaseInsensitiveContains("client")
            if !isClientIDError && settings.isEnabled && settings.hasValidClientIDFormat {
                scheduleReconnect()
            }

        case .disconnected, .connecting:
            lastSentSnapshot = nil
        }
    }

    // MARK: - Private Sync & Timers

    private func startUITimer() {
        uiTimer?.invalidate()
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.now = Date()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        uiTimer = timer
    }

    private func connectToDiscord() {
        reconnectTask?.cancel()
        reconnectTask = nil
        discordClient.connect(clientID: settings.normalizedClientID)
    }

    private func scheduleReconnect() {
        reconnectTask?.cancel()
        reconnectAttempts += 1
        let delay = min(10.0, Double(min(reconnectAttempts, 5)) * 2.0)

        reconnectTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled, let self else { return }
            guard self.settings.isEnabled, self.settings.hasValidClientIDFormat else { return }
            guard !self.discordState.isConnected else { return }
            self.discordClient.connect(clientID: self.settings.normalizedClientID)
        }
    }

    private func handleMusicSnapshot(_ snapshot: MusicMonitorSnapshot) {
        isMusicRunning = snapshot.isMusicRunning
        isAutomationDenied = snapshot.permissionDenied
        musicScriptError = snapshot.scriptError
        track = snapshot.track

        if let newTrack = snapshot.track, newTrack.hasTrackMetadata {
            isDemoPreviewActive = false

            if snapshot.artworkTrackKey != lastArtworkTrackKey {
                lastArtworkTrackKey = snapshot.artworkTrackKey
                localArtworkImage = snapshot.artworkData.flatMap { NSImage(data: $0) }
            } else if localArtworkImage == nil, let data = snapshot.artworkData {
                localArtworkImage = NSImage(data: data)
            }

            if newTrack.trackIdentityKey != lastLookupTrackKey {
                lastLookupTrackKey = newTrack.trackIdentityKey
                startArtworkLookup(for: newTrack)
                return
            }
        } else {
            if lastLookupTrackKey != nil {
                lastArtworkTrackKey = nil
                lastLookupTrackKey = nil
                localArtworkImage = nil
                remoteArtworkURL = nil
                remoteAppleMusicURL = nil
                remoteArtworkSource = .none
                remoteArtworkImage = nil
                artworkLookupTask?.cancel()
                artworkGraceTask?.cancel()
                isLookingUpArtwork = false
            }
        }

        syncDiscordPresence(force: false)
    }

    private func startArtworkLookup(for newTrack: TrackInfo) {
        artworkLookupTask?.cancel()
        artworkGraceTask?.cancel()

        remoteArtworkURL = nil
        remoteAppleMusicURL = ArtworkQueryHelper.appleMusicSearchURL(for: newTrack)
        remoteArtworkSource = .none
        remoteArtworkImage = nil
        isLookingUpArtwork = true

        let expectedIdentity = newTrack.trackIdentityKey

        // Allow up to 400ms for artwork lookup so Discord receives cover art on the very first update
        artworkGraceTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled, let self else { return }
            if self.isLookingUpArtwork && self.track?.trackIdentityKey == expectedIdentity {
                self.isLookingUpArtwork = false
                self.syncDiscordPresence(force: false)
            }
        }

        artworkLookupTask = Task { [weak self] in
            guard let self else { return }
            let result = await self.artworkService.lookupArtwork(for: newTrack)
            guard !Task.isCancelled else { return }

            var downloadedImage: NSImage?
            if let remoteURL = result.remoteURL, self.localArtworkImage == nil {
                if let (data, _) = try? await URLSession.shared.data(from: remoteURL) {
                    downloadedImage = NSImage(data: data)
                }
            }
            guard !Task.isCancelled else { return }

            guard self.track?.trackIdentityKey == expectedIdentity else { return }
            self.artworkGraceTask?.cancel()
            self.isLookingUpArtwork = false
            self.remoteArtworkURL = result.remoteURL
            self.remoteAppleMusicURL = result.appleMusicURL ?? ArtworkQueryHelper.appleMusicSearchURL(for: newTrack)
            self.remoteArtworkSource = result.source
            if let downloadedImage {
                self.remoteArtworkImage = downloadedImage
            }
            self.syncDiscordPresence(force: false)
        }
    }

    private func syncDiscordPresence(force: Bool) {
        guard settings.isEnabled, discordState.isConnected else { return }

        guard let track, track.hasTrackMetadata, track.state != .stopped, track.state != .notRunning else {
            if lastSentSnapshot != nil || force {
                lastSentSnapshot = nil
                discordClient.clearActivity()
            }
            return
        }

        if track.state == .paused && settings.hideOnPause {
            if lastSentSnapshot != nil || force {
                lastSentSnapshot = nil
                discordClient.clearActivity()
            }
            return
        }

        if isLookingUpArtwork && !force {
            return
        }

        let artworkString = remoteArtworkURL?.absoluteString
        let listenString = effectiveListenURL?.absoluteString
        let currentDate = Date()

        guard force || DiscordPayloadBuilder.shouldSendUpdate(
            previous: lastSentSnapshot,
            track: track,
            artworkURL: artworkString,
            listenURL: listenString,
            settings: settings,
            now: currentDate
        ) else {
            return
        }

        discordClient.sendActivity(
            track: track,
            artworkURL: artworkString,
            listenURL: listenString,
            settings: settings,
            now: currentDate
        ) { [weak self] result in
            if case .success(let snapshot) = result {
                Task { @MainActor [weak self] in
                    self?.lastSentSnapshot = snapshot
                }
            }
        }
    }
}
