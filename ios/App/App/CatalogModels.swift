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
    var isLocal: Bool { LocalImportStore.isLocalBvid(bvid) }
    var hasPlaybackSource: Bool { isLocal || cid != 0 }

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

/// Local playback is the only source of increments. Sync compares device
/// counts with the server without importing plays from other devices.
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

    private static func isVideoID(_ id: String) -> Bool {
        id.hasPrefix("BV") && id.utf8.count == 12 && id.utf8.dropFirst(2).allSatisfy {
            (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0)
        }
    }

    static func pendingUploads(local: [String: Int], acknowledged: [String: Int]) -> [(key: String, value: Int)] {
        local.filter {
            $0.value > 0 && acknowledged[$0.key] != $0.value && isVideoID($0.key)
        }.sorted { $0.key < $1.key }
    }

    /// PostgreSQL int8 may arrive as a string. A missing response leaves the
    /// last successful upload receipts intact.
    static func remoteCounts(from data: Data) -> [String: Int]? {
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let items = root["items"] as? [[String: Any]] else { return nil }
        var tally: [String: Int] = [:]
        for item in items {
            guard let bvid = item["video_id"] as? String, isVideoID(bvid) else { continue }
            let raw = item["play_count"]
            var value: Int?
            if let n = raw as? Int { value = n }
            else if let n = raw as? NSNumber { value = n.intValue }
            else if let text = raw as? String { value = Int(text) }
            guard let value, value > 0 else { continue }
            tally[bvid] = value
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

    /// feat 234 最常听专辑: bvid→专辑名解析后按专辑聚合播放计数, 同一张
    /// 专辑里的多首歌的播放次数折叠进一个桶。解析走 bvid→album 映射, 所
    /// 以曲库已经不认识的 bvid 不落位也不进「未知专辑」桶 (与 topArtists
    /// 同契约)。最重在前; 并列按专辑名排序保证跨启动确定序。
    static func topAlbums(_ tally: [String: Int], albums: [String: String]) -> [(name: String, count: Int)] {
        var sums: [String: Int] = [:]
        for (bvid, count) in tally where count > 0 {
            if let album = albums[bvid] { sums[album, default: 0] += count }
        }
        return sums.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
            .map { (name: $0.key, count: $0.value) }
    }

    /// feat 235 收听次数分布: 把曲目按各自播放次数落进四个深度桶 (恰 1
    /// 次 / 恰 2 次 / 3–5 次 / 6 次以上), 每格数「种」数——即落入该深度
    /// 的不同 bvid 有几个。零计数条目不算种 (与 uniqueTracks 同契约),
    /// 空表四格全零, 桶序固定从浅到深。
    static func countBuckets(_ tally: [String: Int]) -> [Int] {
        var bins = [0, 0, 0, 0]
        for count in tally.values where count > 0 {
            if count == 1 { bins[0] += 1 }
            else if count == 2 { bins[1] += 1 }
            else if count <= 5 { bins[2] += 1 }
            else { bins[3] += 1 }
        }
        return bins
    }

    /// feat 227 收听时段热力图: 24 格直方图, 每格数一条 history 条目落进
    /// 哪个本地小时 (history 与 activeDays 同源同契约——bvid→最近一次播放
    /// 时间戳, calendar 注入让钉测钉死小时边界)。
    static func hourHistogram(history: [String: Double], calendar: Calendar = .current) -> [Int] {
        var bins = Array(repeating: 0, count: 24)
        for stamp in history.values {
            bins[calendar.component(.hour, from: Date(timeIntervalSince1970: stamp))] += 1
        }
        return bins
    }

    /// The heatmap's headline: the heaviest hour, earliest on ties;
    /// an all-zero histogram names nothing.
    static func peakHour(_ bins: [Int]) -> Int? {
        guard let best = bins.max(), best > 0 else { return nil }
        return bins.firstIndex(of: best)
    }

    /// feat 228 收听趋势: 最近 `days` 个本地日历日的每日播放条目数, 旧→新
    /// (索引 0 = days-1 天前, 末位 = 今天)。history 与 activeDays/
    /// hourHistogram 同源同契约——bvid→最近一次播放时间戳; today 与
    /// calendar 都注入让钉测钉死窗口边界, 不被当前时刻或时区漂移。窗口外
    /// 的条目不计。
    static func dayTrend(history: [String: Double], today: Date, days: Int, calendar: Calendar = .current) -> [Int] {
        guard days > 0 else { return [] }
        var bins = Array(repeating: 0, count: days)
        let todayStart = calendar.startOfDay(for: today)
        for stamp in history.values {
            let dayStart = calendar.startOfDay(for: Date(timeIntervalSince1970: stamp))
            let offset = calendar.dateComponents([.day], from: dayStart, to: todayStart).day ?? Int.max
            if offset >= 0 && offset < days { bins[days - 1 - offset] += 1 }
        }
        return bins
    }

    /// feat 228 连听天数: 从今天往回数连续有播放的日历日数, 今天没有
    /// 播放即 0 (严格含今天语义)。
    static func streakDays(history: [String: Double], today: Date, calendar: Calendar = .current) -> Int {
        let playedDays = Set(history.values.map { calendar.startOfDay(for: Date(timeIntervalSince1970: $0)) })
        var day = calendar.startOfDay(for: today)
        var streak = 0
        while playedDays.contains(day) {
            streak += 1
            day = calendar.date(byAdding: .day, value: -1, to: day) ?? day.addingTimeInterval(-86400)
        }
        return streak
    }

    /// feat 229 收听星期分布: 7 格直方图, 每格数一条 history 条目落进星
    /// 期几——索引 0 = 周一 … 6 = 周日 (YTM 周开头语义, Calendar.weekday
    /// 的 1=周日 换算进周一开头的格序)。history 与 hourHistogram 同源同
    /// 契约——bvid→最近一次播放时间戳, calendar 注入让钉测钉死星期边界。
    static func weekdayHistogram(history: [String: Double], calendar: Calendar = .current) -> [Int] {
        var bins = Array(repeating: 0, count: 7)
        for stamp in history.values {
            let weekday = calendar.component(.weekday, from: Date(timeIntervalSince1970: stamp))
            bins[(weekday - 2 + 7) % 7] += 1
        }
        return bins
    }

    /// The weekday card's headline: the busiest weekday, earliest on ties;
    /// an all-zero histogram names nothing.
    static func peakWeekday(_ bins: [Int]) -> Int? {
        guard let best = bins.max(), best > 0 else { return nil }
        return bins.firstIndex(of: best)
    }

    /// feat 230 收听月度趋势: months 格逐月计数趋势数组, 每格数一条
    /// history 条目落进哪个日历月——最后一格锚定今天所在月, 往前回推;
    /// 空集全零填充, 窗口外的旧月直接截断。history 与 hourHistogram/
    /// dayTrend/weekdayHistogram 同源同契约——bvid→最近一次播放时间戳,
    /// calendar 注入让钉测钉死月界。逐条目先归到它自己的月初再沿锚点
    /// 向回走对齐, 月界判定只认月初午夜, 不被当日时钟漂移干扰。
    static func monthTrend(history: [String: Double], today: Date, months: Int = 12, calendar: Calendar = .current) -> [Int] {
        guard months > 0 else { return [] }
        let anchor = calendar.date(from: calendar.dateComponents([.year, .month], from: today))
            ?? calendar.startOfDay(for: today)
        var bins = Array(repeating: 0, count: months)
        for stamp in history.values {
            let date = Date(timeIntervalSince1970: stamp)
            let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: date)) ?? date
            var cursor = anchor
            for o in stride(from: months - 1, through: 0, by: -1) {
                if cursor == monthStart {
                    bins[o] += 1
                    break
                }
                cursor = calendar.date(byAdding: .month, value: -1, to: cursor) ?? cursor
            }
        }
        return bins
    }

    /// The month card's headline: the busiest month, earliest on ties;
    /// an all-zero trend names nothing.
    static func peakMonth(_ bins: [Int]) -> Int? {
        guard let best = bins.max(), best > 0 else { return nil }
        return bins.firstIndex(of: best)
    }

    /// feat 231 收听纪录: 全库(无窗口截断)最忙单个自然日——逐条目按
    /// startOfDay 落格计数, 峰值格计数最大者胜, 并列取最早的一天;
    /// 空集 nil。与 228 dayTrend 的差别只在窗口: trend 只看今天往前
    /// N 天, 纪录扫整段 history。history 与 hourHistogram 同源同契约
    /// ——bvid→最近一次播放时间戳, calendar 注入钉死日界不被时区漂移。
    static func busiestDay(history: [String: Double], calendar: Calendar = .current) -> (day: Date, count: Int)? {
        var counts: [Date: Int] = [:]
        for stamp in history.values {
            let day = calendar.startOfDay(for: Date(timeIntervalSince1970: stamp))
            counts[day, default: 0] += 1
        }
        var best: (day: Date, count: Int)? = nil
        for (day, count) in counts {
            if best == nil || count > best!.count || (count == best!.count && day < best!.day) {
                best = (day, count)
            }
        }
        return best
    }

    /// feat 231 收听纪录: 全库最忙单个自然月——逐条目归到自己月初再
    /// 聚合, 峰值月并列取最早; 空集 nil。与 230 monthTrend 的差别只在
    /// 窗口: trend 只看 12 格, 纪录扫整段 history, 与 busiestDay 同族
    /// 差别只在落格粒度(日 vs 月)。
    static func busiestMonth(history: [String: Double], calendar: Calendar = .current) -> (monthStart: Date, count: Int)? {
        var counts: [Date: Int] = [:]
        for stamp in history.values {
            let date = Date(timeIntervalSince1970: stamp)
            let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: date)) ?? date
            counts[monthStart, default: 0] += 1
        }
        var best: (monthStart: Date, count: Int)? = nil
        for (monthStart, count) in counts {
            if best == nil || count > best!.count || (count == best!.count && monthStart < best!.monthStart) {
                best = (monthStart, count)
            }
        }
        return best
    }

    /// feat 232 收听概览: 有声量曲种数——播放计数里 count>0 的键才计入
    /// (0 计数与防御性负值不算种), 与 226 CSV 导出同真源 playCounts。
    static func uniqueTracks(_ tally: [String: Int]) -> Int {
        tally.values.filter { $0 > 0 }.count
    }

    /// feat 232 收听概览: 收听天数跨度——最早一条 history 条目的自然日到
    /// 今天(两端含)的日历日数, 空集 nil。与 228 streakDays 相对: streak
    /// 从今天往回连续、断档即止; 跨度只看首尾, 中间断档不截断。
    static func listeningDays(history: [String: Double], today: Date, calendar: Calendar = .current) -> Int? {
        guard let earliest = history.values.map({ calendar.startOfDay(for: Date(timeIntervalSince1970: $0)) }).min() else {
            return nil
        }
        let todayStart = calendar.startOfDay(for: today)
        return (calendar.dateComponents([.day], from: earliest, to: todayStart).day ?? 0) + 1
    }

    /// feat 232 收听概览: 日均播放——总次数平摊到收听天数, 向下取整;
    /// 天数非正(空集/防御)归 0。
    static func dailyAverage(total: Int, days: Int) -> Int {
        days > 0 ? total / days : 0
    }

    /// feat 233 首听日期: 全史最早一条 history 条目的自然日, 空集 nil。
    /// YTM 统计页 "Listening since" 对等面; 与 231 busiestDay 同族——
    /// 差别只在聚合: busiestDay 数落格频次取峰值, firstListen 取最小戳,
    /// 并列同刻同格只回一个。
    static func firstListen(history: [String: Double], calendar: Calendar = .current) -> Date? {
        history.values.map({ calendar.startOfDay(for: Date(timeIntervalSince1970: $0)) }).min()
    }

    /// feat 236 最近收听: 全史最新一条 history 条目的自然日, 空集 nil。
    /// 与 233 firstListen 互为镜像——firstListen 取最小戳看起点,
    /// lastListen 取最大戳看终点; 逐条 startOfDay 后再取 max, 并列同刻
    /// 同格只回一个, 不重复数同日多枚。
    static func lastListen(history: [String: Double], calendar: Calendar = .current) -> Date? {
        history.values.map({ calendar.startOfDay(for: Date(timeIntervalSince1970: $0)) }).max()
    }

    /// feat 237 最长空窗: 首听日到今天之间最长一段连续无任何收听记录的
    /// 日历日数, 空集 nil。与 228 streakDays 互为负像——streak 数连续有
    /// 播放的日段, 本函数数连续无播放的日段: 相邻收听日之间零日段长
    /// (间隔-1) 与尾段(最近收听日到今天, 不含收听日本身)取最大, 今天有
    /// 收听且各间隔均 ≤1 天时回 0。
    static func longestGapDays(history: [String: Double], today: Date, calendar: Calendar = .current) -> Int? {
        guard !history.isEmpty else { return nil }
        let days = Set(history.values.map { calendar.startOfDay(for: Date(timeIntervalSince1970: $0)) }).sorted()
        let todayStart = calendar.startOfDay(for: today)
        var longest = 0
        var previous = days[0]
        for day in days.dropFirst() {
            let gap = (calendar.dateComponents([.day], from: previous, to: day).day ?? 0) - 1
            if gap > longest { longest = gap }
            previous = day
        }
        let trailing = calendar.dateComponents([.day], from: previous, to: todayStart).day ?? 0
        return max(longest, max(0, trailing))
    }

    /// feat 238 最长连听: 全史最长一段连续有收听记录的日历日数, 空集
    /// nil。与 237 longestGapDays 互为镜像——gap 数连续无播放日段(尾段
    /// 吃 today), 本函数数连续有播放日段; 不吃 today——历史极值不随
    /// 今天衰减(228 streakDays 数「从今天回溯的当前连听」, 本函数扫全
    /// 史终局), 单枚旧历史 streak 恒 1 而 gap 随尾段增长。
    static func longestStreakDays(history: [String: Double], calendar: Calendar = .current) -> Int? {
        guard !history.isEmpty else { return nil }
        let days = Set(history.values.map { calendar.startOfDay(for: Date(timeIntervalSince1970: $0)) }).sorted()
        var longest = 1
        var run = 1
        var previous = days[0]
        for day in days.dropFirst() {
            if calendar.dateComponents([.day], from: previous, to: day).day == 1 {
                run += 1
            } else {
                run = 1
            }
            if run > longest { longest = run }
            previous = day
        }
        return longest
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
    /// 时间倒序)。
    static func upserting(_ bvid: String, into entries: [String]) -> [String] {
        guard !bvid.isEmpty else { return entries }
        return [bvid] + entries.filter { $0 != bvid }
    }

    /// 取消点赞的纯函数：缺席键原样返回，重放一次移出不炸不碰邻行。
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

    /// Matches sequential likes (last selected first), with one write per key.
    static func add(_ rows: [(bvid: String, title: String?)], defaults: UserDefaults = .standard) {
        let entries = ordered(defaults: defaults)
        var seen = Set(entries)
        let additions = rows.filter { !$0.bvid.isEmpty && seen.insert($0.bvid).inserted }
        guard !additions.isEmpty else { return }
        defaults.set(additions.reversed().map(\.bvid) + entries, forKey: storageKey)
        upgradeTitles(additions.map { ($0.bvid, $0.title ?? "") }, defaults: defaults)
    }

    static func liked(defaults: UserDefaults = .standard) -> Set<String> {
        Set(ordered(defaults: defaults))
    }

    /// feat 185: B站点赞列表合入本地序的纯合并。远端行是权威时间线
    /// (API 按点赞时间倒序),本地独有行(还没推上 B 站的)垫在最前;
    /// 两侧都去重,空串条目照 ordered 的防御语义剔除,不参与占位。
    /// 纯函数返回新表,不落盘。
    static func merging(remote: [String], into entries: [String]) -> [String] {
        var seen = Set<String>()
        let remoteClean = remote.filter { bvid in !bvid.isEmpty && seen.insert(bvid).inserted }
        var merged: [String] = []
        for bvid in entries where !bvid.isEmpty && !seen.contains(bvid) {
            merged.append(bvid)
            seen.insert(bvid)
        }
        merged.append(contentsOf: remoteClean)
        return merged
    }

    /// feat 185: 远端行标题快照升级——同名键覆盖空缺快照,空标题不
    /// 落笔(裸 bvid 行照旧走 title(for:) 的兜底阶梯)。纯函数返回新表。
    static func upgradedTitles(_ rows: [(bvid: String, title: String)], into titles: [String: String]) -> [String: String] {
        var titles = titles
        for row in rows where !row.bvid.isEmpty && !row.title.isEmpty {
            titles[row.bvid] = row.title
        }
        return titles
    }

    /// feat 185: 远端合并落盘——只在有差异时落笔(省一次 defaults
    /// 通知风暴)。返回是否有变化。
    @discardableResult
    static func mergeRemote(_ remote: [String], defaults: UserDefaults = .standard) -> Bool {
        let entries = ordered(defaults: defaults)
        let merged = merging(remote: remote, into: entries)
        guard merged != entries else { return false }
        defaults.set(merged, forKey: storageKey)
        return true
    }

    /// feat 185: 远端标题快照升级落盘,同样只在有差异时写。
    @discardableResult
    static func upgradeTitles(_ rows: [(bvid: String, title: String)], defaults: UserDefaults = .standard) -> Bool {
        let titles = defaults.object(forKey: titlesKey) as? [String: String] ?? [:]
        let upgraded = upgradedTitles(rows, into: titles)
        guard upgraded != titles else { return false }
        defaults.set(upgraded, forKey: titlesKey)
        return true
    }

    /// ①指令回删账本：B 站确认过的喜欢 bvid 集——远端拉回的行与
    /// push .ok 回执都在内。回删只摘"B 站曾有、本次拉取缺席"的行；
    /// 从未同步成功的本地独有行（待补推腿）不进账本、永不误摘。
    static let syncedKey = "local_liked_synced"

    static func synced(defaults: UserDefaults = .standard) -> Set<String> {
        Set((defaults.stringArray(forKey: syncedKey) ?? []).filter { !$0.isEmpty })
    }

    /// 记账：push .ok 回执或远端行确认后写入。返回是否有变化。
    @discardableResult
    static func markSynced(_ bvids: Set<String>, defaults: UserDefaults = .standard) -> Bool {
        let current = synced(defaults: defaults)
        let updated = current.union(bvids.filter { !$0.isEmpty })
        guard updated != current else { return false }
        defaults.set(updated.sorted(), forKey: syncedKey)
        return true
    }

    /// 本地取消点赞时同步摘账目——孤儿账目会在下次回删里误摘重新
    /// 喜欢（push 被拒）的行：账本只对本地还挂着的行记账。返回是否有变化。
    @discardableResult
    static func dropSynced(_ bvid: String, defaults: UserDefaults = .standard) -> Bool {
        let current = synced(defaults: defaults)
        guard current.contains(bvid) else { return false }
        defaults.set(current.subtracting([bvid]).sorted(), forKey: syncedKey)
        return true
    }

    /// ①指令回删纯函数：B 站曾有（账本在内）而本次远端缺席的本地行
    /// 摘除；远端缺席但不在账本 = 从未同步成功的待补推腿，原位不动。
    /// 返回 (保留行, 被摘键)，纯函数不落盘。空串条目照 merging 的
    /// 防御语义剔除。
    static func reconciling(remote: [String], into entries: [String], synced: Set<String>) -> (rows: [String], removed: [String]) {
        let remoteSet = Set(remote.filter { !$0.isEmpty })
        var rows: [String] = []
        var removed: [String] = []
        for bvid in entries where !bvid.isEmpty {
            if synced.contains(bvid) && !remoteSet.contains(bvid) {
                removed.append(bvid)
            } else {
                rows.append(bvid)
            }
        }
        return (rows, removed)
    }

    /// ①指令回删落盘：mergeRemote 语义（合入远端行）之后按账本回删，
    /// 账本收口 = (旧账 ∪ 远端行) 限定在保留行内——被摘行连账目一起走。
    /// 只在有差异时落笔。返回被摘的键。调用方须先过截断门（远端拉取
    /// 覆盖完整列表）才进这里，见 refreshLikedFromBilibili。
    @discardableResult
    static func reconcileRemote(_ remote: [String], protecting localChanges: Set<String> = [],
                                defaults: UserDefaults = .standard) -> [String] {
        let entries = ordered(defaults: defaults)
        let merged = merging(remote: remote, into: entries)
        let currentSynced = synced(defaults: defaults)
        let result = reconciling(remote: remote, into: merged, synced: currentSynced.subtracting(localChanges))
        if result.rows != entries {
            defaults.set(result.rows, forKey: storageKey)
        }
        let updatedSynced = currentSynced
            .union(remote.filter { !$0.isEmpty })
            .intersection(Set(result.rows))
        if updatedSynced != currentSynced {
            defaults.set(updatedSynced.sorted(), forKey: syncedKey)
        }
        return result.removed
    }

    /// 页面行阶梯：孤儿行回退点赞时捕获的标题，再退到裸 bvid。
    static func title(for bvid: String, defaults: UserDefaults = .standard) -> String {
        let titles = defaults.object(forKey: titlesKey) as? [String: String] ?? [:]
        let title = titles[bvid] ?? ""
        return title.isEmpty ? bvid : title
    }

    /// 清空(测试入口防御用)：条目与标题快照表一起走。
    static func clearAll(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
        defaults.removeObject(forKey: titlesKey)
        defaults.removeObject(forKey: syncedKey)
    }
}

