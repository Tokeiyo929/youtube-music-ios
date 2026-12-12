import Foundation

/// feat 117 从 MusicPlayerModel.swift 迁来: root navigation tabs
/// (YTM's bottom tab bar: 首页/搜索/曲库). The old library/search sheets
/// became tabs; the original presenting flags survive as computed bridges
/// so the smoke harness, menus, quick actions and widget commands keep
/// driving the same flags untouched. Foundation-only, so the split
/// sidebar's item list rides the core pin-test layer.
enum MusicTab: Hashable {
    case home, search, library
}

/// feat 117 iPad 分栏壳: regular 横向宽度把底部 tab 栏换成左侧侧栏——
/// 同一份 tab 清单的两种呈现, 行清单进 core 锁行序与字面量 (行序=
/// tab 序, 与底部 tab 栏同源), 壳只是呈现。
enum SplitSidebar {
    /// 行模型用 struct 不用具名元组: 键路径进不了元组成员
    /// (ForEach id: \.tab / map(\.title) 都过不了编译), 数组也不能 ==。
    struct Item {
        let tab: MusicTab
        let title: String
        let icon: String
    }

    /// 侧栏行清单, 顺序与底部 tab 栏一致。
    static let items: [Item] = [
        Item(tab: .home, title: "首页", icon: "house.fill"),
        Item(tab: .search, title: "搜索", icon: "magnifyingglass"),
        Item(tab: .library, title: "曲库", icon: "bookmark"),
    ]
}

/// Track model, the sample queue entry, and the remote catalog payload.
/// Kept in its own Foundation-only file so the swiftc core test layer can
/// compile and exercise the decoding logic (see tests/CorePlaybackTests.swift).
struct DemoTrack {
    let title: String
    let artist: String
    let album: String
    let artworkURL: URL
    let lyrics: [LyricLine]
    var bilibiliURL: URL
    let bvid: String
    let cid: UInt64
    let duration: Double
    /// Release form (TrackVersion's raw spelling) from the catalog seed;
    /// empty when unclassified, which renders no badge.
    let version: String
    /// 翻译歌词行 (YTM 的 lyrics translation),与 `lyrics` 逐行同 seconds
    /// 对齐;空数组 = 本曲无翻译,歌词页不渲染译文也不显示开关。
    let lyricsTranslation: [LyricLine]

    static let bilibiliSample = DemoTrack(
        title: "金玉良缘 DJ 降调版",
        artist: "守家老锤石",
        album: "国风大慢摇",
        artworkURL: URL(string: "https://images.unsplash.com/photo-1519608487953-e999c86e7455?w=1200&q=80")!,
        lyrics: [
            LyricLine(time: "0:00", text: "就算是天定的良缘"),
            LyricLine(time: "0:08", text: "也会有辛苦"),
            LyricLine(time: "0:16", text: "和错"),
            LyricLine(time: "0:24", text: "都不必太在乎"),
            LyricLine(time: "0:32", text: "为爱退让并不是输"),
            LyricLine(time: "0:40", text: "抓紧你的手走过"),
            LyricLine(time: "0:48", text: "我的朝朝暮暮")
        ],
        bilibiliURL: URL(string: "https://www.bilibili.com/video/BV1d6Et6WE8E")!,
        bvid: "BV1d6Et6WE8E",
        cid: 38935396652,
        duration: 181,
        version: "remix",
        // 内置中→英样例翻译:歌词翻译功能的数据流演示,时间戳与原文逐行
        // 相同,让 LyricsView 的 seconds 对齐在 smoke 03-lyrics 里可见。
        // 参数在 memberwise init 里按属性声明顺序排,跟在 version 之后。
        lyricsTranslation: [
            LyricLine(time: "0:00", text: "Even a match made in heaven"),
            LyricLine(time: "0:08", text: "brings its share of hardship"),
            LyricLine(time: "0:16", text: "and mistakes"),
            LyricLine(time: "0:24", text: "not worth fretting over"),
            LyricLine(time: "0:32", text: "Yielding for love is no defeat"),
            LyricLine(time: "0:40", text: "Grip your hand and walk through"),
            LyricLine(time: "0:48", text: "my every morning and night")
        ]
    )

    struct MediaID: Hashable {
        let bvid: String
        let cid: UInt64
    }

    var mediaID: MediaID { MediaID(bvid: bvid, cid: cid) }

    static func mergingCatalog(_ catalog: [DemoTrack], into queue: [DemoTrack], addingNewTracks: Bool) -> [DemoTrack] {
        let metadata = Dictionary(catalog.map { ($0.mediaID, $0) }, uniquingKeysWith: { first, _ in first })
        var updated = queue.map { metadata[$0.mediaID] ?? $0 }
        if addingNewTracks {
            var ids = Set(queue.map(\.mediaID))
            updated += catalog.filter { ids.insert($0.mediaID).inserted }
        }
        return updated
    }

}

/// Old queue snapshots can still carry the prototype's media URLs. Codable
/// ignores those keys because streams now resolve from bvid and cid.
extension DemoTrack: Codable {
    private enum CodingKeys: String, CodingKey { case title, artist, album, artworkURL, lyrics, lyricsTranslation, bilibiliURL, bvid, cid, duration, version }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        title = try c.decode(String.self, forKey: .title)
        artist = try c.decode(String.self, forKey: .artist)
        album = try c.decode(String.self, forKey: .album)
        // 历史 worker/缓存快照可能存 http:// 或 //i0.hdslb.com 形状; 统一升
        // https——ATS 拦明文 http, 不归一真机封面永远空, URLCache 也救不了。
        let picText = try c.decode(String.self, forKey: .artworkURL)
        artworkURL = BiliSearch.httpsPic(picText) ?? URL(string: picText) ?? LocalImportPlan.blankArtwork
        lyrics = try c.decode([LyricLine].self, forKey: .lyrics)
        // Pre-translation caches lack the key; decodeIfPresent keeps them
        // loading (one missing key must not sink the restored queue).
        lyricsTranslation = try c.decodeIfPresent([LyricLine].self, forKey: .lyricsTranslation) ?? []
        bilibiliURL = try c.decode(URL.self, forKey: .bilibiliURL)
        bvid = try c.decode(String.self, forKey: .bvid)
        cid = try c.decode(UInt64.self, forKey: .cid)
        duration = try c.decode(Double.self, forKey: .duration)
        // Pre-badge caches lack the key; decodeIfPresent keeps them loading
        // (the strict-decode lesson: one missing key must not sink the
        // whole restored queue into the sample fallback).
        version = try c.decodeIfPresent(String.self, forKey: .version) ?? ""
    }

}

/// Local playback tally: every on-device play of a track bumps its count in
/// UserDefaults, so the number survives relaunches and works with no network.
/// This is the user's own listening count, unrelated to bilibili's view
/// count; the server copy (POST /api/music/plays) mirrors it for cross-device
/// visibility. Kept here so the Foundation-only core test layer can exercise
/// it with an isolated defaults suite.
enum LocalPlayCounter {
    static let storageKey = "local_play_counts"

    static func count(for bvid: String, defaults: UserDefaults = .standard) -> Int {
        counts(defaults: defaults)[bvid] ?? 0
    }

    @discardableResult
    static func increment(bvid: String, defaults: UserDefaults = .standard) -> Int {
        var tally = counts(defaults: defaults)
        tally[bvid, default: 0] += 1
        defaults.set(tally, forKey: storageKey)
        return tally[bvid]!
    }

    /// Reads the whole tally defensively: entries written outside this type
    /// (or an older app version) must not sink unrelated keys.
    static func counts(defaults: UserDefaults = .standard) -> [String: Int] {
        let raw = defaults.object(forKey: storageKey) as? [String: Any] ?? [:]
        var tally: [String: Int] = [:]
        for (bvid, value) in raw {
            if let n = value as? Int { tally[bvid] = n }
            else if let n = value as? NSNumber { tally[bvid] = n.intValue }
        }
        return tally
    }
}

/// Listening stats (YouTube Music Recap spirit): pure aggregations over the
/// local play tally and history so the settings sheet can surface numbers,
/// and the core test layer can pin the ranking, the cap and the
/// activity-window count.
enum ListenStats {
    /// Most-played tracks, heaviest first; ties break by bvid so the order
    /// is deterministic; capped at `limit`.
    static func topTracks(_ tally: [String: Int], limit: Int) -> [(bvid: String, count: Int)] {
        guard limit > 0 else { return [] }
        return tally.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
            .prefix(limit)
            .map { (bvid: $0.key, count: $0.value) }
    }

    /// Whole-library plays.
    static func totalPlays(_ tally: [String: Int]) -> Int {
        tally.values.reduce(0, +)
    }

    /// Estimated listening minutes (YTM Recap's total-listening card):
    /// every play contributes its track's known duration, floored to whole
    /// minutes at the end so short tracks still add up. Tracks without a
    /// resolvable duration (never queued this session) contribute nothing
    /// rather than a guess, so the estimate never overstates.
    static func totalMinutes(_ tally: [String: Int], durations: [String: Double]) -> Int {
        let seconds = tally.reduce(0.0) { sum, entry in
            guard let duration = durations[entry.key], duration > 0, entry.value > 0 else { return sum }
            return sum + duration * Double(entry.value)
        }
        return Int(seconds / 60)
    }

    /// Distinct local calendar days with at least one play inside the
    /// trailing `window` days ending at `now`. History timestamps are
    /// epoch seconds; the calendar is injectable so tests pin exact days.
    static func activeDays(history: [String: Double], now: Date, window: Int, calendar: Calendar = .current) -> Int {
        guard window > 0 else { return 0 }
        let cutoff = now.addingTimeInterval(-Double(window) * 86400).timeIntervalSince1970
        var seen = Set<DateComponents>()
        for stamp in history.values where stamp >= cutoff {
            seen.insert(calendar.dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: stamp)))
        }
        return seen.count
    }

    /// Top artists aggregated over the play tally: each tally key resolves
    /// through the bvid→artist map, so plays of tracks the library no
    /// longer knows contribute nothing rather than an unknown-artist
    /// bucket. Heaviest first; ties break by name so the order stays
    /// deterministic across launches (same contract as topTracks).
    static func topArtists(_ tally: [String: Int], artists: [String: String]) -> [(name: String, count: Int)] {
        var sums: [String: Int] = [:]
        for (bvid, count) in tally where count > 0 {
            if let artist = artists[bvid] { sums[artist, default: 0] += count }
        }
        return sums.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
            .map { (name: $0.key, count: $0.value) }
    }
}

/// Local like set: YouTube Music's thumb toggles on and stays liked across
/// launches, stored as a bvid array in UserDefaults — the device-side mirror
/// of a playlist/likes service this client doesn't have yet. The array keeps
/// insertion order (newest like first, like the YTM likes page) and captures
/// a title snapshot per entry so the standalone liked-songs page can label
/// orphan rows. Kept here so the Foundation-only core test layer can
/// exercise it with an isolated defaults suite, exactly like
/// LocalPlayCounter.
enum LocalLikeStore {
    static let storageKey = "local_liked_bvids"
    static let titlesKey = "local_liked_titles"

    static func isLiked(_ bvid: String, defaults: UserDefaults = .standard) -> Bool {
        liked(defaults: defaults).contains(bvid)
    }

    /// 点赞落盘的纯函数：新键置顶、旧键原位保留(YTM 喜欢列表按点赞
    /// 时间倒序)。同构 LocalListenLater.upserting。
    static func upserting(_ bvid: String, into entries: [String]) -> [String] {
        guard !bvid.isEmpty else { return entries }
        return [bvid] + entries.filter { $0 != bvid }
    }

    /// 取消点赞的纯函数：缺席键原样返回，重放一次移出不炸不碰邻行，
    /// 同构 LocalListenLater.removing。
    static func removing(_ bvid: String, from entries: [String]) -> [String] {
        guard entries.contains(bvid) else { return entries }
        var entries = entries
        entries.removeAll { $0 == bvid }
        return entries
    }

    /// Flips the like and reports the new state. Entries written outside
    /// this type must not sink the rest, so the read is defensive too.
    /// Liking snapshots the title; unliking strips that row's snapshot —
    /// the two snapshot tables act independently, a missing one never
    /// drags the other down.
    @discardableResult
    static func toggle(_ bvid: String, title: String? = nil, defaults: UserDefaults = .standard) -> Bool {
        let entries = ordered(defaults: defaults)
        let wasLiked = entries.contains(bvid)
        let updated = wasLiked ? removing(bvid, from: entries) : upserting(bvid, into: entries)
        guard updated != entries else { return wasLiked }
        defaults.set(updated, forKey: storageKey)
        var titles = defaults.object(forKey: titlesKey) as? [String: String] ?? [:]
        if !wasLiked, let title, !title.isEmpty {
            titles[bvid] = title
            defaults.set(titles, forKey: titlesKey)
        } else if wasLiked, titles[bvid] != nil {
            titles[bvid] = nil
            defaults.set(titles, forKey: titlesKey)
        }
        return !wasLiked
    }

    /// 有序读：新赞在前，防御外界写坏的空串条目不落行。
    static func ordered(defaults: UserDefaults = .standard) -> [String] {
        (defaults.stringArray(forKey: storageKey) ?? []).filter { !$0.isEmpty }
    }

    static func liked(defaults: UserDefaults = .standard) -> Set<String> {
        Set(ordered(defaults: defaults))
    }

    /// 页面行阶梯：孤儿行回退点赞时捕获的标题，再退到裸 bvid，
    /// 同构 LocalListenLater.title(for:)。
    static func title(for bvid: String, defaults: UserDefaults = .standard) -> String {
        let titles = defaults.object(forKey: titlesKey) as? [String: String] ?? [:]
        let title = titles[bvid] ?? ""
        return title.isEmpty ? bvid : title
    }

    /// 清空(测试入口防御用)：条目与标题快照表一起走。
    static func clearAll(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
        defaults.removeObject(forKey: titlesKey)
    }
}

/// 本地歌曲别名（B 站投稿标题常乱，单曲可改个顺眼的名字）：a
/// bvid→alias dictionary overriding the displayed title everywhere the
/// row renders. Empty/trim-blank aliases and aliases identical to the
/// original title are removed instead of stored (净零), so a stray edit
/// never plants an empty row. Kept here so the Foundation-only core
/// test layer can exercise it with an isolated defaults suite, exactly
/// like LocalLikeStore.
enum LocalAliasStore {
    static let storageKey = "local_track_aliases"

    /// 缺席/空串条目统一读成 nil，外界写坏不落行。
    static func alias(for bvid: String, defaults: UserDefaults = .standard) -> String? {
        let alias = all(defaults: defaults)[bvid] ?? ""
        return alias.isEmpty ? nil : alias
    }

    /// 落盘：别名 trim 后为空或与原名相同 → 移除该键(净零)；其余
    /// 覆盖写入。返回生效后的别名（nil = 已移除/从未生效）。
    @discardableResult
    static func setAlias(_ alias: String, for bvid: String, original: String? = nil, defaults: UserDefaults = .standard) -> String? {
        let trimmed = alias.trimmingCharacters(in: .whitespacesAndNewlines)
        var aliases = all(defaults: defaults)
        if trimmed.isEmpty || trimmed == (original ?? "") {
            guard aliases[bvid] != nil else { return nil }
            aliases[bvid] = nil
            defaults.set(aliases, forKey: storageKey)
            return nil
        }
        aliases[bvid] = trimmed
        defaults.set(aliases, forKey: storageKey)
        return trimmed
    }

    /// 摘除别名：缺席键原样返回，重放一次不炸不落盘，同构
    /// LocalLikeStore.removing 的防御语义。
    static func removeAlias(for bvid: String, defaults: UserDefaults = .standard) {
        var aliases = all(defaults: defaults)
        guard aliases[bvid] != nil else { return }
        aliases[bvid] = nil
        defaults.set(aliases, forKey: storageKey)
    }

    static func all(defaults: UserDefaults = .standard) -> [String: String] {
        (defaults.object(forKey: storageKey) as? [String: String] ?? [:])
            .filter { !$0.key.isEmpty && !$0.value.isEmpty }
    }

    /// 清空(测试入口防御用)。
    static func clearAll(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
    }
}

/// 歌单自定义封面 (YouTube Music's playlist cover override): a
/// name→artwork-URL map that replaces the automatic collage of the
/// playlist's first rows. Trim-blank entries are removed instead of
/// stored (净零), so a stray edit never plants an empty row. Kept here
/// so the Foundation-only core test layer can exercise it with an
/// isolated defaults suite, exactly like LocalAliasStore.
enum LocalPlaylistCoverStore {
    static let storageKey = "local_playlist_covers"

    /// 缺席/空串条目统一读成 nil，外界写坏不落行。
    static func cover(for name: String, defaults: UserDefaults = .standard) -> URL? {
        let raw = all(defaults: defaults)[name] ?? ""
        return raw.isEmpty ? nil : URL(string: raw)
    }

    /// 落盘：URL 串 trim 后为空 → 移除该键(净零)；其余覆盖写入。
    /// 返回生效后的 URL 串（nil = 已移除/从未生效）。
    @discardableResult
    static func set(_ urlString: String, for name: String, defaults: UserDefaults = .standard) -> String? {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        var covers = all(defaults: defaults)
        if trimmed.isEmpty {
            guard covers[name] != nil else { return nil }
            covers[name] = nil
            defaults.set(covers, forKey: storageKey)
            return nil
        }
        covers[name] = trimmed
        defaults.set(covers, forKey: storageKey)
        return trimmed
    }

    /// 摘除自定义封面：缺席键原样返回，重放一次不炸不落盘，同构
    /// LocalAliasStore.removeAlias 的防御语义。
    static func remove(for name: String, defaults: UserDefaults = .standard) {
        var covers = all(defaults: defaults)
        guard covers[name] != nil else { return }
        covers[name] = nil
        defaults.set(covers, forKey: storageKey)
    }

    static func all(defaults: UserDefaults = .standard) -> [String: String] {
        (defaults.object(forKey: storageKey) as? [String: String] ?? [:])
            .filter { !$0.key.isEmpty && !$0.value.isEmpty }
    }

