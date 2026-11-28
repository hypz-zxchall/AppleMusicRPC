import Foundation

public enum PlaybackState: String, Sendable, Equatable, Codable {
    case playing
    case paused
    case stopped
    case notRunning

    public var isPlaying: Bool {
        self == .playing
    }
}

public struct TrackInfo: Sendable, Equatable {
    public var persistentID: String
    public var title: String
    public var artist: String
    public var album: String
    public var albumArtist: String
    public var duration: TimeInterval
    public var position: TimeInterval
    public var state: PlaybackState
    public var sampledAt: Date

    public init(
        persistentID: String,
        title: String,
        artist: String,
        album: String,
        albumArtist: String = "",
        duration: TimeInterval,
        position: TimeInterval,
        state: PlaybackState,
        sampledAt: Date = Date()
    ) {
        self.persistentID = persistentID
        self.title = title
        self.artist = artist
        self.album = album
        self.albumArtist = albumArtist
        self.duration = max(0, duration)
        self.position = max(0, position)
        self.state = state
        self.sampledAt = sampledAt
    }

    /// Unique key identifying the track metadata independent of playback position.
    public var trackIdentityKey: String {
        if !persistentID.isEmpty {
            return "\(persistentID)|\(title)|\(artist)|\(album)"
        }
        return "\(title)|\(artist)|\(album)"
    }

    public var hasTrackMetadata: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Estimates the live playback position at `date` without hitting Music.app every second.
    public func estimatedPosition(at date: Date = Date()) -> TimeInterval {
        guard state == .playing else {
            return clampedPosition(position)
        }
        let elapsed = max(0, date.timeIntervalSince(sampledAt))
        return clampedPosition(position + elapsed)
    }

    public func progressFraction(at date: Date = Date()) -> Double {
        guard duration > 0 else { return 0 }
        return min(1.0, max(0.0, estimatedPosition(at: date) / duration))
    }

    private func clampedPosition(_ raw: TimeInterval) -> TimeInterval {
        if duration > 0 {
            return min(duration, max(0, raw))
        }
        return max(0, raw)
    }

    public static func formatTime(_ seconds: TimeInterval) -> String {
        let totalSeconds = max(0, Int(seconds.rounded(.down)))
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let secs = totalSeconds % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%d:%02d", minutes, secs)
    }

    public static func demoSample(now: Date = Date()) -> TrackInfo {
        TrackInfo(
            persistentID: "DEMO-TRACK-001",
            title: "Midnight City",
            artist: "M83",
            album: "Hurry Up, We're Dreaming",
            albumArtist: "M83",
            duration: 243,
            position: 84,
            state: .playing,
            sampledAt: now
        )
    }
}
