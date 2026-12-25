import Foundation
import Observation

/// Never forward the Bilibili session or the short-lived bearer to a redirect target.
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

    static func send(_ route: String, method: String, token: String? = nil, body: Data? = nil) async throws -> Data {
        typealias Failure = MusicCloudState.Failure
        guard let url = URL(string: "https://myfood.tuqingyu.xyz/api/music/" + route) else { throw Failure.invalid }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
        let (data, response) = try await session.data(for: request)
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200: return data
        case 401: throw Failure.unauthorized
        case 409: throw Failure.stale
        case 413: throw Failure.size
        case 502: throw Failure.identity
        default: throw Failure.unavailable
        }
    }
}

@MainActor @Observable
final class MusicCloud {
    private typealias State = MusicCloudState
    private typealias Object = State.Object
    private typealias Failure = State.Failure
    private static let ownerKey = "music.activeUID"
    private static let enabledKey = "music.accountSync"
    private static let guest = "guest"
    private static var testing: Bool {
        let args = ProcessInfo.processInfo.arguments
        return args.contains("-autoSmoke") || args.contains("-autoTest")
    }

    private(set) var status = "扫码登录后自动同步"
    private(set) var busy = false
    private(set) var generation = UUID()
    private(set) var sameAccount = false
    private(set) var enabled = UserDefaults.standard.object(forKey: MusicCloud.enabledKey) as? Bool
        ?? CloudBackupKey.isDevicePlaySyncEnabled
    private(set) var owner = UserDefaults.standard.string(forKey: MusicCloud.ownerKey)
    @ObservationIgnored private var session: (mid: String, token: String)?
    @ObservationIgnored private var job: Task<Void, Never>?
    @ObservationIgnored private var delayed: Task<Void, Never>?
    @ObservationIgnored private var pending = false
    @ObservationIgnored private var epoch = UUID()
    @ObservationIgnored private var lastAcknowledged: Data?
    @ObservationIgnored weak var player: MusicPlayerModel?

    var linked: Bool { owner != nil && owner != Self.guest }
    private var scanned: Bool { UserDefaults.standard.bool(forKey: "music.confirmedQR") }

    func setEnabled(_ on: Bool) {
        enabled = on
        UserDefaults.standard.set(on, forKey: Self.enabledKey)
        if on { sync() }
        else { disconnect(); status = "已暂停云同步" }
    }