    /// 歌单改名的封面键迁移：旧名有封面 → 搬到新名（覆盖新名已有），
    /// 旧名没有 → 原样返回不落盘。renamePlaylist 每次都调用，所以
    /// 缺席键必须保持 no-op 而不是写空字典。
    static func renameCover(from oldName: String, to newName: String, defaults: UserDefaults = .standard) {
        var covers = all(defaults: defaults)
        guard let url = covers[oldName], !newName.isEmpty, newName != oldName else { return }
        covers[oldName] = nil
        covers[newName] = url
        defaults.set(covers, forKey: storageKey)
    }

    /// 清空(测试入口防御用)。
    static func clearAll(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
    }
}

/// Local dislikes (YouTube Music's thumbs-down): a bvid set marking
/// "不感兴趣" tracks — the daily mix drops them and pressing the thumb
/// on the playing track skips to the next. Kept here so the
/// Foundation-only core test layer can exercise it with an isolated
/// defaults suite, exactly like LocalLikeStore.
enum LocalDislikeStore {
    static let storageKey = "local_disliked_bvids"

    static func isDisliked(_ bvid: String, defaults: UserDefaults = .standard) -> Bool {
        disliked(defaults: defaults).contains(bvid)
    }

    /// Flips the dislike and reports the new state. Entries written
    /// outside this type must not sink the rest, so the read is
    /// defensive too — same shape as the like store.
    @discardableResult
    static func toggle(_ bvid: String, defaults: UserDefaults = .standard) -> Bool {
        var set = disliked(defaults: defaults)
        if set.contains(bvid) { set.remove(bvid) } else { set.insert(bvid) }
        defaults.set(Array(set), forKey: storageKey)
        return set.contains(bvid)
    }

    static func disliked(defaults: UserDefaults = .standard) -> Set<String> {
        Set(defaults.stringArray(forKey: storageKey) ?? [])
    }

    /// 点赞侧清踩用的定向清除：有踩才摘，缺席键原样返回不落盘。
    /// like 清踩绝不能走 toggle——翻转语义会给未踩行反加一踩
    /// （a0c2a6f 批量收藏路径已点名绕开，单行路径同坑）。
    @discardableResult
    static func clearing(_ bvid: String, defaults: UserDefaults = .standard) -> Bool {
        guard disliked(defaults: defaults).contains(bvid) else { return false }
        var set = disliked(defaults: defaults)
        set.remove(bvid)
        defaults.set(Array(set), forKey: storageKey)
        return true
    }
}

/// 屏蔽歌手（YouTube Music 的队列行长按 → 屏蔽歌手）：an artist-name
/// set — 自动推进跳过他们的队列行（手动切歌不受影响）。Kept here so
/// the Foundation-only core test layer can exercise it with an isolated
/// defaults suite, exactly like LocalDislikeStore.
enum LocalBlockedArtistStore {
    static let storageKey = "local_blocked_artists"

    static func isBlocked(_ name: String, defaults: UserDefaults = .standard) -> Bool {
        blockedArtists(defaults: defaults).contains(name)
    }

    /// Flips the block and reports the new state. Entries written outside
    /// this type must not sink the rest, so the read is defensive too —
    /// same shape as the dislike store.
    @discardableResult
    static func toggle(_ name: String, defaults: UserDefaults = .standard) -> Bool {
        var set = blockedArtists(defaults: defaults)
        if set.contains(name) { set.remove(name) } else { set.insert(name) }
        defaults.set(Array(set), forKey: storageKey)
        return set.contains(name)
    }

    static func blockedArtists(defaults: UserDefaults = .standard) -> Set<String> {
        Set(defaults.stringArray(forKey: storageKey) ?? [])
    }
}

/// 关注歌手（YouTube Music 的订阅频道 → 曲库"我的关注"筛选）：an
/// artist-name set — 曲库筛选只看他们的行、艺人页 chip 标记关注态。
/// 与屏蔽歌手同构（一个偏好集合，无顺序语义）。Kept here so the
/// Foundation-only core test layer can exercise it with an isolated
/// defaults suite, exactly like LocalBlockedArtistStore.
enum LocalFollowedArtistStore {
    static let storageKey = "local_followed_artists"

    static func isFollowing(_ name: String, defaults: UserDefaults = .standard) -> Bool {
        followedArtists(defaults: defaults).contains(name)
    }

    /// Flips the follow and reports the new state. Entries written outside
    /// this type must not sink the rest, so the read is defensive too —
    /// same shape as the block store.
    @discardableResult
    static func toggle(_ name: String, defaults: UserDefaults = .standard) -> Bool {
        var set = followedArtists(defaults: defaults)
        if set.contains(name) { set.remove(name) } else { set.insert(name) }
        defaults.set(Array(set), forKey: storageKey)
        return set.contains(name)
    }

    static func followedArtists(defaults: UserDefaults = .standard) -> Set<String> {
        Set(defaults.stringArray(forKey: storageKey) ?? [])
    }
}

/// 弹幕关键词屏蔽（Bilibili 弹幕设置抽屉的屏蔽词列表）：UserDefaults 里的
/// 有序词表，模型上镜像一份让 SwiftUI 可观察。顺序有意义——抽屉按最新
/// 在前展示 chip，与站上一致；列表设上限防失控增长。
enum LocalDanmakuKeywordStore {
    static let storageKey = "local_danmaku_keywords"
    static let limit = 50

    static func keywords(defaults: UserDefaults = .standard) -> [String] {
        defaults.stringArray(forKey: storageKey) ?? []
    }

    /// 头插一个 trim 过、去重的词。空白词忽略（既不匹配任何弹幕，也会
    /// 渲染成死 chip）；重复添加幂等而不是出第二个 chip。
    @discardableResult
    static func add(_ word: String, defaults: UserDefaults = .standard) -> Bool {
        let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        var words = keywords(defaults: defaults)
        guard !words.contains(trimmed) else { return false }
        words.insert(trimmed, at: 0)
        if words.count > limit { words = Array(words.prefix(limit)) }
        defaults.set(words, forKey: storageKey)
        return true
    }

    static func remove(_ word: String, defaults: UserDefaults = .standard) {
        var words = keywords(defaults: defaults)
        words.removeAll { $0 == word }
        defaults.set(words, forKey: storageKey)
    }
}

/// feat 168 弹幕发送者屏蔽（Bilibili 弹幕列表长按 → 屏蔽发送者）：a
/// sender-ID set — no order semantics, unlike the keyword list's newest-
/// first chips, so it mirrors LocalBlockedArtistStore's shape instead.
/// Kept here so the Foundation-only core test layer can exercise it with
/// an isolated defaults suite, exactly like the sibling preference sets.
enum LocalDanmakuBlockedSenderStore {
    static let storageKey = "local_danmaku_blocked_senders"

    static func isBlocked(_ sender: String, defaults: UserDefaults = .standard) -> Bool {
        blockedSenders(defaults: defaults).contains(sender)
    }

    /// Flips the block and reports the new state. Entries written outside
    /// this type must not sink the rest, so the read is defensive too —
    /// same shape as the block-artist store.
    @discardableResult
    static func toggle(_ sender: String, defaults: UserDefaults = .standard) -> Bool {
        var set = blockedSenders(defaults: defaults)
        if set.contains(sender) { set.remove(sender) } else { set.insert(sender) }
        defaults.set(Array(set), forKey: storageKey)
        return set.contains(sender)
    }

    static func blockedSenders(defaults: UserDefaults = .standard) -> Set<String> {
        Set(defaults.stringArray(forKey: storageKey) ?? [])
    }
}

/// Older playlists contain bare video IDs. A CID suffix records an exact part.
struct PlaylistTrackReference {
    let bvid: String
    let cid: UInt64?

    init(bvid: String, cid: UInt64? = nil) {
        self.bvid = bvid
        self.cid = Self.validVideoID(bvid) ? cid.flatMap { $0 == 0 ? nil : $0 } : nil
    }

    init?(_ key: String) {
        let fields = key.split(separator: "#", omittingEmptySubsequences: false)
        guard let first = fields.first, !first.isEmpty else { return nil }
        if fields.count == 1 {
            self.init(bvid: String(first))
        } else {
            guard fields.count == 2, fields[1].hasPrefix("cid="),
                  Self.validVideoID(String(first)),
                  let cid = UInt64(fields[1].dropFirst(4)), cid != 0 else { return nil }
            self.init(bvid: String(first), cid: cid)
        }
    }

    private static func validVideoID(_ id: String) -> Bool {
        !id.isEmpty && id.utf8.allSatisfy { (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) }
    }

    var key: String { cid.map { "\(bvid)#cid=\($0)" } ?? bvid }

    func exportURL(_ url: URL) -> String {
        guard let cid, var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url.absoluteString
        }
        components.fragment = "cid=\(cid)"
        return components.string ?? url.absoluteString
    }
}

/// Local playlists (YouTube Music's Save to playlist): named bvid lists in
/// UserDefaults — the device-side stand-in for a playlists service this
/// client doesn't have yet. Kept here so the Foundation-only core test
/// layer can exercise the CRUD with an isolated defaults suite, exactly
/// like LocalLikeStore.
enum LocalPlaylistStore {
    static let storageKey = "local_playlists"

    /// Named lists, pinned ones leading (PinnedPlaylistStore, feat 70's
    /// 置顶) with both groups name-ascending so every menu shows the same
    /// order. Stale pin names that no longer match a list are ignored
    /// here, so the order never invents rows. Entries written outside
    /// this type (or by an older version) must not sink unrelated keys,
    /// so the read stays defensive like the tally.
    static func playlists(defaults: UserDefaults = .standard) -> [(name: String, bvids: [String])] {
        let lists = dictionary(defaults: defaults)
        let pins = Set(PinnedPlaylistStore.pinnedNames(defaults: defaults))
        let ordered = lists.keys.sorted { $0 < $1 }
        return (ordered.filter { pins.contains($0) } + ordered.filter { !pins.contains($0) })
            .map { (name: $0, bvids: lists[$0]!) }
    }

    /// Creates an empty list; an existing or blank name is inert so a
    /// double-tap on 新建 never wipes a filled list.
    static func create(_ name: String, defaults: UserDefaults = .standard) {
        var lists = dictionary(defaults: defaults)
        guard !name.isEmpty, lists[name] == nil else { return }
        lists[name] = []
        defaults.set(lists, forKey: storageKey)
    }

    /// feat 136 合集存为歌单：把合集标题落成歌单名时，重名绝不能静默
    /// 并进既有表（create 的双击防抖语义在这个场景是陷阱——save-as-new
    /// 会把整条合集追加到同名旧歌单尾部）。第一次冲突起带 " (n)" 后缀
    /// 找第一个空位；base 空闲或空白（空白原样返回，调用方自守）则不动。
    static func uniqueName(for base: String, existing: Set<String>) -> String {
        let trimmed = base.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !existing.contains(trimmed) else {
            var n = 2
            while existing.contains("\(trimmed) (\(n))") { n += 1 }
            return "\(trimmed) (\(n))"
        }
        return trimmed
    }

    static func delete(_ name: String, defaults: UserDefaults = .standard) {
        var lists = dictionary(defaults: defaults)
        lists.removeValue(forKey: name)
        defaults.set(lists, forKey: storageKey)
        // Dropping a list also drops its pin, so the pin set never
        // outlives the names it refers to. The fav subscription (feat 76)
        // drops with it for the same reason — a deleted list must not
        // keep pulling pages on every sync pass.
        if PinnedPlaylistStore.isPinned(name, defaults: defaults) {
            PinnedPlaylistStore.toggle(name, defaults: defaults)
        }
        if let sub = LocalFavSubStore.binding(for: name, defaults: defaults) {
            LocalFavSubStore.remove(sub.fid, defaults: defaults)
        }
        // The group binding (feat 80) dies with the list for the same
        // reason — a deleted list must not keep anchoring a group block.
        LocalPlaylistGroupStore.unassign(name, defaults: defaults)
        // The description (feat 85) dies with the list too — a deleted
        // list must not keep writing prose under a dead name.
        LocalPlaylistDescriptionStore.delete(name, defaults: defaults)
    }

    /// Renames a list, keeping its tracks (YTM's playlist edit). The
    /// target is trimmed, and a blank or already-taken one is inert so a
    /// rename can never collide with, wipe, or strand a list under an
    /// all-whitespace name (the source is removed, so a whitespace target
    /// would orphan its tracks); an unknown source is inert too. Renaming
    /// onto the source itself falls through the taken-target guard and
    /// leaves the store untouched.
    static func rename(from oldName: String, to newName: String, defaults: UserDefaults = .standard) {
        var lists = dictionary(defaults: defaults)
        let target = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let bvids = lists[oldName], !target.isEmpty, lists[target] == nil else { return }
        lists.removeValue(forKey: oldName)
        lists[target] = bvids
        defaults.set(lists, forKey: storageKey)
        // A pinned list keeps its seat through a rename: the pin moves to
        // the new name in the same flow (the taken-target guard above
        // already rules out renaming onto itself). A fav subscription
        // (feat 76) moves with it too — the binding's next sync pass must
        // append into the list under its new name, not fold out.
        if PinnedPlaylistStore.isPinned(oldName, defaults: defaults) {
            PinnedPlaylistStore.toggle(target, defaults: defaults)
            PinnedPlaylistStore.toggle(oldName, defaults: defaults)
        }
        if let sub = LocalFavSubStore.binding(for: oldName, defaults: defaults) {
            LocalFavSubStore.record(fid: sub.fid, playlistName: target, defaults: defaults)
        }
        // The group binding (feat 80) moves with the list, so the renamed
        // list keeps its group seat under the new name.
        if let group = LocalPlaylistGroupStore.group(for: oldName, defaults: defaults) {
            LocalPlaylistGroupStore.assign(target, to: group, defaults: defaults)
            LocalPlaylistGroupStore.unassign(oldName, defaults: defaults)
        }
        // The description (feat 85) moves with the list too — a renamed
        // list keeps its prose instead of losing it to the name change.
        LocalPlaylistDescriptionStore.move(from: oldName, to: target, defaults: defaults)
    }

    /// Toggles one track's membership: present entries drop out, absent
    /// ones join. Returns whether the track ended up in the list.
    @discardableResult
    static func toggle(bvid: String, name: String, defaults: UserDefaults = .standard) -> Bool {
        var lists = dictionary(defaults: defaults)
        var bvids = lists[name] ?? []
        if let index = bvids.firstIndex(of: bvid) {
            bvids.remove(at: index)
        } else {
            bvids.append(bvid)
        }
        lists[name] = bvids
        defaults.set(lists, forKey: storageKey)
        return bvids.contains(bvid)
    }

    static func contains(bvid: String, name: String, defaults: UserDefaults = .standard) -> Bool {
        dictionary(defaults: defaults)[name]?.contains(bvid) ?? false
    }

    /// Bulk append (the save-the-queue flow): joins only the tracks the
    /// list lacks, keeping the given order, so re-saving the same queue
    /// stays idempotent. Blank tracks and blank names are inert; a list
    /// that does not exist is inert — callers create it first. Returns
    /// how many tracks actually joined.
    @discardableResult
    static func append(bvids: [String], name: String, identity: (String) -> String = { $0 },
                       defaults: UserDefaults = .standard) -> Int {
        var lists = dictionary(defaults: defaults)
        guard !name.isEmpty, var joined = lists[name] else { return 0 }
        var seen = Set(joined.map(identity))
        let additions = bvids.filter { !$0.isEmpty && seen.insert(identity($0)).inserted }
        guard !additions.isEmpty else { return 0 }
        joined += additions
        lists[name] = joined
        defaults.set(lists, forKey: storageKey)
        return additions.count
    }

    /// Move the visible songs among their original slots in the saved list.
    static func reorder(name: String, visibleBvids: Set<String>, from source: IndexSet, to destination: Int,
                        identity: (String) -> String = { $0 }, defaults: UserDefaults = .standard) {
        var lists = dictionary(defaults: defaults)
        guard var bvids = lists[name] else { return }
        let slots = bvids.indices.filter { visibleBvids.contains(bvids[$0]) }
        let visibleKeys = slots.map { bvids[$0] }
        let entriesByID = Dictionary(grouping: visibleKeys, by: identity)
        var seen = Set<String>()
        let visible = visibleKeys.map(identity).filter { seen.insert($0).inserted }
        let moved = PlaybackState.moved(visible, from: source, to: destination)
        guard moved != visible else { return }
        let movedKeys = moved.flatMap { entriesByID[$0] ?? [] }
        for (slot, key) in zip(slots, movedKeys) { bvids[slot] = key }
        lists[name] = bvids
        defaults.set(lists, forKey: storageKey)
    }

    /// Batch removal (the playlist multi-select's 移除): drops every
    /// selected track from the list in one store write, keeping the
    /// remaining order intact. An unknown list, an empty selection, or a
    /// selection nothing matches are all inert. Returns how many entries
    /// actually left, for the toast.
    @discardableResult
    static func remove(bvids: Set<String>, name: String, defaults: UserDefaults = .standard) -> Int {
        var lists = dictionary(defaults: defaults)
        guard !name.isEmpty, var joined = lists[name], !bvids.isEmpty else { return 0 }
        let before = joined.count
        joined.removeAll { bvids.contains($0) }
        guard joined.count != before else { return 0 }
        lists[name] = joined
        defaults.set(lists, forKey: storageKey)
        return before - joined.count
    }

    /// Dedupe one list (feat 98's 歌单去重 menu action): keeps each track's
    /// first occurrence and drops later repeats in one store write, so the
    /// remaining order is the deduped original order. An unknown list or
    /// a blank name is inert; a list with no repeats is inert too — the
    /// write only lands when something actually left. Returns how many
    /// rows left, for the toast (the same deduplicationToast the queue
    /// sheet uses).
    @discardableResult
    static func deduplicate(_ name: String, identity: (String) -> String = { $0 },
                            defaults: UserDefaults = .standard) -> Int {
        var lists = dictionary(defaults: defaults)
        guard !name.isEmpty, var joined = lists[name] else { return 0 }
        let plan = PlaybackState.playlistDeduplicationPlan(bvids: joined.map(identity))
        guard !plan.isEmpty else { return 0 }
        joined = joined.indices.filter { !plan.contains($0) }.map { joined[$0] }
        lists[name] = joined
        defaults.set(lists, forKey: storageKey)
        return plan.count
    }

