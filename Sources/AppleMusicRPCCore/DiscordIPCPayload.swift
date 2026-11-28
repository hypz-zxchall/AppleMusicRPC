import Foundation

public enum DiscordIPCOpcode: UInt32, Sendable {
    case handshake = 0
    case frame = 1
    case close = 2
    case ping = 3
    case pong = 4
}

public enum DiscordIPCError: Error, Equatable, Sendable, LocalizedError {
    case invalidClientID
    case payloadTooLarge
    case encodingFailed
    case socketNotFound
    case connectionFailed(String)
    case remoteError(String)
    case connectionClosed(String?)

    public var errorDescription: String? {
        switch self {
        case .invalidClientID:
            return "Некорректный Discord Application ID."
        case .payloadTooLarge:
            return "Превышен размер пакета Discord IPC."
        case .encodingFailed:
            return "Не удалось сериализовать JSON для Discord."
        case .socketNotFound:
            return "Discord не запущен или IPC-сокет не найден."
        case .connectionFailed(let detail):
            return "Ошибка подключения к Discord: \(detail)"
        case .remoteError(let message):
            return "Discord вернул ошибку: \(message)"
        case .connectionClosed(let reason):
            if let reason, !reason.isEmpty {
                return "Discord закрыл соединение: \(reason)"
            }
            return "Соединение с Discord закрыто."
        }
    }
}

public struct DiscordDecodedFrame: Sendable, Equatable {
    public let opcode: DiscordIPCOpcode
    public let payload: Data

    public init(opcode: DiscordIPCOpcode, payload: Data) {
        self.opcode = opcode
        self.payload = payload
    }
}

public enum DiscordIPCFrameCodec {
    public static let headerSize = 8
    public static let maxPayloadBytes = 4 * 1024 * 1024

    public static func encode(opcode: DiscordIPCOpcode, payload: Data) throws -> Data {
        guard payload.count <= maxPayloadBytes else {
            throw DiscordIPCError.payloadTooLarge
        }
        var data = Data(capacity: headerSize + payload.count)
        var opLE = opcode.rawValue.littleEndian
        var lenLE = UInt32(payload.count).littleEndian
        withUnsafeBytes(of: &opLE) { data.append(contentsOf: $0) }
        withUnsafeBytes(of: &lenLE) { data.append(contentsOf: $0) }
        data.append(payload)
        return data
    }

    public static func encodeJSON<T: Encodable>(opcode: DiscordIPCOpcode, body: T) throws -> Data {
        let encoder = JSONEncoder()
        guard let jsonData = try? encoder.encode(body) else {
            throw DiscordIPCError.encodingFailed
        }
        return try encode(opcode: opcode, payload: jsonData)
    }

    /// Extracts one complete frame from the front of `buffer` if enough bytes are available.
    public static func extractFrame(from buffer: inout Data) throws -> DiscordDecodedFrame? {
        guard buffer.count >= headerSize else { return nil }

        let opRaw: UInt32 = buffer.withUnsafeBytes { ptr in
            ptr.loadUnaligned(fromByteOffset: 0, as: UInt32.self).littleEndian
        }
        let lenRaw: UInt32 = buffer.withUnsafeBytes { ptr in
            ptr.loadUnaligned(fromByteOffset: 4, as: UInt32.self).littleEndian
        }

        let length = Int(lenRaw)
        guard length >= 0, length <= maxPayloadBytes else {
            throw DiscordIPCError.payloadTooLarge
        }

        let totalSize = headerSize + length
        guard buffer.count >= totalSize else { return nil }

        let payload = Data(buffer.dropFirst(headerSize).prefix(length))
        buffer = Data(buffer.dropFirst(totalSize))

        guard let opcode = DiscordIPCOpcode(rawValue: opRaw) else {
            return DiscordDecodedFrame(opcode: .frame, payload: payload)
        }
        return DiscordDecodedFrame(opcode: opcode, payload: payload)
    }
}

public struct DiscordHandshakeRequest: Codable, Sendable, Equatable {
    public let v: Int
    public let client_id: String

    public init(v: Int = 1, clientID: String) {
        self.v = v
        self.client_id = clientID
    }
}

public struct DiscordTimestamps: Codable, Sendable, Equatable {
    public let start: Int?
    public let end: Int?

    public init(start: Int?, end: Int?) {
        self.start = start
        self.end = end
    }
}

public struct DiscordAssets: Codable, Sendable, Equatable {
    public let large_image: String?
    public let large_text: String?
    public let small_image: String?
    public let small_text: String?

    public init(
        largeImage: String? = nil,
        largeText: String? = nil,
        smallImage: String? = nil,
        smallText: String? = nil
    ) {
        self.large_image = largeImage
        self.large_text = largeText
        self.small_image = smallImage
        self.small_text = smallText
    }
}

public struct DiscordActivityButton: Codable, Sendable, Equatable {
    public let label: String
    public let url: String

