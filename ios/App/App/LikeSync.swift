import Foundation

/// Reads and writes are keyed by BV, so every part of a video shares one heart.
@MainActor
final class LikeSync {
    // Device-only outbox. Never replay a Bilibili mutation from another device.
    private static let pendingKey = "bilibili.pendingLikes"
    private let client: BiliDirectClient
    private let defaults: UserDefaults
    private var enabled: Bool
    private var desired: [String: Bool]
    private var edits: [String: Int] = [:]
    private var writer: Task<Void, Never>?
    private var reader: Task<Void, Never>?
    private var currentCheck: Task<Void, Never>?
    private var sweep: Task<Void, Never>?
    private var lastChecked: [String: Date] = [:]
    var onChange: (([BiliLiked.Row]) -> Void)?
    var onIssue: ((String?) -> Void)?
    var onWriteFailure: ((String) -> Void)?

    init(client: BiliDirectClient = .shared, defaults: UserDefaults = .standard,
         enabled: Bool = !MusicCloudState.isTestRun(ProcessInfo.processInfo.arguments)) {
        self.client = client
        self.defaults = defaults
        self.enabled = enabled
        desired = defaults.dictionary(forKey: Self.pendingKey) as? [String: Bool] ?? [:]
    }

    func cancel() {
        enabled = false
        reader?.cancel()
        currentCheck?.cancel()
        sweep?.cancel()
        writer?.cancel()
    }

    func resetSession() {
        let wasEnabled = enabled
        cancel()
        enabled = wasEnabled
        reader = nil
        currentCheck = nil
        sweep = nil
        writer = nil
        lastChecked.removeAll()
        edits.removeAll()
        desired.removeAll()
        persist()
        onIssue?(nil)
    }

    private func persist() {
        if desired.isEmpty { defaults.removeObject(forKey: Self.pendingKey) }
        else { defaults.set(desired, forKey: Self.pendingKey) }
    }

    var canWrite: Bool {
        !enabled || (BiliSessdataKey.value(defaults: defaults) != nil && BiliJctKey.value(defaults: defaults) != nil)
    }

    func enqueue(_ videos: [String], liked: Bool) {
        guard enabled, canWrite else { return }
        for id in videos where BiliIDConverter.aid(from: id) != nil {
            desired[id] = liked
            edits[id, default: 0] += 1
        }
        persist()
        resumeWrites()
    }

    private func resumeWrites() {
        guard enabled, canWrite, writer == nil, !desired.isEmpty else { return }
        writer = Task { [weak self] in await self?.drain() }
    }

    private func drain() async {
        defer { if !Task.isCancelled { writer = nil } }
        var retry = 0
        var stalled = Set<String>()
        while !Task.isCancelled, let (id, liked) = desired.first(where: { !stalled.contains($0.key) }) {
            do {
                let result = try await client.likeVideo(bvid: id, like: liked, defaults: defaults)
                guard !Task.isCancelled else { return }
                guard desired[id] == liked else { continue }
                if result == .notLoggedIn {
                    onWriteFailure?("请重新登录 B 站后同步点赞")
                    return
                }
                // A duplicate action may be rejected even though the server is
                // already in the requested state. Read it before reverting.
                var actual = liked
                if result == .rejected {
                    actual = try await client.hasLikedVideo(id, defaults: defaults)
                }
                guard !Task.isCancelled else { return }
                guard desired[id] == liked else { continue }
                desired[id] = nil
                persist()
                apply(id, liked: actual)
                if actual != liked { onWriteFailure?("B 站未接受操作，已恢复原点赞状态") }
                retry = 0
            } catch {
                guard !Task.isCancelled else { return }
                if retry == 0 { onWriteFailure?("点赞暂未同步，联网后自动重试") }
                if retry >= 2 {
                    stalled.insert(id)
                    retry = 0
                    continue
                }
                retry += 1
                try? await Task.sleep(for: .seconds(retry * 5))
                continue
            }
            if !desired.isEmpty { try? await Task.sleep(for: .milliseconds(500)) }
        }
    }

    private func apply(_ id: String, liked: Bool) {
        lastChecked[id] = Date()
        let changed = LocalLikeStore.isLiked(id, defaults: defaults) != liked
        if liked {
            if changed { LocalLikeStore.add([(id, nil)], defaults: defaults) }
            LocalLikeStore.markSynced([id], defaults: defaults)
        } else {
            if changed { LocalLikeStore.remove([id], defaults: defaults) }
            LocalLikeStore.dropSynced(id, defaults: defaults)
        }
        if changed { onChange?([]) }
    }