    /// Merges one list into another (the 歌单合并 flow): joins every
    /// source track the target lacks, in source order, and drops the
    /// source in the same write when asked. Blank names, unknown
    /// endpoints and a self-merge are inert; blank tracks are skipped
    /// like append. Returns how many tracks actually joined, for the
    /// toast.
    @discardableResult
    static func merge(from source: String, into target: String, deleteSource: Bool, identity: (String) -> String = { $0 },
                      defaults: UserDefaults = .standard) -> Int {
        var lists = dictionary(defaults: defaults)
        guard !source.isEmpty, !target.isEmpty, source != target,
              let moving = lists[source], var joined = lists[target] else { return 0 }
        var seen = Set(joined.map(identity))
        let additions = moving.filter { !$0.isEmpty && seen.insert(identity($0)).inserted }
        joined += additions
        lists[target] = joined
        if deleteSource {
            lists.removeValue(forKey: source)
            // The consumed source's pin dies with it; the target keeps
            // whatever pin state it already had.
            if PinnedPlaylistStore.isPinned(source, defaults: defaults) {
                PinnedPlaylistStore.toggle(source, defaults: defaults)
            }
            // The consumed source's group binding dies with it too (feat
            // 80) — a merged-away list must not keep anchoring a block.
            LocalPlaylistGroupStore.unassign(source, defaults: defaults)
            // The consumed source's description (feat 85) dies with it for
            // the same reason — the target keeps whatever prose it had.
            LocalPlaylistDescriptionStore.delete(source, defaults: defaults)
        }
        defaults.set(lists, forKey: storageKey)
        return additions.count
    }

    private static func dictionary(defaults: UserDefaults) -> [String: [String]] {
        let raw = defaults.object(forKey: storageKey) as? [String: Any] ?? [:]
        var lists: [String: [String]] = [:]
        for (name, value) in raw {
            if let bvids = value as? [String] { lists[name] = bvids }
        }
        return lists
    }
}

/// Playlist pin flags (feat 70's 置顶): a separate key so the playlist
/// dictionary's [name: bvids] shape — and with it every backup and
/// restore path — stays untouched. The pinned group keeps name-ascending
/// order like the rest, so a read through LocalPlaylistStore.playlists
/// shows one consistent order everywhere. A blank name is inert, and
/// LocalPlaylistStore's delete/rename/merge keep this set in step with
/// the lists it refers to.
enum PinnedPlaylistStore {
    static let storageKey = "local_playlist_pins"

    /// Toggles one list's pin: pinned entries drop out (returns false),
    /// unpinned ones join (returns true). Blank names are inert.
    @discardableResult
    static func toggle(_ name: String, defaults: UserDefaults = .standard) -> Bool {
        var pins = pinnedNames(defaults: defaults)
        if let index = pins.firstIndex(of: name) {
            pins.remove(at: index)
            defaults.set(pins, forKey: storageKey)
            return false
        }
        guard !name.isEmpty else { return false }
        pins.append(name)
        defaults.set(pins, forKey: storageKey)
        return true
    }

    static func isPinned(_ name: String, defaults: UserDefaults = .standard) -> Bool {
        pinnedNames(defaults: defaults).contains(name)
    }

    static func pinnedNames(defaults: UserDefaults = .standard) -> [String] {
        defaults.stringArray(forKey: storageKey) ?? []
    }
}

/// Speed dial tiles (feat 153, YTM's home Speed dial): the pinned
/// playlists surfaced as quick-launch tiles at the top of the home page.
/// A pure read over the lists the caller already resolved — the UI passes
/// LocalPlaylistStore.playlists() and PinnedPlaylistStore.isPinned — so
/// the Foundation-only core test layer can pin every rule with literal
/// fixtures. Rules: only pinned lists become tiles, an empty list has
/// nothing to start so it never renders, tile order follows the caller's
/// (pinned leading, name-ascending), and the strip caps at YTM Speed
/// dial's full rack of eight tiles.
struct SpeedDialTile: Equatable {
    let name: String
    let trackCount: Int
}

enum SpeedDialPlan {
    static let tileLimit = 8

    static func tiles(
        playlists: [(name: String, bvids: [String])],
        isPinned: (String) -> Bool
    ) -> [SpeedDialTile] {
        playlists
            .filter { isPinned($0.name) && !$0.bvids.isEmpty }
            .prefix(tileLimit)
            .map { SpeedDialTile(name: $0.name, trackCount: $0.bvids.count) }
    }
}

/// Playlist group bindings (feat 80, YTM's playlist folders): a separate
/// key so the playlist dictionary's [name: bvids] shape — and with it
/// every backup and restore path — stays untouched, exactly like the pin
/// set. One list sits in at most one group; a blank list or group name is
/// inert, and LocalPlaylistStore's delete/rename/merge keep this map in
/// step with the lists it refers to (a stale binding folds out of the
/// read instead of inventing a group). Kept here so the Foundation-only
/// core test layer can exercise the CRUD with an isolated defaults suite.
enum LocalPlaylistGroupStore {
    static let storageKey = "local_playlist_groups"

    /// Every binding. The read stays defensive like the playlists' read:
    /// entries written by another version, or with a blank list or group
    /// name, drop out rather than sinking unrelated keys.
    static func all(defaults: UserDefaults = .standard) -> [String: String] {
        let raw = defaults.object(forKey: storageKey) as? [String: Any] ?? [:]
        var groups: [String: String] = [:]
        for (name, value) in raw {
            if let group = value as? String, !name.isEmpty, !group.isEmpty {
                groups[name] = group
            }
        }
        return groups
    }

    /// The group one list belongs to, or nil when it is ungrouped.
    static func group(for name: String, defaults: UserDefaults = .standard) -> String? {
        all(defaults: defaults)[name]
    }

    /// Every group name that has at least one live list behind it,
    /// name-ascending so every menu shows the same order.
    static func names(defaults: UserDefaults = .standard) -> [String] {
        Array(Set(all(defaults: defaults).values)).sorted()
    }

    /// Joins one list to a group, creating the group on first use; a list
    /// that already belonged elsewhere moves over (one group per list).
    static func assign(_ name: String, to group: String, defaults: UserDefaults = .standard) {
        let trimmed = group.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !trimmed.isEmpty else { return }
        var groups = all(defaults: defaults)
        groups[name] = trimmed
        defaults.set(groups, forKey: storageKey)
    }

    /// Drops one list's binding; an ungrouped list is inert.
    static func unassign(_ name: String, defaults: UserDefaults = .standard) {
        var groups = all(defaults: defaults)
        guard groups.removeValue(forKey: name) != nil else { return }
        defaults.set(groups, forKey: storageKey)
    }

    /// Deletes a whole group: every member folds back to ungrouped and the
    /// group vanishes in one write. An unknown group is inert.
    static func remove(_ group: String, defaults: UserDefaults = .standard) {
        var groups = all(defaults: defaults)
        let before = groups.count
        groups = groups.filter { $0.value != group }
        guard groups.count != before else { return }
        defaults.set(groups, forKey: storageKey)
    }

    /// Renames a whole group (feat 82): every member's binding moves to
    /// the new name in one write, so a group renamed onto an existing one
    /// merges into a single block at read time. A blank new name, a
    /// self-rename, and an unknown group stay inert.
    static func rename(_ group: String, to new: String, defaults: UserDefaults = .standard) {
        let trimmed = new.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, group != trimmed,
              all(defaults: defaults).values.contains(group) else { return }
        var groups = all(defaults: defaults)
        let members = groups.filter { $0.value == group }.map(\.key)
        for name in members {
            groups[name] = trimmed
        }
        defaults.set(groups, forKey: storageKey)
    }
}

/// Playlist descriptions (feat 85, YTM's playlist page prose blurb): a
/// separate key so the playlist dictionary's [name: bvids] shape — and
/// with it every backup and restore path — stays untouched, exactly like
/// the pin set and the group map. Stored by name like those, so a
/// deleted list's description dies with it (LocalPlaylistStore's
/// delete/rename/merge keep this map in step) and a rename moves it.
/// Kept here so the Foundation-only core test layer can exercise the
/// CRUD with an isolated defaults suite.
enum LocalPlaylistDescriptionStore {
    static let storageKey = "local_playlist_descriptions"

    /// The longest description kept (characters after trimming) — YTM's
    /// page blurbs are short prose, and a ceiling keeps one list from
    /// writing a novel into a key the whole home page reads.
    static let maxLength = 500

    /// Normalizes one draft: leading/trailing whitespace and newlines go,
    /// the length ceiling applies to what remains. A blank draft
    /// normalizes to "" — the caller's clear signal.
    static func normalize(_ text: String) -> String {
        String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxLength))
    }

    /// Every description. The read stays defensive like the playlists'
    /// read: entries written by another version, or with a blank list
    /// name, drop out rather than sinking unrelated keys.
    static func all(defaults: UserDefaults = .standard) -> [String: String] {
        let raw = defaults.object(forKey: storageKey) as? [String: Any] ?? [:]
        var texts: [String: String] = [:]
        for (name, value) in raw {
            if let text = value as? String, !name.isEmpty, !text.isEmpty {
                texts[name] = text
            }
        }
        return texts
    }

    /// One list's description, or "" when it has none — callers branch on
    /// emptiness, so the missing case never needs an Optional.
    static func text(for name: String, defaults: UserDefaults = .standard) -> String {
        all(defaults: defaults)[name] ?? ""
    }

    /// Records one draft for a list: blank or whitespace-only text
    /// removes the entry (clearing), otherwise the normalized draft is
    /// stored. A blank list name is inert.
    static func record(_ text: String, for name: String, defaults: UserDefaults = .standard) {
        guard !name.isEmpty else { return }
        var texts = all(defaults: defaults)
        let value = normalize(text)
        if value.isEmpty {
            guard texts.removeValue(forKey: name) != nil else { return }
        } else {
            texts[name] = value
        }
        defaults.set(texts, forKey: storageKey)
    }

    /// Moves one description to a renamed list (feat 85): an absent
    /// description and a self-move stay inert.
    static func move(from oldName: String, to newName: String, defaults: UserDefaults = .standard) {
        guard oldName != newName else { return }
        var texts = all(defaults: defaults)
        guard let value = texts.removeValue(forKey: oldName) else { return }
        texts[newName] = value
        defaults.set(texts, forKey: storageKey)
    }

    /// Drops one list's description; an absent one is inert.
    static func delete(_ name: String, defaults: UserDefaults = .standard) {
        var texts = all(defaults: defaults)
        guard texts.removeValue(forKey: name) != nil else { return }
        defaults.set(texts, forKey: storageKey)
    }
}

/// Fav folder subscriptions (feat 76, YTM's auto-synced playlist): fid →
/// (playlist name, last sync time) persisted in UserDefaults, so an
/// imported 收藏夹 keeps pulling its newcomers on later sync passes. The
/// name keying has the pins' limitation — a rename re-points the binding
/// (LocalPlaylistStore.rename moves it), a delete drops it, and any
/// binding whose list vanished folds out on the next sync instead of
/// re-creating a list. Kept here so the Foundation-only core test layer
/// can exercise the CRUD with an isolated defaults suite.
enum LocalFavSubStore {
    static let storageKey = "local_fav_subscriptions"

    struct Binding: Equatable {
        var fid: String
        var playlistName: String
        var syncedAt: Date
    }

    /// Every binding, fid-ascending for a deterministic sync order. The
    /// read stays defensive like the playlists read: entries written by
    /// another version, or missing a usable name, drop out rather than
    /// sink unrelated keys. A binding without a recorded sync reads
    /// distantPast (never yet synced).
    static func all(defaults: UserDefaults = .standard) -> [Binding] {
        let raw = defaults.object(forKey: storageKey) as? [String: Any] ?? [:]
        return raw.compactMap { fid, value in
            guard let entry = value as? [String: Any],
                  let name = entry["name"] as? String, !name.isEmpty else { return nil }
            let synced = (entry["synced"] as? Double).map(Date.init(timeIntervalSince1970:)) ?? .distantPast
            return Binding(fid: fid, playlistName: name, syncedAt: synced)
        }
        .sorted { $0.fid < $1.fid }
    }

    /// Records or re-points a binding and stamps it as just-synced; a
    /// blank fid or name is inert (whitespace-only names count as blank)
    /// so a failed pull can never write an unresolvable entry.
    static func record(fid: String, playlistName: String, defaults: UserDefaults = .standard) {
        let trimmedName = playlistName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !fid.isEmpty, !trimmedName.isEmpty else { return }
        var raw = defaults.object(forKey: storageKey) as? [String: Any] ?? [:]
        raw[fid] = ["name": playlistName, "synced": Date().timeIntervalSince1970]
        defaults.set(raw, forKey: storageKey)
    }

    /// The binding for one list (the menu needs fid + subscribed state by
    /// playlist name, not fid).
    static func binding(for name: String, defaults: UserDefaults = .standard) -> Binding? {
        all(defaults: defaults).first(where: { $0.playlistName == name })
    }

    static func isSubscribed(_ fid: String, defaults: UserDefaults = .standard) -> Bool {
        all(defaults: defaults).contains(where: { $0.fid == fid })
    }

    static func remove(_ fid: String, defaults: UserDefaults = .standard) {
        var raw = defaults.object(forKey: storageKey) as? [String: Any] ?? [:]
        guard raw[fid] != nil else { return }
        raw.removeValue(forKey: fid)
        defaults.set(raw, forKey: storageKey)
    }
}

/// Playlist backup (换机往返): JSON text both the export share sheet and
/// the import file picker feed. Import merges — it never deletes or
/// replaces an existing list, it unions the missing bvids in export
/// order, so a stale backup cannot wipe newer local edits. Blank names
/// and empty lists are skipped on both sides, and malformed or
/// wrong-version text is a nil (the UI says unrecognized) rather than a
/// partial import. Kept here so the Foundation-only core test layer can
/// round-trip it with an isolated defaults suite, like LocalPlaylistStore
/// itself.
enum PlaylistBackup {
    /// What an import actually changed, so the toast can say real numbers.
    struct ImportOutcome: Equatable {
        var listsCreated: Int
        var listsMerged: Int
        var tracksAdded: Int
    }

    private struct Payload: Codable {
        var version: Int
        var playlists: [Entry]
        struct Entry: Codable {
            var name: String
            var bvids: [String]
        }
    }

    private static let version = 1

    /// Serializes every list (name-ascending, the store's read order);
    /// nil on an empty store — the UI hides export when there is nothing
    /// to back up.
    static func exportJSON(defaults: UserDefaults = .standard) -> String? {
        let lists = LocalPlaylistStore.playlists(defaults: defaults)
            .filter { !$0.bvids.isEmpty }
        guard !lists.isEmpty else { return nil }
        let payload = Payload(
            version: version,
            playlists: lists.map { .init(name: $0.name, bvids: $0.bvids) }
        )
        guard let data = try? JSONEncoder().encode(payload),
              let text = String(data: data, encoding: .utf8) else { return nil }
        return text
    }

    /// Parses backup text and merges it into the store: lists that do not
    /// exist yet are created (created count), existing ones only gain
    /// tracks they lack (merged count), and the added tally covers every
    /// track that actually joined across both. Returns nil when the text
    /// is not a recognizable version-1 backup.
    static func importJSON(_ text: String, identity: (String) -> String = { $0 },
                           defaults: UserDefaults = .standard) -> ImportOutcome? {
        guard let data = text.data(using: .utf8),
              let payload = try? JSONDecoder().decode(Payload.self, from: data),
              payload.version == version else { return nil }
        var created = 0
        var merged = 0
        var added = 0
        for entry in payload.playlists {
            let name = entry.name.trimmingCharacters(in: .whitespacesAndNewlines)
            let bvids = entry.bvids.filter { !$0.isEmpty }
            guard !name.isEmpty, !bvids.isEmpty else { continue }
            if LocalPlaylistStore.playlists(defaults: defaults).contains(where: { $0.name == name }) {
                let joined = LocalPlaylistStore.append(bvids: bvids, name: name, identity: identity, defaults: defaults)
                if joined > 0 { merged += 1 }
                added += joined
            } else {
                LocalPlaylistStore.create(name, defaults: defaults)
                let joined = LocalPlaylistStore.append(bvids: bvids, name: name, identity: identity, defaults: defaults)
                if joined > 0 { created += 1 }
                added += joined
            }
        }
        return ImportOutcome(listsCreated: created, listsMerged: merged, tracksAdded: added)
    }
}

/// Cloud backup token (歌单云备份): the passcode gating the worker's
/// backup route, persisted locally like the playlists it protects. Reads
/// and saves trim, and a blank save erases the key so a mistyped token
/// never lingers. Kept here so the core test layer can pin it with an
/// isolated defaults suite.
enum CloudBackupKey {
    static let devicePlaySyncKey = "sync_device_play_counts"
    static var isDevicePlaySyncEnabled: Bool { isDevicePlaySyncEnabled() }

    /// 记录播放数据是这个 app 存在的第一目的, 同步必须是默认态:
    /// 键从未写过 = 开; 只有用户在云备份页显式关过 (键 = false) 才停。
    /// 显式关机依然被尊重, 新装机/老用户未碰过开关的则直接开始上云。
    static func isDevicePlaySyncEnabled(defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: devicePlaySyncKey) == nil ? true : defaults.bool(forKey: devicePlaySyncKey)
    }

    static let storageKey = "playlist_cloud_backup_token"

    static func token(defaults: UserDefaults = .standard) -> String? {
        let raw = defaults.string(forKey: storageKey) ?? ""
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    static func save(_ token: String, defaults: UserDefaults = .standard) {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            defaults.removeObject(forKey: storageKey)
        } else {
            defaults.set(trimmed, forKey: storageKey)
        }
    }
}