/// feat 241 专辑收藏 (YTM 已点赞专辑): the same device-side persistence
/// family as LocalLikeStore, keyed by album name instead of bvid — an
/// album here is a derived grouping (PlaybackState.albumGroups over the
/// library's album field), so the store holds bare names and stale
/// entries (an album later removed from the library) stay listed with a
/// zero count, mirroring the liked-songs orphan-row tolerance.
enum LocalLikedAlbumStore {
    static let storageKey = "local_liked_albums"

    static func isLiked(_ name: String, defaults: UserDefaults = .standard) -> Bool {
        likedNames(defaults: defaults).contains(name)
    }

    /// 收藏的纯函数：空白名不收（与 LocalLikeStore 的 add 同门），新名
    /// 置顶（最新收藏在最上，与点赞页同序），重复收藏不挪位。
    static func upserting(_ name: String, into names: [String]) -> [String] {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return names }
        if names.first == trimmed { return names }
        return [trimmed] + names.filter { $0 != trimmed }
    }

    /// 取消收藏的纯函数：缺席名原样返回，重放一次移出不炸不碰邻行。
    static func removing(_ name: String, from names: [String]) -> [String] {
        guard names.contains(name) else { return names }
        var names = names
        names.removeAll { $0 == name }
        return names
    }

    /// 有序读：新收藏在前，防御外界写坏的空串条目不落行。
    static func likedNames(defaults: UserDefaults = .standard) -> [String] {
        (defaults.stringArray(forKey: storageKey) ?? []).filter { !$0.isEmpty }
    }

    /// Flips the album's heart and reports the new state. No-op flips
    /// (blank name) leave the store untouched and report "not liked".
    @discardableResult
    static func toggle(_ name: String, defaults: UserDefaults = .standard) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        let names = likedNames(defaults: defaults)
        let wasLiked = names.contains(trimmed)
        let updated = wasLiked ? removing(trimmed, from: names) : upserting(trimmed, into: names)
        guard updated != names else { return wasLiked }
        defaults.set(updated, forKey: storageKey)
        return !wasLiked
    }

    /// 清空(测试入口防御用)。
    static func clearAll(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
    }
}

