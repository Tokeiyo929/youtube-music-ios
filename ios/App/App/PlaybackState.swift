import Foundation

/// Repeat mode mirrors Apple Music's cycle: off → all → one. The String
/// raw value lets the persisted preference store spell it out.
enum RepeatMode: String { case off, all, one }

/// Search filter chips (YouTube Music's search filter row): the scope a
/// queue search matches under.
enum SearchScope: String, CaseIterable { case all, title, artist }

/// Version filter chips (the release-form extension of the queue search's
/// filter row): narrow the search hits to one release form — 官方MV/翻唱/
/// DJ版/现场 — or keep them all. The .mv/.cover/.live/.remix spellings are
/// TrackVersion's, so filtering and badge rendering stay in lockstep.
enum VersionFilter: String, CaseIterable { case all, mv, cover, live, remix }

/// Playlist sort keys (YouTube Music's playlist page "Sort by" menu).
enum PlaylistSortKey { case custom, title, artist, duration }

/// Track release form (YouTube Music's version badge): the catalog seed
/// classifies each row server-side (tests/fetch_space_catalog.py) and the
/// queue/history rows render it as a small pill after the title. The raw
/// spelling is the DB column's, so the two layers stay in lockstep.
enum TrackVersion: String {
    case mv, cover, live, remix

    /// Chinese pill label. mv still labels itself (官方MV) — the badge is
    /// the only place the release form is visible; the plain title alone
    /// doesn't carry it.
    var label: String {
        switch self {
        case .mv: return "官方MV"
        case .cover: return "翻唱"
        case .live: return "现场"
        case .remix: return "DJ版"
        }
    }

    /// Nil for empty/unknown raw values so unclassified tracks (radio
    /// additions, pre-badge caches) simply render no badge instead of a
    /// wrong one.
    init?(raw: String?) {
        guard let raw, !raw.isEmpty, let value = TrackVersion(rawValue: raw) else { return nil }
        self = value
    }
}

/// Sleep timer mirrors YouTube Music's overflow-menu item: pick a duration
/// or cancel, and the deadline pauses playback when it passes. Pure helpers
/// so the core test layer can pin the choices and the countdown text.
enum SleepTimer {
    static let choices: [Double] = [15, 30, 60, 90] // minutes