/// feat 100 (B站 CC 字幕登录墙): the user's SESSDATA cookie value, pasted
/// into 缓存设置 like the cloud backup token. The player/CC subtitle list
/// (player/wbi/v2) returns `data.need_login_subtitle=true` and an empty
/// subtitles array for unauthenticated requests — app-direct requests on
/// a residential IP with this cookie are the only egress that gets real
/// CC lyrics (the worker's egress IP is 412-blocked by bilibili, so
/// proxying through it is dead).
///
/// 单用户装机即登录(feat 170):仓库内恒是占位串(非真凭据);CI 在
/// build-ios.yml 的烘焙步骤把占位串替换成 secrets.BILI_SESSDATA /
/// secrets.BILI_JCT 的值(无 secret 时替换成空串)后编译,真凭据只存
/// 在于 CI 构建,不进仓库。装机后第
/// 一次读到空存储就从烘焙值播种进 UserDefaults,用户从此无需再在缓存
/// 设置粘贴。smoke/autotest 车道(-autoSmoke/-autoTest 启动参)恒不播
/// 种——那两道车道靠未登录分支出确定性文案,且带凭据会把探针的点赞/
/// 评论/关注变成对真实账号的写操作。
enum BiliBakedCredentials {
    static let sessdata = "__BILI_BAKED_SESSDATA__"
    static let jct = "__BILI_BAKED_JCT__"

    /// 存储为空(nil)且烘焙值非空且不是漏替换的占位串时播种一次。
    /// 运行侧手贴/清除的值永远优先:存储非空则不动。
    @discardableResult
    static func seedIfEmpty(storageKey: String, baked: String, defaults: UserDefaults = .standard) -> Bool {
        let raw = baked.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty, !raw.hasPrefix("__BILI_BAKED") else { return false }
        let arguments = ProcessInfo.processInfo.arguments
        guard !arguments.contains("-autoSmoke"), !arguments.contains("-autoTest") else { return false }
        guard defaults.string(forKey: storageKey) == nil else { return false }
        defaults.set(raw, forKey: storageKey)
        return true
    }
}

enum BiliSessdataKey {
    static let storageKey = "bilibili_sessdata"

    static func value(defaults: UserDefaults = .standard) -> String? {
        BiliBakedCredentials.seedIfEmpty(storageKey: storageKey, baked: BiliBakedCredentials.sessdata, defaults: defaults)
        let normalized = normalize(defaults.string(forKey: storageKey) ?? "")
        return normalized.isEmpty ? nil : normalized
    }

    static func save(_ value: String, defaults: UserDefaults = .standard) {
        let normalized = normalize(value)
        if normalized.isEmpty {
            defaults.removeObject(forKey: storageKey)
        } else {
            defaults.set(normalized, forKey: storageKey)
        }
    }

    /// 从浏览器 devtools 整对复制的粘贴常带 "SESSDATA=" 前缀——原样入库
    /// 会让 Cookie 头变成 "SESSDATA=SESSDATA=…",服务端解析为无效值
    /// (字幕/收藏全落登录墙形状)。读写两侧都归一,旧坏粘贴读时自愈。
    static func normalize(_ value: String) -> String {
        var s = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.lowercased().hasPrefix("sessdata=") {
            s = String(s.dropFirst("sessdata=".count)).trimmingCharacters(in: .whitespaces)
        }
        return s
    }
}

/// feat 101 (评论点赞): bili_jct cookie value, pasted alongside SESSDATA
/// in 缓存设置. B 站 mutation endpoints (POST x/v2/reply/like) require
/// the csrf parameter to equal the bili_jct cookie — SESSDATA alone
/// authenticates reads but cannot authorize writes. Same browser-cookie
/// paste flow as BiliSessdataKey.
enum BiliJctKey {
    static let storageKey = "bilibili_jct"

    static func value(defaults: UserDefaults = .standard) -> String? {
        BiliBakedCredentials.seedIfEmpty(storageKey: storageKey, baked: BiliBakedCredentials.jct, defaults: defaults)
        let normalized = normalize(defaults.string(forKey: storageKey) ?? "")
        return normalized.isEmpty ? nil : normalized
    }

    static func save(_ value: String, defaults: UserDefaults = .standard) {
        let normalized = normalize(value)
        if normalized.isEmpty {
            defaults.removeObject(forKey: storageKey)
        } else {
            defaults.set(normalized, forKey: storageKey)
        }
    }

    /// 同 BiliSessdataKey.normalize 的粘贴前缀 hazard,这里剥 "bili_jct="。
    static func normalize(_ value: String) -> String {
        var s = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.lowercased().hasPrefix("bili_jct=") {
            s = String(s.dropFirst("bili_jct=".count)).trimmingCharacters(in: .whitespaces)
        }
        return s
    }
}

/// feat 112 (账号页): x/web-interface/nav 的账户域消费 —— isLogin/uname/
/// face/mid。未登录该端点回 code=-101 但仍带 data.isLogin=false（wbi
/// key 腿同款形状实证），所以 decode 不看 code，只看 data 是否成形。
/// 字段全宽容：头像可空、mid 数字/字符串双兼容（B站各端点漂移同款）。
/// decode 保持 Foundation 纯，core 钉测零网络可钉。
struct BiliNavAccount: Equatable {
    var isLogin: Bool
    var uname: String
    var faceURL: URL?
    var mid: Int64?

    static func decode(_ data: Data) -> BiliNavAccount? {
        struct Payload: Decodable {
            struct NavData: Decodable {
                let isLogin: Bool?
                let uname: String?
                let face: String?
            }
            let data: NavData?
        }
        // mid 双兼容独立解码：数字与字符串各试一次，漂移不炸整体。
        // 两次试解都锚在 data 节点下（mid 不在顶层）。
        struct MidNumPayload: Decodable {
            struct NavData: Decodable { let mid: Int? }
            let data: NavData?
        }
        struct MidStrPayload: Decodable {
            struct NavData: Decodable { let mid: String? }
            let data: NavData?
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data),
              let navData = payload.data else { return nil }
        var mid: Int64?
        if let num = try? JSONDecoder().decode(MidNumPayload.self, from: data), let n = num.data?.mid {
            mid = Int64(n)
        } else if let str = try? JSONDecoder().decode(MidStrPayload.self, from: data), let s = str.data?.mid {
            mid = Int64(s)
        }
        return BiliNavAccount(
            isLogin: navData.isLogin ?? false,
            uname: navData.uname ?? "",
            faceURL: navData.face.flatMap(BiliSearch.httpsPic),
            mid: mid
        )
    }
}

/// The cloud backup wire shapes (myfood-worker 的
/// /api/music/playlists/backup): the upload posts {"payload": <backup
/// text>} and answers {size, lists, tracks, updated_at}; the restore GET
/// answers {payload, updated_at} with the original backup text. Decode
/// helpers stay Foundation-pure so the core test layer can pin them
/// without network, exactly like PlaylistBackup itself.
enum PlaylistCloudBackup {
    struct UploadResult: Equatable {
        var size: Int
        var lists: Int
        var tracks: Int
        var updatedAt: String?
    }

    struct StoredBackup: Equatable {
        var payload: String
        var updatedAt: String?
    }

    private struct UploadWire: Decodable {
        var size: Int
        var lists: Int
        var tracks: Int
        var updatedAt: String?
        enum CodingKeys: String, CodingKey {
            case size, lists, tracks
            case updatedAt = "updated_at"
        }
    }

    private struct StoredWire: Decodable {
        var payload: String
        var updatedAt: String?
        enum CodingKeys: String, CodingKey {
            case payload
            case updatedAt = "updated_at"
        }
    }

    static func uploadBody(payload: String) -> Data? {
        try? JSONSerialization.data(withJSONObject: ["payload": payload])
    }

    static func uploadResult(from data: Data) -> UploadResult? {
        guard let wire = try? JSONDecoder().decode(UploadWire.self, from: data) else { return nil }
        return UploadResult(size: wire.size, lists: wire.lists, tracks: wire.tracks, updatedAt: wire.updatedAt)
    }

    static func storedBackup(from data: Data) -> StoredBackup? {
        guard let wire = try? JSONDecoder().decode(StoredWire.self, from: data) else { return nil }
        return StoredBackup(payload: wire.payload, updatedAt: wire.updatedAt)
    }
}

/// Resume positions are stored per playable part. Bare video IDs belong to older versions.
enum LocalResumePosition {
    static let storageKey = "local_resume_seconds"
    /// Companion recency list for the continue-playing shelf: partKeys,
    /// most recently saved first. Empty on installs that predate it.
    static let orderKey = "local_resume_order"

    static func resumeOffset(saved: Double?, duration: Double, minimum: Double = 5, tailMargin: Double = 10) -> Double? {
        guard let saved, saved.isFinite, saved >= minimum else { return nil }
        guard duration <= 0 || saved <= duration - tailMargin else { return nil }
        return saved
    }

    static func saveBucketed(_ track: DemoTrack.MediaID, seconds: Double, defaults: UserDefaults = .standard) {
        save(track, seconds: (seconds / 10).rounded(.down) * 10, defaults: defaults)
    }

    static func save(_ track: DemoTrack.MediaID, seconds: Double, defaults: UserDefaults = .standard) {
        guard seconds.isFinite, seconds >= 0 else { return }
        var positions = all(defaults: defaults)
        let key = partKey(track)
        let removedLegacy = positions.removeValue(forKey: track.bvid) != nil
        guard removedLegacy || positions[key] != seconds else { return }
        positions[key] = seconds
        defaults.set(positions, forKey: storageKey)
        // Recency shelf: the continue-playing row reads this order (most
        // recently saved first) so a fresh breakpoint floats to the front.
        // Keys whose position vanished are pruned here.
        let existing = defaults.stringArray(forKey: orderKey) ?? []
        let pruned = existing.filter { $0 != key && positions[$0] != nil }
        defaults.set([key] + pruned, forKey: orderKey)
    }

    static func remove(_ track: DemoTrack.MediaID, defaults: UserDefaults = .standard) {
        var positions = all(defaults: defaults)
        let removedLegacy = positions.removeValue(forKey: track.bvid) != nil
        let removedPart = positions.removeValue(forKey: partKey(track)) != nil
        guard removedLegacy || removedPart else { return }
        defaults.set(positions, forKey: storageKey)
        let key = partKey(track)
        let existing = defaults.stringArray(forKey: orderKey) ?? []
        let pruned = existing.filter { $0 != key && positions[$0] != nil }
        if pruned.count != existing.count { defaults.set(pruned, forKey: orderKey) }
    }

    /// Saved breakpoints keyed by `bvid/cid`; the continue-playing shelf
    /// matches these back to library tracks. Exposed for the UI layer,
    /// which cannot reach the private reader.
    static func savedPositions(defaults: UserDefaults = .standard) -> [String: Double] {
        all(defaults: defaults)
    }

    /// Keys ordered most-recently-saved first; empty when no order history
    /// exists (older installs predate the shelf), which callers read as
    /// "fall back to library order".
    static func recentKeyOrder(defaults: UserDefaults = .standard) -> [String] {
        let order = defaults.stringArray(forKey: orderKey) ?? []
        let positions = all(defaults: defaults)
        return order.filter { positions[$0] != nil }
    }

    /// The continue-playing shelf: saved breakpoints mapped back to library
    /// tracks, filtered to offsets worth resuming (resumeOffset's 5 s floor
    /// and 10 s tail margin), most recently saved first when an order
    /// history exists and library order otherwise. Keys without a matching
    /// library track are skipped.
    static func candidates(tracks: [DemoTrack], positions: [String: Double],
                           orderedKeys: [String]? = nil) -> [(DemoTrack, Double)] {
        var byKey: [String: (DemoTrack, Double)] = [:]
        for track in tracks {
            let key = partKey(track.mediaID)
            guard let saved = positions[key],
                  let offset = resumeOffset(saved: saved, duration: track.duration) else { continue }
            byKey[key] = (track, offset)
        }
        var result: [(DemoTrack, Double)] = []
        func drainInLibraryOrder() {
            for track in tracks {
                let key = partKey(track.mediaID)
                if let entry = byKey.removeValue(forKey: key) { result.append(entry) }
            }
        }
        if let order = orderedKeys, !order.isEmpty {
            for key in order {
                if let entry = byKey.removeValue(forKey: key) { result.append(entry) }
            }
            drainInLibraryOrder()
        } else {
            drainInLibraryOrder()
        }
        return result
    }

    static func position(for track: DemoTrack.MediaID, allowLegacy: () -> Bool = { false },
                         defaults: UserDefaults = .standard) -> Double? {
        let positions = all(defaults: defaults)
        if let seconds = positions[partKey(track)] { return seconds }
        if let legacy = positions[track.bvid], allowLegacy() { return legacy }
        return nil
    }

    private static func partKey(_ track: DemoTrack.MediaID) -> String { "\(track.bvid)/\(track.cid)" }

    private static func all(defaults: UserDefaults) -> [String: Double] {
        let raw = defaults.dictionary(forKey: storageKey) ?? [:]
        return raw.compactMapValues { ($0 as? NSNumber)?.doubleValue }
    }
}

/// Global intro-skip preference (YouTube Music's podcast "skip intro"):
/// every mount whose start-position policy has no surviving resume point
/// begins at the configured offset. 0 encodes "off", so one key carries the
/// whole setting; reads clamp out-of-family values back to off. Kept here
/// so the Foundation-only core test layer can exercise the policy with an
/// isolated defaults suite, exactly like LocalResumePosition.
enum LocalIntroSkip {
    static let secondsKey = "local_intro_skip_seconds"
    static let allowedChoices = [0, 10, 15, 30, 60]

    static func seconds(defaults: UserDefaults = .standard) -> Int {
        let stored = defaults.integer(forKey: secondsKey)
        return allowedChoices.contains(stored) ? stored : 0
    }

    static func set(seconds: Int, defaults: UserDefaults = .standard) {
        guard allowedChoices.contains(seconds) else { return }
        defaults.set(seconds, forKey: secondsKey)
    }

    /// Start-position policy mirroring the resume clamp: a surviving resume
    /// point wins; otherwise the offset applies only when the tail margin
    /// still leaves room. An unknown duration (<= 0) applies unclamped —
    /// the seek defers through requestedStartTime until the item is ready,
    /// same as resume.
    static func startOffset(resume: Double?, seconds: Int, duration: Double,
                            tailMargin: Double = 10) -> Double? {
        guard resume == nil, seconds > 0 else { return nil }
        guard duration <= 0 || Double(seconds) <= duration - tailMargin else { return nil }
        return Double(seconds)
    }
}

/// Global outro-skip preference (the intro skip's tail mirror): the playing
/// tick ends the track early once elapsed crosses duration - outro, riding
/// handleTrackEnd's whole end-of-track semantics (repeat-one replay,
/// stop-after-track, radio extension, advance). 0 encodes "off"; reads clamp
/// out-of-family values back to off. Unlike the intro offset, an unknown
/// duration can never fire — an early end needs the tail geometry — and the
/// cut must leave a head margin of real content, so a choice that would
/// swallow the whole clip lets the track play whole.
enum LocalOutroSkip {
    static let secondsKey = "local_outro_skip_seconds"
    static let allowedChoices = [0, 10, 15, 30, 60]

    static func seconds(defaults: UserDefaults = .standard) -> Int {
        let stored = defaults.integer(forKey: secondsKey)
        return allowedChoices.contains(stored) ? stored : 0
    }

    static func set(seconds: Int, defaults: UserDefaults = .standard) {
        guard allowedChoices.contains(seconds) else { return }
        defaults.set(seconds, forKey: secondsKey)
    }

    /// End-position policy: fire when elapsed has reached the cut point
    /// (duration - outro). The cut point must survive the head margin —
    /// otherwise the track is shorter than its own outro and plays whole.
    static func cutPoint(elapsed: Double, seconds: Int, duration: Double,
                         headMargin: Double = 10) -> Double? {
        guard seconds > 0, duration > 0 else { return nil }
        let cut = duration - Double(seconds)
        guard cut >= headMargin, elapsed >= cut else { return nil }
        return cut
    }
}

/// Persisted video quality preference: the qn id of the tier the user picked
/// in the quality menu, so it survives relaunches (YouTube Music remembers
/// your quality). An absent entry reads as nil — "no preference", the
/// resolver keeps its default progressive-first choice. Kept here so the
/// Foundation-only core test layer can exercise it with an isolated defaults
/// suite, exactly like LocalPlayCounter.
enum LocalQualityStore {
    static let storageKey = "local_video_quality_qn"

    static func quality(defaults: UserDefaults = .standard) -> Int? {
        let value = defaults.integer(forKey: storageKey)
        return value > 0 ? value : nil
    }

    static func save(_ quality: Int, defaults: UserDefaults = .standard) {
        defaults.set(quality, forKey: storageKey)
    }

    /// Back to "no preference": the next resolve returns to the default
    /// progressive-first choice.
    static func clear(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
    }
}

/// Cache-quota choice for the stream cache: how much disk the warmed
/// downloads may hold before oldest-first eviction. Megabyte raw values
/// keep the store trivially serializable; 0 means "no cap" (the OS can
/// purge Caches anyway). Default stays the historical 200 MB so existing
/// installs keep their footprint.
enum CacheQuotaChoice: Int, CaseIterable, Identifiable {
    case mb200 = 200
    case mb500 = 500
    case gb1 = 1024
    case gb2 = 2048
    case unlimited = 0

    var id: Int { rawValue }

    /// Bytes the cache may hold before eviction; 0 = no cap (inert).
    var bytes: Int { rawValue * 1024 * 1024 }

    /// "500 MB" / "1 GB" / "不限" for the picker; deterministic so the
    /// core test layer can pin the mapping.
    var label: String {
        rawValue == 0 ? "不限" : rawValue < 1024 ? "\(rawValue) MB" : "\(rawValue / 1024) GB"
    }
}