    public init(label: String, url: String) {
        self.label = label
        self.url = url
    }
}

public struct DiscordActivity: Codable, Sendable, Equatable {
    public let type: Int
    public let status_display_type: Int?
    public let details: String?
    public let state: String?
    public let timestamps: DiscordTimestamps?
    public let assets: DiscordAssets?
    public let buttons: [DiscordActivityButton]?

    public init(
        type: Int = 2,
        statusDisplayType: Int? = nil,
        details: String? = nil,
        state: String? = nil,
        timestamps: DiscordTimestamps? = nil,
        assets: DiscordAssets? = nil,
        buttons: [DiscordActivityButton]? = nil
    ) {
        self.type = type
        self.status_display_type = statusDisplayType
        self.details = details
        self.state = state
        self.timestamps = timestamps
        self.assets = assets
        self.buttons = buttons
    }
}

public struct DiscordSetActivityArgs: Encodable, Sendable, Equatable {
    public let pid: Int32
    public let activity: DiscordActivity?

    public init(pid: Int32, activity: DiscordActivity?) {
        self.pid = pid
        self.activity = activity
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(pid, forKey: .pid)
        if let activity {
            try container.encode(activity, forKey: .activity)
        }
    }

    private enum CodingKeys: String, CodingKey {
        case pid
        case activity
    }
}

public struct DiscordSetActivityRequest: Encodable, Sendable, Equatable {
    public let cmd: String
    public let args: DiscordSetActivityArgs
    public let nonce: String

    public init(args: DiscordSetActivityArgs, nonce: String = UUID().uuidString) {
        self.cmd = "SET_ACTIVITY"
        self.args = args
        self.nonce = nonce
    }
}

public struct SentActivitySnapshot: Sendable, Equatable {
    public let trackIdentityKey: String
    public let state: PlaybackState
    public let artworkURL: String?
    public let listenURL: String?
    public let showListenButton: Bool
    public let resolvedLanguage: AppLanguage
    public let statusDisplayType: StatusDisplayType
    public let smallImageKey: String
    public let startEpochSeconds: Int?
    public let sentAt: Date
    public let basePosition: TimeInterval

    public init(
        trackIdentityKey: String,
        state: PlaybackState,
        artworkURL: String?,
        listenURL: String?,
        showListenButton: Bool,
        resolvedLanguage: AppLanguage,
        statusDisplayType: StatusDisplayType,
        smallImageKey: String,
        startEpochSeconds: Int?,
        sentAt: Date,
        basePosition: TimeInterval
    ) {
        self.trackIdentityKey = trackIdentityKey
        self.state = state
        self.artworkURL = artworkURL
        self.listenURL = listenURL
        self.showListenButton = showListenButton
        self.resolvedLanguage = resolvedLanguage
        self.statusDisplayType = statusDisplayType
        self.smallImageKey = smallImageKey
        self.startEpochSeconds = startEpochSeconds
        self.sentAt = sentAt
        self.basePosition = basePosition
    }
}

public enum DiscordPayloadBuilder {
    /// Discord requires activity string fields to be 2..128 characters if present.
    public static func clampField(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.count == 1 {
            return trimmed + "\u{200B}"
        }
        if trimmed.count > 128 {
            let prefix = trimmed.prefix(127)
            return String(prefix) + "…"
        }
        return trimmed
    }

    /// Discord button labels must be 2..32 characters.
    public static func clampButtonLabel(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.count == 1 {
            return trimmed + "\u{200B}"
        }
        if trimmed.count > 32 {
            return String(trimmed.prefix(31)) + "…"
        }
        return trimmed
    }