    /// "m:ss" remaining, nil once expired or unset. Rounds up so a fresh
    /// timer reads its full duration ("15:00", not "14:59").
    static func remainingText(deadline: Date?, now: Date) -> String? {
        guard let deadline else { return nil }
        let seconds = Int(deadline.timeIntervalSince(now).rounded(.up))
        guard seconds > 0 else { return nil }
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

struct PlaybackState {
    private(set) var progress: Double = 0
    private(set) var lyricIndex = 0
    private(set) var lyricOffset: Double = 0
    private(set) var isPlaying = false
    let duration: Double
    let lyricTimes: [Double]

    init(duration: Double, lyricTimes: [Double]) {
        self.duration = max(duration, 0.001)
        self.lyricTimes = lyricTimes.sorted()
    }

    mutating func play() { isPlaying = true }
    mutating func pause() { isPlaying = false }

    mutating func seek(progress: Double) {
        self.progress = min(max(progress, 0), 1)
        updateLyricIndex()
        if progress >= 1 { isPlaying = false }
    }

    /// Adopts the player's real elapsed time so progress reflects actual playback
    /// instead of a timer's assumption — a stalled stream keeps progress still.
    mutating func sync(seconds: Double) {
        guard seconds.isFinite, seconds >= 0 else { return }
        progress = min(seconds / duration, 1)
        updateLyricIndex()
        if progress >= 1 { isPlaying = false }
    }

    mutating func advance(by seconds: Double) {
        guard isPlaying else { return }
        let next = progress + max(seconds, 0) / duration
        progress = min(next, 1)
        updateLyricIndex()
        if progress >= 1 { isPlaying = false }
    }

    /// Lyrics timeline calibration (the 歌词提前/延后 nudge desynced LRC
    /// files need): a positive offset shifts every line later by that many
    /// seconds, negative earlier, clamped to ±10. The active index
    /// recomputes against the adjusted clock immediately.
    mutating func setLyricOffset(_ seconds: Double) {
        lyricOffset = min(max(seconds, -10), 10)
        updateLyricIndex()
    }

    private mutating func updateLyricIndex() {
        let seconds = progress * duration - lyricOffset
        lyricIndex = lyricTimes.lastIndex(where: { $0 <= seconds }) ?? 0
    }

    /// Pure end-of-track decision: which queue index to play when the active
    /// item finishes, or nil to stop. Repeat-one answers the same index —
    /// meaning restart in place, not a full reload. Manual skips wrap
    /// regardless; only the automatic advance consults the repeat mode.
    static func repeatAdvance(mode: RepeatMode, index: Int, count: Int) -> Int? {
        switch mode {
        case .one: return count > 0 ? index : nil
        case .all: return count > 0 ? (index + 1) % count : nil
        case .off: return index + 1 < count ? index + 1 : nil
        }
    }

    /// Queue drag-to-reorder (YouTube Music's Up Next). Replays the move over
    /// an index permutation so the now-playing row keeps its identity by
    /// position rather than bvid — duplicated tracks can't collide. Invalid
    /// selections leave the playing index untouched. Pure so the core test
    /// layer can pin it.
    static func movedPlayingIndex(count: Int, playing: Int, from source: IndexSet, to destination: Int) -> Int {
        guard count > 0, (0..<count).contains(playing) else { return playing }
        guard !source.isEmpty, destination >= 0, destination <= count, source.allSatisfy({ $0 < count }) else { return playing }
        let order = moved(Array(0..<count), from: source, to: destination)
        return order.firstIndex(of: playing) ?? playing
    }

    /// YouTube Music's "Play next": an index permutation moving `target` to
    /// directly after `playing`. The playing row keeps its identity by
    /// position like movedPlayingIndex. nil when the move is a no-op (the
    /// target already sits next, or it is the playing row) or invalid.
    static func playedNext(count: Int, playing: Int, target: Int) -> [Int]? {
        guard count > 1, (0..<count).contains(playing), (0..<count).contains(target),
              target != playing, target != playing + 1 else { return nil }
        var order = Array(0..<count)
        order.remove(at: target)
        // After removing target, `playing` sits at playing - 1 when target
        // was ahead of it, so the insertion point becomes playing either way.
        order.insert(target, at: target < playing ? playing : playing + 1)
        return order
    }

    /// YouTube Music's remove-from-queue: an index permutation dropping
    /// `target` while the playing row keeps its identity by position, like
    /// playedNext. nil when the removal is disallowed (the playing row) or
    /// invalid. Pure so the core test layer can pin it.
    static func removed(count: Int, playing: Int, target: Int) -> [Int]? {
        guard count > 1, (0..<count).contains(playing), (0..<count).contains(target),
              target != playing else { return nil }
        var order = Array(0..<count)
        order.remove(at: target)
        return order
    }

    /// Array.move(fromOffsets:toOffset:) reimplemented by hand: the compiler
    /// behind the core self test doesn't see that Foundation extension
    /// (run 8bbd04b, "[Int] has no member 'move'"), and the semantics are
    /// one documented paragraph — remove the selected block, then insert it
    /// at the offset in the post-removal collection. Invalid input is inert.
    static func moved<T>(_ items: [T], from source: IndexSet, to destination: Int) -> [T] {
        guard !source.isEmpty, destination >= 0, destination <= items.count,
              source.allSatisfy({ $0 < items.count }) else { return items }
        let sorted = source.sorted()
        var result = items
        let block = sorted.map { result[$0] }
        for index in sorted.reversed() { result.remove(at: index) }
        result.insert(contentsOf: block, at: min(destination, result.count))
        return result
    }

    /// Keeps the playing row's position after a catalog refresh: the queue
    /// is re-served by bvid, so the playing row maps by identity, not by
    /// slot. A track the fresh catalog no longer carries falls back to the
    /// old index clamped into range. Pure so the core test layer pins the
    /// mapping and the clamped-fallback cases.
    static func refreshedIndex(playingBvid: String, freshBvids: [String], fallback: Int) -> Int {
        if let index = freshBvids.firstIndex(of: playingBvid) { return index }
        return min(max(fallback, 0), max(freshBvids.count - 1, 0))
    }

    /// 自动连播 rows that outlive a catalog refresh: the related tracks
    /// aren't catalog rows, so the whole-queue replacement would evaporate
    /// them — these re-attach after the fresh queue in their original
    /// order. Pure so the core test layer pins the filter.
    static func radioExtras(currentBvids: [String], catalogBvids: [String], radioBvids: Set<String>) -> [String] {
        let catalogSet = Set(catalogBvids)
        return currentBvids.filter { radioBvids.contains($0) && !catalogSet.contains($0) }
    }

    /// YouTube Music's playlist duration line ("12 首 · 47 分钟"): the
    /// queue's aggregate length, hours split out once the total passes an
    /// hour and dropped entirely when the queue is shorter than a minute.
    /// Pure so the core test layer can pin the rounding and both splits.
    static func queueSummary(count: Int, totalSeconds: Double) -> String {
        guard count > 0 else { return "" }
        let minutes = Int((totalSeconds / 60).rounded())
        guard minutes > 0 else { return "\(count) 首" }
        let hours = minutes / 60
        let rest = minutes % 60
        if hours == 0 { return "\(count) 首 · \(rest) 分钟" }
        if rest == 0 { return "\(count) 首 · \(hours) 小时" }
        return "\(count) 首 · \(hours) 小时 \(rest) 分钟"
    }

    /// The append actions' confirmation (YTM's add-to-queue snackbar): the
    /// one honest line counting the rows an append lined up, nil so an
    /// empty append stays silent instead of toasting about nothing.
    /// Pure so the core test layer can pin the count and the silence.
    static func appendedToast(count: Int) -> String? {
        guard count > 0 else { return nil }
        return "已把 \(count) 首加入队列"
    }

    /// 播放倍速's offered speeds (YTM's playback speed menu). Pure data so
    /// the core test layer and the menu share one list.
    static let playbackSpeeds: [Double] = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]

    /// The speed chip's spelling ("0.5x" … "2x"): %g keeps whole numbers
    /// bare and every fractional step exact. Pure so the core test layer
    /// pins the label.
    static func playbackSpeedLabel(_ speed: Double) -> String {
        "\(String(format: "%g", speed))x"
    }

    /// Sleep-timer fade span: the loudness starts ramping down this many
    /// seconds before the deadline.
    static let sleepFadeSpan: Double = 30

    /// Sleep-timer fade curve: full loudness until `fadeSpan` seconds remain
    /// on the deadline, then a linear ramp to silence as it passes. The app
    /// applies this straight to the AVPlayers so the persisted volume never
    /// records the ramp-down. Pure so the core test layer can pin the curve.
    static func fadeVolume(secondsRemaining: Double, fadeSpan: Double) -> Double {
        guard fadeSpan > 0 else { return 1 }
        return min(max(secondsRemaining, 0), fadeSpan) / fadeSpan
    }

    /// The artist page's 热门 rows (YTM's artist-page popular tracks): rows
    /// with at least one play, ranked by play count descending, ties keeping
    /// the catalog order (Swift's sort is stable), capped at `limit`. Pure
    /// so the core test layer pins the ranking.
    static func popularTracks(_ rows: [(index: Int, plays: Int)], limit: Int) -> [Int] {
        rows.filter { $0.plays > 0 }
            .sorted { $0.plays > $1.plays }
            .prefix(limit)
            .map(\.index)
    }

    /// Next-track warmup (seamless transition): the queue row the repeat
    /// mode would advance to, minus rows whose audio already sits on disk
    /// and minus the wrap-onto-self cases (repeat-one, a one-row queue).
    /// nil means nothing to warm. Pure so the core test layer can pin the
    /// matrix.
    static func warmupTarget(bvids: [String], cids: [UInt64], playing: Int, mode: RepeatMode, cached: Set<String>) -> (bvid: String, cid: UInt64)? {
        guard bvids.count == cids.count,
              let next = repeatAdvance(mode: mode, index: playing, count: bvids.count),
              next != playing,
              !cached.contains(bvids[next]) else { return nil }
        return (bvids[next], cids[next])
    }

    /// Loading a local playlist into the playable queue: catalog indices in
    /// the playlist's own order, dropping bvids the catalog no longer
    /// carries and duplicate mentions. A catalog bvid repeated across rows
    /// keeps its first position. Pure so the core test layer pins the
    /// ordering.
    static func playlistOrder(catalogBvids: [String], wanted: [String]) -> [Int] {
        var positions: [String: Int] = [:]
        for (index, bvid) in catalogBvids.enumerated() where positions[bvid] == nil { positions[bvid] = index }
        var seen = Set<String>()
        return wanted.compactMap { bvid in
            guard let index = positions[bvid], !seen.contains(bvid) else { return nil }
            seen.insert(bvid)
            return index
        }
    }

    /// Chip text for one search scope: 全部 / 歌曲 / 艺人. Pure so the core
    /// test layer pins the spelling.
    static func searchScopeLabel(_ scope: SearchScope) -> String {
        switch scope {
        case .all: return "全部"
        case .title: return "歌曲"
        case .artist: return "艺人"
        }
    }

    /// Queue search under a filter chip: a blank or whitespace query passes
    /// every scope; otherwise the query must appear inside the chosen
    /// field, case- and diacritic-insensitively. A term spanning both
    /// fields matches neither. Pure so the core test layer pins the
    /// semantics — the unscoped path mirrors DemoTrack.matches.
    static func searchPasses(scope: SearchScope, title: String, artist: String, query: String) -> Bool {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return true }
        switch scope {
        case .all:
            return title.localizedCaseInsensitiveContains(trimmed)
                || artist.localizedCaseInsensitiveContains(trimmed)
        case .title:
            return title.localizedCaseInsensitiveContains(trimmed)
        case .artist:
            return artist.localizedCaseInsensitiveContains(trimmed)
        }
    }