/// Persisted cache-quota preference. The absent key must read as the
/// 200 MB default and not as `.unlimited`, so lookup goes through
/// object(forKey:) rather than integer(forKey:).
enum LocalCacheQuotaStore {
    static let storageKey = "local_cache_quota_mb"

    static func choice(defaults: UserDefaults = .standard) -> CacheQuotaChoice {
        guard let raw = defaults.object(forKey: storageKey) as? Int,
              let matched = CacheQuotaChoice(rawValue: raw) else { return .mb200 }
        return matched
    }

    static func save(_ choice: CacheQuotaChoice, defaults: UserDefaults = .standard) {
        defaults.set(choice.rawValue, forKey: storageKey)
    }

    static func clear(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
    }
}

/// feat 150 (本地音乐导入, YTM uploads 对应物): a locally imported audio
/// file joined to the library as a first-class track. The bvid is
/// synthetic ("local:" prefix) so every keyed surface (queue, history,
/// stats, Spotlight, dedupe) keeps working untouched; the audio file is
/// copied into Documents/LocalImports at import time, which sidesteps
/// security-scoped bookmark expiry entirely.
struct LocalImportTrack: Codable, Equatable {
    let bvid: String
    let title: String
    let artist: String
    let duration: Double
    /// File name inside the LocalImports directory (no bookmarks).
    let fileName: String
    let addedAt: Date
}

/// feat 150: persisted import ledger + the on-disk copy directory. The
/// ledger survives library refreshes that rebuild rows from the worker
/// catalog, so re-injection can re-run rememberTracks after every refresh.
enum LocalImportStore {
    static let storageKey = "local_import_tracks"
    static let directoryName = "LocalImports"
    /// Synthetic bvid prefix; makes imported rows unmistakable downstream.
    static let bvidPrefix = "local:"

    static func rows(defaults: UserDefaults = .standard) -> [LocalImportTrack] {
        guard let data = defaults.data(forKey: storageKey) else { return [] }
        return (try? JSONDecoder().decode([LocalImportTrack].self, from: data)) ?? []
    }

    static func save(_ rows: [LocalImportTrack], defaults: UserDefaults = .standard) {
        guard let data = try? JSONEncoder().encode(rows) else { return }
        defaults.set(data, forKey: storageKey)
    }

    static func clear(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
    }

    /// bvid scheme "local:<fileName>", unique per file name so a re-import
    /// of the same file lands as an update instead of a duplicate row.
    static func syntheticBvid(for fileName: String) -> String {
        bvidPrefix + fileName
    }

    static func isLocalBvid(_ bvid: String) -> Bool {
        bvid.hasPrefix(bvidPrefix)
    }

    /// The Documents/LocalImports copy directory, created on demand.
    static func importDirectory() -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent(directoryName)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    static func fileURL(for track: LocalImportTrack) -> URL {
        importDirectory().appendingPathComponent(track.fileName)
    }
}

/// feat 150 pure planning: derive track metadata from a picked file name.
/// File names in the wild split artist and title with a dash (spaced
/// " - " first, bare "-", full-width "－"); a stem without any usable
/// split keeps the whole text as the title and falls back to the generic
/// 本地导入 artist, mirroring what YTM shows for untagged uploads.
enum LocalImportPlan {
    static let fallbackArtist = "本地导入"
    /// Imported rows carry no artwork and no bilibili page; these inert
    /// URLs keep DemoTrack's non-optional fields while never being fetched.
    static let blankArtwork = URL(string: "about:blank")!
    static let blankLink = URL(string: "about:blank")!
    /// Audio extensions stripped from the picked file's stem before parsing.
    static let audioExtensions = ["mp3", "m4a", "flac", "wav", "aac", "opus", "ogg", "wma", "ape"]

    static func parseFileName(_ rawName: String) -> (artist: String, title: String) {
        let trimmed = rawName.trimmingCharacters(in: .whitespaces)
        let lowered = trimmed.lowercased()
        var stem = trimmed
        for ext in audioExtensions where lowered.hasSuffix("." + ext) {
            stem = String(trimmed.dropLast(ext.count + 1))
            break
        }
        for separator in [" - ", "-", "－"] {
            if let range = stem.range(of: separator) {
                let left = stem[..<range.lowerBound].trimmingCharacters(in: .whitespaces)
                let right = stem[range.upperBound...].trimmingCharacters(in: .whitespaces)
                if !left.isEmpty && !right.isEmpty {
                    return (artist: left, title: right)
                }
            }
        }
        return (artist: fallbackArtist, title: stem)
    }

    /// feat 150: ledger row → library row. Imported files are audio-only:
    /// cid stays 0, artwork and page link are the inert blank URLs, and
    /// the empty version renders no release badge.
    static func track(from row: LocalImportTrack) -> DemoTrack {
        DemoTrack(
            title: row.title,
            artist: row.artist,
            album: "",
            artworkURL: blankArtwork,
            lyrics: [],
            bilibiliURL: blankLink,
            bvid: row.bvid,
            cid: 0,
            duration: row.duration,
            version: "",
            lyricsTranslation: []
        )
    }
}

/// Persisted audio-quality preference (the 音质 selector): the DASH audio
/// id survives relaunches the way the video qn does. Kept beside
/// LocalQualityStore so the core test layer can exercise both with an
/// isolated defaults suite.
enum LocalAudioQualityStore {
    static let storageKey = "local_audio_quality_id"

    static func quality(defaults: UserDefaults = .standard) -> Int? {
        let value = defaults.integer(forKey: storageKey)
        return value > 0 ? value : nil
    }

    static func save(_ quality: Int, defaults: UserDefaults = .standard) {
        defaults.set(quality, forKey: storageKey)
    }

    static func clear(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
    }
}

/// Download quality (feat 154, YouTube Music's download quality setting):
/// its own key so downloads can pin a lower or higher tier than the
/// streaming quality without the streaming menu ever touching it. The
/// read validates against the DASH audio ladder — a stale or tampered
/// store folds back to "follow the streaming quality" instead of feeding
/// an unknown id into the download resolver. Kept here so the
/// Foundation-only core test layer can exercise it with an isolated
/// defaults suite, exactly like LocalAudioQualityStore.
enum LocalDownloadQualityStore {
    static let storageKey = "local_download_quality_id"

    static func quality(defaults: UserDefaults = .standard) -> Int? {
        let value = defaults.integer(forKey: storageKey)
        guard value > 0, DownloadQualityPlan.audioLadder.contains(value) else { return nil }
        return value
    }

    static func save(_ quality: Int, defaults: UserDefaults = .standard) {
        defaults.set(quality, forKey: storageKey)
    }

    static func clear(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
    }
}

/// The download-tier resolution rules (feat 154): an explicit download
/// tier wins; nil means "follow the streaming quality", so the download
/// matches what the user hears; when neither side names a tier the
/// download rides the resolver's default. All checks are pure so the
/// core test layer pins the whole fallback chain.
enum DownloadQualityPlan {
    /// The Bilibili DASH audio ladder the downloads can pin to — the
    /// same tiers qualityLabel prints.
    static let audioLadder = [30216, 30232, 30280]

    static func audioID(downloadTier: Int?, streamTier: Int?) -> Int? {
        if let tier = downloadTier, audioLadder.contains(tier) { return tier }
        return streamTier
    }
}

/// Persisted playback-mode preference: the repeat mode and shuffle state
/// survive relaunches the way YouTube Music remembers them. The repeat mode
/// is stored under its raw spelling so a corrupted entry falls back to
/// repeat-all. Kept here so the Foundation-only core test layer can exercise
/// it with an isolated defaults suite, exactly like LocalQualityStore.
enum LocalPlaybackModeStore {
    static let repeatKey = "local_repeat_mode"
    static let shuffleKey = "local_shuffle_on"
    static let speedKey = "local_playback_speed"

    static func repeatMode(defaults: UserDefaults = .standard) -> RepeatMode {
        switch defaults.string(forKey: repeatKey) {
        case "off": return .off
        case "one": return .one
        default: return .all
        }
    }

    static func save(repeat mode: RepeatMode, defaults: UserDefaults = .standard) {
        defaults.set(mode.rawValue, forKey: repeatKey)
    }

    static func isShuffleOn(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: shuffleKey)
    }

    static func save(shuffle: Bool, defaults: UserDefaults = .standard) {
        defaults.set(shuffle, forKey: shuffleKey)
    }

    /// The persisted playback speed: stored as a raw double, but only the
    /// offered rates read back — anything else falls to 1.0x so a stale
    /// or tampered store can't run the audio at an arbitrary rate.
    static func playbackSpeed(defaults: UserDefaults = .standard) -> Double {
        let value = defaults.double(forKey: speedKey)
        return PlaybackState.playbackSpeeds.contains(value) ? value : 1.0
    }

    static func save(speed: Double, defaults: UserDefaults = .standard) {
        defaults.set(speed, forKey: speedKey)
    }
}

/// Persisted loudness: the app-level volume slider survives relaunches so a
/// quiet-listening session doesn't blast on the next open (YouTube Music
/// remembers your volume). Stored as a raw double; anything outside 0...1
/// or absent reads as the 1.0 default. Isolated-suite testable like the
/// other local stores.
enum LocalVolumeStore {
    static let storageKey = "local_volume"

    static func volume(defaults: UserDefaults = .standard) -> Double? {
        let value = defaults.double(forKey: storageKey)
        return (0...1).contains(value) && defaults.object(forKey: storageKey) != nil ? value : nil
    }

    static func save(_ volume: Double, defaults: UserDefaults = .standard) {
        defaults.set(volume, forKey: storageKey)
    }
}

/// Persisted precache policy (YouTube Music's download-over-Wi-Fi-only
/// preference): when on, the background cache warmup parks itself on
/// metered links; user-initiated downloads ignore the policy.
enum LocalPrecacheStore {
    static let storageKey = "local_precache_wifi_only"

    static func wifiOnly(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: storageKey)
    }

    static func save(wifiOnly: Bool, defaults: UserDefaults = .standard) {
        defaults.set(wifiOnly, forKey: storageKey)
    }
}

/// 曲间过渡 (YTM's crossfade) span choice, persisted like the other
/// playback preferences so a relaunch keeps the ramp armed. Zero means
/// off; the key is absent until the user first picks a span, so a fresh
/// install starts off — and a stored value outside the ladder reads as
/// off rather than a broken ramp.
enum LocalCrossfadeStore {
    static let storageKey = "local_crossfade_seconds"

    static func seconds(defaults: UserDefaults = .standard) -> Double {
        let stored = defaults.double(forKey: storageKey)
        return PlaybackState.crossfadeSpans.contains(stored) ? stored : 0
    }

    static func save(seconds: Double, defaults: UserDefaults = .standard) {
        defaults.set(seconds, forKey: storageKey)
    }
}

/// The 数据节省 toggle (YTM's Data saver), persisted like the other
/// playback preferences so a relaunch keeps the policy armed.
enum LocalDataSaverStore {
    static let storageKey = "local_data_saver_on"

    static func isOn(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: storageKey)
    }

    static func save(on: Bool, defaults: UserDefaults = .standard) {
        defaults.set(on, forKey: storageKey)
    }
}

/// YTM's video toggle (播放页的视频开关): off means the resolve never
/// mounts the video stream — its bytes are never fetched — while the
/// audio keeps playing exactly as before. The key is absent until the
/// user turns video off, so absent reads as on and a fresh install gets
/// video playback without a stored default.
enum LocalVideoPlaybackStore {
    static let storageKey = "local_video_playback_on"

    static func isOn(defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: storageKey) == nil ? true : defaults.bool(forKey: storageKey)
    }

    static func save(on: Bool, defaults: UserDefaults = .standard) {
        defaults.set(on, forKey: storageKey)
    }
}

/// Per-track lyrics offset (the calibration nudges desynced LRC files
/// need): bvid→seconds, so a calibrated timeline survives relaunches.
/// Zero removes the entry — an uncalibrated track stores nothing.
enum LocalLyricOffsetStore {
    static let storageKey = "local_lyric_offsets"

    static func offset(bvid: String, defaults: UserDefaults = .standard) -> Double {
        let raw = defaults.object(forKey: storageKey) as? [String: Any] ?? [:]
        switch raw[bvid] {
        case let n as Double: return n
        case let n as Int: return Double(n)
        case let n as NSNumber: return n.doubleValue
        default: return 0
        }
    }

    static func save(offset: Double, bvid: String, defaults: UserDefaults = .standard) {
        var table = defaults.object(forKey: storageKey) as? [String: Any] ?? [:]
        if offset == 0 { table.removeValue(forKey: bvid) } else { table[bvid] = offset }
        defaults.set(table, forKey: storageKey)
    }
}

/// Persisted lyrics font scale: the chosen LyricScale step survives
/// relaunches (YouTube Music's larger-lyrics preference). Anything not on
/// the step list reads as nil so the view keeps its standard sizing.
/// Isolated-suite testable like the other local stores.
enum LocalLyricScaleStore {
    static let storageKey = "local_lyric_scale"

    static func scale(defaults: UserDefaults = .standard) -> Double? {
        let value = defaults.double(forKey: storageKey)
        return LyricScale.steps.contains(value) ? value : nil
    }

    static func save(_ scale: Double, defaults: UserDefaults = .standard) {
        defaults.set(scale, forKey: storageKey)
    }
}

/// Persisted Up Next queue: the whole queue and the playing slot survive
/// relaunches, so an offline start (catalog fetch fails) still opens with
/// the previous session's queue instead of the lone sample. Online starts
/// hand the queue to the catalog refresh, which stays authoritative.
/// Persisted appearance choice: YouTube Music's 外观 row (跟随系统 / 浅色 /
/// 深色). Stored as the option's tag string; an absent or unknown tag reads
/// as 深色 — the app's original all-dark look — so every surface stays
/// unchanged until the user opts out. The tag→ColorScheme mapping lives in
/// the app layer (this file stays Foundation-only for the core suite).
/// Isolated-suite testable like the other local stores.
enum LocalColorSchemeStore {
    enum Option: String, CaseIterable {
        case system, light, dark

        var label: String {
            switch self {
            case .system: return "跟随系统"
            case .light: return "浅色"
            case .dark: return "深色"
            }
        }
    }

    static let storageKey = "local_color_scheme"

    static func option(defaults: UserDefaults = .standard) -> Option {
        option(fromTag: defaults.string(forKey: storageKey))
    }

    static func option(fromTag tag: String?) -> Option {
        guard let tag, let value = Option(rawValue: tag) else { return .dark }
        return value
    }

    static func save(_ option: Option, defaults: UserDefaults = .standard) {
        defaults.set(option.rawValue, forKey: storageKey)
    }
}

/// An unparsable snapshot reads as nil and the app falls back to its
/// catalog-seeded state. Isolated-suite testable like the other stores.
enum LocalLibraryStore {
    private static let file = URL.applicationSupportDirectory.appendingPathComponent("music-library.json")
    private static let writer = DispatchQueue(label: "music-library-write", qos: .utility)

    static func load() -> [DemoTrack]? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode([DemoTrack].self, from: data)
    }

    static func save(_ tracks: [DemoTrack]) {
        writer.async {
            do {
                try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                try JSONEncoder().encode(tracks).write(to: file, options: .atomic)
            } catch {
                print("library save failed: \(error.localizedDescription)")
            }
        }
    }
}

enum LocalQueueStore {
    struct Snapshot {
        let tracks: [DemoTrack]
        let index: Int
        let shuffledOrder: [Int]?
        let id: String?
    }

    static let snapshotKey = "local_queue_snapshot"
    static let cursorKey = "local_queue_cursor"
    static let tracksKey = "local_queue_tracks"
    static let indexKey = "local_queue_index"

    static func load(defaults: UserDefaults = .standard) -> Snapshot? {
        if let record = defaults.dictionary(forKey: snapshotKey) {
            guard let id = record["id"] as? String, let tracks = decode(record["tracks"] as? Data) else { return nil }
            let cursor = defaults.dictionary(forKey: cursorKey)
            // A cursor written for the previous queue cannot select a row in its replacement.
            let matchingIndex = cursor?["id"] as? String == id ? cursor?["index"] as? Int : nil
            let index = matchingIndex ?? (record["index"] as? Int ?? 0)
            let order = record["shuffle"] as? [Int]
            let validOrder: [Int]? = order.flatMap { values in
                values.count == tracks.count && Set(values) == Set(tracks.indices) ? values : nil
            }
            return Snapshot(tracks: tracks, index: tracks.indices.contains(index) ? index : 0,
                            shuffledOrder: validOrder, id: id)
        }
        guard let tracks = decode(defaults.data(forKey: tracksKey)) else { return nil }
        let index = defaults.integer(forKey: indexKey)
        return Snapshot(tracks: tracks, index: tracks.indices.contains(index) ? index : 0,
                        shuffledOrder: nil, id: nil)
    }

    private static func decode(_ data: Data?) -> [DemoTrack]? {
        guard let data, let tracks = try? JSONDecoder().decode([DemoTrack].self, from: data),
              !tracks.isEmpty else { return nil }
        return tracks
    }

    @discardableResult
    static func save(tracks: [DemoTrack], index: Int, shuffledOrder: [Int]?, defaults: UserDefaults = .standard) -> String? {
        guard !tracks.isEmpty, let data = try? JSONEncoder().encode(tracks) else { return nil }
        let id = UUID().uuidString
        var snapshot: [String: Any] = ["id": id, "tracks": data, "index": index]
        if let shuffledOrder { snapshot["shuffle"] = shuffledOrder }
        defaults.set(snapshot, forKey: snapshotKey)
        if defaults.object(forKey: tracksKey) != nil {
            defaults.removeObject(forKey: tracksKey)
            defaults.removeObject(forKey: indexKey)
        }
        return id
    }

    static func saveIndex(_ index: Int, id: String, defaults: UserDefaults = .standard) {
        let cursor: [String: Any] = ["id": id, "index": index]
        defaults.set(cursor, forKey: cursorKey)
    }