    public static func clampURL(_ raw: String?, maxLength: Int = 256) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= maxLength else { return nil }
        return trimmed
    }

    public static func clampExternalButtonURL(_ raw: String?) -> String? {
        guard let valid = clampURL(raw, maxLength: 512) else { return nil }
        let lower = valid.lowercased()
        guard lower.hasPrefix("https://") || lower.hasPrefix("http://") else { return nil }
        return valid
    }

    public static func buildActivity(
        track: TrackInfo,
        artworkURL: String?,
        listenURL: String? = nil,
        settings: RPCPreferences,
        now: Date = Date()
    ) -> DiscordActivity {
        let strings = settings.strings
        let details = clampField(track.title)
        let artistFallback = track.artist.isEmpty ? track.albumArtist : track.artist
        let stateText: String? = {
            if track.state == .paused {
                let base = artistFallback.isEmpty ? "Apple Music" : artistFallback
                return clampField("\(base) • \(strings.discordPausedTag)")
            }
            return clampField(artistFallback)
        }()

        let timestamps: DiscordTimestamps?
        if track.state == .playing, track.duration > 0 {
            let pos = track.estimatedPosition(at: now)
            let nowEpoch = now.timeIntervalSince1970
            let start = Int(floor(nowEpoch - pos))
            let end = Int(floor(nowEpoch + max(0, track.duration - pos)))
            timestamps = DiscordTimestamps(start: start, end: end)
        } else {
            timestamps = nil
        }

        let validLargeImage = clampURL(artworkURL)
        let validSmallImage = clampURL(settings.smallImageKey)
        let largeText = clampField(track.album)
        let smallText = validSmallImage != nil
            ? (track.state == .paused ? "Apple Music (\(strings.discordPausedTag))" : "Apple Music")
            : nil

        let assets: DiscordAssets?
        if validLargeImage != nil || largeText != nil || validSmallImage != nil {
            assets = DiscordAssets(
                largeImage: validLargeImage,
                largeText: largeText,
                smallImage: validSmallImage,
                smallText: smallText
            )
        } else {
            assets = nil
        }

        let buttons: [DiscordActivityButton]?
        if settings.showListenButton,
           let validButtonURL = clampExternalButtonURL(listenURL),
           let validLabel = clampButtonLabel(strings.discordListenButtonLabel) {
            buttons = [DiscordActivityButton(label: validLabel, url: validButtonURL)]
        } else {
            buttons = nil
        }

        return DiscordActivity(
            type: 2,
            statusDisplayType: settings.statusDisplayType.rawValue,
            details: details,
            state: stateText,
            timestamps: timestamps,
            assets: assets,
            buttons: buttons
        )
    }

    public static func buildHandshakeFrame(clientID: String) throws -> Data {
        let trimmed = clientID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw DiscordIPCError.invalidClientID }
        let body = DiscordHandshakeRequest(clientID: trimmed)
        return try DiscordIPCFrameCodec.encodeJSON(opcode: .handshake, body: body)
    }

    public static func buildSetActivityFrame(
        track: TrackInfo,
        artworkURL: String?,
        listenURL: String? = nil,
        settings: RPCPreferences,
        pid: Int32 = ProcessInfo.processInfo.processIdentifier,
        nonce: String = UUID().uuidString,
        now: Date = Date()
    ) throws -> (frame: Data, snapshot: SentActivitySnapshot) {
        let activity = buildActivity(
            track: track,
            artworkURL: artworkURL,
            listenURL: listenURL,
            settings: settings,
            now: now
        )
        let req = DiscordSetActivityRequest(
            args: DiscordSetActivityArgs(pid: pid, activity: activity),
            nonce: nonce
        )
        let frame = try DiscordIPCFrameCodec.encodeJSON(opcode: .frame, body: req)
        let snapshot = SentActivitySnapshot(
            trackIdentityKey: track.trackIdentityKey,
            state: track.state,
            artworkURL: artworkURL,
            listenURL: listenURL,
            showListenButton: settings.showListenButton,
            resolvedLanguage: settings.strings.language,
            statusDisplayType: settings.statusDisplayType,
            smallImageKey: settings.smallImageKey.trimmingCharacters(in: .whitespacesAndNewlines),
            startEpochSeconds: activity.timestamps?.start,
            sentAt: now,
            basePosition: track.estimatedPosition(at: now)
        )
        return (frame, snapshot)
    }

    public static func buildClearActivityFrame(
        pid: Int32 = ProcessInfo.processInfo.processIdentifier,
        nonce: String = UUID().uuidString
    ) throws -> Data {
        let req = DiscordSetActivityRequest(
            args: DiscordSetActivityArgs(pid: pid, activity: nil),
            nonce: nonce
        )
        return try DiscordIPCFrameCodec.encodeJSON(opcode: .frame, body: req)
    }

    /// Determines if we should re-send `SET_ACTIVITY` (avoiding redundant updates every second).
    public static func shouldSendUpdate(
        previous: SentActivitySnapshot?,
        track: TrackInfo,
        artworkURL: String?,
        listenURL: String? = nil,
        settings: RPCPreferences,
        now: Date = Date(),
        seekToleranceSeconds: TimeInterval = 2.5
    ) -> Bool {
        guard let previous else { return true }
        if previous.trackIdentityKey != track.trackIdentityKey { return true }
        if previous.state != track.state { return true }
        if previous.artworkURL != artworkURL { return true }
        if previous.listenURL != listenURL { return true }
        if previous.showListenButton != settings.showListenButton { return true }
        if previous.resolvedLanguage != settings.strings.language { return true }
        if previous.statusDisplayType != settings.statusDisplayType { return true }
        if previous.smallImageKey != settings.smallImageKey.trimmingCharacters(in: .whitespacesAndNewlines) {
            return true
        }

        if track.state == .playing, track.duration > 0 {
            let expectedPosition = previous.basePosition + max(0, now.timeIntervalSince(previous.sentAt))
            let actualPosition = track.estimatedPosition(at: now)
            if abs(actualPosition - expectedPosition) > seekToleranceSeconds {
                return true
            }
        }
        return false
    }
}
