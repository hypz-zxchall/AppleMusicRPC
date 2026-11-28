import Foundation
import Darwin

public enum DiscordConnectionState: Sendable, Equatable {
    case disconnected
    case connecting
    case waitingForDiscord
    case connected(username: String?)
    case error(String)

    public var isConnected: Bool {
        if case .connected = self { return true }
        return false
    }
}

public protocol DiscordIPCClientDelegate: AnyObject, Sendable {
    func discordClient(_ client: DiscordIPCClient, didChangeState state: DiscordConnectionState)
}

public final class DiscordIPCClient: @unchecked Sendable {
    public weak var delegate: DiscordIPCClientDelegate?

    private let queue = DispatchQueue(label: "com.applemusicrpc.discord-ipc", qos: .utility)
    private var socketFD: Int32 = -1
    private var readSource: DispatchSourceRead?
    private var readBuffer = Data()
    private var currentState: DiscordConnectionState = .disconnected
    private var isHandshakeReady = false
    private var activeClientID: String = ""
    private let customSocketPaths: [String]?
    private let callbackQueue: DispatchQueue
    private let customConnector: (@Sendable () -> Int32?)?

    public init(
        customSocketPaths: [String]? = nil,
        callbackQueue: DispatchQueue = .main,
        customConnector: (@Sendable () -> Int32?)? = nil
    ) {
        self.customSocketPaths = customSocketPaths
        self.callbackQueue = callbackQueue
        self.customConnector = customConnector
    }

    deinit {
        if let source = readSource {
            source.cancel()
        } else if socketFD >= 0 {
            Darwin.close(socketFD)
        }
    }

    public static func candidateSocketPaths() -> [String] {
        var directories: [String] = []

        if let envXDG = ProcessInfo.processInfo.environment["XDG_RUNTIME_DIR"], !envXDG.isEmpty {
            directories.append(envXDG)
        }

        // confstr DARWIN_USER_TEMP_DIR matches Discord's tmpdir on macOS
        var buf = [CChar](repeating: 0, count: Int(PATH_MAX))
        let len = confstr(_CS_DARWIN_USER_TEMP_DIR, &buf, buf.count)
        if len > 0 {
            let path = buf.withUnsafeBufferPointer { ptr -> String in
                guard let base = ptr.baseAddress else { return "" }
                return String(cString: base)
            }
            if !path.isEmpty {
                directories.append(path)
            }
        }

        if let envTmp = ProcessInfo.processInfo.environment["TMPDIR"], !envTmp.isEmpty {
            directories.append(envTmp)
        }
        directories.append(NSTemporaryDirectory())
        directories.append("/tmp")

        var normalizedDirs: [String] = []
        var seenDirs = Set<String>()
        for dir in directories {
            let clean = (dir as NSString).standardizingPath
            if !clean.isEmpty, seenDirs.insert(clean).inserted {
                normalizedDirs.append(clean)
            }
        }

        var paths: [String] = []
        for dir in normalizedDirs {
            for index in 0..<10 {
                let candidate = (dir as NSString).appendingPathComponent("discord-ipc-\(index)")
                paths.append(candidate)
            }
        }
        return paths
    }

    public func connect(clientID: String) {
        let trimmed = clientID.trimmingCharacters(in: .whitespacesAndNewlines)
        queue.async { [weak self] in
            guard let self else { return }
            self.teardownSocket(emitDisconnected: false)
            self.activeClientID = trimmed

            guard !trimmed.isEmpty else {
                self.updateState(.error("Укажите Discord Application ID в настройках."))
                return
            }

            self.updateState(.connecting)

            var connectedFD: Int32 = -1

            if let customConnector = self.customConnector {
                if let fd = customConnector() {
                    self.configureConnectedSocket(fd)
                    connectedFD = fd
                }
            } else {
                let paths = self.customSocketPaths ?? Self.candidateSocketPaths()
                for path in paths {
                    guard FileManager.default.fileExists(atPath: path) else { continue }
                    if let fd = self.openAndConnectUnixSocket(at: path) {
                        connectedFD = fd
                        break
                    }
                }
            }

            guard connectedFD >= 0 else {
                self.updateState(.waitingForDiscord)
                return
            }

            self.socketFD = connectedFD
            self.readBuffer.removeAll(keepingCapacity: true)
            self.startReadSource(for: connectedFD)

            do {
                let handshake = try DiscordPayloadBuilder.buildHandshakeFrame(clientID: trimmed)
                try self.writeFrame(handshake, to: connectedFD)
            } catch {
                self.teardownSocket(emitDisconnected: false)
                self.updateState(.error(error.localizedDescription))
            }
        }
    }