    static func saveOrder(_ order: [Int]?, id: String, defaults: UserDefaults = .standard) {
        guard var snapshot = defaults.dictionary(forKey: snapshotKey), snapshot["id"] as? String == id else { return }
        if let order {
            snapshot["shuffle"] = order
        } else {
            snapshot.removeValue(forKey: "shuffle")
        }
        defaults.set(snapshot, forKey: snapshotKey)
    }
}

/// Local play history: the most recent time each track was played, stored
/// as a bvid→epoch map in UserDefaults — the backbone of a YouTube
/// Music-style 最近播放 section. Kept here so the Foundation-only core
/// test layer can exercise it with an isolated defaults suite, exactly
/// like LocalPlayCounter.
/// One History bucket (a section header plus its bvids): a struct rather
/// than a labeled tuple because SwiftUI's ForEach travels by keypath over
/// Hashable elements, and tuples can never conform.
struct PlayHistoryGroup: Identifiable, Hashable {
    let id: Date
    let label: String
    let bvids: [String]
}

enum LocalPlayHistory {
    static let storageKey = "local_play_history"
    // YouTube Music's pause-watch-history flag: its own key so arming or
    // lifting the pause never touches the timeline, and clearAll leaves
    // the setting alone.
    static let pausedKey = "local_play_history_paused"

    /// While paused, new plays stop entering the store — existing entries
    /// stay put and the 最近播放 timeline freezes; lifting the pause
    /// resumes recording where it left off.
    static func isPaused(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: pausedKey)
    }

    static func setPaused(_ paused: Bool, defaults: UserDefaults = .standard) {
        defaults.set(paused, forKey: pausedKey)
    }

    static func record(bvid: String, at date: Date = Date(), title: String? = nil, pic: String? = nil, defaults: UserDefaults = .standard) {
        // The pause is enforced here so every caller obeys it, not just
        // the one the player remembers to guard.
        guard !isPaused(defaults: defaults) else { return }
        var tally = all(defaults: defaults)
        tally[bvid] = date.timeIntervalSince1970
        defaults.set(tally, forKey: storageKey)
        if let title { saveTitle(title, for: bvid, defaults: defaults) }
        if let pic { savePic(pic, for: bvid, defaults: defaults) }
    }

    /// Title snapshots (the radio seeds' 标题落存储 pattern): the bvid's
    /// display title captured at record time, so a History page row whose
    /// track has left the queue still shows its song instead of a raw BV
    /// id — no per-row network probe (the view endpoint's WAF dice) needed.
    static let titlesKey = "local_play_history_titles"

    static func titleSnapshots(defaults: UserDefaults = .standard) -> [String: String] {
        (defaults.dictionary(forKey: titlesKey) ?? [:]).compactMapValues { $0 as? String }
    }

    static func picSnapshots(defaults: UserDefaults = .standard) -> [String: String] {
        (defaults.dictionary(forKey: picsKey) ?? [:]).compactMapValues { $0 as? String }
    }

    static func title(for bvid: String, defaults: UserDefaults = .standard) -> String? {
        (defaults.dictionary(forKey: titlesKey) ?? [:])[bvid] as? String
    }

    static func saveTitle(_ title: String, for bvid: String, defaults: UserDefaults = .standard) {
        var table = defaults.object(forKey: titlesKey) as? [String: String] ?? [:]
        table[bvid] = title
        defaults.set(table, forKey: titlesKey)
    }

    /// Cover snapshots ride the same record-time channel (feature 30): the
    /// queue row's thumbnail URL persists for orphaned bvids so a History
    /// row still shows artwork after its track leaves the queue — YouTube
    /// Music's history rows all carry one. A parallel [String: String]
    /// table keyed like titlesKey keeps both reads plist-native with no
    /// hand-decode and every write through the same channel.
    static let picsKey = "local_play_history_pics"

    static func pic(for bvid: String, defaults: UserDefaults = .standard) -> String? {
        (defaults.object(forKey: picsKey) as? [String: Any])?[bvid] as? String
    }

    static func savePic(_ pic: String, for bvid: String, defaults: UserDefaults = .standard) {
        var table = defaults.object(forKey: picsKey) as? [String: String] ?? [:]
        table[bvid] = pic
        defaults.set(table, forKey: picsKey)
    }

    /// Bvids ordered most-recent play first.
    static func recentBvids(defaults: UserDefaults = .standard) -> [String] {
        all(defaults: defaults).sorted { $0.value > $1.value }.map(\.key)
    }

    /// History management (YouTube Music's 清除观看记录): empties the whole
    /// store so the 最近播放 section folds away. Title and cover snapshots
    /// are part of the rows' data and go with it; the pause flag stays.
    static func clearAll(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
        defaults.removeObject(forKey: titlesKey)
        defaults.removeObject(forKey: picsKey)
    }

    /// Single-entry history removal (YouTube Music's per-row 删除 from the
    /// History page): drops just this bvid's timestamp, leaving every other
    /// entry's clock untouched so bucket boundaries stay put. Pure so the
    /// core test layer pins the no-op contract on an absent key — the UI
    /// replaying a removal for an already-gone entry must neither crash nor
    /// touch unrelated entries. Unlike record, removal ignores the pause:
    /// the pause freezes new plays in, it never blocks history edits.
    static func removing(_ bvid: String, from entries: [String: Double]) -> [String: Double] {
        guard entries[bvid] != nil else { return entries }
        var entries = entries
        entries[bvid] = nil
        return entries
    }

    /// The store-backed single-entry removal: reads the whole map, drops
    /// the one key, writes the rest back through the same channel record
    /// and clearAll use. An absent key skips the write entirely. The title
    /// snapshot rides along when the tally entry actually goes.
    static func remove(bvid: String, defaults: UserDefaults = .standard) {
        let entries = all(defaults: defaults)
        let updated = removing(bvid, from: entries)
        guard updated.count != entries.count else { return }
        defaults.set(updated, forKey: storageKey)
        // Each snapshot strip is independent: an entry can carry one
        // table without the other, so a missing title must not swallow
        // the cover strip (and vice versa).
        var titles = defaults.object(forKey: titlesKey) as? [String: String] ?? [:]
        if titles[bvid] != nil {
            titles[bvid] = nil
            defaults.set(titles, forKey: titlesKey)
        }
        var pics = defaults.object(forKey: picsKey) as? [String: String] ?? [:]
        if pics[bvid] != nil {
            pics[bvid] = nil
            defaults.set(pics, forKey: picsKey)
        }
    }

    /// Reads the whole map defensively: entries written outside this type
    /// (or an older app version) must not sink unrelated keys.
    static func all(defaults: UserDefaults = .standard) -> [String: Double] {
        let raw = defaults.object(forKey: storageKey) as? [String: Any] ?? [:]
        var tally: [String: Double] = [:]
        for (bvid, value) in raw {
            if let n = value as? Double { tally[bvid] = n }
            else if let n = value as? Int { tally[bvid] = Double(n) }
            else if let n = value as? NSNumber { tally[bvid] = n.doubleValue }
        }
        return tally
    }

    /// The History page's bucketing granularity selector (feature 110's
    /// week/month aggregation): day is YTM's own calendar shape, week and
    /// month collapse the same tally onto calendar week/month starts so
    /// long-range listening reads as fewer, larger sections.
    enum HistoryBucket: String, CaseIterable {
        case day, week, month
    }

    /// YouTube Music's grouped History, calendar-shaped: 今天 and 昨天
    /// stand alone, every day inside the past week shows its weekday
    /// (周三…, one section per distinct day), and older days collapse to
    /// their date label (12月3日). Sections order newest day first, entries
    /// within a section newest play first, empty days never appear. The
    /// calendar comes in as a parameter so the core test layer pins the
    /// bucketing in a fixed timezone instead of trusting the CI runner's
    /// local date.
    ///
    /// `granularity` (feature 110) reroutes the same tally: week/month
    /// modes bucket on the calendar period's start (the dateInterval start
    /// survives DST and month-length drift, unlike -30*day arithmetic),
    /// keep the same newest-first section order and newest-play-first
    /// entries, and drop empty periods the same way. The current/previous
    /// period gets a relative name (本周/上周, 本月/上个月); older periods
    /// fall back to the period-start date label (weeks) or year+month
    /// (months — always carrying the year because the fallback can cross
    /// one). The default `.day` keeps the original YTM shape byte-for-byte.
    static func groups(from tally: [String: Double], now: Date = Date(), calendar: Calendar = .current, granularity: HistoryBucket = .day) -> [PlayHistoryGroup] {
        let day: TimeInterval = 86400
        var dayOrder: [Date] = []
        var byDay: [Date: (label: String, bvids: [String])] = [:]
        for (bvid, epoch) in tally.sorted(by: { $0.value > $1.value }) {
            let played = Date(timeIntervalSince1970: epoch)
            let dayStart = calendar.startOfDay(for: played)
            let label: String
            if calendar.isDate(played, inSameDayAs: now) {
                label = "今天"
            } else if calendar.isDate(played, inSameDayAs: now.addingTimeInterval(-day)) {
                label = "昨天"
            } else if epoch >= now.timeIntervalSince1970 - 7 * day {
                // shortWeekdaySymbols renders 周三 for zh-CN (and Wed for
                // en), which is exactly YTM's weekday section header.
                label = calendar.shortWeekdaySymbols[calendar.component(.weekday, from: played) - 1]
            } else {
                let parts = calendar.dateComponents([.month, .day], from: played)
                label = "\(parts.month ?? 0)月\(parts.day ?? 0)日"
            }
            if byDay[dayStart] == nil {
                dayOrder.append(dayStart)
                byDay[dayStart] = (label, [])
            }
            byDay[dayStart]!.bvids.append(bvid)
        }
        let dayGroups = dayOrder.compactMap { (dayStart: Date) -> PlayHistoryGroup? in
            guard let bucket = byDay[dayStart], !bucket.bvids.isEmpty else { return nil }
            return PlayHistoryGroup(id: dayStart, label: bucket.label, bvids: bucket.bvids)
        }
        if granularity == .day { return dayGroups }

        // Week/month modes: bucket on the calendar period's start, keep
        // the same tally-sorted (newest play first) entry order and the
        // same newest-period-first section order, and drop empty periods
        // the same way the day path does.
        var periodOrder: [Date] = []
        var byPeriod: [Date: (label: String, bvids: [String])] = [:]
        let unit: Calendar.Component = granularity == .week ? .weekOfYear : .month
        // calendar.date(byAdding:) (not -30*day arithmetic) so the previous
        // period lands in the right period even across 28..31-day months.
        let previous = calendar.date(byAdding: unit, value: -1, to: now) ?? now.addingTimeInterval(-7 * 86400)
        for (bvid, epoch) in tally.sorted(by: { $0.value > $1.value }) {
            let played = Date(timeIntervalSince1970: epoch)
            let periodStart = calendar.dateInterval(of: unit, for: played)?.start ?? calendar.startOfDay(for: played)
            let label: String
            switch granularity {
            case .week:
                if calendar.isDate(played, equalTo: now, toGranularity: .weekOfYear) {
                    label = "本周"
                } else if calendar.isDate(played, equalTo: previous, toGranularity: .weekOfYear) {
                    label = "上周"
                } else {
                    let parts = calendar.dateComponents([.month, .day], from: periodStart)
                    label = "\(parts.month ?? 0)月\(parts.day ?? 0)日"
                }
            case .month:
                if calendar.isDate(played, equalTo: now, toGranularity: .month) {
                    label = "本月"
                } else if calendar.isDate(played, equalTo: previous, toGranularity: .month) {
                    label = "上个月"
                } else {
                    let parts = calendar.dateComponents([.year, .month], from: periodStart)
                    label = "\(parts.year ?? 0)年\(parts.month ?? 0)月"
                }
            case .day:
                continue // unreachable: the day path already returned
            }
            if byPeriod[periodStart] == nil {
                periodOrder.append(periodStart)
                byPeriod[periodStart] = (label, [])
            }
            byPeriod[periodStart]!.bvids.append(bvid)
        }
        return periodOrder.compactMap { (periodStart: Date) -> PlayHistoryGroup? in
            guard let bucket = byPeriod[periodStart], !bucket.bvids.isEmpty else { return nil }
            return PlayHistoryGroup(id: periodStart, label: bucket.label, bvids: bucket.bvids)
        }
    }

    /// The History page's search field (YouTube Music's 播放历史搜索框):
    /// keeps every row whose effective title or bvid contains the query
    /// (ASCII case-folded, CJK substring is a plain contains). A blank
    /// query is the page's bucketed mode, so the helper hands back the
    /// recency order unchanged — the caller composes effective titles
    /// the same way historyRow resolves them (queue title first, record
    /// snapshot, raw id fallback) so orphan rows filter on what they
    /// render. The artist arm is the search-as-singer extension (搜歌手
    /// 名也能翻出听过的歌): the caller maps one artist per bvid for
    /// queue-resolved rows; an absent entry simply never matches, which
    /// keeps orphan rows (the snapshot carries only a title) title-only.
    /// Pure: the caller owns recency order, the helper never re-sorts.
    static func filtering(bvids: [String], titles: [String: String], artists: [String: String] = [:], query: String) -> [String] {
        filtering(bvids: bvids, query: query) { (title: titles[$0] ?? "", artist: artists[$0] ?? "") }
    }

    static func filtering(bvids: [String], query: String, metadata: (String) -> (title: String, artist: String)) -> [String] {
        let folded = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !folded.isEmpty else { return bvids }
        return bvids.filter { bvid in
            let row = metadata(bvid)
            return row.title.lowercased().contains(folded)
                || bvid.lowercased().contains(folded)
                || row.artist.lowercased().contains(folded)
        }
    }
}

/// 稍后听（YTM 的 Listen Later）：一个不可删的系统集合，有序数组存
/// bvid、新加入置顶——页面即数组序，播放也按数组序接管队列。标题与
/// 封面快照双表同构 LocalPlayHistory（record-time 捕获，曲目离开队列
/// 后行仍完整渲染）。独立于 LocalPlaylistStore 是因为 Listen Later
/// 不能被删除或改名，是系统语义不是用户集合。
enum LocalListenLater {
    static let storageKey = "local_listen_later"
    static let titlesKey = "local_listen_later_titles"
    static let picsKey = "local_listen_later_pics"

    /// 加入的纯函数：已存在的条目从原位抽出置顶（YTM 的重复加入即
    /// 移动到顶），新条目直接置顶。Core test layer 钉三臂：空库、
    /// 重复置顶、全新前置。
    static func upserting(_ bvid: String, into entries: [String]) -> [String] {
        guard !bvid.isEmpty else { return entries }
        var entries = entries.filter { $0 != bvid }
        entries.insert(bvid, at: 0)
        return entries
    }

    /// 单条移出的纯函数，同一契约同构 LocalPlayHistory.removing：
    /// 缺席键原样返回，重放一次移出不炸不碰邻行。
    static func removing(_ bvid: String, from entries: [String]) -> [String] {
        guard entries.contains(bvid) else { return entries }
        var entries = entries
        entries.removeAll { $0 == bvid }
        return entries
    }

    /// 加入落盘：置顶 + 标题/封面快照随行捕获。
    static func add(bvid: String, title: String? = nil, pic: String? = nil, defaults: UserDefaults = .standard) {
        let updated = upserting(bvid, into: entries(defaults: defaults))
        defaults.set(updated, forKey: storageKey)
        if let title { saveTitle(title, for: bvid, defaults: defaults) }
        if let pic { savePic(pic, for: bvid, defaults: defaults) }
    }

    static func remove(bvid: String, defaults: UserDefaults = .standard) {
        let entries = entries(defaults: defaults)
        let updated = removing(bvid, from: entries)
        guard updated.count != entries.count else { return }
        defaults.set(updated, forKey: storageKey)
        // 快照双表各自独立剥离：缺一张表不得连坐另一张。
        var titles = defaults.object(forKey: titlesKey) as? [String: String] ?? [:]
        if titles[bvid] != nil {
            titles[bvid] = nil
            defaults.set(titles, forKey: titlesKey)
        }
        var pics = defaults.object(forKey: picsKey) as? [String: String] ?? [:]
        if pics[bvid] != nil {
            pics[bvid] = nil
            defaults.set(pics, forKey: picsKey)
        }
    }

    /// 防御读：外界写坏的条目（空串、非字符串元素已由 as? 兜住）不落行。
    static func entries(defaults: UserDefaults = .standard) -> [String] {
        (defaults.stringArray(forKey: storageKey) ?? []).filter { !$0.isEmpty }
    }

    static func contains(_ bvid: String, defaults: UserDefaults = .standard) -> Bool {
        entries(defaults: defaults).contains(bvid)
    }

    /// 清空（YTM 稍后听页菜单）：条目与两张快照表一起走。
    static func clearAll(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
        defaults.removeObject(forKey: titlesKey)
        defaults.removeObject(forKey: picsKey)
    }

    // 标题/封面快照双表，读写形状同构 LocalPlayHistory 的同名表。
    static func title(for bvid: String, defaults: UserDefaults = .standard) -> String? {
        (defaults.object(forKey: titlesKey) as? [String: Any])?[bvid] as? String
    }

    static func saveTitle(_ title: String, for bvid: String, defaults: UserDefaults = .standard) {
        var table = defaults.object(forKey: titlesKey) as? [String: String] ?? [:]
        table[bvid] = title
        defaults.set(table, forKey: titlesKey)
    }

    static func pic(for bvid: String, defaults: UserDefaults = .standard) -> String? {
        (defaults.object(forKey: picsKey) as? [String: Any])?[bvid] as? String
    }

    static func savePic(_ pic: String, for bvid: String, defaults: UserDefaults = .standard) {
        var table = defaults.object(forKey: picsKey) as? [String: String] ?? [:]
        table[bvid] = pic
        defaults.set(table, forKey: picsKey)
    }
}