    /// A response from before a local tap must not overwrite its result.
    private func check(_ id: String) async throws {
        guard desired[id] == nil, BiliIDConverter.aid(from: id) != nil else { return }
        let version = edits[id]
        let previous = lastChecked[id]
        let liked = try await client.hasLikedVideo(id, defaults: defaults)
        guard !Task.isCancelled, version == edits[id], previous == lastChecked[id], desired[id] == nil else { return }
        apply(id, liked: liked)
    }

    func checkPlaying(_ id: String) {
        guard enabled, BiliSessdataKey.value(defaults: defaults) != nil else { return }
        currentCheck?.cancel()
        currentCheck = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            try? await self?.check(id)
        }
    }

    func refresh(known: [String]) async {
        guard enabled, BiliSessdataKey.value(defaults: defaults) != nil else { return }
        resumeWrites()
        if let reader { await reader.value; return }
        let pending = Set(desired.keys)
        let before = edits
        let task = Task { [weak self] in
            guard let self, !Task.isCancelled else { return }
            defer { if !Task.isCancelled { self.reader = nil } }
            var recent = Set<String>()
            do {
                let rows = try await client.likedVideos(defaults: defaults)
                guard !Task.isCancelled else { return }
                let previous = LocalLikeStore.ordered(defaults: defaults)
                let local = Set(previous)
                let accepted = rows.filter { row in
                    let id = row.bvid
                    guard !pending.contains(id), desired[id] == nil, edits[id] == before[id] else { return false }
                    // The space feed may lag a confirmed unlike. An individual
                    // status read can pick up a later re-like on the website.
                    if !local.contains(id), let last = lastChecked[id], Date().timeIntervalSince(last) < 60 {
                        return false
                    }
                    return true
                }
                recent = Set(accepted.map(\.bvid))
                let protected = previous.filter { desired[$0] == true || edits[$0] != before[$0] }
                let leading = protected + accepted.map(\.bvid)
                var seen = Set<String>()
                let merged = (leading + previous).filter { seen.insert($0).inserted }
                if merged != previous { defaults.set(merged, forKey: LocalLikeStore.storageKey) }
                LocalLikeStore.markSynced(recent, defaults: defaults)
                LocalLikeStore.upgradeTitles(accepted.map { ($0.bvid, $0.item.title) }, defaults: defaults)
                for id in recent { lastChecked[id] = Date() }
                onChange?(accepted)
                onIssue?(nil)
            } catch BiliDirectError.needLogin {
                if !Task.isCancelled { onIssue?("请重新登录 B 站以同步点赞") }
                return
            } catch {
                guard !Task.isCancelled else { return }
                onIssue?("暂时无法获取 B 站近期点赞，已保留本地记录")
            }
            // The space API can omit older likes or return a private list.
            // Reconcile known videos independently without blocking the UI.
            startSweep(LocalLikeStore.ordered(defaults: defaults) + known, skipping: recent)
        }
        reader = task
        await task.value
    }

    #if DEBUG
    func waitForSync() async {
        await writer?.value
        await reader?.value
        await sweep?.value
    }
    #endif

    private func startSweep(_ videos: [String], skipping recent: Set<String>) {
        guard sweep == nil else { return }
        var seen = recent
        let ids = videos.filter { seen.insert($0).inserted && BiliIDConverter.aid(from: $0) != nil }
        sweep = Task { [weak self] in
            guard let self else { return }
            defer { if !Task.isCancelled { self.sweep = nil } }
            var failures = 0
            for (index, id) in ids.enumerated() {
                guard !Task.isCancelled else { return }
                if let last = lastChecked[id] {
                    let interval: TimeInterval = LocalLikeStore.isLiked(id, defaults: defaults) ? 60 : 3600
                    if Date().timeIntervalSince(last) < interval { continue }
                }
                do {
                    try await check(id)
                    failures = 0
                } catch BiliDirectError.needLogin { return }
                catch {
                    failures += 1
                    if failures >= 2 { return }
                }
                if index + 1 < ids.count { try? await Task.sleep(for: .seconds(1)) }
            }
        }
    }
}