/// feat 186 识曲历史: every recognition attempt lands here — searchable
/// matches AND failures, the point of the list is "what did I try to
/// identify". Per-entry JSON blob storage with tolerant per-row decode
/// (a corrupted row skips itself, never drags the table), defaults suite
/// injectable for the Foundation-only core test lane, exactly like
/// LocalLikeStore.
struct SongMatchHistoryEntry: Codable, Hashable {
    var title: String?
    var artist: String?
    var verdict: String?
    var timestamp: Double
}

extension SongMatchHistoryEntry {
    /// 宽容解码：任意字段可缺可空，timestamp 缺失或坏型回退当前时刻
    /// ——单行形状漂移在 decoding 的逐行 skip 再兜一层，绝不拖垮整表
    /// (tolerant-decode 镜像习惯：硬 try 只留给容器本身)。
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        title = try c.decodeIfPresent(String.self, forKey: .title)
        artist = try c.decodeIfPresent(String.self, forKey: .artist)
        verdict = try c.decodeIfPresent(String.self, forKey: .verdict)
        let t = try? c.decodeIfPresent(Double.self, forKey: .timestamp)
        timestamp = t ?? Date().timeIntervalSince1970
    }

    /// 搜索词阶梯同 SongMatchPlan.searchText：标题必须非空(trim 承重
    /// ——识别产物可能带尾空白)，艺人消歧。verdict 行(失败/没听出)
    /// 无标题，天然 nil 不可搜。
    var searchText: String? {
        let t = (title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return nil }
        let a = (artist ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return a.isEmpty ? t : "\(t) \(a)"
    }
}