/// 收藏电台种子（YTM 对电台的持久化缺口在 B 站侧的一等化）：一个种子
/// = 一个 bvid + 重建电台所需的标题快照。标题落存储是因为重播入口
/// startSearchResultRadio 只吃最小 item（firstCID 兜底拉 cid），不回查
/// archive 就能起播；时间戳只管曲库的新到旧排序。
enum LocalRadioSeeds {
    struct Entry: Codable, Equatable {
        var title: String
        var at: Double
    }

    static let storageKey = "radio_seeds"

    /// The toggle as a pure function: a present key drops out, an absent
    /// key enters with the given snapshot. Core test layer pins both arms
    /// plus the idempotent re-toggle.
    static func toggling(_ bvid: String, title: String, at: Double, in entries: [String: Entry]) -> [String: Entry] {
        var entries = entries
        if entries[bvid] != nil {
            entries[bvid] = nil
        } else {
            entries[bvid] = Entry(title: title, at: at)
        }
        return entries
    }

    static func toggle(bvid: String, title: String, at date: Date = Date(), defaults: UserDefaults = .standard) {
        let updated = toggling(bvid, title: title, at: date.timeIntervalSince1970, in: all(defaults: defaults))
        defaults.set(dictionary(updated), forKey: storageKey)
    }

    static func isSeeded(_ bvid: String, defaults: UserDefaults = .standard) -> Bool {
        all(defaults: defaults)[bvid] != nil
    }

    /// Seeds newest-first, so the 曲库's 电台 section reads like the
    /// 最近播放 timeline.
    static func all(defaults: UserDefaults = .standard) -> [String: Entry] {
        let raw = defaults.object(forKey: storageKey) as? [String: Any] ?? [:]
        var tally: [String: Entry] = [:]
        for (bvid, value) in raw {
            // Swift 严格解码遇 JSON 形状漂移会整体抛错——逐条手解，坏行
            // 丢弃不连坐（tolerant-decode 铁律）。
            if let dict = value as? [String: Any],
               let title = dict["title"] as? String,
               let at = dict["at"] as? Double ?? (dict["at"] as? NSNumber)?.doubleValue {
                tally[bvid] = Entry(title: title, at: at)
            }
        }
        return tally
    }

    /// Single-entry removal, same contract as LocalPlayHistory.remove:
    /// absent key is a silent no-op that skips the write.
    static func removingOne(_ bvid: String, from entries: [String: Entry]) -> [String: Entry] {
        guard entries[bvid] != nil else { return entries }
        var entries = entries
        entries[bvid] = nil
        return entries
    }

    static func removeOne(bvid: String, defaults: UserDefaults = .standard) {
        let entries = all(defaults: defaults)
        let updated = removingOne(bvid, from: entries)
        guard updated.count != entries.count else { return }
        defaults.set(dictionary(updated), forKey: storageKey)
    }

    /// UserDefaults 只收 plist 兼容类型——Codable 结构体直接 set 会在运行
    /// 时炸,落盘前摊平成 [String: [String: Any]];读侧 all() 逐条宽容手解。
    private static func dictionary(_ entries: [String: Entry]) -> [String: Any] {
        entries.mapValues { ["title": $0.title, "at": $0.at] }
    }
}

/// 搜索排序筛选（YouTube Music's filter row）：综合排序是 B 站的空参数
/// 缺省，最多播放/最新发布走 `order=click/pubdate`。rawValue 即 API 值，
/// 让客户端层与 chip 层共用同一份真源；core 测试钉住这三组值，防手滑
/// 改坏任一侧。
enum MusicSearchSort: String, CaseIterable {
    case comprehensive = ""
    case byPlay = "click"
    case byDate = "pubdate"

    var label: String {
        switch self {
        case .comprehensive: return "综合排序"
        case .byPlay: return "最多播放"
        case .byDate: return "最新发布"
        }
    }
}

/// 搜索时长筛选（B站 search/type 的 `duration` 免签参数）：0 是空参数
/// 缺省（全部），1/2/3/4 对应 10分钟内/10-30分/30-60分/60分以上。
/// rawValue 即 API 值，客户端层只在非 0 时带参——与 MusicSearchSort
/// 的空串缺省同构；core 测试钉住五组值。
enum MusicSearchDuration: Int, CaseIterable {
    case all = 0
    case under10 = 1
    case mid10to30 = 2
    case long30to60 = 3
    case over60 = 4

    var label: String {
        switch self {
        case .all: return "全部时长"
        case .under10: return "10分钟内"
        case .mid10to30: return "10-30分"
        case .long30to60: return "30-60分"
        case .over60: return "60分以上"
        }
    }
}

/// Recent search terms (YouTube Music's search history): the queries this
/// install ran, most recent first, shown as tappable suggestions whenever
/// the queue search field is empty. Pure helpers so the core test layer
/// can pin dedupe, recency and the cap.
enum LocalSearchHistory {
    static let storageKey = "local_search_history"
    static let limit = 8

    /// Returns the updated history: an already-stored term moves to the
    /// front, a new term is prepended, and the list is capped. Blank terms
    /// are ignored — they can't produce a search.
    static func updated(_ history: [String], with term: String, limit: Int = LocalSearchHistory.limit) -> [String] {
        let trimmed = term.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return history }
        let deduped = [trimmed] + history.filter { $0 != trimmed }
        return Array(deduped.prefix(limit))
    }

    static func all(defaults: UserDefaults = .standard) -> [String] {
        return defaults.stringArray(forKey: storageKey) ?? []
    }

    static func save(_ history: [String], defaults: UserDefaults = .standard) {
        defaults.set(history, forKey: storageKey)
    }

    /// YouTube Music's 清除搜索记录: empties the store so the suggestion
    /// rows fold away.
    static func clearAll(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
    }

    /// YouTube Music's per-row ✕ on recent searches: drops exactly one
    /// term, keeping the rest in order. An absent term returns the list
    /// unchanged so the caller can skip the write.
    static func removing(_ term: String, from history: [String]) -> [String] {
        let filtered = history.filter { $0 != term }
        return filtered.count == history.count ? history : filtered
    }
}

/// 自动连播 (YouTube Music's Start radio) persisted toggle, default off.
/// Kept here so the Foundation-only core test layer can exercise it with an
/// isolated defaults suite.
enum LocalRadioStore {
    static let storageKey = "local_radio_on"

    static func isOn(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: storageKey)
    }

    static func save(_ on: Bool, defaults: UserDefaults = .standard) {
        defaults.set(on, forKey: storageKey)
    }
}

/// Device identity cookie for the related-archive API: requests without one
/// are rejected with code -503, so a random buvid3 is minted once and
/// persisted for the app's lifetime. Isolated-suite testable like
/// LocalRadioStore.
enum LocalBuvidStore {
    static let storageKey = "local_buvid3"

    static func buvid(defaults: UserDefaults = .standard) -> String? {
        let value = defaults.string(forKey: storageKey) ?? ""
        return value.isEmpty ? nil : value
    }

    /// An existing value always wins; a missing one is minted exactly once
    /// per install.
    static func ensure(defaults: UserDefaults = .standard) -> String {
        if let existing = buvid(defaults: defaults) { return existing }
        let fresh = UUID().uuidString + "infoc"
        defaults.set(fresh, forKey: storageKey)
        return fresh
    }
}

/// 歌词翻译显隐开关,持久 UserDefaults:默认开(有翻译数据即显示),用户
/// 显式关闭后才为 false——与 LocalBuvidStore 同款 isolated-suite 可测
/// 模式。无值的旧安装读作 true,行为与功能上线前"看到原文"的期望一致。
enum LyricsTranslationPreference {
    static let storageKey = "local_lyrics_translation_on"

    static func isOn(defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: storageKey) as? Bool ?? true
    }

    static func set(_ on: Bool, defaults: UserDefaults = .standard) {
        defaults.set(on, forKey: storageKey)
    }
}

/// feat 59 响度归一化: 每曲测得的综合响度 (LUFS, BS.1770-4) 本地缓存。
/// 键 `bvid-cid` 与 StreamCache 文件名同构; 存测量值不存增益——目标响度
/// 将来调整无需重新分析, 读取侧经 LoudnessMath 换算即可。isolated-suite
/// 可测同款模式。条目体积极小 (每曲一个 Double), 不设淘汰。
enum LocalLoudnessStore {
    static let storageKey = "local_loudness_lufs"

    static func key(bvid: String, cid: UInt64) -> String {
        "\(bvid)-\(cid)"
    }

    /// 全量读出, 非 finite 条目防御性剔除 (手改 plist 容错)。
    static func lufs(defaults: UserDefaults = .standard) -> [String: Double] {
        let raw = defaults.dictionary(forKey: storageKey) as? [String: NSNumber] ?? [:]
        var out: [String: Double] = [:]
        out.reserveCapacity(raw.count)
        for (k, n) in raw where n.doubleValue.isFinite {
            out[k] = n.doubleValue
        }
        return out
    }

    static func lufs(bvid: String, cid: UInt64, defaults: UserDefaults = .standard) -> Double? {
        lufs(defaults: defaults)[key(bvid: bvid, cid: cid)]
    }

    /// 只在测得时写; 非 finite 静默丢弃。
    static func save(bvid: String, cid: UInt64, _ value: Double, defaults: UserDefaults = .standard) {
        guard value.isFinite else { return }
        var all = lufs(defaults: defaults)
        all[key(bvid: bvid, cid: cid)] = value
        defaults.set(all, forKey: storageKey)
    }

    /// 读取侧一步到位: 未测/关闭恒等 1.0; 测得经 目标−实测 钳位换算。
    /// target 带默认值 nil → 读档位 store, 既有调用签名零破坏。
    static func linearAmp(bvid: String, cid: UInt64, enabled: Bool = true,
                          target: Double? = nil,
                          defaults: UserDefaults = .standard) -> Float {
        guard enabled, let measured = lufs(bvid: bvid, cid: cid, defaults: defaults) else { return 1.0 }
        return LoudnessMath.linearAmp(
            from: LoudnessMath.normalizationGain(measured: measured, target: target ?? LocalLoudnessTargetStore.target()))
    }

    /// 缓存条目删除联动: 删掉 .audio 文件即清测量, 视频文件删除不动。
    static func remove(bvid: String, cid: UInt64, defaults: UserDefaults = .standard) {
        var all = lufs(defaults: defaults)
        guard all.removeValue(forKey: key(bvid: bvid, cid: cid)) != nil else { return }
        defaults.set(all, forKey: storageKey)
    }

    /// 全清 (clearStreamCache 联动)。
    static func removeAll(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
    }

}

/// feat 59 响度均衡开关 (settings Toggle 持久化)。默认关——未测/关闭恒等
/// 增益, 特性零风险 opt-in; 测量不受开关门控, 开启时已测曲目立即生效。
enum LocalLoudnessPrefStore {
    static let storageKey = "loudness_normalization_on"

    static func isOn() -> Bool {
        UserDefaults.standard.object(forKey: storageKey) as? Bool ?? false
    }

    static func save(_ on: Bool) {
        UserDefaults.standard.set(on, forKey: storageKey)
    }
}

/// feat 59 切片C: 目标响度档位 (settings Picker 持久化)。默认 −14 LUFS
/// (流媒体主流基准); 切档即时重算当前曲 amp, 已测曲目免重分析。
enum LocalLoudnessTargetStore {
    static let storageKey = "loudness_target_lufs"
    static let choices: [Double] = [-23, -16, -14, -12]

    static func target(defaults: UserDefaults = .standard) -> Double {
        let raw = defaults.object(forKey: storageKey) as? Double ?? -14
        return choices.contains(raw) ? raw : -14
    }

    static func save(_ value: Double, defaults: UserDefaults = .standard) {
        guard choices.contains(value) else { return }
        defaults.set(value, forKey: storageKey)
    }
}

/// feat 155 跳过静音: 已测曲目的静音区间存储, 形状镜像 LocalLoudnessStore
/// (键 `bvid-cid`、按 cid 隔离、读写双侧防御过滤)。值 = 扁平 [start, end]
/// 秒对; 空数组 = "测过但无静音" 的合法测量, 与缺键 (未测) 区分开,
/// 分析 hook 按缺键重测。
enum LocalSilenceStore {
    static let storageKey = "local_silence_windows"

    static func key(bvid: String, cid: UInt64) -> String {
        "\(bvid)-\(cid)"
    }

    /// 全量读出; 每对必须恰两元素、均 finite、0 ≤ start < end, 其余剔除
    /// (手改 plist 容错, 同 loudness 的非 finite 防御)。
    static func allWindows(defaults: UserDefaults = .standard) -> [String: [SilenceDetection.Window]] {
        let raw = defaults.dictionary(forKey: storageKey) ?? [:]
        var out: [String: [SilenceDetection.Window]] = [:]
        out.reserveCapacity(raw.count)
        for (k, list) in raw {
            guard let pairs = list as? [[Double]] else { continue }
            let valid = pairs.compactMap { pair -> SilenceDetection.Window? in
                guard pair.count == 2 else { return nil }
                let s = pair[0], e = pair[1]
                guard s.isFinite, e.isFinite, s >= 0, s < e else { return nil }
                return SilenceDetection.Window(start: s, end: e)
            }
            out[k] = valid
        }
        return out
    }

    static func windows(bvid: String, cid: UInt64, defaults: UserDefaults = .standard) -> [SilenceDetection.Window] {
        allWindows(defaults: defaults)[key(bvid: bvid, cid: cid)] ?? []
    }

    /// 是否测过 (含"无静音"的空测量); 分析 hook 的重测门。
    static func isMeasured(bvid: String, cid: UInt64, defaults: UserDefaults = .standard) -> Bool {
        defaults.dictionary(forKey: storageKey)?[key(bvid: bvid, cid: cid)] != nil
    }

    /// 只写合法区间, 其余静默剔除; 空数组照写 (标记"测过, 无静音")。
    static func save(bvid: String, cid: UInt64, _ windows: [SilenceDetection.Window], defaults: UserDefaults = .standard) {
        let valid = windows.filter { $0.start.isFinite && $0.end.isFinite && $0.start >= 0 && $0.start < $0.end }
        var all = allWindows(defaults: defaults)
        all[key(bvid: bvid, cid: cid)] = valid
        defaults.set(all.mapValues { $0.map { window in [window.start, window.end] } }, forKey: storageKey)
    }

    /// 缓存条目删除联动: 删掉 .audio 文件即清测量, 视频文件删除不动。
    static func remove(bvid: String, cid: UInt64, defaults: UserDefaults = .standard) {
        var all = allWindows(defaults: defaults)
        guard all.removeValue(forKey: key(bvid: bvid, cid: cid)) != nil else { return }
        defaults.set(all.mapValues { $0.map { window in [window.start, window.end] } }, forKey: storageKey)
    }

    /// 全清 (clearStreamCache 联动)。
    static func removeAll(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
    }
}

/// feat 155 跳过静音开关 (settings Toggle 持久化)。默认关——无区间数据
/// 时门裁决恒 nil, 特性零风险 opt-in; 测量不受开关门控, 开启时已测曲目
/// 立即生效。
enum LocalSkipSilencePrefStore {
    static let storageKey = "skip_silence_on"

    static func isOn() -> Bool {
        UserDefaults.standard.object(forKey: storageKey) as? Bool ?? false
    }

    static func save(_ on: Bool) {
        UserDefaults.standard.set(on, forKey: storageKey)
    }
}

/// feat 167 触感反馈开关 (settings Toggle 持久化)。默认开——feat 122 的
/// 触觉动作本体已在, 这里只加控制面; Haptics 静态门与模型态读同一存储,
/// 单一真源避免双状态漂移。
enum LocalHapticsPrefStore {
    static let storageKey = "haptics_on"

    static func isOn() -> Bool {
        UserDefaults.standard.object(forKey: storageKey) as? Bool ?? true
    }

    static func save(_ on: Bool) {
        UserDefaults.standard.set(on, forKey: storageKey)
    }
}

/// feat 93: 播放控制 Widget 的命令 URL (YTM widget 的 transport row)。
/// 入口组 widget 只前台化; 这一组命令按钮经 widgetURL 回主 App 后由
/// onOpenURL 执行——纯解析函数, 主 App 与 smoke probe 共用同一裁决。
/// scheme 必须 youtubemusic; host command 走 action query, 未知
/// action/缺参数回 nil (nil = 只前台化, 不做事, 同老入口的 open)。
enum WidgetCommand: Equatable {
    case playPause, next, previous, openQueue, openSearch
    /// feat 116 大尺寸小组件: the large tile's catalog rows ride the same
    /// host-split parse surface as queue/search — new rows are new hosts,
    /// never divergent query shapes.
    case openLiked, openListenLater
    /// feat 94 链接直达: a shared youtubemusic://track?bvid=BV... URL drops
    /// the recipient straight onto the track, the same contract Spotlight
    /// continuation rides (queue hit plays in place, else appends+plays).
    /// feat 97 带进度分享: the optional t query carries the share's seek
    /// seconds — a missing or non-integer value parses nil and the command
    /// still lands on the track (the timestamp is a decoration, not the
    /// command).
    case track(bvid: String, t: Int?)
    /// feat 126 无 extension 分享面: youtubemusic://import?bvid=<链接或BV号>
    /// 把一个 B 站视频置顶进稍后听——用户自建 Shortcut 收到 B 站链接后
    /// open 这条 URL 即复刻「添加到 YouTube Music」的分享面。bvid 参数值
    /// 允许裸 BV 号或完整分享 URL（Shortcuts 侧原样透传）；parse 只守
    /// 非空，形状归一在模型层复用 feat 125 的四腿提取，URL 层不做形状
    /// 裁决。
    case importListenLater(bvid: String)
    /// feat 131 分享面浏览深链: youtubemusic://playlist?name=X 落歌单
    /// 详情 sheet（同 feat 119 Spotlight 曲库路由的落点），share 到
    /// Shortcuts 的歌单页链接 open 即复刻。name 只守非空（同 track/
    /// import 契约）；匹配不到的歌单是 presentedSheet 的既有语义，不
    /// 在 URL 层另设防。
    case openPlaylist(name: String)
    /// feat 157 专辑深链: youtubemusic://album?name=X 落专辑详情
    /// sheet（presentedSheet 的 .album 面，播放页标题行已是同一落点）。
    /// name 只守非空（同 playlist 契约）；匹配不到的专辑是
    /// presentedSheet 的既有语义，不在 URL 层另设防。
    case openAlbum(name: String)
    /// feat 158 艺人深链: youtubemusic://artist?name=X 落艺人详情
    /// sheet（presentedSheet 的 .artist 面，专辑页/播放页艺人行同落点）。
    /// name 只守非空（同 album 契约）；匹配不到的艺人是
    /// presentedSheet 的既有语义，不在 URL 层另设防。
    case openArtist(name: String)
    /// feat 159 合集深链: youtubemusic://season?bvid=BV 落合集详情
    /// sheet（presentedSheet 的 .season 面，货架行点开同落点）。bvid 只
    /// 守非空（同 track/import 契约）——锚是合集任一集的 bvid（成员的
    /// view 响应都折回同一 ugc_season），view 抓取失败/空合集是既有
    /// 抓取语义，不在 URL 层另设防。
    case openSeason(bvid: String)
    /// feat 131 的电台侧: youtubemusic://source?raw=Y 起播固定源电台
    /// （supermix/liked/listenLater/libraryShuffle），raw 走 ShortcutSource
    /// 解析——未命中回 nil，不脑补成默认源（同 unknownSource 哲学）。
    case openSource(ShortcutSource)

