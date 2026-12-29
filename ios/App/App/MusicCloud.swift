import Foundation
import Observation
import Security
import CryptoKit

/// A random library key belongs to this app's keychain access group. Devices
/// sharing iCloud Keychain can use the same library without a Bilibili login.
private enum MusicLibraryKey {
    static func load() throws -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "music.neon.library",
            kSecAttrAccount as String: "primary",
            kSecAttrSynchronizable as String: true
        ]
        var lookup = query
        lookup[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(lookup as CFDictionary, &result)
        if status == errSecSuccess, let data = result as? Data, data.count == 32 {
            return data.map { String(format: "%02x", $0) }.joined()
        }
        // Never generate a replacement if the keychain is locked or unavailable.
        guard status == errSecItemNotFound else { throw MusicCloudState.Failure.keychain }
        var bytes = [UInt8](repeating: 0, count: 32)
        guard SecRandomCopyBytes(kSecRandomDefault, 32, &bytes) == errSecSuccess else {
            throw MusicCloudState.Failure.keychain
        }
        var insert = query
        insert[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        insert[kSecValueData as String] = Data(bytes)
        let added = SecItemAdd(insert as CFDictionary, nil)
        guard added == errSecSuccess || added == errSecDuplicateItem else { throw MusicCloudState.Failure.keychain }
        guard SecItemCopyMatching(lookup as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data, data.count == 32 else { throw MusicCloudState.Failure.keychain }
        return data.map { String(format: "%02x", $0) }.joined()
    }
}

private final class MusicCloudTransport: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }

    static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.httpCookieStorage = nil
        config.urlCache = nil
        config.timeoutIntervalForRequest = 18
        return URLSession(configuration: config, delegate: MusicCloudTransport(), delegateQueue: nil)
    }()

    static func send(token: String, body: Data? = nil) async throws -> Data {
        typealias Failure = MusicCloudState.Failure
        var request = URLRequest(url: URL(string: "https://myfood.tuqingyu.xyz/api/music/state")!)
        request.httpMethod = body == nil ? "GET" : "PUT"
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        let (data, response) = try await session.data(for: request)
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200: return data
        case 400: throw Failure.invalid
        case 401: throw Failure.unauthorized
        case 409: throw Failure.stale
        case 413: throw Failure.size
        default: throw Failure.unavailable
        }
    }
}

@MainActor @Observable
final class MusicCloud {
    private typealias State = MusicCloudState
    private typealias Object = State.Object
    private typealias Failure = State.Failure
    private static var testing: Bool {
        // Simulator relaunches can lose their original test arguments.
        #if targetEnvironment(simulator)
        return true
        #else
        return MusicCloudState.isTestRun(ProcessInfo.processInfo.arguments)
        #endif
    }

    private(set) var status = "等待同步"
    private(set) var busy = false
    private(set) var generation = UUID()
    @ObservationIgnored private var delayed: Task<Void, Never>?
    @ObservationIgnored private var pending = false
    @ObservationIgnored private var retryDelay = 5
    @ObservationIgnored private var lastAcknowledged: Data?
    @ObservationIgnored weak var player: MusicPlayerModel?

    func schedule() {
        schedule(after: 2, force: false)
    }

    private func schedule(after seconds: Int, force: Bool) {
        guard !Self.testing, player != nil, delayed == nil else { return }
        delayed = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(seconds)) } catch { return }
            self?.delayed = nil
            self?.sync(force: force)
        }
    }

    func sync(force: Bool = true) {
        guard !Self.testing, player != nil else { return }
        if busy { pending = true; return }
        delayed?.cancel()
        delayed = nil
        busy = true
        Task {
            defer {
                busy = false
                if pending { pending = false; schedule() }
            }
            do {
                if !force, let lastAcknowledged, try State.data(capture()) == lastAcknowledged { return }
                status = "正在同步…"
                let token = try MusicLibraryKey.load()
                for attempt in 0...1 {
                    do {
                        try await reconcile(token: token)
                        retryDelay = 5
                        return
                    } catch Failure.stale where attempt == 0 { continue }
                }
            } catch {
                switch error {
                case Failure.size: status = "数据超过 8 MB，已保留本机和云端原有数据"; return
                case Failure.invalid: status = "数据格式异常，已暂停写入"; return
                case Failure.keychain: status = "钥匙串暂不可用"
                case Failure.unauthorized: status = "曲库密钥验证失败"
                case Failure.stale: status = "云端有新数据"
                case Failure.unavailable: status = "云服务暂不可用"
                default: status = "同步失败，已保留本机数据"
                }
                status += "，\(retryDelay) 秒后自动重试"
                schedule(after: retryDelay, force: true)
                retryDelay = min(300, retryDelay * 2)
            }
        }
    }

    private func capture() throws -> Object {
        try State.capture(tracks: LocalLibraryStore.synchronizedTracks())
    }

    private func reconcile(token: String) async throws {
        let response = try await MusicCloudTransport.send(token: token)
        guard let envelope = try JSONSerialization.jsonObject(with: response) as? Object,
              let rev = envelope["revision"] as? Int, rev >= 0,
              let remote = envelope["state"] as? Object, rev == 0 ? remote.isEmpty : remote["library"] is [Any]
        else { throw Failure.invalid }
        let local = try capture()
        let dir = URL.applicationSupportDirectory
        let fingerprint = SHA256.hash(data: Data(token.utf8)).prefix(12).map { String(format: "%02x", $0) }.joined()
        let file = dir.appendingPathComponent("music-base-\(fingerprint).json")
        var base = Object()
        if rev > 0, FileManager.default.fileExists(atPath: file.path) {
            guard let saved = try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? Object else {
                throw Failure.invalid
            }
            base = saved
        }
        let merged = rev == 0 ? local : try State.merged(local: local, remote: remote, base: base)
        let rows = try State.tracks(in: merged)
        let snapshot = try State.data(merged)
        if !State.equal(merged, remote) {
            let payload = try State.data(["revision": rev, "state": merged])
            guard payload.count <= 8 * 1024 * 1024 else { throw Failure.size }
            let receipt = try await MusicCloudTransport.send(token: token, body: payload)
            guard let ack = try JSONSerialization.jsonObject(with: receipt) as? Object,
                  ack["revision"] as? Int == rev + 1 else { throw Failure.invalid }
        }
        // If local edits raced the PUT, reconcile them against what we sent
        // so a deletion during the first upload cannot be resurrected.
        // Installing a remote edit rebuilds the player. Rebase any unsaved
        // seconds from the current item before replacing the local snapshot.
        if !State.equal(local, merged) { player?.checkpointPlayTime() }
        let current = try capture()
        if !State.equal(local, current) {
            let rebased = try State.merged(local: current, remote: merged, base: local)
            if !State.equal(current, rebased) { try install(rebased, tracks: State.tracks(in: rebased)) }
            pending = true
        } else if !State.equal(local, merged) {
            try install(merged, tracks: rows)
        }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try snapshot.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        lastAcknowledged = snapshot
        status = "已同步 · " + Date().formatted(date: .abbreviated, time: .standard)
    }

    private func install(_ state: Object, tracks: [DemoTrack]) throws {
        let previous = try LocalLibraryStore.synchronizedTracks()
        try LocalLibraryStore.replace(tracks)
        do { try State.restore(state) }
        catch {
            try LocalLibraryStore.replace(previous)
            throw error
        }
        player?.stopForProfileChange()
        generation = UUID()
    }
}
