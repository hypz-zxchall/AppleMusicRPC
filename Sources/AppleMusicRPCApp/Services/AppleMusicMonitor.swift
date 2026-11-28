import AppKit
import Foundation
import AppleMusicRPCCore

public struct MusicMonitorSnapshot: Sendable {
    public let track: TrackInfo?
    public let artworkData: Data?
    public let artworkTrackKey: String?
    public let permissionDenied: Bool
    public let isMusicRunning: Bool
    public let scriptError: String?
}

public final class AppleMusicMonitor: @unchecked Sendable {
    public var onUpdate: (@MainActor @Sendable (MusicMonitorSnapshot) -> Void)?

    private let scriptQueue = DispatchQueue(label: "com.applemusicrpc.applescript", qos: .utility)
    private var pollTimer: DispatchSourceTimer?
    private var distributedObserver: NSObjectProtocol?
    private var launchObserver: NSObjectProtocol?
    private var terminationObserver: NSObjectProtocol?
    private var lastArtworkTrackKey: String?
    private var cachedArtworkData: Data?
    private var lastNotificationTrack: TrackInfo?
    private var isStarted = false

    private var compiledTrackScript: NSAppleScript?
    private var compiledArtworkScript: NSAppleScript?

    private let trackInfoScriptSource = """
    tell application "Music"
        if player state is playing then
            set playerStateStr to "playing"
        else if player state is paused then
            set playerStateStr to "paused"
        else if player state is fast forwarding then
            set playerStateStr to "playing"
        else if player state is rewinding then
            set playerStateStr to "playing"
        else
            set playerStateStr to "stopped"
        end if

        if playerStateStr is "stopped" then
            return {playerStateStr, "", "", "", "", 0.0, 0.0, ""}
        end if

        set posSeconds to 0.0
        try
            set posSeconds to player position as real
        end try

        try
            set currentTrack to current track
            set trackTitle to ""
            try
                set trackTitle to name of currentTrack as text
            end try
            set trackArtist to ""
            try
                set trackArtist to artist of currentTrack as text
            end try
            set trackAlbum to ""
            try
                set trackAlbum to album of currentTrack as text
            end try
            set trackAlbumArtist to ""
            try
                set trackAlbumArtist to album artist of currentTrack as text
            end try
            set trackDuration to 0.0
            try
                set trackDuration to duration of currentTrack as real
            end try
            set trackPersistentID to ""
            try
                set trackPersistentID to persistent ID of currentTrack as text
            end try
            return {playerStateStr, trackTitle, trackArtist, trackAlbum, trackAlbumArtist, trackDuration, posSeconds, trackPersistentID}
        on error
            return {playerStateStr, "", "", "", "", 0.0, posSeconds, ""}
        end try
    end tell
    """

    private let artworkScriptSource = """
    tell application "Music"
        try
            if (count of artworks of current track) > 0 then
                return raw data of artwork 1 of current track
            end if
        on error
            return missing value
        end try
    end tell
    return missing value
    """

    public init() {}

    deinit {
        stop()
    }

    public func start() {
        scriptQueue.async { [weak self] in
            guard let self, !self.isStarted else { return }
            self.isStarted = true
            self.registerNotifications()
            self.startPollTimer()
            self.pollNowOnQueue(forceArtworkReload: true)
        }
    }

    public func stop() {
        let distObs = distributedObserver
        let launchObs = launchObserver
        let termObs = terminationObserver
        distributedObserver = nil
        launchObserver = nil
        terminationObserver = nil

        if let distObs {
            DistributedNotificationCenter.default().removeObserver(distObs)
        }
        if let launchObs {
            NSWorkspace.shared.notificationCenter.removeObserver(launchObs)
        }
        if let termObs {
            NSWorkspace.shared.notificationCenter.removeObserver(termObs)
        }

        scriptQueue.async { [weak self] in
            guard let self else { return }
            self.isStarted = false
            self.pollTimer?.cancel()
            self.pollTimer = nil
        }
    }

    public func refreshNow() {
        scriptQueue.async { [weak self] in
            self?.pollNowOnQueue(forceArtworkReload: false)
        }
    }

