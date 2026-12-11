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

    /// Snapshots the cache directory for stats displays; modified dates are
    /// not needed here and stale ones keep the compactMap cheap.
    static func directoryEntries() -> [Entry] {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: [.fileSizeKey]
        )) ?? []
        return files.compactMap { url in
            let values = try? url.resourceValues(forKeys: [.fileSizeKey])
            guard let size = values?.fileSize, size > 0 else { return nil }
            return Entry(name: url.lastPathComponent, size: size, modified: .distantPast)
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

    /// Publish the file after a complete download so playback never opens a partial file.
    @discardableResult
    static func download(from remote: URL, headers: [String: String], to destination: URL) async -> Bool {
        var request = URLRequest(url: remote)
        for (key, value) in headers { request.setValue(value, forHTTPHeaderField: key) }
        guard let (file, response) = try? await URLSession.shared.download(for: request) else { return false }
        let manager = FileManager.default
        defer { try? manager.removeItem(at: file) }
        let mime = response.mimeType?.lowercased() ?? ""
        guard !Task.isCancelled, (response as? HTTPURLResponse)?.statusCode == 200,
              !mime.hasPrefix("text/"), !mime.hasSuffix("/json"), !mime.hasSuffix("+json"),
              let size = try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > 0 else { return false }
        do {
            try manager.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
            try manager.moveItem(at: file, to: destination)
        } catch {
            return has(destination)
        }
        evict()
        return has(destination)
    }

    /// Smart Downloads worklist: liked tracks lead, recent history fills in,
    /// duplicates keep their first mention, and the list caps so a cold start
    /// can't hammer the CDN with a hundred resolves. Pure so the core test
    /// layer can pin the ordering, dedup and limit behavior.
    static func precacheOrder(liked: [String], recent: [String], limit: Int) -> [String] {
        guard limit > 0 else { return [] }
        var seen = Set<String>()
        var order: [String] = []
        for bvid in liked + recent where !seen.contains(bvid) {
            seen.insert(bvid)
            order.append(bvid)
            if order.count == limit { break }
        }
        return order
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
    }

    static func groupedSummaries(_ entries: [Entry]) -> [TrackSummary] {
        var tracks: [TrackID: [Entry]] = [:]
        for entry in entries {
            guard let item = parsed(entry.name) else { continue }
            let id = TrackID(bvid: item.bvid, cid: item.cid)
            tracks[id, default: []].append(entry)
        }
        let summaries = tracks.map { id, files in
            TrackSummary(id: id, entries: files, bytes: totalBytes(files))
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

    /// Re-run the eviction pass now; the quota picker calls this after a
    /// cap drop so the directory immediately fits the new choice instead
    /// of waiting for the next warm.
    static func enforceQuota() { evict() }

    private static func evict() {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey]
        )) ?? []
        let entries: [Entry] = files.compactMap { url in
            let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
            guard let size = values?.fileSize, size > 0 else { return nil }
            return Entry(name: url.lastPathComponent, size: size, modified: values?.contentModificationDate ?? .distantPast)
        }
        for name in evictionPlan(entries, capBytes: capacityBytes) {
            try? FileManager.default.removeItem(at: directory.appendingPathComponent(name))
        }
    }
}