    /// Chip text for one version filter: 全部 plus each TrackVersion's pill
    /// label. Pure so the core test layer pins the spelling.
    static func versionFilterLabel(_ filter: VersionFilter) -> String {
        switch filter {
        case .all: return "全部"
        case .mv: return TrackVersion.mv.label
        case .cover: return TrackVersion.cover.label
        case .live: return TrackVersion.live.label
        case .remix: return TrackVersion.remix.label
        }
    }

    /// Queue search under a version chip: 全部 passes every row; a release
    /// form keeps only rows classified as that form. An unclassified row
    /// (empty/unknown version, radio additions) never matches a specific
    /// form — it can only be surfaced by 全部. Pure so the core test layer
    /// pins the semantics.
    static func versionPasses(version: String, filter: VersionFilter) -> Bool {
        guard filter != .all else { return true }
        return TrackVersion(raw: version) == TrackVersion(rawValue: filter.rawValue)
    }

    /// 每日混合 (YTM's Daily Mix): a personal mix over the catalog built
    /// from local signals only — play counts (capped so one replayed
    /// track can't dominate), likes and listening recency — ranked by
    /// score, then rotated by the calendar-day seed so the order shifts
    /// daily without losing the ranking. Tracks never played, liked or
    /// recently heard score zero and stay out; a thumbs-downed track
    /// stays out however strong its other signals are ("不感兴趣" wins).
    /// Pure so the core test layer pins the scoring, the cap, the
    /// exclusions and the per-day rotation.
    static func dailyMix(counts: [String: Int], liked: Set<String>, disliked: Set<String>, recent: [String], catalogBvids: [String], daySeed: Int, limit: Int) -> [String] {
        var recency: [String: Int] = [:]
        for (index, bvid) in recent.enumerated() where recency[bvid] == nil { recency[bvid] = index }
        // The dislike filter stands alone: chaining it onto the scoring
        // pipeline pushed the whole expression over the type-check cliff
        // (run 47114325153).
        let candidates = catalogBvids.filter { !disliked.contains($0) }
        let scored = candidates
            .map { bvid -> (bvid: String, score: Int) in
                let count = min(max(counts[bvid] ?? 0, 0), 20)
                let like = liked.contains(bvid) ? 5 : 0
                let fresh = recency[bvid].map { max(0, 8 - $0) } ?? 0
                return (bvid, count + like + fresh)
            }
            .filter { $0.score > 0 }
            .sorted { $0.score != $1.score ? $0.score > $1.score : $0.bvid < $1.bvid }
        let picked = scored.prefix(max(limit, 0)).map(\.bvid)
        guard !picked.isEmpty else { return [] }
        let shift = daySeed % picked.count
        return Array(picked[shift...] + picked[..<shift])
    }