    public func sendActivity(
        track: TrackInfo,
        artworkURL: String?,
        listenURL: String? = nil,
        settings: RPCPreferences,
        now: Date = Date(),
        completion: (@Sendable (Result<SentActivitySnapshot, Error>) -> Void)? = nil
    ) {
        queue.async { [weak self] in
            guard let self else { return }
            guard self.socketFD >= 0, self.isHandshakeReady else {
                completion?(.failure(DiscordIPCError.socketNotFound))
                return
            }
            do {
                let built = try DiscordPayloadBuilder.buildSetActivityFrame(
                    track: track,
                    artworkURL: artworkURL,
                    listenURL: listenURL,
                    settings: settings,
                    now: now
                )
                try self.writeFrame(built.frame, to: self.socketFD)
                completion?(.success(built.snapshot))
            } catch {
                self.handleWriteFailure(error)
                completion?(.failure(error))
            }
        }
    }

    public func clearActivity(completion: (@Sendable (Result<Void, Error>) -> Void)? = nil) {
        queue.async { [weak self] in
            guard let self else { return }
            guard self.socketFD >= 0, self.isHandshakeReady else {
                completion?(.success(()))
                return
            }
            do {
                let frame = try DiscordPayloadBuilder.buildClearActivityFrame()
                try self.writeFrame(frame, to: self.socketFD)
                completion?(.success(()))
            } catch {
                self.handleWriteFailure(error)
                completion?(.failure(error))
            }
        }
    }

    public func disconnect(clearPresenceFirst: Bool = true) {
        queue.async { [weak self] in
            guard let self else { return }
            if clearPresenceFirst, self.socketFD >= 0, self.isHandshakeReady {
                if let clearFrame = try? DiscordPayloadBuilder.buildClearActivityFrame() {
                    try? self.writeFrame(clearFrame, to: self.socketFD)
                }
            }
            self.teardownSocket(emitDisconnected: true)
        }
    }

    /// Synchronous best-effort clear before process termination.
    public func clearAndCloseSynchronously(timeoutSeconds: TimeInterval = 0.5) {
        let semaphore = DispatchSemaphore(value: 0)
        queue.async { [weak self] in
            guard let self else {
                semaphore.signal()
                return
            }
            if self.socketFD >= 0, self.isHandshakeReady {
                if let clearFrame = try? DiscordPayloadBuilder.buildClearActivityFrame() {
                    try? self.writeFrame(clearFrame, to: self.socketFD)
                }
            }
            self.teardownSocket(emitDisconnected: true)
            semaphore.signal()
        }
        _ = semaphore.wait(timeout: .now() + timeoutSeconds)
    }

    // MARK: - Private Socket Helpers (called exclusively on `queue`)

    private func openAndConnectUnixSocket(at path: String) -> Int32? {
        let fd = Darwin.socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { return nil }

        var addr = sockaddr_un()
        addr.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
        addr.sun_family = sa_family_t(AF_UNIX)
        let maxPathBytes = MemoryLayout.size(ofValue: addr.sun_path)

        let pathCString = path.utf8CString
        guard pathCString.count <= maxPathBytes else {
            Darwin.close(fd)
            return nil
        }

        withUnsafeMutablePointer(to: &addr.sun_path) { ptr in
            ptr.withMemoryRebound(to: CChar.self, capacity: maxPathBytes) { dest in
                pathCString.withUnsafeBufferPointer { src in
                    if let base = src.baseAddress {
                        memcpy(dest, base, src.count)
                    }
                }
            }
        }

        let addrLen = socklen_t(MemoryLayout<sockaddr_un>.size)
        let connectResult = withUnsafePointer(to: &addr) { ptr -> Int32 in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                Darwin.connect(fd, sockPtr, addrLen)
            }
        }

        guard connectResult == 0 else {
            Darwin.close(fd)
            return nil
        }

