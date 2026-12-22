import Foundation

/// Offline audio cache (YouTube Music's Smart Downloads spirit): the first
/// play streams through the loopback proxy and warms a disk copy in
/// Caches/streams; later plays of the same track serve the local file
/// directly. Audio only — video stays streamed, its files are an order of
/// magnitude larger. Foundation-only so the core test layer can compile and
/// exercise the eviction policy.
enum StreamCache {
    struct Entry {
        let name: String
        let size: Int
        let modified: Date
    }

    /// Total bytes the cache may hold before oldest-first eviction; the
    /// user's quota choice (200 MB by default, 0 = no cap). The OS can
    /// purge Caches anyway, this just keeps one library from squatting.
    static var capacityBytes: Int { LocalCacheQuotaStore.choice().bytes }

    static var directory: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("streams", isDirectory: true)
    }

    /// One file per (track, stream kind): the CDN URL is signed and rotates,
    /// so the identity has to come from the catalog row, not the remote path.
    static func fileURL(for bvid: String, cid: UInt64, kind: String) -> URL {
        directory.appendingPathComponent("\(bvid)-\(cid).\(kind)", isDirectory: false)
    }

    static func has(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    static func directoryEntries(includeDates: Bool = false) -> [Entry] {
        let keys: [URLResourceKey] = includeDates ? [.fileSizeKey, .contentModificationDateKey] : [.fileSizeKey]
        let keySet = Set(keys)
        let files = (try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: keys
        )) ?? []
        return files.compactMap { url in
            let values = try? url.resourceValues(forKeys: keySet)
            guard let size = values?.fileSize, size > 0 else { return nil }
            return Entry(name: url.lastPathComponent, size: size, modified: values?.contentModificationDate ?? .distantPast)
        }
    }

    static func totalBytes(_ entries: [Entry]) -> Int {
        entries.reduce(0) { $0 + $1.size }
    }

    /// "12.3 MB" style; deterministic so the core test layer pins it.
    static func formattedSize(_ bytes: Int) -> String {
        String(format: "%.1f MB", Double(bytes) / 1_048_576)
    }

    static func clearAll() {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: nil
        )) ?? []
        for url in files { try? FileManager.default.removeItem(at: url) }
    }

    /// The transfer leaves a temporary file. Only the cache owner may publish it.
    static func download(from remote: URL, headers: [String: String]) async -> URL? {
        var request = URLRequest(url: remote)
        for (key, value) in headers { request.setValue(value, forHTTPHeaderField: key) }
        guard let (file, response) = try? await URLSession.shared.download(for: request) else { return nil }
        let mime = response.mimeType?.lowercased() ?? ""
        guard !Task.isCancelled, (response as? HTTPURLResponse)?.statusCode == 200,
              !mime.hasPrefix("text/"), !mime.hasSuffix("/json"), !mime.hasSuffix("+json"),
              let size = try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > 0 else {
            try? FileManager.default.removeItem(at: file)
            return nil
        }
        return file
    }

    /// Match the exact selected media, preserving queue order and the per-pass limit.
    static func smartDownloadPlan<ID: Hashable>(liked: [ID], cached: Set<ID>,
                                                enabled: Bool, limit: Int) -> [ID] {
        guard enabled, limit > 0 else { return [] }
        var seen = cached
        var order: [ID] = []
        for id in liked where seen.insert(id).inserted {
            order.append(id)
            if order.count == limit { break }
        }
        return order
    }

    /// feat 275 队列暂停后恢复的纯函数门: 队列非空、未暂停且智能下载仍被允许才重踢排水循环。
    /// Three gates must all pass; the caller re-kicks the drain loop on true.
    static func shouldResumeDownloadQueue(queueCount: Int, paused: Bool, allowed: Bool) -> Bool {
        !paused && allowed && queueCount > 0
    }

    /// feat 291 下载失败重试的纯函数计划: 失败清单里既不在途排队、也未落盘的
    /// 条目按失败原顺序回队; 已在队列/已落盘的条目不重复回队, 失败清单自身的
    /// 重复也取首次提及。无上限——失败条目当初就是排队过的, 回队不该有新闸。
    /// Pure so the core test layer pins the retry surface.
    static func downloadRetryPlan<ID: Hashable>(failed: [ID], busy: Set<ID>) -> [ID] {
        var seen = busy
        var order: [ID] = []
        for id in failed where seen.insert(id).inserted {
            order.append(id)
        }
        return order
    }

    /// feat 351 自动重试的纯函数门: 单条失败是否值得排一次自动回队。尝试
    /// 计数在上限内、未被用户摘出、且行属喜欢的歌曲(feat 221 liked-only)
    /// 三门全过才排; 非喜欢的行自动回队只会把垃圾停进队列, 与手动重试的
    /// 停进行为一致。Pure so the core test layer pins the auto-retry surface.
    static func downloadAutoRetryPlan(attempts: Int, dismissed: Bool, liked: Bool,
                                      maxAttempts: Int) -> Bool {
        attempts <= maxAttempts && !dismissed && liked
    }

    /// feat 351 自动重试延迟: 指数退避, 第 n 次尝试等 base * 2^(n-1) 秒。
    /// n=1 即首次失败等 base; n=2 等 2*base, 逐级拉长。Pure so the core
    /// test layer pins the backoff curve.
    static func downloadAutoRetryDelay(attempt: Int, base: TimeInterval) -> TimeInterval {
        let exponent = max(0, attempt - 1)
        return base * pow(2, Double(exponent))
    }

    /// feat 351 自动重试上限: 每条目最多 2 次自动回队, 之后留待手动重试,
    /// 防死循环刷网络。
    static let downloadAutoRetryMaxAttempts = 2

    /// feat 351 自动重试基准延迟(秒): 首试 5s, 指数退避逐级翻倍; 烟测
    /// 探针临时调小加速级联, 用完还原。
    static var downloadAutoRetryBaseDelay: TimeInterval = 5

    /// feat 222 下载完成通知文案: 批下载收尾的人话 body, 与前台 toast 同一
    /// 真源——通知与 toast 不会漂移成两套措辞。零完成(失败面)返回 nil 留给
    /// 调用侧, 成功与部分成功面由纯函数出文案: 单行全成带题名, 多行全成
    /// 报计数, 部分成功报成败拆分。Pure so the core test layer pins the copy.
    static func downloadNotifyBody(finished: Int, total: Int, title: String?) -> String? {
        guard total > 0, finished > 0 else { return nil }
        if finished == total {
            if finished == 1 {
                return title.map { "已下载「\($0)」" } ?? "已下载 1 首"
            }
            return "已下载 \(finished) 首"
        }
        return "\(finished) 首已下载，\(total - finished) 首失败"
    }

    /// feat 224 缓存孤儿清理: 缓存里不在任何保留集合 (曲库/歌单/点赞/
    /// 队列/历史) 的 bvid 就是孤儿——按 bvid 判定不按 cid, 一个 bvid 的
    /// 所有缓存组同判 (清理侧按组逐删)。保序 + 重复保首现; 空保留集合
    /// 把全部缓存判为孤儿 (管理页调用侧总传真实 keep 集, 空集面交给
    /// 钉测钉语义)。Pure so the core test layer pins the gating and
    /// ordering.
    static func orphanCacheBvids(cached: [String], kept: Set<String>) -> [String] {
        var seen = Set<String>()
        var orphans: [String] = []
        for bvid in cached where !seen.contains(bvid) {
            seen.insert(bvid)
            if !kept.contains(bvid) { orphans.append(bvid) }
        }
        return orphans
    }

    /// Splits a cache filename into its identity parts, the inverse of
    /// fileURL(for:kind:): `<bvid>-<cid>.<kind>`. BV ids are alphanumeric,
    /// so the last dash separates them; anything the app didn't write
    /// yields nil and stays invisible to the management list while its
    /// bytes still count toward the totals. Pure so the core test layer
    /// pins the shape.
    static func parsed(_ name: String) -> (bvid: String, cid: UInt64, kind: String)? {
        guard let dot = name.lastIndex(of: ".") else { return nil }
        let kind = String(name[name.index(after: dot)...])
        let stem = String(name[..<dot])
        guard let dash = stem.lastIndex(of: "-"), dash != stem.startIndex else { return nil }
        let bvid = String(stem[..<dash])
        guard let cid = UInt64(stem[stem.index(after: dash)...]) else { return nil }
        return (bvid, cid, kind)
    }

    struct TrackID: Hashable {
        let bvid: String
        let cid: UInt64
    }

    struct TrackSummary: Identifiable {
        let id: TrackID
        let entries: [Entry]
        let bytes: Int
        /// feat 298 缓存时间档 (recent) 的排序键 = 组内最新文件时间; 295
        /// 左滑删除等其余消费面不看它。
        let modified: Date
    }

    static func groupedSummaries(_ entries: [Entry]) -> [TrackSummary] {
        var tracks: [TrackID: [Entry]] = [:]
        for entry in entries {
            guard let item = parsed(entry.name) else { continue }
            let id = TrackID(bvid: item.bvid, cid: item.cid)
            tracks[id, default: []].append(entry)
        }
        let summaries = tracks.map { id, files in
            TrackSummary(id: id, entries: files, bytes: totalBytes(files), modified: files.map(\.modified).max() ?? .distantPast)
        }
        return summaries.sorted { left, right in
            if left.bytes != right.bytes { return left.bytes > right.bytes }
            if left.id.bvid != right.id.bvid { return left.id.bvid < right.id.bvid }
            return left.id.cid < right.id.cid
        }
    }

    @discardableResult
    static func remove(_ name: String) -> Bool {
        let url = directory.appendingPathComponent(name, isDirectory: false)
        do {
            try FileManager.default.removeItem(at: url)
            return true
        } catch {
            return !has(url)
        }
    }

    /// Precache network gate (Smart Downloads' Wi-Fi-only option): the
    /// background pass runs only on a usable link, and when the policy is
    /// on, only on one the system doesn't flag as metered. Explicitly
    /// requested downloads never consult this. Pure so the core test
    /// layer pins the matrix.
    static func precacheAllowed(isExpensive: Bool, isConstrained: Bool, isAvailable: Bool, wifiOnly: Bool) -> Bool {
        guard isAvailable else { return false }
        guard wifiOnly else { return true }
        return !isExpensive && !isConstrained
    }

    static func cachedAudioCids(from entries: [Entry]) -> [String: Set<UInt64>] {
        var tracks: [String: Set<UInt64>] = [:]
        for entry in entries {
            guard let key = parsed(entry.name), key.kind == "audio" else { continue }
            tracks[key.bvid, default: []].insert(key.cid)
        }
        return tracks
    }

    /// Oldest-first eviction until the directory fits the cap. Returns the
    /// file names to delete, in deletion order. A cap of 0 means "no cap"
    /// (the 不限 quota choice) and is inert alongside negative caps. Pure so
    /// the core test layer can pin the ordering and the fits-already and
    /// single-oversize cases.
    static func evictionPlan(_ entries: [Entry], capBytes: Int) -> [String] {
        guard capBytes > 0 else { return [] }
        var total = entries.reduce(0) { $0 + $1.size }
        guard total > capBytes else { return [] }
        let sorted = entries.sorted { $0.modified < $1.modified }
        var doomed: [String] = []
        for entry in sorted {
            if total <= capBytes { break }
            doomed.append(entry.name)
            total -= entry.size
        }
        return doomed
    }

    /// feat 330 配额调整破坏面预演: 新上限下会被驱逐的文件折回不同曲目
    /// 行数——整组俱灭与部分驱逐 (双文件组只丢一头) 都算一行。计数给
    /// 确认弹窗讲真实销毁面 (284 CacheWipePrompt 同族), 快照回种撤销
    /// 只认库源行, 计数不设快照上界。Pure so the core test layer pins
    /// the ordered/partial/inert matrix.
    static func quotaChangeEvictionCount(entries: [Entry], newCapBytes: Int) -> Int {
        let doomed = Set(evictionPlan(entries, capBytes: newCapBytes))
        guard !doomed.isEmpty else { return 0 }
        var hit: Set<TrackID> = []
        for entry in entries where doomed.contains(entry.name) {
            guard let key = parsed(entry.name) else { continue }
            hit.insert(TrackID(bvid: key.bvid, cid: key.cid))
        }
        return hit.count
    }
}
