import Darwin
import Foundation
import Testing
@testable import AppleMusicRPCCore

@Suite("AppleMusicRPCCore Tests")
struct AppleMusicRPCTests {

    @Test("Frame codec encodes little-endian headers and handles partial buffering")
    func frameCodecRoundTripAndPartialBuffering() throws {
        let payload1 = Data(#"{"cmd":"SET_ACTIVITY"}"#.utf8)
        let payload2 = Data(#"{"ping":true}"#.utf8)

        let frame1 = try DiscordIPCFrameCodec.encode(opcode: .frame, payload: payload1)
        let frame2 = try DiscordIPCFrameCodec.encode(opcode: .ping, payload: payload2)

        #expect(frame1[0] == 1)
        #expect(frame1[1] == 0)
        #expect(frame1[4] == UInt8(payload1.count))

        var buffer = Data(frame1.prefix(10))
        #expect(try DiscordIPCFrameCodec.extractFrame(from: &buffer) == nil)

        buffer.append(frame1.dropFirst(10))
        buffer.append(frame2)

        let decoded1 = try #require(try DiscordIPCFrameCodec.extractFrame(from: &buffer))
        #expect(decoded1.opcode == .frame)
        #expect(decoded1.payload == payload1)

        let decoded2 = try #require(try DiscordIPCFrameCodec.extractFrame(from: &buffer))
        #expect(decoded2.opcode == .ping)
        #expect(decoded2.payload == payload2)

        #expect(buffer.isEmpty)
    }

    @Test("Payload builder clamps 1-char and >128-char fields and sets Listening timestamps in seconds")
    func payloadFieldClampingAndListeningActivity() throws {
        #expect(DiscordPayloadBuilder.clampField("   ") == nil)
        let padded = DiscordPayloadBuilder.clampField("X")
        #expect(padded == "X\u{200B}")
        #expect(padded?.count == 2)

        let longTitle = String(repeating: "A", count: 140)
        let clamped = DiscordPayloadBuilder.clampField(longTitle)
        #expect(clamped?.count == 128)
        #expect(clamped?.hasSuffix("…") == true)

        let now = Date(timeIntervalSince1970: 1_700_000_100)
        let track = TrackInfo(
            persistentID: "ABC123",
            title: "Midnight City",
            artist: "M83",
            album: "Hurry Up, We're Dreaming",
            duration: 243,
            position: 43,
            state: .playing,
            sampledAt: now
        )
        let prefs = RPCPreferences(
            isEnabled: true,
            clientID: "123456789012345678",
            hideOnPause: true,
            statusDisplayType: .artist,
            smallImageKey: "apple_music"
        )

        let built = try DiscordPayloadBuilder.buildSetActivityFrame(
            track: track,
            artworkURL: "https://is1-ssl.mzstatic.com/image/thumb/600x600bb.jpg",
            settings: prefs,
            pid: 999,
            nonce: "test-nonce",
            now: now
        )

        var buf = built.frame
        let decoded = try #require(try DiscordIPCFrameCodec.extractFrame(from: &buf))
        let json = try #require(try JSONSerialization.jsonObject(with: decoded.payload) as? [String: Any])

        #expect(json["cmd"] as? String == "SET_ACTIVITY")
        #expect(json["nonce"] as? String == "test-nonce")

        let args = try #require(json["args"] as? [String: Any])
        #expect(args["pid"] as? Int == 999)

        let activity = try #require(args["activity"] as? [String: Any])
        #expect(activity["type"] as? Int == 2)
        #expect(activity["status_display_type"] as? Int == 1)
        #expect(activity["details"] as? String == "Midnight City")
        #expect(activity["state"] as? String == "M83")

        let timestamps = try #require(activity["timestamps"] as? [String: Any])
        #expect(timestamps["start"] as? Int == 1_700_000_057)
        #expect(timestamps["end"] as? Int == 1_700_000_300)

        let assets = try #require(activity["assets"] as? [String: Any])
        #expect(assets["large_image"] as? String == "https://is1-ssl.mzstatic.com/image/thumb/600x600bb.jpg")
        #expect(assets["large_text"] as? String == "Hurry Up, We're Dreaming")
        #expect(assets["small_image"] as? String == "apple_music")
    }

    @Test("Clear activity omits activity key while preserving pid")
    func clearActivityOmitsActivityField() throws {
        let frame = try DiscordPayloadBuilder.buildClearActivityFrame(pid: 4321, nonce: "clear-1")
        var buf = frame
        let decoded = try #require(try DiscordIPCFrameCodec.extractFrame(from: &buf))
        let json = try #require(try JSONSerialization.jsonObject(with: decoded.payload) as? [String: Any])
        let args = try #require(json["args"] as? [String: Any])
        #expect(args["pid"] as? Int == 4321)
        #expect(args["activity"] == nil)
    }

    @Test("Seek and metadata diff detection suppresses normal playback ticks and detects seeks")
    func seekAndMetadataDiffDetection() throws {
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        let track = TrackInfo(
            persistentID: "ID1",
            title: "Song",
            artist: "Artist",
            album: "Album",
            duration: 200,
            position: 10,
            state: .playing,
            sampledAt: t0
        )
        let prefs = RPCPreferences(isEnabled: true, clientID: "123456789012345678")
        let built = try DiscordPayloadBuilder.buildSetActivityFrame(
            track: track,
            artworkURL: nil,
            settings: prefs,
            now: t0
        )

        let t1 = t0.addingTimeInterval(2.0)
        let normalTrack = TrackInfo(
            persistentID: "ID1",
            title: "Song",
            artist: "Artist",
            album: "Album",
            duration: 200,
            position: 12.2,
            state: .playing,
            sampledAt: t1
        )
        #expect(!DiscordPayloadBuilder.shouldSendUpdate(
            previous: built.snapshot,
            track: normalTrack,
            artworkURL: nil,
            settings: prefs,
            now: t1
        ))

        let seekedTrack = TrackInfo(
            persistentID: "ID1",
            title: "Song",
            artist: "Artist",
            album: "Album",
            duration: 200,
            position: 45,
            state: .playing,
            sampledAt: t1
        )
        #expect(DiscordPayloadBuilder.shouldSendUpdate(
            previous: built.snapshot,
            track: seekedTrack,
            artworkURL: nil,
            settings: prefs,
            now: t1
        ))

        #expect(DiscordPayloadBuilder.shouldSendUpdate(
            previous: built.snapshot,
            track: normalTrack,
            artworkURL: "https://example.com/art.jpg",
            settings: prefs,
            now: t1
        ))
    }

    @Test("Artwork query helper upgrades URLs, strips tags, and prefers authentic track matches")
    func artworkQueryHelpersAndScoring() {
        let upgraded = ArtworkQueryHelper.upgradeITunesArtworkURL(
            "http://is1-ssl.mzstatic.com/image/thumb/Music115/v4/100x100bb.jpg",
            size: 600
        )
        #expect(upgraded == "https://is1-ssl.mzstatic.com/image/thumb/Music115/v4/600x600bb.jpg")

        #expect(
            ArtworkQueryHelper.cleanQueryComponent("Starboy (feat. Daft Punk) [Explicit]") == "Starboy"
        )
        #expect(
            ArtworkQueryHelper.primaryArtist("The Weeknd feat. Daft Punk") == "The Weeknd"
        )

        let originalScore = ArtworkQueryHelper.scoreCandidate(
            candidateTitle: "Midnight City",
            candidateArtist: "M83",
            candidateAlbum: "Hurry Up, We're Dreaming",
            targetTitle: "Midnight City",
            targetArtist: "M83",
            targetAlbum: "Hurry Up, We're Dreaming"
        )
        let karaokeScore = ArtworkQueryHelper.scoreCandidate(
            candidateTitle: "Midnight City (Karaoke Version)",
            candidateArtist: "Karaoke Band",
            candidateAlbum: "Tribute Hits",
            targetTitle: "Midnight City",
            targetArtist: "M83",
            targetAlbum: "Hurry Up, We're Dreaming"
        )
        #expect(originalScore > karaokeScore)
        #expect(originalScore > 100)
    }

    @Test("Track formatting and Client ID format validation")
    func trackFormattingAndClientIDValidation() {
        #expect(TrackInfo.formatTime(0) == "0:00")
        #expect(TrackInfo.formatTime(84) == "1:24")
        #expect(TrackInfo.formatTime(3665) == "1:01:05")

        #expect(!RPCPreferences(clientID: "").hasValidClientIDFormat)
        #expect(!RPCPreferences(clientID: "abc123456789012345").hasValidClientIDFormat)
        #expect(RPCPreferences(clientID: " 123456789012345678 ").hasValidClientIDFormat)
    }

    @Test("Discord Listen button payload respects 32-char limit, URL validation, and toggle")
    func discordListenButtonPayloadAndToggle() throws {
        let track = TrackInfo.demoSample()
        let prefsWithButton = RPCPreferences(
            isEnabled: true,
            clientID: "123456789012345678",
            showListenButton: true,
            language: .ru
        )

        let built = try DiscordPayloadBuilder.buildSetActivityFrame(
            track: track,
            artworkURL: "https://example.com/art.jpg",
            listenURL: "https://music.apple.com/us/album/midnight-city/12345?i=67890",
            settings: prefsWithButton
        )

        var buf = built.frame
        let decoded = try #require(try DiscordIPCFrameCodec.extractFrame(from: &buf))
        let json = try #require(try JSONSerialization.jsonObject(with: decoded.payload) as? [String: Any])
        let args = try #require(json["args"] as? [String: Any])
        let activity = try #require(args["activity"] as? [String: Any])
        let buttons = try #require(activity["buttons"] as? [[String: String]])

        #expect(buttons.count == 1)
        #expect(buttons[0]["label"] == "Слушать в Apple Music")
        #expect(buttons[0]["url"] == "https://music.apple.com/us/album/midnight-city/12345?i=67890")

        // When disabled, buttons should be omitted
        var prefsNoButton = prefsWithButton
        prefsNoButton.showListenButton = false
        let noButtonActivity = DiscordPayloadBuilder.buildActivity(
            track: track,
            artworkURL: nil,
            listenURL: "https://music.apple.com/us/album/midnight-city/12345",
            settings: prefsNoButton
        )
        #expect(noButtonActivity.buttons == nil)

        // Changing listenButton visibility or listenURL must trigger update
        #expect(DiscordPayloadBuilder.shouldSendUpdate(
            previous: built.snapshot,
            track: track,
            artworkURL: "https://example.com/art.jpg",
            listenURL: "https://music.apple.com/us/album/midnight-city/12345?i=67890",
            settings: prefsNoButton
        ))

        // Invalid scheme URL must be filtered out
        #expect(DiscordPayloadBuilder.clampExternalButtonURL("music://track/123") == nil)
        #expect(DiscordPayloadBuilder.clampButtonLabel(String(repeating: "B", count: 40))?.count == 32)

        // Fallback Apple Music search URL
        let fallbackURL = ArtworkQueryHelper.appleMusicSearchURL(for: track)
        #expect(fallbackURL?.host == "music.apple.com")
        #expect(fallbackURL?.absoluteString.contains("M83") == true)
    }

    @Test("System language resolves Chinese, Russian, Japanese, German, Spanish, English and fits button limits")
    func localizationResolutionAndButtonConstraints() {
        #expect(AppLanguage.resolveSystemLanguage(preferredLanguages: ["zh-Hans-CN"]) == .zhHans)
        #expect(AppLanguage.resolveSystemLanguage(preferredLanguages: ["zh-CN"]) == .zhHans)
        #expect(AppLanguage.resolveSystemLanguage(preferredLanguages: ["zh-Hant-TW"]) == .zhHant)
        #expect(AppLanguage.resolveSystemLanguage(preferredLanguages: ["zh-HK"]) == .zhHant)
        #expect(AppLanguage.resolveSystemLanguage(preferredLanguages: ["ru-RU"]) == .ru)
        #expect(AppLanguage.resolveSystemLanguage(preferredLanguages: ["ja-JP"]) == .ja)
        #expect(AppLanguage.resolveSystemLanguage(preferredLanguages: ["de-DE"]) == .de)
        #expect(AppLanguage.resolveSystemLanguage(preferredLanguages: ["es-419"]) == .es)
        #expect(AppLanguage.resolveSystemLanguage(preferredLanguages: ["en-US"]) == .en)
        #expect(AppLanguage.resolveSystemLanguage(preferredLanguages: ["fr-FR"]) == .en)

        for lang in AppLanguage.concreteLanguages {
            let strings = AppStrings(language: lang)
            let buttonLabel = strings.discordListenButtonLabel
            #expect(buttonLabel.count >= 2 && buttonLabel.count <= 32)
            #expect(!strings.enableRichPresenceTitle.isEmpty)
            #expect(!strings.quitButton.isEmpty)
        }
        #expect(AppStrings(language: .zhHans).discordListenButtonLabel == "在 Apple Music 收听")
    }

    @Test("DiscordIPCClient performs Unix socket handshake, SET_ACTIVITY, PING/PONG, and synchronous clear")
    func discordIPCClientSocketHandshakeAndSetActivity() async throws {
        var fds: [Int32] = [-1, -1]
        #expect(Darwin.socketpair(AF_UNIX, SOCK_STREAM, 0, &fds) == 0)
        let clientFD = fds[0]
        let serverConn = fds[1]
        #expect(clientFD >= 0)
        #expect(serverConn >= 0)

        actor EventRecorder {
            var gotHandshake = false
            var gotPong = false
            var gotSetActivity = false
            var gotClearActivity = false
            var serverDone = false

            func markHandshake() { gotHandshake = true }
            func markPong() { gotPong = true }
            func markSetActivity() { gotSetActivity = true }
            func markClearActivity() { gotClearActivity = true }
            func markServerDone() { serverDone = true }
        }

        final class DelegateObserver: DiscordIPCClientDelegate, @unchecked Sendable {
            private let lock = NSLock()
            private var states: [DiscordConnectionState] = []

            func waitUntil(timeoutSeconds: TimeInterval = 3.0, matching: @escaping @Sendable (DiscordConnectionState) -> Bool) async -> DiscordConnectionState? {
                let deadline = Date().addingTimeInterval(timeoutSeconds)
                while Date() < deadline {
                    if let match = lock.withLock({ states.first(where: matching) }) {
                        return match
                    }
                    try? await Task.sleep(for: .milliseconds(25))
                }
                let snapshot = lock.withLock { states }
                Issue.record("Timed out waiting for state. Observed states: \(snapshot)")
                return nil
            }

            func discordClient(_ client: DiscordIPCClient, didChangeState state: DiscordConnectionState) {
                lock.withLock {
                    states.append(state)
                }
            }
        }

        let recorder = EventRecorder()
        let serverQueue = DispatchQueue(label: "test.mock.discord.server")
        serverQueue.async {
            defer {
                Darwin.close(serverConn)
                Task { await recorder.markServerDone() }
            }

            var buf = Data()
            var tmp = [UInt8](repeating: 0, count: 4096)

            while true {
                let n = Darwin.read(serverConn, &tmp, tmp.count)
                if n <= 0 { break }
                buf.append(contentsOf: tmp[0..<n])
                if let frame = try? DiscordIPCFrameCodec.extractFrame(from: &buf),
                   frame.opcode == .handshake {
                    Task { await recorder.markHandshake() }
                    break
                }
            }

            let readyJSON = Data(#"{"cmd":"DISPATCH","evt":"READY","data":{"user":{"username":"TestUser"}}}"#.utf8)
            if let readyFrame = try? DiscordIPCFrameCodec.encode(opcode: .frame, payload: readyJSON) {
                readyFrame.withUnsafeBytes { raw in
                    _ = Darwin.write(serverConn, raw.baseAddress!, raw.count)
                }
            }

            if let pingFrame = try? DiscordIPCFrameCodec.encode(opcode: .ping, payload: Data("hi".utf8)) {
                pingFrame.withUnsafeBytes { raw in
                    _ = Darwin.write(serverConn, raw.baseAddress!, raw.count)
                }
            }

            while true {
                let n = Darwin.read(serverConn, &tmp, tmp.count)
                if n <= 0 { break }
                buf.append(contentsOf: tmp[0..<n])
                while let frame = try? DiscordIPCFrameCodec.extractFrame(from: &buf) {
                    if frame.opcode == .pong {
                        Task { await recorder.markPong() }
                    } else if frame.opcode == .frame,
                              let obj = try? JSONSerialization.jsonObject(with: frame.payload) as? [String: Any],
                              obj["cmd"] as? String == "SET_ACTIVITY" {
                        let args = obj["args"] as? [String: Any]
                        if args?["activity"] != nil {
                            Task { await recorder.markSetActivity() }
                        } else {
                            Task { await recorder.markClearActivity() }
                        }
                    }
                }
            }
        }

        let client = DiscordIPCClient(
            callbackQueue: DispatchQueue(label: "test.discord.callback"),
            customConnector: { clientFD }
        )
        let delegate = DelegateObserver()
        client.delegate = delegate

        client.connect(clientID: "123456789012345678")
        let connectedState = await delegate.waitUntil { state in
            if case .connected = state { return true }
            return false
        }
        #expect(connectedState == .connected(username: "TestUser"))

        let track = TrackInfo.demoSample()
        let prefs = RPCPreferences(isEnabled: true, clientID: "123456789012345678")

        let sendSucceeded = await withCheckedContinuation { cont in
            client.sendActivity(track: track, artworkURL: "https://example.com/cover.jpg", settings: prefs) { result in
                if case .success = result {
                    cont.resume(returning: true)
                } else {
                    cont.resume(returning: false)
                }
            }
        }
        #expect(sendSucceeded)

        client.clearAndCloseSynchronously(timeoutSeconds: 1.0)
        let disconnectedState = await delegate.waitUntil { $0 == .disconnected }
        #expect(disconnectedState == .disconnected)

        let serverDeadline = Date().addingTimeInterval(2.0)
        while Date() < serverDeadline {
            if await recorder.serverDone { break }
            try? await Task.sleep(for: .milliseconds(25))
        }
        try? await Task.sleep(for: .milliseconds(50))

        let gotHandshake = await recorder.gotHandshake
        let gotPong = await recorder.gotPong
        let gotSet = await recorder.gotSetActivity
        let gotClear = await recorder.gotClearActivity

        #expect(gotHandshake)
        #expect(gotPong)
        #expect(gotSet)
        #expect(gotClear)
    }
}