    static let scheme = "youtubemusic"
    static let commandHost = "command"
    static let trackHost = "track"
    static let importHost = "import"
    static let playlistHost = "playlist"
    static let albumHost = "album"
    static let artistHost = "artist"
    static let seasonHost = "season"
    static let sourceHost = "source"

    static func parse(_ url: URL) -> WidgetCommand? {
        guard url.scheme?.lowercased() == scheme else { return nil }
        guard let host = url.host?.lowercased() else { return nil }
        switch host {
        case "queue":
            return .openQueue
        case "search":
            return .openSearch
        case "liked":
            return .openLiked
        case "listenlater":
            return .openListenLater
        case commandHost:
            let action = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?
                .first { $0.name.lowercased() == "action" }?
                .value?
                .lowercased()
            switch action {
            case "playpause": return .playPause
            case "next": return .next
            case "previous": return .previous
            default: return nil
            }
        case trackHost:
            // 链接直达: the bvid query value is the whole command. A missing
            // or empty value parses nil = front-only, exactly like an
            // unknown action — the app surface never fakes a track. feat 97
            // 带进度分享: the optional t query rides along as an
            // exact-integer decoration — absent, empty, or non-integer
            // drops the seek and keeps the 94 command intact (negative
            // parses honestly; the seek side clamps).
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems
            let bvid = items?
                .first { $0.name.lowercased() == "bvid" }?
                .value?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard let bvid, !bvid.isEmpty else { return nil }
            let t = items?
                .first { $0.name.lowercased() == "t" }?
                .value
                .flatMap { Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
            return .track(bvid: bvid, t: t)
        case importHost:
            // 导入面 (feat 126): the bvid query value is the whole command
            // — same non-empty-only contract as track, and the same honest
            // nil for a missing or empty value. 形状 (裸 BV vs 完整 URL)
            // 不在此裁决: the model layer normalizes through the shared
            // text extractor, so a Shortcut can pass the share URL as-is.
            let bvid = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?
                .first { $0.name.lowercased() == "bvid" }?
                .value?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard let bvid, !bvid.isEmpty else { return nil }
            return .importListenLater(bvid: bvid)
        case playlistHost:
            // feat 131 浏览深链: the name query value is the whole
            // command — same non-empty-only contract as track/import. A
            // missing or empty value parses nil = front-only; resolving
            // the name against the store stays the model layer's job.
            let name = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?
                .first { $0.name.lowercased() == "name" }?
                .value?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard let name, !name.isEmpty else { return nil }
            return .openPlaylist(name: name)
        case albumHost:
            // feat 157 专辑深链: the name query value is the whole
            // command — the same non-empty-only contract as playlist. A
            // missing or empty value parses nil = front-only; resolving
            // the name against the library stays the model layer's job.
            let name = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?
                .first { $0.name.lowercased() == "name" }?
                .value?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard let name, !name.isEmpty else { return nil }
            return .openAlbum(name: name)
        case artistHost:
            // feat 158 艺人深链: the name query value is the whole
            // command — the same non-empty-only contract as album. A
            // missing or empty value parses nil = front-only; resolving
            // the name against the library stays the model layer's job.
            let name = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?
                .first { $0.name.lowercased() == "name" }?
                .value?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard let name, !name.isEmpty else { return nil }
            return .openArtist(name: name)
        case seasonHost:
            // feat 159 合集深链: the bvid query value is the whole
            // command — the same non-empty-only contract as track/import.
            // A missing or empty value parses nil = front-only; resolving
            // the bvid against view() stays the model layer's job.
            let bvid = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?
                .first { $0.name.lowercased() == "bvid" }?
                .value?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard let bvid, !bvid.isEmpty else { return nil }
            return .openSeason(bvid: bvid)
        case sourceHost:
            // feat 131 电台深链: raw 解析走 ShortcutSource 枚举——只有
            // 真命中的源落命令，未知 raw 回 nil 不脑补成默认源（同
            // SpotlightRoute 未知前缀拒绝的哲学）。
            let raw = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?
                .first { $0.name.lowercased() == "raw" }?
                .value?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard let raw, let source = ShortcutSource(rawValue: raw) else { return nil }
            return .openSource(source)
        default:
            return nil
        }
    }
}

enum TrackLink {
    private static let videoBase = URL(string: "https://www.bilibili.com/video")!

    static func url(for bvid: String, page: Int? = nil) -> URL {
        let url = videoBase.appendingPathComponent(bvid)
        guard let page, page > 0, var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url
        }
        components.queryItems = [URLQueryItem(name: "p", value: String(page))]
        return components.url ?? url
    }

    static func timeStamped(_ url: URL, at seconds: Double?) -> URL {
        guard let seconds, let time = Int(exactly: seconds.rounded(.down)), time > 0,
              var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url
        }
        var items = (components.queryItems ?? []).filter { $0.name != "t" }
        items.append(URLQueryItem(name: "t", value: String(time)))
        components.queryItems = items
        return components.url ?? url
    }

    static func page(in url: URL) -> Int? {
        guard let value = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "p" })?.value,
              let page = Int(value), page > 0 else { return nil }
        return page
    }
}

/// feat 132 出站深链: 分享面递出去的 App 内直开链接（收件人装有本
/// App 时点开直达对象，没装则系统回落浏览器）。生成侧与
/// WidgetCommand.parse 严格同一套 host/参数契约——track 的 bvid+t、
/// playlist 的 name、source 的 raw——往返由 CorePlaybackTests 钉住。
/// 输入裁决不做在这里：trim/非空/未知 raw 的守门全部留在 parse，
/// 生成器只负责忠实地把值编进 URL。
enum AppDeepLink {
    /// youtubemusic://track?bvid=<bv>[&t=<秒>]——t 只在正整数秒时带上
    /// （0/负秒不带，同 TrackLink.timeStamped 的守门）。
    static func track(_ bvid: String, at seconds: Double? = nil) -> URL {
        var components = URLComponents()
        components.scheme = WidgetCommand.scheme
        components.host = WidgetCommand.trackHost
        var items = [URLQueryItem(name: "bvid", value: bvid)]
        if let seconds, let time = Int(exactly: seconds.rounded(.down)), time > 0 {
            items.append(URLQueryItem(name: "t", value: String(time)))
        }
        components.queryItems = items
        return components.url!
    }

    /// youtubemusic://playlist?name=<名>——CJK 由 URLComponents 自动
    /// percent 编码，parse 侧解码+trim，往返净效果一致。
    static func playlist(_ name: String) -> URL {
        var components = URLComponents()
        components.scheme = WidgetCommand.scheme
        components.host = WidgetCommand.playlistHost
        components.queryItems = [URLQueryItem(name: "name", value: name)]
        return components.url!
    }

    /// youtubemusic://source?raw=<rawValue>——raw 就是 ShortcutSource
    /// 的 rawValue，未知/改动 raw 由 parse 侧折 nil。
    static func source(_ source: ShortcutSource) -> URL {
        var components = URLComponents()
        components.scheme = WidgetCommand.scheme
        components.host = WidgetCommand.sourceHost
        components.queryItems = [URLQueryItem(name: "raw", value: source.rawValue)]
        return components.url!
    }

    /// youtubemusic://album?name=<名>——feat 157 的专辑详情出站面，
    /// 与 playlist 构造器同形：CJK 由 URLComponents 自动 percent 编码，
    /// parse 侧解码+trim，往返净效果一致。
    static func album(_ name: String) -> URL {
        var components = URLComponents()
        components.scheme = WidgetCommand.scheme
        components.host = WidgetCommand.albumHost
        components.queryItems = [URLQueryItem(name: "name", value: name)]
        return components.url!
    }

    /// youtubemusic://artist?name=<名>——feat 158 的艺人详情出站面，
    /// 与 album 构造器同形：CJK 由 URLComponents 自动 percent 编码，
    /// parse 侧解码+trim，往返净效果一致。
        static func artist(_ name: String) -> URL {
            var components = URLComponents()
            components.scheme = WidgetCommand.scheme
            components.host = WidgetCommand.artistHost
            components.queryItems = [URLQueryItem(name: "name", value: name)]
            return components.url!
        }

        /// youtubemusic://season?bvid=<bv>——feat 159 的合集详情出站面，
        /// 与 track 构造器同形：锚是合集任一集的 bvid，AV 号字段由
        /// URLComponents 自动 percent 编码（bvid 是 ASCII，直落原样）。
        static func season(_ bvid: String) -> URL {
            var components = URLComponents()
            components.scheme = WidgetCommand.scheme
            components.host = WidgetCommand.seasonHost
            components.queryItems = [URLQueryItem(name: "bvid", value: bvid)]
            return components.url!
        }
}

/// feat 95 视频画面截图: the share filename for one captured frame. The
/// name is the capture's only user-visible surface, so the formatter lives
/// in the Foundation-only core test layer next to TrackLink. A negative or
/// non-finite clock reading clamps to 0 — a paused player can carry a
/// non-finite head, and that frame still deserves a name. Seconds floor
/// (not round), so 123.9 and 123.0 share one name and 0.9 never rounds up
/// to 1; the bvid passes through verbatim like TrackLink.url.
enum FrameCapture {
    static let fileExtension = "png"

    static func fileName(bvid: String, seconds: Double) -> String {
        let safeSeconds = seconds.isFinite && seconds > 0
            ? Int(seconds.rounded(.down)) : 0
        return "\(bvid)-\(safeSeconds)-frame.\(fileExtension)"
    }
}

/// feat 115 键盘快捷键: the resolution of one hardware-key press. The
/// iPad keyboard is the third frontend under the same contract as the
/// car (feat 114) — the key map lives here, the model routes the action
/// to the very playback entries the buttons, remote commands and
/// shortcuts already drive; no keyboard-specific queue is derived.
enum KeyboardAction: Equatable {
    case playPause, seekBack, seekForward, skipPrevious, skipNext
    case toggleRepeat, toggleShuffle, toggleQueue
}

enum KeyboardRoute {
    /// YTM web's shortcut map, minus mute (the app has no mute surface).
    /// Letters lower-case before matching: SwiftUI delivers the shifted
    /// glyphs as "J"/"L" with the shift flag set, and the flag — not the
    /// glyph case — is what separates seek from skip.
    static func action(forKey key: String, shift: Bool) -> KeyboardAction? {
        switch key.lowercased() {
        case " ", "k": return .playPause
        case "j": return shift ? .skipPrevious : .seekBack
        case "l": return shift ? .skipNext : .seekForward
        case "r": return .toggleRepeat
        case "s": return .toggleShuffle
        case "q": return .toggleQueue
        default: return nil
        }
    }
}

/// feat 119 Spotlight 曲库索引: how a system-search hit maps back into
/// the app. feat 94's donation keys items by plain bvid, so an unprefixed
/// identifier stays a track; the catalog extensions (playlists, albums,
/// artists) carry a kind prefix. Pure string work so the core pins can
/// hold the scheme without CoreSpotlight in the core compile.
enum SpotlightRoute {
    enum Target: Equatable {
        case track(bvid: String)
        case playlist(String)
        case album(String)
        case artist(String)
    }

    /// Unknown "x:" prefixes reject rather than fall through to track —
    /// a malformed identifier must not silently start a garbage search.
    static func route(_ identifier: String) -> Target? {
        let trimmed = identifier.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        for (prefix, make) in [("playlist:", Target.playlist), ("album:", Target.album), ("artist:", Target.artist)] {
            if trimmed.hasPrefix(prefix) {
                let name = String(trimmed.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces)
                guard !name.isEmpty else { return nil }
                return make(name)
            }
        }
        // The reject branch the header comment promises: any other
        // prefix-like "x:..." shape must not fall through to track —
        // a malformed identifier starts a garbage search otherwise.
        if let colon = trimmed.firstIndex(of: ":"), !trimmed[..<colon].isEmpty {
            return nil
        }
        return .track(bvid: trimmed)
    }
}

/// feat 120 锁屏/灵动岛播控: the Live Activity control buttons ride one
/// NotificationCenter wire string ("activity:<cmd>"), routed by the same
/// prefix scheme as SpotlightRoute. Pure string work so the core pins
/// hold the wire without AppIntents in the core compile. feat 121 补 prev:
/// 桌面播控 Widget 的交互按钮走同一条线串。
enum ActivityCommand: String {
    case playPause
    case next
    case prev
    /// feat 124 Siri 语音面：语音命令是确定性动作而非切换——"暂停"必须
    /// 暂停、"继续"必须播放，不能落进 toggle 的掷骰。UI 面继续用
    /// playPause，这两个新命令只给语音入口。
    case play
    case pause
    /// feat 128 Siri 收藏面：语音"收藏这首歌"——对当前播放曲 toggleLike，
    /// 语义本就是切换（再喊一次取消收藏），无态短路问题。
    case like
    /// feat 129 Siri 稍后听面：语音"稍后听这首歌"——对当前播放曲
    /// toggleListenLater，同为切换语义（再喊一次移出），复用 UI 行菜单路。
    case listenLater

    /// Unknown suffixes reject — a stale widget payload must not fire a
    /// random command; an unprefixed string stays unrouted (Spotlight's
    /// plain-bvid channel lives on its own wire).
    static func route(_ raw: String?) -> ActivityCommand? {
        guard let raw, raw.hasPrefix("activity:") else { return nil }
        return ActivityCommand(rawValue: String(raw.dropFirst("activity:".count)))
    }
}

/// feat 119 Spotlight 曲库索引: the library snapshot → search-entry
/// builder. App-side SpotlightIndexer converts these into
/// CSSearchableItems; core only owns shapes, order, dedupe and the cap.
enum SpotlightCatalog {
    struct Entry: Equatable {
        let identifier: String
        let title: String
        let subtitle: String
        let kind: String
    }

    struct Snapshot {
        var tracks: [DemoTrack] = []
        var playlists: [(name: String, count: Int)] = []
        var likedCount = 0
        var listenLaterCount = 0
        var albums: [String] = []
        var artists: [String] = []
    }

    /// Index writes are eventual anyway; the cap keeps a huge library
    /// from stalling CSSearchableIndex on every refresh.
    static let maxEntries = 500

    static func entries(_ snapshot: Snapshot) -> [Entry] {
        var out: [Entry] = []
        var seenBvids = Set<String>()
        for track in snapshot.tracks {
            guard !track.bvid.isEmpty, !seenBvids.contains(track.bvid) else { continue }
            seenBvids.insert(track.bvid)
            let subtitle = track.album.isEmpty ? track.artist : "\(track.artist) · \(track.album)"
            out.append(Entry(identifier: track.bvid, title: track.title, subtitle: subtitle, kind: "audio"))
        }
        for playlist in snapshot.playlists where !playlist.name.isEmpty {
            out.append(Entry(identifier: "playlist:\(playlist.name)", title: playlist.name,
                             subtitle: "\(playlist.count) 首", kind: "playlist"))
        }
        if snapshot.likedCount > 0 {
            out.append(Entry(identifier: "playlist:喜欢的歌曲", title: "喜欢的歌曲",
                             subtitle: "\(snapshot.likedCount) 首", kind: "playlist"))
        }
        if snapshot.listenLaterCount > 0 {
            out.append(Entry(identifier: "playlist:稍后听", title: "稍后听",
                             subtitle: "\(snapshot.listenLaterCount) 首", kind: "playlist"))
        }
        var seenAlbums = Set<String>()
        for album in snapshot.albums where !album.isEmpty && !seenAlbums.contains(album) {
            seenAlbums.insert(album)
            out.append(Entry(identifier: "album:\(album)", title: album, subtitle: "专辑", kind: "album"))
        }
        var seenArtists = Set<String>()
        for artist in snapshot.artists where !artist.isEmpty && !seenArtists.contains(artist) {
            seenArtists.insert(artist)
            out.append(Entry(identifier: "artist:\(artist)", title: artist, subtitle: "艺人", kind: "artist"))
        }
        return Array(out.prefix(maxEntries))
    }
}

// feat 147 语音搜索: 识别器原始转写 → 搜索词的纯函数整理面。
enum VoiceQuery {
    /// 剥首尾空白与结尾连续标点(识别器常给句子补句号),内部空白压成单空格;
    /// 剥完只剩符号的转写返回空串,避免把纯噪声喂进搜索。
    static func cleanup(_ transcript: String) -> String {
        var text = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        while let last = text.last, "。！？，、；,.!?;:".contains(last) {
            text.removeLast()
        }
        let words = text.split(whereSeparator: { $0.isWhitespace || $0.isNewline })
        let joined = words.joined(separator: " ")
        guard joined.contains(where: { !$0.isPunctuation && !$0.isSymbol && !$0.isWhitespace }) else { return "" }
        return joined
    }
}