    private func registerNotifications() {
        let distCenter = DistributedNotificationCenter.default()
        distributedObserver = distCenter.addObserver(
            forName: NSNotification.Name("com.apple.Music.playerInfo"),
            object: nil,
            queue: nil
        ) { [weak self] note in
            guard let monitor = self else { return }
            let parsedNoteTrack = Self.parsePlayerInfoNotification(note.userInfo)
            monitor.scriptQueue.async {
                monitor.lastNotificationTrack = parsedNoteTrack
                monitor.pollNowOnQueue(forceArtworkReload: false)
            }
        }

        let wsCenter = NSWorkspace.shared.notificationCenter
        launchObserver = wsCenter.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification,
            object: nil,
            queue: nil
        ) { [weak self] note in
            guard let monitor = self,
                  let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  app.bundleIdentifier == "com.apple.Music" else { return }
            monitor.scriptQueue.asyncAfter(deadline: .now() + 0.6) {
                monitor.pollNowOnQueue(forceArtworkReload: true)
            }
        }

        terminationObserver = wsCenter.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification,
            object: nil,
            queue: nil
        ) { [weak self] note in
            guard let monitor = self,
                  let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  app.bundleIdentifier == "com.apple.Music" else { return }
            monitor.scriptQueue.async {
                monitor.lastArtworkTrackKey = nil
                monitor.cachedArtworkData = nil
                monitor.lastNotificationTrack = nil
                monitor.emit(MusicMonitorSnapshot(
                    track: nil,
                    artworkData: nil,
                    artworkTrackKey: nil,
                    permissionDenied: false,
                    isMusicRunning: false,
                    scriptError: nil
                ))
            }
        }
    }

    private func startPollTimer() {
        let timer = DispatchSource.makeTimerSource(queue: scriptQueue)
        timer.schedule(deadline: .now() + 2.0, repeating: 2.0, leeway: .milliseconds(250))
        timer.setEventHandler { [weak self] in
            self?.pollNowOnQueue(forceArtworkReload: false)
        }
        pollTimer = timer
        timer.resume()
    }

    private func pollNowOnQueue(forceArtworkReload: Bool) {
        let isRunning = !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Music").isEmpty
        guard isRunning else {
            lastArtworkTrackKey = nil
            cachedArtworkData = nil
            lastNotificationTrack = nil
            emit(MusicMonitorSnapshot(
                track: nil,
                artworkData: nil,
                artworkTrackKey: nil,
                permissionDenied: false,
                isMusicRunning: false,
                scriptError: nil
            ))
            return
        }

        let script: NSAppleScript
        if let compiledTrackScript {
            script = compiledTrackScript
        } else if let created = NSAppleScript(source: trackInfoScriptSource) {
            compiledTrackScript = created
            script = created
        } else {
            return
        }

        var errorDict: NSDictionary?
        let descriptor = script.executeAndReturnError(&errorDict)

        if let errorDict {
            let errorCode = errorDict[NSAppleScript.errorNumber] as? Int ?? 0
            let errorMessage = errorDict[NSAppleScript.errorMessage] as? String
            // -1743 = errAEEventNotPermitted, -1744 = errAEEventWouldRequireUserConsent
            let denied = (errorCode == -1743 || errorCode == -1744)
            emit(MusicMonitorSnapshot(
                track: lastNotificationTrack,
                artworkData: nil,
                artworkTrackKey: lastNotificationTrack?.trackIdentityKey,
                permissionDenied: denied,
                isMusicRunning: true,
                scriptError: denied ? nil : errorMessage
            ))
            return
        }

        guard descriptor.numberOfItems >= 8 else {
            emit(MusicMonitorSnapshot(
                track: lastNotificationTrack,
                artworkData: nil,
                artworkTrackKey: lastNotificationTrack?.trackIdentityKey,
                permissionDenied: false,
                isMusicRunning: true,
                scriptError: nil
            ))
            return
        }

        let stateStr = descriptor.atIndex(1)?.stringValue ?? "stopped"
        let state = PlaybackState(rawValue: stateStr) ?? .stopped
        let title = descriptor.atIndex(2)?.stringValue ?? ""
        let artist = descriptor.atIndex(3)?.stringValue ?? ""
        let album = descriptor.atIndex(4)?.stringValue ?? ""
        let albumArtist = descriptor.atIndex(5)?.stringValue ?? ""
        let duration = descriptor.atIndex(6)?.doubleValue ?? 0
        let position = descriptor.atIndex(7)?.doubleValue ?? 0
        let persistentID = descriptor.atIndex(8)?.stringValue ?? ""

        if state == .stopped {
            lastArtworkTrackKey = nil
            cachedArtworkData = nil
            lastNotificationTrack = nil
            emit(MusicMonitorSnapshot(
                track: nil,
                artworkData: nil,
                artworkTrackKey: nil,
                permissionDenied: false,
                isMusicRunning: true,
                scriptError: nil
            ))
            return
        }

        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedTitle.isEmpty {
            // Fallback to playerInfo notification metadata if AppleScript returned blank track (e.g. radio transition)
            if let fallback = lastNotificationTrack, fallback.hasTrackMetadata {
                var adjusted = fallback
                adjusted.state = state
                if position > 0 {
                    adjusted.position = position
                    adjusted.sampledAt = Date()
                }
                emit(MusicMonitorSnapshot(
                    track: adjusted,
                    artworkData: cachedArtworkData,
                    artworkTrackKey: adjusted.trackIdentityKey,
                    permissionDenied: false,
                    isMusicRunning: true,
                    scriptError: nil
                ))
                return
            }

            lastArtworkTrackKey = nil
            cachedArtworkData = nil
            emit(MusicMonitorSnapshot(
                track: nil,
                artworkData: nil,
                artworkTrackKey: nil,
                permissionDenied: false,
                isMusicRunning: true,
                scriptError: nil
            ))
            return
        }

        let track = TrackInfo(
            persistentID: persistentID,
            title: title,
            artist: artist,
            album: album,
            albumArtist: albumArtist,
            duration: duration,
            position: position,
            state: state,
            sampledAt: Date()
        )

        let trackKey = track.trackIdentityKey
        if forceArtworkReload || lastArtworkTrackKey != trackKey {
            lastArtworkTrackKey = trackKey
            cachedArtworkData = fetchEmbeddedArtwork()
        }

        emit(MusicMonitorSnapshot(
            track: track,
            artworkData: cachedArtworkData,
            artworkTrackKey: trackKey,
            permissionDenied: false,
            isMusicRunning: true,
            scriptError: nil
        ))
    }

    private func fetchEmbeddedArtwork() -> Data? {
        let script: NSAppleScript
        if let compiledArtworkScript {
            script = compiledArtworkScript
        } else if let created = NSAppleScript(source: artworkScriptSource) {
            compiledArtworkScript = created
            script = created
        } else {
            return nil
        }

        var errorDict: NSDictionary?
        let result = script.executeAndReturnError(&errorDict)
        guard errorDict == nil else { return nil }
        let descType = result.descriptorType
        if descType == OSType(0x6E756C6C) /* 'null' */ || descType == OSType(0x6D736E67) /* 'msng' */ {
            return nil
        }
        let data = result.data
        return data.isEmpty ? nil : data
    }

    private static func parsePlayerInfoNotification(_ userInfo: [AnyHashable: Any]?) -> TrackInfo? {
        guard let userInfo else { return nil }
        let rawState = (userInfo["Player State"] as? String ?? "").lowercased()
        let state: PlaybackState
        switch rawState {
        case "playing": state = .playing
        case "paused": state = .paused
        default: return nil
        }

        let title = (userInfo["Name"] as? String) ?? ""
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }

        let artist = (userInfo["Artist"] as? String) ?? ""
        let album = (userInfo["Album"] as? String) ?? ""
        let albumArtist = (userInfo["Album Artist"] as? String) ?? ""
        let totalTimeMs = (userInfo["Total Time"] as? Double) ?? Double((userInfo["Total Time"] as? Int) ?? 0)
        let duration = totalTimeMs > 0 ? totalTimeMs / 1000.0 : 0
        let persistentID: String
        if let strID = userInfo["PersistentID"] as? String {
            persistentID = strID
        } else if let intID = userInfo["PersistentID"] as? Int64 {
            persistentID = String(intID)
        } else {
            persistentID = ""
        }

        return TrackInfo(
            persistentID: persistentID,
            title: title,
            artist: artist,
            album: album,
            albumArtist: albumArtist,
            duration: duration,
            position: 0,
            state: state,
            sampledAt: Date()
        )
    }

    private func emit(_ snapshot: MusicMonitorSnapshot) {
        guard let handler = onUpdate else { return }
        Task { @MainActor in
            handler(snapshot)
        }
    }
}