enum SongMatchHistoryStore {
    static let storageKey = "song_match_history"
    static let maxEntries = 50

    /// 纯函数：新条目置顶(最新识别在最上)，超出上限截掉最老的尾巴。
    static func appending(_ entry: SongMatchHistoryEntry,
                          into rows: [SongMatchHistoryEntry],
                          limit: Int = 50) -> [SongMatchHistoryEntry] {
        var rows = rows
        rows.insert(entry, at: 0)
        return rows.count > limit ? Array(rows.prefix(limit)) : rows
    }

    /// 有序读：逐行宽容解码，外界写坏的单行跳行不炸不碰邻行。
    static func decoding(_ blobs: [Data]) -> [SongMatchHistoryEntry] {
        blobs.compactMap { try? JSONDecoder().decode(SongMatchHistoryEntry.self, from: $0) }
    }

    static func ordered(defaults: UserDefaults = .standard) -> [SongMatchHistoryEntry] {
        decoding(defaults.object(forKey: storageKey) as? [Data] ?? [])
    }

    /// 落笔：纯函数出新表后整表回写。记录点永远有新条目，无差异
    /// 短路形态(同 mergeRemote 的差异判断不适用)。
    static func record(_ entry: SongMatchHistoryEntry, defaults: UserDefaults = .standard) {
        let updated = appending(entry, into: ordered(defaults: defaults))
        let blobs = updated.compactMap { try? JSONEncoder().encode($0) }
        defaults.set(blobs, forKey: storageKey)
    }

    /// 整表回写(历史页单行删除用)：读改序落盘与 record 共形。
    static func rewrite(_ rows: [SongMatchHistoryEntry], defaults: UserDefaults = .standard) {
        let blobs = rows.compactMap { try? JSONEncoder().encode($0) }
        defaults.set(blobs, forKey: storageKey)
    }

    /// 清空(历史页「清空」入口+测试防御)：整键移除。
    static func clearAll(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
    }
}

/// Bilibili-fav echo set (feat 179): the star chip on the playing page
/// lights up for bvids this app has pushed into the account's default
/// Bilibili favorites folder. Append-only — the write leg (feat 178) has
/// no remove path, so the store mirrors "collected from this app" rather
/// than the folder itself; cross-device status has no read endpoint to
/// pull from anyway (x/web-interface/archive/has/fav is a 404 page, the
/// has/like sibling answers -101 — verified 2026-12-15). Kept here so the
/// Foundation-only core test layer can exercise it with an isolated
/// defaults suite, exactly like LocalLikeStore.
enum LocalBiliFavStore {
    static let storageKey = "local_bilibili_fav_bvids"

    /// 收藏落盘的纯函数：缺席键插入、在席键幂等(重复收藏 add=1 在 B 站
    /// 侧本来就成功，镜像侧跟着幂等)。空键拒收，净零。
    static func inserting(_ bvid: String, into entries: Set<String>) -> Set<String> {
        guard !bvid.isEmpty else { return entries }
        return entries.union([bvid])
    }

    static func favoured(defaults: UserDefaults = .standard) -> Set<String> {
        Set(defaults.stringArray(forKey: storageKey) ?? [])
    }

    /// 变异型写入（模型侧 pushVideoFav ok 分支的入口）：读-改-写一步。
    static func insert(_ bvid: String, defaults: UserDefaults = .standard) {
        save(inserting(bvid, into: favoured(defaults: defaults)), defaults: defaults)
    }

    static func save(_ entries: Set<String>, defaults: UserDefaults = .standard) {
        defaults.set(entries.sorted(), forKey: storageKey)
    }

    static func isFavoured(_ bvid: String, defaults: UserDefaults = .standard) -> Bool {
        favoured(defaults: defaults).contains(bvid)
    }