    func schedule() {
        guard !Self.testing, enabled, scanned, player != nil, BiliSessdataKey.value() != nil, delayed == nil else { return }
        delayed = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            self?.delayed = nil
            self?.sync(force: false)
        }
    }

    func signedIn() {
        disconnect()
        BiliDirectClient.shared.invalidateAccountMidCache()
        sync()
    }

    func sync(force: Bool = true) {
        guard !Self.testing, enabled, player != nil else { return }
        guard scanned else { status = "请扫码登录以连接云端"; return }
        guard let cookie = BiliSessdataKey.value() else { status = "请先扫码登录 B 站"; return }
        if busy { pending = true; return }
        busy = true
        let nonce = epoch
        job = Task {
            defer {
                if nonce == epoch {
                    busy = false
                    job = nil
                    if pending { pending = false; schedule() }
                }
            }
            do {
                if session == nil {
                    status = "正在验证 B 站账号…"
                    let raw = try await MusicCloudTransport.send("session", method: "POST",
                                                               body: State.data(["sessdata": cookie]))
                    try check(nonce, cookie)
                    guard let auth = try JSONSerialization.jsonObject(with: raw) as? Object,
                          let mid = auth["mid"] as? String, let value = Int64(mid), value > 0,
                          String(value) == mid, let token = auth["token"] as? String, !token.isEmpty
                    else { throw Failure.invalid }
                    try switchProfile(to: mid)
                    session = (mid, token)
                }
                guard let session, session.mid == owner else { throw Failure.identity }
                for attempt in 0...1 {
                    do {
                        try await reconcile(mid: session.mid, token: session.token, nonce: nonce,
                                            cookie: cookie, force: force || attempt > 0)
                        break
                    } catch Failure.stale where attempt == 0 { continue }
                }
            } catch {
                guard nonce == epoch, !Task.isCancelled else { return }
                switch error {
                case Failure.unauthorized:
                    if session != nil { session = nil; lastAcknowledged = nil; pending = true; status = "正在重新验证…" }
                    else { status = "B 站身份验证失败，请重新扫码" }
                case Failure.identity: status = "云端暂时无法验证 B 站身份，请稍后重试"
                case Failure.size: status = "数据超过 8 MB，未覆盖云端数据"
                case Failure.stale: status = "云端已更新，请重新同步"
                case Failure.invalid: status = "同步数据格式异常，已停止写入"
                case Failure.unavailable: status = "云服务不可用，请检查 Worker 部署与数据库"
                default: status = "同步失败，已保留本机数据，请检查网络后重试"
                }
            }
        }
    }

    private func check(_ nonce: UUID, _ cookie: String) throws {
        guard !Task.isCancelled, nonce == epoch, enabled, BiliSessdataKey.value() == cookie else {
            throw CancellationError()
        }
    }

    private func capture() throws -> Object {
        try State.capture(tracks: LocalLibraryStore.synchronizedTracks())
    }

    private func reconcile(mid: String, token: String, nonce: UUID, cookie: String, force: Bool) async throws {
        if !force, let lastAcknowledged, try State.data(capture()) == lastAcknowledged { return }
        status = "正在同步…"
        let response = try await MusicCloudTransport.send("state", method: "GET", token: token)
        try check(nonce, cookie)
        guard let envelope = try JSONSerialization.jsonObject(with: response) as? Object,
              envelope["mid"] as? String == mid, let rev = envelope["revision"] as? Int,
              let remote = envelope["state"] as? Object, rev == 0 || remote["library"] is [Any]
        else { throw Failure.invalid }
        let local = try capture()
        let base = try read("base", mid: mid)
        let merged = rev == 0 ? local : try State.merged(local: local, remote: remote, base: base)
        let rows = try State.tracks(in: merged)
        let snapshot = try State.data(merged)
        if !State.equal(merged, remote) {
            let payload = try State.data(["revision": rev, "state": merged])
            guard payload.count <= 8 * 1024 * 1024 else { throw Failure.size }
            let receipt = try await MusicCloudTransport.send("state", method: "PUT", token: token, body: payload)
            try check(nonce, cookie)
            guard let ack = try JSONSerialization.jsonObject(with: receipt) as? Object,
                  ack["mid"] as? String == mid, ack["revision"] as? Int == rev + 1 else { throw Failure.invalid }
        }
        // Local writes that raced the network must be included in the next pass.
        let current = try capture()
        if !State.equal(local, current) {
            pending = true
            status = "本机数据有更新，等待继续同步"
            return
        }
        if !State.equal(local, merged) { try install(merged, tracks: rows, preservingPlayback: true) }
        try write(snapshot, kind: "base", mid: mid)
        lastAcknowledged = snapshot
        status = "已同步 · " + Date().formatted(date: .abbreviated, time: .shortened)
    }

    private func disconnect() {
        epoch = UUID()
        delayed?.cancel(); delayed = nil
        job?.cancel(); job = nil
        busy = false
        pending = false
        if let token = session?.token {
            Task { _ = try? await MusicCloudTransport.send("session", method: "DELETE", token: token) }
        }
        session = nil
        lastAcknowledged = nil
    }

    func signOut() {
        disconnect()
        do {
            if !Self.testing, owner != nil { try switchProfile(to: Self.guest) }
            player?.cancelBiliSignOut()
            player?.signOutBiliCredentials()
            status = "已退出登录"
        } catch {
            status = "本机账号数据保存失败，未退出登录"
        }
    }

    private func switchProfile(to mid: String) throws {
        guard owner != mid else { return }
        // The first verified account adopts the existing device library exactly once.
        if let old = owner {
            try write(State.data(capture()), kind: "local", mid: old)
            let next = try read("local", mid: mid)
            try install(next, tracks: State.tracks(in: next))
        }
        owner = mid
        UserDefaults.standard.set(mid, forKey: Self.ownerKey)
    }

    private func install(_ state: Object, tracks: [DemoTrack], preservingPlayback: Bool = false) throws {
        let previous = try LocalLibraryStore.synchronizedTracks()
        try LocalLibraryStore.replace(tracks)
        do { try State.restore(state) }
        catch {
            try LocalLibraryStore.replace(previous)
            throw error
        }
        player?.stopForProfileChange()
        sameAccount = preservingPlayback
        generation = UUID()
    }

    private func file(_ kind: String, mid: String) throws -> URL {
        guard mid == Self.guest || Int64(mid) != nil else { throw Failure.invalid }
        return URL.applicationSupportDirectory.appendingPathComponent("music-\(kind)-\(mid).json")
    }

    private func read(_ kind: String, mid: String) throws -> Object {
        let url = try file(kind, mid: mid)
        guard FileManager.default.fileExists(atPath: url.path) else { return [:] }
        guard let object = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? Object else {
            throw Failure.invalid
        }
        return object
    }

    private func write(_ data: Data, kind: String, mid: String) throws {
        let url = try file(kind, mid: mid)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}
