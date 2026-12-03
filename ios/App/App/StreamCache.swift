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

    /// Total bytes the cache may hold before oldest-first eviction; the OS
    /// can purge Caches anyway, this just keeps one library from squatting.
    static let capacityBytes = 200 * 1024 * 1024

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

    static func store(_ data: Data, to destination: URL) {
        try? FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: destination, options: .atomic)
        evict()
    }

    /// Warms the cache from a freshly resolved CDN URL. The URL is signed
    /// and short-lived, so callers start this the moment resolve returns;
    /// a failed or partial download just leaves no file and the next play
    /// streams as before. Only a complete 200 response is stored.
    @discardableResult
    static func download(from remote: URL, headers: [String: String], to destination: URL) async -> Bool {
        var request = URLRequest(url: remote)
        for (key, value) in headers { request.setValue(value, forHTTPHeaderField: key) }
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse, http.statusCode == 200, !data.isEmpty
        else { return false }
        store(data, to: destination)
        return true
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

    /// Downloads management rows: one summary per cached track with its
    /// combined bytes, heaviest first (ties break by bvid so the order is
    /// deterministic). Unparsable entries contribute nothing. Pure so the
    /// core test layer pins the grouping.
    static func groupedSummaries(_ entries: [Entry]) -> [(bvid: String, bytes: Int)] {
        var totals: [String: Int] = [:]
        for entry in entries {
            guard let parsed = parsed(entry.name) else { continue }
            totals[parsed.bvid, default: 0] += entry.size
        }
        return totals.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
            .map { ($0.key, $0.value) }
    }

    /// Removes one cached file by its directory entry name (the per-row
    /// delete in the management sheet); unknown names are inert.
    static func remove(_ name: String) {
        let url = directory.appendingPathComponent(name, isDirectory: false)
        try? FileManager.default.removeItem(at: url)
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

    /// Smart Downloads cache readout: the bvids whose audio already sits on
    /// disk, extracted from file names of the shape bvid-cid.kind (BV ids
    /// are alphanumeric, so the last dash separates them). Pure so the core
    /// test layer can pin the .audio filter and the dash-splitting.
    static func cachedBvids(from entries: [Entry]) -> Set<String> {
        var bvids: Set<String> = []
        for entry in entries where entry.name.hasSuffix(".audio") {
            let stem = String(entry.name.dropLast(".audio".count))
            if let dash = stem.lastIndex(of: "-") { bvids.insert(String(stem[..<dash])) }
        }
        return bvids
    }

    /// Oldest-first eviction until the directory fits the cap. Returns the
    /// file names to delete, in deletion order. Pure so the core test layer
    /// can pin the ordering and the fits-already and single-oversize cases.
    static func evictionPlan(_ entries: [Entry], capBytes: Int) -> [String] {
        guard capBytes >= 0 else { return [] }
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