    /// YouTube Music's playlist "Sort by": display-only reordering of the
    /// playlist's catalog indices. Custom keeps the stored order untouched;
    /// title and artist sort case-insensitively ascending, duration sorts
    /// shortest-first, and ties keep the stored order (Swift's sort is
    /// stable). Pure so the core test layer pins each key's ordering.
    static func playlistSorted(_ rows: [(index: Int, title: String, artist: String, duration: Double)], key: PlaylistSortKey) -> [Int] {
        switch key {
        case .custom:
            return rows.map(\.index)
        case .title:
            return rows.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }.map(\.index)
        case .artist:
            return rows.sorted { $0.artist.localizedCaseInsensitiveCompare($1.artist) == .orderedAscending }.map(\.index)
        case .duration:
            return rows.sorted { $0.duration < $1.duration }.map(\.index)
        }
    }

    /// Playlist-page search (YTM's 在此播放列表中搜索): the displayed rows
    /// whose title or artist contains the query, case-insensitively, keeping
    /// the sort's order. Whitespace around the query is trimmed and an empty
    /// query passes every row through. Pure so the core test layer pins the
    /// matching.
    static func playlistFiltered(_ rows: [(index: Int, title: String, artist: String, duration: Double)], query: String) -> [(index: Int, title: String, artist: String, duration: Double)] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return rows }
        let needle = trimmed.lowercased()
        return rows.filter { $0.title.lowercased().contains(needle) || $0.artist.lowercased().contains(needle) }
    }

    /// Playlist share text (YTM's playlist share): a plain-text export —
    /// a 「name」 header line, then one numbered "title - artist" row per
    /// track. An empty list shares the header alone. Pure so the core
    /// test layer pins the layout.
    static func playlistShareText(name: String, rows: [(title: String, artist: String)]) -> String {
        let body = rows.enumerated().map { index, row in
            "\(index + 1). \(row.title) - \(row.artist)"
        }.joined(separator: "\n")
        return body.isEmpty ? "歌单「\(name)」" : "歌单「\(name)」\n" + body
    }

    /// One lyric line's share card (YTM's long-press-a-line share): the
    /// quoted line, then the track identity, then a "listen at m:ss" stamp
    /// so the recipient knows where in the song the line lands. Pure so
    /// the core test layer pins the layout. A blank line (instrumental
    /// markers) still shares — the stamp keeps the card self-explanatory.
    static func lyricShareText(line: String, track: String, artist: String, at seconds: Double) -> String {
        let stamp = String(format: "%d:%02d", Int(seconds) / 60, Int(seconds) % 60)
        var card = "♪ \(line)\n"
        card += "\n— \(track) · \(artist)\n"
        card += "\n（在 \(stamp) 收听）"
        return card
    }

    /// 热门 50 (YTM's Explore charts): the catalog's most-played tracks,
    /// ranked by play count descending with ties keeping catalog order,
    /// capped to the chart size. Tracks the queue never served (zero or
    /// negative counts) stay off the chart. Pure so the core test layer
    /// pins the ranking, the tie-break and the exclusions.
    static func hotChart(counts: [String: Int], catalogBvids: [String], limit: Int) -> [String] {
        let ranked = catalogBvids
            .enumerated()
            .filter { (counts[$1] ?? 0) > 0 }
            .sorted { left, right in
                let leftCount = counts[left.element] ?? 0
                let rightCount = counts[right.element] ?? 0
                if leftCount != rightCount { return leftCount > rightCount }
                // Equal counts keep catalog order via the index tie-break.
                return left.offset < right.offset
            }
            .map(\.element)
        return Array(ranked.prefix(max(limit, 0)))
    }

    /// 库的艺人 rows (YTM's library artists tab): distinct artist names
    /// in first-seen catalog order with their row counts; blank names stay
    /// out. Pure so the core test layer pins the grouping.
    static func artistGroups(artists: [String]) -> [(name: String, count: Int)] {
        var order: [String] = []
        var counts: [String: Int] = [:]
        for name in artists where !name.isEmpty {
            if counts[name] == nil { order.append(name) }
            counts[name, default: 0] += 1
        }
        return order.map { (name: $0, count: counts[$0] ?? 0) }
    }

    /// 库的专辑 rows (YTM's library albums tab): the same grouping over
    /// album names. Pure so the core test layer pins the grouping.
    static func albumGroups(albums: [String]) -> [(name: String, count: Int)] {
        artistGroups(artists: albums)
    }

    /// The album page's sibling rows (YTM's "more from the artist"): the
    /// same grouping with the page's own album folded out, matched
    /// case-insensitively like albumIndices so a differently cased twin
    /// still disappears. Pure so the core test layer pins the exclusion.
    static func otherAlbumGroups(albums: [String], excluding name: String) -> [(name: String, count: Int)] {
        albumGroups(albums: albums).filter {
            $0.name.localizedCaseInsensitiveCompare(name) != .orderedSame
        }
    }
}