    /// 清空(测试入口防御用)。
    static func clearAll(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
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

/// 歌单排序键的按歌单持久化（feat 257，YouTube Music 歌单页「排序方式」
/// 菜单的记忆）：名字→PlaylistSortKey.rawValue 字典。同 CoverStore 的
/// plist 原生形状，读侧把写坏/过期的值统一过滤成缺席（回落自定义），
/// 这样历史脏值不会让排序面渲染崩溃。Kept here so the Foundation-only
/// core test layer can exercise it with an isolated defaults suite.
enum LocalPlaylistSortStore {
    static let storageKey = "local_playlist_sort_keys"

    /// 缺席条目读成 nil → 调用侧回落 .custom。未知 rawValue（旧版本残留
    /// 或写坏）同缺席，不抛错。
    static func sortKey(for name: String, defaults: UserDefaults = .standard) -> PlaylistSortKey? {
        guard let raw = all(defaults: defaults)[name], !raw.isEmpty else { return nil }
        return PlaylistSortKey(rawValue: raw)
    }

    /// 落盘：覆盖写入（custom 也是合法持久值——用户显式选了自定义）。
    /// 返回生效后的 raw 串。
    @discardableResult
    static func set(_ key: PlaylistSortKey, for name: String, defaults: UserDefaults = .standard) -> String {
        var entries = all(defaults: defaults)
        entries[name] = key.rawValue
        defaults.set(entries, forKey: storageKey)
        return key.rawValue
    }

    /// 歌单改名的键迁移：旧名有键 → 搬到新名（覆盖新名已有），旧名没有
    /// → 原样返回不落盘。renamePlaylist 每次都调用，缺席键保持 no-op。
    static func renameSort(from oldName: String, to newName: String, defaults: UserDefaults = .standard) {
        var entries = all(defaults: defaults)
        guard let raw = entries[oldName], !raw.isEmpty, !newName.isEmpty, newName != oldName else { return }
        entries[oldName] = nil
        entries[newName] = raw
        defaults.set(entries, forKey: storageKey)
    }

    /// 读侧统一过滤：空键/空值/未知 rawValue 都不算存在。
    static func all(defaults: UserDefaults = .standard) -> [String: String] {
        (defaults.object(forKey: storageKey) as? [String: String] ?? [:])
            .filter { !$0.key.isEmpty && !$0.value.isEmpty && PlaylistSortKey(rawValue: $0.value) != nil }
    }

    /// 清空(测试入口防御用)。
    static func clearAll(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
    }
}

/// 屏蔽歌手（YouTube Music 的队列行长按 → 屏蔽歌手）：an artist-name
/// set — 自动推进跳过他们的队列行（手动切歌不受影响）。Kept here so
/// the Foundation-only core test layer can exercise it with an isolated
/// defaults suite, exactly like LocalLikeStore.
enum LocalBlockedArtistStore {
    static let storageKey = "local_blocked_artists"

    static func isBlocked(_ name: String, defaults: UserDefaults = .standard) -> Bool {
        blockedArtists(defaults: defaults).contains(name)
    }

    /// Flips the block and reports the new state. Entries written outside
    /// this type must not sink the rest, so the read is defensive too.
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

/// feat 239 订阅 UP主新投稿：关注动作的快照侧录。LocalFollowedArtistStore
/// 的名字集合是 214 列表页真源，本 store 不动它。mid 是 spaceVideos 的
/// 必需键——快照只在有 mid 上下文的场合（艺人页投稿 sheet 自解析、检查轮
/// searchUsers 补解析）才补录；无 mid 的快照不参与检查轮。
struct ArtistSubscription: Codable, Equatable {
    let name: String
    var mid: UInt64
    /// 上次检查轮见底的 bvid 集（空集=从未检查过，首拍全量登记）。
    var lastSeenBvids: [String]
}

enum LocalArtistSubscriptionStore {
    static let storageKey = "local_artist_subscriptions"

    static func subscriptions(defaults: UserDefaults = .standard) -> [ArtistSubscription] {
        guard let data = defaults.data(forKey: storageKey) else { return [] }
        return (try? JSONDecoder().decode([ArtistSubscription].self, from: data)) ?? []
    }

    static func subscription(named name: String, defaults: UserDefaults = .standard) -> ArtistSubscription? {
        subscriptions(defaults: defaults).first { $0.name == name }
    }

    /// Upsert by name：mid 或 lastSeenBvids 任一更新都全量落盘。取消关注
    /// 不删快照——重关注时检查轮连续（未读水位语义），已取关的订阅由
    /// 检查轮用关注集合过滤掉。
    static func upsert(_ record: ArtistSubscription, defaults: UserDefaults = .standard) {
        var records = subscriptions(defaults: defaults)
        if let index = records.firstIndex(where: { $0.name == record.name }) {
            records[index] = record
        } else {
            records.append(record)
        }
        if let data = try? JSONEncoder().encode(records) {
            defaults.set(data, forKey: storageKey)
        }
    }
}

/// feat 192 收藏的评论：跨视频的评论书签。rpid 即 B 站全局唯一评论主
/// 键（直接存 BiliComment.id 的字符串原样，免 Int 解析的 +/- 号坑），
/// 行渲染需要的快照字段随收藏动作一并落盘——收藏是快照不是活引用，
/// 源视频后续的点赞数变化不回灌。
struct FavoriteComment: Codable, Equatable {
    let rpid: String
    let bvid: String
    let uname: String
    let message: String
    let like: Int
    let action: Int
    let timeText: String
    let avatarURL: String?
}

/// 本地收藏评论存储（YTM 的 已收藏评论 页签在评论 sheet 内）：单键数组
/// 存 Codable 记录，toggle 按 rpid 去重——已存在即移除，否则插到最前
/// （阅读序=最近收藏在前）。与邻近偏好 store 同构：入口防御，
/// 坏 JSON 整表读空不崩。
enum LocalFavoriteCommentStore {
    static let storageKey = "local_favorite_comments"

    static func records(defaults: UserDefaults = .standard) -> [FavoriteComment] {
        guard let data = defaults.data(forKey: storageKey) else { return [] }
        return (try? JSONDecoder().decode([FavoriteComment].self, from: data)) ?? []
    }

    static func isFavorited(_ rpid: String, defaults: UserDefaults = .standard) -> Bool {
        records(defaults: defaults).contains { $0.rpid == rpid }
    }

    /// Flips the favorite and reports the new state. Matching is by rpid
    /// only: a re-toggle of an existing rpid (whatever its snapshot
    /// fields) removes rather than duplicates, so the list never shows
    /// one comment twice.
    @discardableResult
    static func toggle(_ record: FavoriteComment, defaults: UserDefaults = .standard) -> Bool {
        var existing = records(defaults: defaults)
        if let index = existing.firstIndex(where: { $0.rpid == record.rpid }) {
            existing.remove(at: index)
        } else {
            existing.insert(record, at: 0)
        }
        guard let data = try? JSONEncoder().encode(existing) else { return false }
        defaults.set(data, forKey: storageKey)
        return existing.contains { $0.rpid == record.rpid }
    }
}

/// feat 197 收藏页签的本地排序。collected=落盘序（收藏动作插队首即
/// 最近收藏在前，恒等投影）；liked=快照点赞数降序。快照不含收藏时刻，
/// 落盘序即收藏时序的唯一真源。同赞数不引入第二键——并列保持收藏序
/// （稳定化用枚举下标，Swift sorted 不承诺稳定）。
enum FavoriteCommentSort: CaseIterable {
    case collected
    case liked

    /// Sorts a favorites snapshot for the tab. Returns a new array; the
    /// input (store order) is never mutated.
    static func sorted(_ records: [FavoriteComment], by mode: FavoriteCommentSort) -> [FavoriteComment] {
        let indexed = records.enumerated().map { (offset: $0.offset, record: $0.element) }
        let arranged: [(offset: Int, record: FavoriteComment)]
        switch mode {
        case .collected:
            arranged = indexed
        case .liked:
            arranged = indexed.sorted { lhs, rhs in
                if lhs.record.like != rhs.record.like {
                    return lhs.record.like > rhs.record.like
                }
                return lhs.offset < rhs.offset
            }
        }
        return arranged.map(\.record)
    }
}

/// feat 198 楼中楼分页：ps=20 的页数/下一页页码/药丸可见性纯折叠。
/// 页码从 1 起；已消费页数按 ceil(loaded/20) 算，容得下半页（第 2 页
/// 只回 5 行时 loaded=25，下一页仍是 3，floor 直除会把 pn 卡回 2）。
enum ThreadPagePlan {
    static let pageSize = 20

    /// total 行要翻几页：0→0，20→1，21→2，40→2，41→3。
    static func pageCount(total: Int) -> Int {
        guard total > 0 else { return 0 }
        return (total + pageSize - 1) / pageSize
    }

    /// 下一页页码：已消费页数 + 1。loaded=0→1，20→2，25→3，40→3。
    static func nextPage(loaded: Int) -> Int {
        pageCount(total: loaded) + 1
    }

    /// 加载更多药丸可见性：loaded == total 收敛消失；total 缺位（0）
    /// 恒 false。边界两侧都按门语义（严格 <）。
    static func hasMore(loaded: Int, total: Int) -> Bool {
        loaded < total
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
        // A local file name can itself contain "#" or "#cid=".
        if LocalImportStore.isLocalBvid(key) {
            self.init(bvid: key)
            return
        }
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

    /// feat 251's undo write-back: restores one list's rows wholesale.
    /// The caller gates it through PlaybackState.playlistUndoEligible, so
    /// the overwrite never swallows a concurrent edit. An unknown list or
    /// a blank name is inert — undo never conjures a list into being.
    static func restoreRows(_ rows: [String], name: String, defaults: UserDefaults = .standard) {
        var lists = dictionary(defaults: defaults)
        guard !name.isEmpty, lists[name] != nil else { return }
        lists[name] = rows
        defaults.set(lists, forKey: storageKey)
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

/// Device-plays sync token (本机播放次数): the passcode gating the
/// worker's device-plays route, persisted locally alongside the play
/// counts it protects. Reads and saves trim, and a blank save erases the
/// key so a mistyped token never lingers. Kept here so the core test
/// layer can pin it with an isolated defaults suite.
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
/// in 播放设置 → B 站字幕登录. The player/CC subtitle list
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
/// 一次读到空存储就从烘焙值播种进 UserDefaults,用户无需再手动粘贴。
/// smoke/autotest 车道(-autoSmoke/-autoTest 启动参)恒不播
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
        // feat 252 (退出登录): 旗真即烘焙种子永久静默——退出后装机即登录
        // 不再复活, 重新持有凭据由两键 save 非空自动清旗。
        guard !BiliCredentialsSignOut.isSignedOut(defaults: defaults) else { return false }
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
            // feat 252: 非空保存=重新持有凭据, 解除种子封锁 (手贴/扫码/
            // harness 回种三条路共用)。
            BiliCredentialsSignOut.clearFlag(defaults: defaults)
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
/// in 播放设置 → B 站字幕登录. B 站 mutation endpoints (POST x/v2/reply/like) require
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
            // feat 252: 同 BiliSessdataKey.save, 非空保存自动解除种子封锁。
            BiliCredentialsSignOut.clearFlag(defaults: defaults)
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

/// feat 252 (退出登录): 凭据清场与装机种子旗。perform 清 SESSDATA/bili_jct
/// 两键并落旗——旗真后 BiliBakedCredentials.seedIfEmpty 恒不回播, 退出后
/// 烘焙种子不再复活。旗的唯一下行口是「重新持有凭据」: 两键 save 非空
/// 自动清旗 (手贴/扫码/harness 回种三条路共用), 空保存不翻旗。旗本身是
/// 普通 Bool 键, 无凭据时为惰性残留, 读侧零感知。
enum BiliCredentialsSignOut {
    static let flagKey = "bili_credentials_signed_out"

    static func isSignedOut(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: flagKey)
    }

    /// 清两键 + 落旗。绕开 save (save 非空会清旗) 直接 removeObject,
    /// 返回退出前是否持有过任一键。
    @discardableResult
    static func perform(defaults: UserDefaults = .standard) -> Bool {
        let hadAny = defaults.string(forKey: BiliSessdataKey.storageKey) != nil
            || defaults.string(forKey: BiliJctKey.storageKey) != nil
        defaults.removeObject(forKey: BiliSessdataKey.storageKey)
        defaults.removeObject(forKey: BiliJctKey.storageKey)
        defaults.set(true, forKey: flagKey)
        return hadAny
    }

    /// 重新持有凭据后解除种子封锁 (净零: 键归 absent, isSignedOut 回 false)。
    static func clearFlag(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: flagKey)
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

/// feat 188 (凭证过期提醒): 登录状态判定纯函数 —— 本地凭据存在性 × nav
/// isLogin 的二维组合。过期与从未登录在 nav 形状上不可分(isLogin 均
/// false,过期凭据打同一端点回同一形状),唯一区分信号是本地是否还存着
/// SESSDATA:存着而 nav 说没登录 = 过期(扫码重登引导);没存 = 从未
/// 登录(粘贴引导)。凭据缺失压倒一切——即便形状异常也不判过期。
/// Foundation 纯,core 钉测零网络可钉。
enum BiliCredentialVerdict: Equatable {
    case ok        // 有凭据且 nav 确认登录
    case expired   // 有凭据但 nav 说未登录 → 凭据失效
    case anonymous // 无凭据 → 从未登录

    static func verdict(hasCredentials: Bool, isLogin: Bool) -> BiliCredentialVerdict {
        guard hasCredentials else { return .anonymous }
        return isLogin ? .ok : .expired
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

    static func fileURL(forBvid bvid: String) -> URL? {
        guard isLocalBvid(bvid) else { return nil }
        let name = String(bvid.dropFirst(bvidPrefix.count))
        guard !name.isEmpty, name != ".", name != "..", !name.contains("/") else { return nil }
        return importDirectory().appendingPathComponent(name, isDirectory: false)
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

/// feat 209: CC 字幕语言偏好(BiliDirect.pickSubtitleEntry 挑选链的
/// 精确匹配第一顺位)。空 = 跟随默认 zh 族策略, 与无偏好行为一致。
/// 与 LocalAudioQualityStore 同款习语, core 测试层用隔离 defaults
/// suite 直接钉。
enum LocalSubtitleLanguageStore {
    static let storageKey = "local_subtitle_lan"

    static func lan(defaults: UserDefaults = .standard) -> String? {
        let value = defaults.string(forKey: storageKey) ?? ""
        return value.isEmpty ? nil : value
    }

    static func save(_ lan: String, defaults: UserDefaults = .standard) {
        defaults.set(lan, forKey: storageKey)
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

/// Cellular streaming quality (feat 171, YouTube Music's mobile audio
/// quality): its own key so a cellular link can pin a cheaper tier than
/// the Wi-Fi pick without the 音质 menu ever touching the Wi-Fi side.
/// nil reads as "follow the Wi-Fi tier" so existing installs keep their
/// behavior. Mirrors LocalAudioQualityStore's raw tolerance — both tiers
/// feed the same resolveStream ladder path, so no off-ladder folding
/// beyond the empty store. Kept here so the Foundation-only core test
/// layer can exercise it with an isolated defaults suite.
enum LocalCellularQualityStore {
    static let storageKey = "local_cellular_quality_id"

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

    // feat 265 静音 toggle: 静音是独立标志而非 volume=0——滑条值与
    // 上次可闻音量都不被静音抹掉 (YouTube Music 的音量钮同语义)。
    static let mutedKey = "local_volume_muted"

    static func isMuted(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: mutedKey)
    }

    static func saveIsMuted(_ on: Bool, defaults: UserDefaults = .standard) {
        defaults.set(on, forKey: mutedKey)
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

/// feat 221's Smart Downloads toggle (YouTube Music's Smart Downloads
/// preference): when on, a like enqueues the row in the offline warmup
/// (182's precache pass); when off, the like parks. On by default — that
/// is the behavior the pass has shipped since 182, so a fresh install
/// cannot regress it, and an absent key reads as on.
enum LocalSmartDownloadsStore {
    static let storageKey = "local_smart_downloads_enabled"

    static func isEnabled(defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: storageKey) == nil ? true : defaults.bool(forKey: storageKey)
    }

    static func save(enabled: Bool, defaults: UserDefaults = .standard) {
        defaults.set(enabled, forKey: storageKey)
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

/// The 锁屏歌词 toggle (feat 180): pushes the current lyric line into the
/// Live Activity on every line change so the Lock Screen card reads like
/// Apple Music's. Same absent-reads-as-on contract as
/// LocalVideoPlaybackStore — the feature is on until the user turns it
/// off, and turning it off stops the pushes without touching the card.
enum LocalLockScreenLyricsStore {
    static let storageKey = "local_lock_screen_lyrics_on"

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
        // feat 242 续播位置: the seconds the playback clock stood at when
        // the session ended, valid only while the cursor still points at
        // this queue (a replaced queue starts its replacement at zero).
        let position: Double?
    }

    static let snapshotKey = "local_queue_snapshot"
    static let cursorKey = "local_queue_cursor"
    static let tracksKey = "local_queue_tracks"
    static let indexKey = "local_queue_index"

    /// feat 262: where the running queue came from (playlist name),
    /// recorded at takeover so the player can name its source. Every
    /// takeover overwrites it, so the key never outlives its queue.
    static let originKey = "local_queue_origin"

    static func origin(defaults: UserDefaults = .standard) -> String? {
        defaults.string(forKey: originKey)
    }

    static func saveOrigin(_ origin: String?, defaults: UserDefaults = .standard) {
        if let origin {
            defaults.set(origin, forKey: originKey)
        } else {
            defaults.removeObject(forKey: originKey)
        }
    }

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
            // The position rides the cursor's identity gate: a cursor from
            // another queue cannot hand its seconds to this replacement.
            let rawPosition = cursor?["id"] as? String == id ? cursor?["seconds"] as? Double : nil
            let position = rawPosition.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
            return Snapshot(tracks: tracks, index: tracks.indices.contains(index) ? index : 0,
                            shuffledOrder: validOrder, id: id, position: position)
        }
        guard let tracks = decode(defaults.data(forKey: tracksKey)) else { return nil }
        let index = defaults.integer(forKey: indexKey)
        return Snapshot(tracks: tracks, index: tracks.indices.contains(index) ? index : 0,
                        shuffledOrder: nil, id: nil, position: nil)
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

    /// feat 242: the playback position rides the same cursor as the index —
    /// saveIndex rewrites the cursor without "seconds", so moving to another
    /// row drops the stale position, and savePosition only updates an
    /// existing cursor (an unmatched id never lands).
    static func savePosition(_ seconds: Double, id: String, defaults: UserDefaults = .standard) {
        guard var cursor = defaults.dictionary(forKey: cursorKey), cursor["id"] as? String == id,
              seconds.isFinite, seconds > 0 else { return }
        cursor["seconds"] = seconds
        defaults.set(cursor, forKey: cursorKey)
    }

    /// Write throttle for the 0.5s tick: one bucket per 15 seconds, so the
    /// cursor is touched only when the bucket moves (pause and background
    /// writes force through, the model tracks the bucket itself).
    static func positionBucket(_ seconds: Double) -> Int {
        guard seconds.isFinite, seconds > 0 else { return 0 }
        return Int(seconds / 15)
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

    // One history row per video. Preserve the exact last-played part alongside
    // its title and artwork. The playback tally remains keyed by video ID.
    private static let partsKey = "local_play_history_parts"

    static func partSnapshots(defaults: UserDefaults = .standard) -> [String: UInt64] {
        (defaults.dictionary(forKey: partsKey) ?? [:]).compactMapValues { raw in
            guard let cid = raw as? UInt64, cid > 0 else { return nil }
            return cid
        }
    }

    @discardableResult
    static func record(bvid: String, cid: UInt64? = nil, at date: Date = Date(),
                       title: String? = nil, pic: String? = nil, defaults: UserDefaults = .standard) -> Bool {
        guard !isPaused(defaults: defaults) else { return false }
        var tally = all(defaults: defaults)
        tally[bvid] = date.timeIntervalSince1970
        defaults.set(tally, forKey: storageKey)
        if let cid, cid > 0 {
            var parts = defaults.dictionary(forKey: partsKey) ?? [:]
            if (parts[bvid] as? UInt64) != cid {
                parts[bvid] = cid
                defaults.set(parts, forKey: partsKey)
            }
        }
        if let title { saveTitle(title, for: bvid, defaults: defaults) }
        if let pic { savePic(pic, for: bvid, defaults: defaults) }
        return true
    }

    /// Title snapshots (标题落存储 pattern): the bvid's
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
        guard table[bvid] != title else { return }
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
        guard table[bvid] != pic else { return }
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
        defaults.removeObject(forKey: partsKey)
    }

    static func removing(_ bvids: Set<String>, from entries: [String: Double]) -> [String: Double] {
        var remaining = entries
        for id in bvids { remaining[id] = nil }
        return remaining
    }

    /// Read and write each history dictionary at most once, even for a large selection.
    /// An absent history entry cannot authorize deleting unrelated metadata.
    static func remove(bvids: Set<String>, defaults: UserDefaults = .standard) {
        guard !bvids.isEmpty else { return }
        let entries = all(defaults: defaults)
        let removed = bvids.filter { entries[$0] != nil }
        guard !removed.isEmpty else { return }
        defaults.set(removing(removed, from: entries), forKey: storageKey)
        for key in [titlesKey, picsKey, partsKey] {
            guard var table = defaults.dictionary(forKey: key) else { continue }
            let count = table.count
            for id in removed { table[id] = nil }
            if table.count != count { defaults.set(table, forKey: key) }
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

/// 久未听的点赞(Forgotten favorites)选曲纯函数:点赞曲目里末次播放
/// 距今超过阈值的,按"越久没听越靠前"排序。从未播放过的点赞不入场
/// ——那是"还没听过",不是"听腻了忘了";刚点赞的也绝不入场。
/// 输入顺序无关(镜像侧是 Set,点赞序已丢),排序只看播放时间戳。
/// 两张存储表都是 Foundation-only,住 LocalPlayHistory 同层的顶层,
/// 核心车道裸名可钉。
enum ForgottenFavoritesPlan {
    /// 遗忘窗:约一个月,对齐 YTM 自动歌单的默认节奏。
    static let thresholdDays: Int = 30

    static func forgottenBvids(liked: Set<String>,
                               lastPlayed: [String: Double],
                               now: Double,
                               thresholdDays: Int = ForgottenFavoritesPlan.thresholdDays) -> [String] {
        let threshold = Double(thresholdDays) * 86_400
        return lastPlayed
            .filter { entry in
                guard liked.contains(entry.key) else { return false }
                return now - entry.value >= threshold
            }
            .sorted { $0.value < $1.value }
            .map(\.key)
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

    /// feat 261: the seed track's display title recorded at arm time, so
    /// the playing-from row can name its source. A nil read (pre-261
    /// installs, or an arm with an empty queue) renders the bare caption.
    static let seedTitleKey = "local_radio_seed_title"

    static func isOn(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: storageKey)
    }

    static func save(_ on: Bool, defaults: UserDefaults = .standard) {
        defaults.set(on, forKey: storageKey)
    }

    static func seedTitle(defaults: UserDefaults = .standard) -> String? {
        defaults.string(forKey: seedTitleKey)
    }

    static func saveSeedTitle(_ title: String?, defaults: UserDefaults = .standard) {
        if let title {
            defaults.set(title, forKey: seedTitleKey)
        } else {
            defaults.removeObject(forKey: seedTitleKey)
        }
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
        let raw = defaults.dictionary(forKey: storageKey)?[key(bvid: bvid, cid: cid)]
        guard let value = (raw as? NSNumber)?.doubleValue, value.isFinite else { return nil }
        return value
    }

    /// 只在测得时写; 非 finite 静默丢弃。
    static func save(bvid: String, cid: UInt64, _ value: Double, defaults: UserDefaults = .standard) {
        guard value.isFinite else { return }
        var all = defaults.dictionary(forKey: storageKey) ?? [:]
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
        var all = defaults.dictionary(forKey: storageKey) ?? [:]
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

    static func windows(bvid: String, cid: UInt64, defaults: UserDefaults = .standard) -> [SilenceDetection.Window] {
        let raw = defaults.dictionary(forKey: storageKey)?[key(bvid: bvid, cid: cid)]
        guard let pairs = raw as? [[Double]] else { return [] }
        return pairs.compactMap { pair in
            guard pair.count == 2, pair[0].isFinite, pair[1].isFinite,
                  pair[0] >= 0, pair[0] < pair[1] else { return nil }
            return SilenceDetection.Window(start: pair[0], end: pair[1])
        }
    }

    /// 是否测过 (含"无静音"的空测量); 分析 hook 的重测门。
    static func isMeasured(bvid: String, cid: UInt64, defaults: UserDefaults = .standard) -> Bool {
        defaults.dictionary(forKey: storageKey)?[key(bvid: bvid, cid: cid)] != nil
    }

    /// 只写合法区间, 其余静默剔除; 空数组照写 (标记"测过, 无静音")。
    static func save(bvid: String, cid: UInt64, _ windows: [SilenceDetection.Window], defaults: UserDefaults = .standard) {
        let valid = windows.filter { $0.start.isFinite && $0.end.isFinite && $0.start >= 0 && $0.start < $0.end }
        var all = defaults.dictionary(forKey: storageKey) ?? [:]
        all[key(bvid: bvid, cid: cid)] = valid.map { [$0.start, $0.end] }
        defaults.set(all, forKey: storageKey)
    }

    /// 缓存条目删除联动: 删掉 .audio 文件即清测量, 视频文件删除不动。
    static func remove(bvid: String, cid: UInt64, defaults: UserDefaults = .standard) {
        var all = defaults.dictionary(forKey: storageKey) ?? [:]
        guard all.removeValue(forKey: key(bvid: bvid, cid: cid)) != nil else { return }
        defaults.set(all, forKey: storageKey)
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

/// feat 225 库内歌词全文搜索: 每曲已加载歌词的文本本地缓存, 键 `bvid-cid`
/// 与 LocalLoudnessStore 同构; 值 = 行文本以 \n 连接 (存文本不存时间戳:
/// 搜索只需要行级命中与快照)。写入侧是歌词加载路径的单点挂钩 (CC 字幕
/// 腿存字幕行, 曲自带腿存 track.lyrics; 本地导入行歌词恒空被 save 静默
/// 丢弃), 离线可查——B 站网络搜索面在风控降级时照样有本地命中可回。
/// isolated-suite 可测同款模式。
enum LocalLyricsStore {
    static let storageKey = "local_lyrics_text"

    static func key(bvid: String, cid: UInt64) -> String {
        "\(bvid)-\(cid)"
    }

    /// 空串视同缺键——空文本对搜索面无意义。
    static func text(bvid: String, cid: UInt64, defaults: UserDefaults = .standard) -> String? {
        let raw = defaults.dictionary(forKey: storageKey)?[key(bvid: bvid, cid: cid)]
        guard let value = raw as? String, !value.isEmpty else { return nil }
        return value
    }

    /// 幂等: 内容未变不落盘 (挂载路径每次播放都会走到, 避免无谓写)。
    /// 全空行集静默丢弃——空行判据走空白折叠, 纯空白行与空串同判 (与搜索面 isHit/matches 的 trim 同门)。
    static func save(bvid: String, cid: UInt64, lines: [String], defaults: UserDefaults = .standard) {
        let joined = lines.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.joined(separator: "\n")
        guard !joined.isEmpty else { return }
        if let existing = text(bvid: bvid, cid: cid, defaults: defaults), existing == joined { return }
        var all = defaults.dictionary(forKey: storageKey) ?? [:]
        all[key(bvid: bvid, cid: cid)] = joined
        defaults.set(all, forKey: storageKey)
    }

    /// 缓存条目删除联动挂点 (与 LocalLoudnessStore.remove 同门)。
    static func remove(bvid: String, cid: UInt64, defaults: UserDefaults = .standard) {
        var all = defaults.dictionary(forKey: storageKey) ?? [:]
        guard all.removeValue(forKey: key(bvid: bvid, cid: cid)) != nil else { return }
        defaults.set(all, forKey: storageKey)
    }

    /// 全清 (clearStreamCache 联动)。
    static func removeAll(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
    }

    /// 搜索面一次性读出全部条目 (以曲计, 体量小)。
    static func entries(defaults: UserDefaults = .standard) -> [LyricsSearch.Entry] {
        let raw = defaults.dictionary(forKey: storageKey) as? [String: String] ?? [:]
        return raw.compactMap { (key, value) in
            let parts = key.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
            guard parts.count == 2, let cid = UInt64(parts[1]) else { return nil }
            return LyricsSearch.Entry(bvid: String(parts[0]), cid: cid, text: value)
        }
    }
}

/// feat 225 歌词全文搜索纯函数: 大小写折叠 contains (CJK 折叠恒等不伤),
/// 每曲只记首条命中行——一轨刷屏会淹没其它曲; 输出按 bvid/cid 排序,
/// 字典读出序不稳定, 排序让结果可钉测。UI 侧再经 snippet 裁窗防长行撑爆。
struct LyricsSearch {
    struct Entry {
        let bvid: String
        let cid: UInt64
        let text: String
    }

    struct Match: Identifiable, Equatable {
        let bvid: String
        let cid: UInt64
        let line: String
        var id: String { "\(bvid)-\(cid)" }
    }

    /// 大小写折叠命中; 空白查询恒不命中 (空 query 的搜索面另有分支)。
    static func isHit(line: String, query: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return false }
        return line.lowercased().contains(q)
    }

    /// 快照: 命中行 ≤ max 原样出; 长行以首个命中点为中心裁窗, 前后截断
    /// 补 …。无命中的行 (不该出现) 折回原样截头。
    static func snippet(line: String, query: String, max: Int = 36) -> String {
        let chars = Array(line)
        guard chars.count > max else { return line }
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let lowered = line.lowercased()
        let hit = q.isEmpty ? nil : lowered.range(of: q)
        let hitStart = hit.map { lowered.distance(from: lowered.startIndex, to: $0.lowerBound) } ?? 0
        let head = Swift.max(0, hitStart - max / 2)
        let tail = min(chars.count, head + max)
        let start = Swift.max(0, tail - max)
        var out = String(chars[start..<tail])
        if start > 0 { out = "…" + out }
        if tail < chars.count { out += "…" }
        return out
    }

    /// entries 按 (bvid, cid) 排序后保序遍历, 行序遍历取每曲首条命中行,
    /// 截 limit。查询空白折叠后为空 → 零命中。
    static func matches(query: String, entries: [Entry], limit: Int = 8) -> [Match] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return [] }
        let sorted = entries.sorted { ($0.bvid, $0.cid) < ($1.bvid, $1.cid) }
        var out: [Match] = []
        for entry in sorted {
            if out.count >= limit { break }
            guard let hit = entry.text.split(separator: "\n", omittingEmptySubsequences: true)
                .first(where: { $0.lowercased().contains(q) }) else { continue }
            out.append(Match(bvid: entry.bvid, cid: entry.cid, line: String(hit)))
        }
        return out
    }
}

/// feat 226 统计 CSV 导出: RFC4180 序列化器 (field 转义 + document 表头
/// 拼装)。真源链与统计页逐行同构——listenStatsAllRows 的 (题名/艺人/
/// 次数/bvid) 四元组即 CSV 行, 行序沿用 topTracks 计数降序, 此处不重排。
/// 含逗号/引号/回车/换行的字段引号包裹且内部引号翻倍; 表头恒在, 空行集
/// 仍是合法 CSV (只有表头一行)。
enum StatsCSV {
    struct Row: Hashable {
        let title: String
        let artist: String
        let plays: Int
        let bvid: String
    }

    static let header = "标题,艺人,播放次数,BV号"

    /// 单字段转义: plain 原样直出; 特殊字段 (逗号/引号/回车/换行) 引号
    /// 包裹并把内部引号翻倍。CJK 无需转义, 原样保留不 trim。
    static func field(_ raw: String) -> String {
        guard raw.contains(",") || raw.contains("\"") || raw.contains("\r") || raw.contains("\n") else {
            return raw
        }
        return "\"" + raw.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    /// 首行表头 + 余行按入参序 (排序职责在 ListenStats.topTracks)。
    /// 列序 固定: 标题, 艺人, 播放次数, BV号; plays 数字直出。
    static func document(rows: [Row]) -> String {
        let lines = [header] + rows.map { row in
            [field(row.title), field(row.artist), String(row.plays), field(row.bvid)]
                .joined(separator: ",")
        }
        return lines.joined(separator: "\n")
    }
}

/// Counts span the device's lifetime. History holds only the latest timestamp per video.
/// 186bbba 从 ListeningReport.swift 挪进本文件: 住 core 车道白名单, 钉测可锁组合映射不串位。
struct ListeningReport {
    typealias Row = (bvid: String, count: Int, title: String, artist: String, duration: Int?)
    let total: Int
    let minutes: Int
    let activeDays: Int
    let hourBins: [Int]
    let dayTrend: [Int]
    let streakDays: Int
    let weekdayBins: [Int]
    let monthBins: [Int]
    let busiestDay: (day: Date, count: Int)?
    let busiestMonth: (monthStart: Date, count: Int)?
    let firstListen: Date?
    let lastListen: Date?
    let longestGap: Int?
    let longestStreak: Int?
    let listeningDays: Int?
    let uniqueTracks: Int
    let artists: [(name: String, count: Int)]
    let albums: [(name: String, count: Int)]
    let countBuckets: [Int]
    let allRows: [Row]

    var peakHour: Int? { ListenStats.peakHour(hourBins) }
    var peakWeekday: Int? { ListenStats.peakWeekday(weekdayBins) }
    var peakMonth: Int? { ListenStats.peakMonth(monthBins) }
    var dailyAverage: Int { ListenStats.dailyAverage(total: total, days: listeningDays ?? 0) }
    var csv: String {
        StatsCSV.document(rows: allRows.map {
            StatsCSV.Row(title: $0.title, artist: $0.artist, plays: $0.count, bvid: $0.bvid)
        })
    }

    init(counts: [String: Int], history: [String: Double], tracks: [String: DemoTrack], now: Date) {
        total = ListenStats.totalPlays(counts)
        minutes = ListenStats.totalMinutes(counts, durations: tracks.mapValues(\.duration))
        activeDays = ListenStats.activeDays(history: history, now: now, window: 7)
        hourBins = ListenStats.hourHistogram(history: history)
        dayTrend = ListenStats.dayTrend(history: history, today: now, days: 14)
        streakDays = ListenStats.streakDays(history: history, today: now)
        weekdayBins = ListenStats.weekdayHistogram(history: history)
        monthBins = ListenStats.monthTrend(history: history, today: now)
        busiestDay = ListenStats.busiestDay(history: history)
        busiestMonth = ListenStats.busiestMonth(history: history)
        firstListen = ListenStats.firstListen(history: history)
        lastListen = ListenStats.lastListen(history: history)
        longestGap = ListenStats.longestGapDays(history: history, today: now)
        longestStreak = ListenStats.longestStreakDays(history: history)
        listeningDays = ListenStats.listeningDays(history: history, today: now)
        uniqueTracks = ListenStats.uniqueTracks(counts)
        artists = ListenStats.topArtists(counts, artists: tracks.mapValues(\.artist))
        albums = ListenStats.topAlbums(counts, albums: tracks.mapValues(\.album))
        countBuckets = ListenStats.countBuckets(counts)
        allRows = ListenStats.topTracks(counts, limit: counts.count).map {
            Self.row($0, track: tracks[$0.bvid])
        }
    }

    static func row(_ entry: (bvid: String, count: Int), track: DemoTrack?) -> Row {
        let duration = track.flatMap { Int(exactly: $0.duration.rounded(.down)) }
        return (entry.bvid, entry.count, track?.title ?? String(entry.bvid.prefix(12)),
                track?.artist ?? "", duration)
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
    case openLiked
    /// feat 94 链接直达: a shared youtubemusic://track?bvid=BV... URL drops
    /// the recipient straight onto the track, the same contract Spotlight
    /// continuation rides (queue hit plays in place, else appends+plays).
    /// feat 97 带进度分享: the optional t query carries the share's seek
    /// seconds — a missing or non-integer value parses nil and the command
    /// still lands on the track (the timestamp is a decoration, not the
    /// command).
    case track(bvid: String, t: Int?)
    /// feat 131 分享面浏览深链: youtubemusic://playlist?name=X 落歌单
    /// 详情 sheet（同 feat 119 Spotlight 曲库路由的落点），share 到
    /// Shortcuts 的歌单页链接 open 即复刻。name 只守非空（同 track
    /// 契约）；匹配不到的歌单是 presentedSheet 的既有语义，不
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
    /// 守非空（同 track 契约）——锚是合集任一集的 bvid（成员的
    /// view 响应都折回同一 ugc_season），view 抓取失败/空合集是既有
    /// 抓取语义，不在 URL 层另设防。
    case openSeason(bvid: String)
    /// feat 131 的源侧: youtubemusic://source?raw=Y 起播固定源
    /// （supermix/liked/libraryShuffle），raw 走 ShortcutSource
    /// 解析——未命中回 nil，不脑补成默认源（同 unknownSource 哲学）。
    case openSource(ShortcutSource)

    static let scheme = "youtubemusic"
    static let commandHost = "command"
    static let trackHost = "track"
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
        case playlistHost:
            // feat 131 浏览深链: the name query value is the whole
            // command — same non-empty-only contract as track. A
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
            // command — the same non-empty-only contract as track.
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
            // feat 131 源深链: raw 解析走 ShortcutSource 枚举——只有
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