        configureConnectedSocket(fd)
        return fd
    }

    private func configureConnectedSocket(_ fd: Int32) {
        var noSigPipe: Int32 = 1
        _ = Darwin.setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &noSigPipe, socklen_t(MemoryLayout<Int32>.size))

        var timeout = timeval(tv_sec: 2, tv_usec: 0)
        _ = Darwin.setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))

        // Switch to non-blocking for DispatchSourceRead
        let flags = Darwin.fcntl(fd, F_GETFL, 0)
        if flags >= 0 {
            _ = Darwin.fcntl(fd, F_SETFL, flags | O_NONBLOCK)
        }
    }

    private func startReadSource(for fd: Int32) {
        let source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: queue)
        source.setEventHandler { [weak self] in
            self?.drainSocket(fd: fd)
        }
        source.setCancelHandler {
            Darwin.close(fd)
        }
        self.readSource = source
        source.resume()
    }

    private func drainSocket(fd: Int32) {
        guard fd == self.socketFD else { return }
        var temp = [UInt8](repeating: 0, count: 8192)

        while true {
            let bytesRead = Darwin.read(fd, &temp, temp.count)
            if bytesRead > 0 {
                readBuffer.append(contentsOf: temp[0..<bytesRead])
            } else if bytesRead == 0 {
                // EOF — Discord closed the socket
                teardownSocket(emitDisconnected: false)
                updateState(.waitingForDiscord)
                return
            } else {
                let err = errno
                if err == EINTR { continue }
                if err == EAGAIN || err == EWOULDBLOCK { break }
                teardownSocket(emitDisconnected: false)
                updateState(.waitingForDiscord)
                return
            }
        }

        processBufferedFrames()
    }

    private func processBufferedFrames() {
        while true {
            do {
                guard let frame = try DiscordIPCFrameCodec.extractFrame(from: &readBuffer) else {
                    break
                }
                handleIncomingFrame(frame)
            } catch {
                teardownSocket(emitDisconnected: false)
                updateState(.error(error.localizedDescription))
                break
            }
        }
    }

    private func handleIncomingFrame(_ frame: DiscordDecodedFrame) {
        switch frame.opcode {
        case .ping:
            if socketFD >= 0,
               let pong = try? DiscordIPCFrameCodec.encode(opcode: .pong, payload: frame.payload) {
                try? writeFrame(pong, to: socketFD)
            }
        case .close:
            let message = extractMessage(from: frame.payload)
            teardownSocket(emitDisconnected: false)
            if let message, !message.isEmpty {
                updateState(.error(Self.humanizeDiscordMessage(message)))
            } else {
                updateState(.waitingForDiscord)
            }
        case .frame:
            handleDispatchJSON(frame.payload)
        case .handshake, .pong:
            break
        }
    }

    private func handleDispatchJSON(_ payload: Data) {
        guard let object = try? JSONSerialization.jsonObject(with: payload) as? [String: Any] else {
            return
        }
        let evt = object["evt"] as? String
        let data = object["data"] as? [String: Any]

        if evt == "READY" {
            isHandshakeReady = true
            let user = data?["user"] as? [String: Any]
            let displayName = (user?["global_name"] as? String) ?? (user?["username"] as? String)
            updateState(.connected(username: displayName))
            return
        }

        if evt == "ERROR" {
            let message = (data?["message"] as? String) ?? "Неизвестная ошибка Discord RPC"
            let localized = Self.humanizeDiscordMessage(message)
            // Invalid client ID requires disconnecting rather than assuming connected
            if message.localizedCaseInsensitiveContains("client") && message.localizedCaseInsensitiveContains("invalid") {
                teardownSocket(emitDisconnected: false)
                updateState(.error(localized))
            } else {
                updateState(.error(localized))
            }
        }
    }

    private func extractMessage(from payload: Data) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: payload) as? [String: Any] else {
            return String(data: payload, encoding: .utf8)
        }
        return object["message"] as? String
    }

    private static func humanizeDiscordMessage(_ message: String) -> String {
        let lower = message.lowercased()
        if lower.contains("invalid client id") || lower.contains("invalid_client") {
            return "Неверный Discord Application ID — проверьте ID в настройках."
        }
        return "Discord: \(message)"
    }

    private func writeFrame(_ data: Data, to fd: Int32) throws {
        try data.withUnsafeBytes { rawBuffer in
            guard let base = rawBuffer.baseAddress else { return }
            var totalWritten = 0
            let total = rawBuffer.count
            let deadline = Date().addingTimeInterval(2.0)

            while totalWritten < total {
                let written = Darwin.write(fd, base.advanced(by: totalWritten), total - totalWritten)
                if written > 0 {
                    totalWritten += written
                } else if written < 0 {
                    let err = errno
                    if err == EINTR { continue }
                    if err == EAGAIN || err == EWOULDBLOCK {
                        let remainingMs = Int32(max(1, deadline.timeIntervalSinceNow * 1000))
                        guard remainingMs > 0 else {
                            throw DiscordIPCError.connectionFailed("Таймаут записи в сокет")
                        }
                        var pfd = pollfd(fd: fd, events: Int16(POLLOUT), revents: 0)
                        let ready = Darwin.poll(&pfd, 1, remainingMs)
                        if ready <= 0 {
                            throw DiscordIPCError.connectionFailed("Таймаут записи в сокет")
                        }
                        continue
                    }
                    let errStr = String(cString: strerror(err))
                    throw DiscordIPCError.connectionFailed(errStr)
                }
            }
        }
    }

    private func handleWriteFailure(_ error: Error) {
        teardownSocket(emitDisconnected: false)
        updateState(.waitingForDiscord)
    }

    private func teardownSocket(emitDisconnected: Bool) {
        isHandshakeReady = false
        if let source = readSource {
            readSource = nil
            socketFD = -1
            source.cancel()
        } else if socketFD >= 0 {
            Darwin.close(socketFD)
            socketFD = -1
        }
        readBuffer.removeAll(keepingCapacity: false)
        if emitDisconnected {
            updateState(.disconnected)
        }
    }

    private func updateState(_ newState: DiscordConnectionState) {
        guard currentState != newState else { return }
        currentState = newState
        let delegate = self.delegate
        callbackQueue.async { [weak self] in
            guard let self else { return }
            delegate?.discordClient(self, didChangeState: newState)
        }
    }
}
