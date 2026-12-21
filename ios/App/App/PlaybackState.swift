import Foundation

/// Repeat mode mirrors Apple Music's cycle: off → all → one. The String
/// raw value lets the persisted preference store spell it out.
enum RepeatMode: String { case off, all, one }

/// Playback positions follow the visible queue. Only the resulting row index
/// may be used to access tracks or select an AVPlayer item.
struct QueueOrder {
    private let shuffled: [Int]?
    private let count: Int
    let position: Int

    init(count: Int, current: Int, shuffled: [Int]?) {
        self.count = count
        self.shuffled = shuffled
        position = shuffled?.firstIndex(of: current) ?? current
    }

    private func row(at offset: Int) -> Int { shuffled?[offset] ?? offset }

    var played: [Int] { shuffled.map { Array($0.prefix(position)) } ?? Array(0..<position) }
    var upcomingCount: Int { count - position - 1 }
    var upcoming: [Int] {
        let start = position + 1
        return shuffled.map { Array($0.dropFirst(start)) } ?? Array(start..<count)
    }

    func automaticNext(_ mode: RepeatMode) -> Int? {
        PlaybackState.repeatAdvance(mode: mode, index: position, count: count).map(row(at:))
    }

    func manualNext(_ mode: RepeatMode) -> Int? {
        PlaybackState.manualSkipAdvance(mode: mode, index: position, count: count).map(row(at:))
    }

    func previous(_ mode: RepeatMode) -> Int? {
        if position > 0 { return row(at: position - 1) }
        return mode != .off && count > 1 ? row(at: count - 1) : nil
    }

    func nextAfterFailure(_ failures: Int) -> Int? {
        PlaybackState.failureAdvance(index: position, count: count, consecutiveFailures: failures).map(row(at:))
    }
}

/// Search filter chips (YouTube Music's search filter row): the scope a
/// queue search matches under.
enum SearchScope: String, CaseIterable { case all, title, artist }

/// Version filter chips (the release-form extension of the queue search's
/// filter row): narrow the search hits to one release form — 官方MV/翻唱/
/// DJ版/现场 — or keep them all. The .mv/.cover/.live/.remix spellings are
/// TrackVersion's, so filtering and badge rendering stay in lockstep.
enum VersionFilter: String, CaseIterable { case all, mv, cover, live, remix }

/// Playlist sort keys (YouTube Music's playlist page "Sort by" menu).
/// feat 257: rawValue is the persisted wire spelling inside
/// LocalPlaylistSortStore's name→key dict; decode drops unknown values.
enum PlaylistSortKey: String { case custom, title, artist, duration, recent, plays }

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
        let seconds = deadline.timeIntervalSince(now).rounded(.up)
        guard seconds > 0, seconds.isFinite else { return nil }
        return PlaybackState.clockText(seconds)
    }
}

struct PlaybackState {
    private(set) var progress: Double = 0
    private(set) var lyricIndex = 0
    /// feat 345 歌词偏移校准: 显示侧时间轴微调秒数 (钳 ±10s, 语义见
    /// setLyricOffset)。行原始时间轴不动, 译文表/点击跳行/逐字 lineEnd
    /// 都按原始秒读, 只有 now 侧加偏移。显式 Double: 0.5s 步进是小数。
    private(set) var lyricOffset: Double = 0
    private(set) var isPlaying = false
    private(set) var duration: Double
    private var lyricTimes: [Double]

    static func clockText(_ time: Double) -> String {
        let seconds = max(Int(exactly: time.rounded(.towardZero)) ?? 0, 0)
        // YTM's clock: durations past an hour roll into h:mm:ss (6:59:02),
        // not total minutes (419:02).
        if seconds >= 3600 {
            return "\(seconds / 3600):" + String(format: "%02d:%02d", (seconds % 3600) / 60, seconds % 60)
        }
        return "\(seconds / 60):" + String(format: "%02d", seconds % 60)
    }

    /// feat 165 队列时长统计: 沿播放顺序 order 汇总全量与剩余(含当前曲)
    /// 时长。durations 按 queue 下标取值, 越界下标按 0 跳过; 非有限值
    /// (NaN/±inf)不入和(与 277 同门, max(NaN, 0) 实测返回 NaN); 
    /// currentIndex 不在 order 内(空队列或游标越出)按剩余 0 处理。语义
    /// 全部由纯函数钉测背书, UI 只渲染 label。
    static func queueDurationSummary(order: [Int], durations: [Double], currentIndex: Int)
        -> (total: Double, remaining: Double) {
        var total = 0.0
        var remaining = 0.0
        var seenCurrent = false
        for index in order {
            let raw = durations.indices.contains(index) ? durations[index] : 0
            let seconds = raw.isFinite ? max(0, raw) : 0
            total += seconds
            if index == currentIndex { seenCurrent = true }
            if seenCurrent { remaining += seconds }
        }
        return (total, remaining)
    }

    /// feat 165 队列头副行文案: "共 N 首 · 总时长 m:ss · 剩余 m:ss"。
    /// count 为 0 返回空串(UI 侧空队列本就整行隐藏, 这里双保险)。
    /// feat 264 随机播放徽记: isShuffle 时尾缀 " · 随机播放中"; 空 count
    /// 仍优先空串——空队列不发明徽记。
    static func queueDurationLabel(count: Int, total: Double, remaining: Double, isShuffle: Bool = false) -> String {
        guard count > 0 else { return "" }
        let base = "共 \(count) 首 · 总时长 \(clockText(total)) · 剩余 \(clockText(remaining))"
        return isShuffle ? base + " · 随机播放中" : base
    }

    /// feat 277 歌单详情副行文案: "共 N 首 · 总时长 m:ss"。count 为 0
    /// 返回空串(UI 侧空歌单本就整行隐藏, 双保险); 负值时长按 0 过滤
    /// (165 同语义); 非有限值(NaN/±inf)不入和——CI 实锤 max(NaN, 0)
    /// 返回 NaN 毒化 total, 必须先 isFinite 再夹逼; 全部时长 ≤0(未挂
    /// 载/未知)不发明时长段, 回落纯首数行。小时段沿 clockText 的
    /// h:mm:ss 滚动(与 165 共用真源)。
    static func playlistDurationLabel(count: Int, durations: [Double]) -> String {
        guard count > 0 else { return "" }
        var total = 0.0
        for seconds in durations {
            guard seconds.isFinite else { continue }
            total += max(0, seconds)
        }
        return total > 0 ? "共 \(count) 首 · 总时长 \(clockText(total))" : "共 \(count) 首"
    }

    /// feat 265 静音 toggle 计划: 静音是独立标志 (isMuted), volume 永不
    /// 被写 0——引擎侧乘零, 滑条值与上次可闻音量都保住 (YouTube Music
    /// 音量钮同语义)。规则: 正音量点击→mute; muted 点击→unmute(音量为
    /// 0 时还原上次可闻值); 未静音但音量恰为 0 点击→还原 (0 音量读作
    /// 静默, 图标点击是恢复手段); 无上次可闻值且音量为 0→恒等空转。
    static func volumeMuteToggle(volume: Float, isMuted: Bool, lastNonZero: Float) -> (volume: Float, isMuted: Bool) {
        if isMuted {
            return (volume > 0 ? volume : lastNonZero, false)
        }
        if volume > 0 {
            return (volume, true)
        }
        return (lastNonZero > 0 ? lastNonZero : volume, false)
    }

    /// feat 265 音量字形: 静音优先 slash; 否则按 87 胶囊既有相位
    /// (0/≤0.34/≤0.67/更高)。UI 两处 (87 胶囊 overlay、音量行左钮)
    /// 共用同一真源, 不容漂移。
    static func volumeGlyph(volume: Float, isMuted: Bool) -> String {
        if isMuted || volume <= 0 { return "speaker.slash.fill" }
        if volume > 0.67 { return "speaker.wave.3.fill" }
        if volume > 0.34 { return "speaker.wave.2.fill" }
        return "speaker.wave.1.fill"
    }

    /// feat 246 进度条右标剩余形态: "-m:ss" (小时滚动沿 clockText)。
    /// duration ≤ 0 或 elapsed 非 finite → nil (UI 回退总时长); elapsed
    /// 越过 duration 钳 "-0:00"。语义由纯函数钉测背书, UI 只渲染。
    static func remainingClockText(elapsed: Double, duration: Double) -> String? {
        guard duration > 0, elapsed.isFinite else { return nil }
        return "-" + clockText(max(duration - elapsed, 0))
    }

    /// feat 246 进度条右标总开关: 总时长形态 vs 剩余形态 (nil 回退总时长)。
    static func scrubTailLabel(showsRemaining: Bool, elapsed: Double, duration: Double) -> String {
        guard showsRemaining else { return clockText(duration) }
        return remainingClockText(elapsed: elapsed, duration: duration) ?? clockText(duration)
    }

    init(duration: Double, lyricTimes: [Double]) {
        self.duration = duration.isFinite ? max(duration, 0) : 0
        self.lyricTimes = lyricTimes.sorted()
        updateLyricIndex()
    }

    @discardableResult
    mutating func setDuration(_ seconds: Double) -> Bool {
        guard seconds.isFinite, seconds > 0, seconds != duration else { return false }
        let elapsed = progress * duration
        duration = seconds
        sync(seconds: elapsed)
        return true
    }

    mutating func setLyricTimes(_ times: [Double]) {
        lyricTimes = times.sorted()
        updateLyricIndex()
    }

    /// feat 345 歌词偏移校准: 正值让行提前激活 (歌词比音频晚出 → 提前校正),
    /// 负值延后 (歌词比音频早出 → 延后校正)。生效侧不加 max(0,...) 钳制——
    /// 负偏移下 intro 起点 rightly 沉入负秒, 二分自然给出 -1 (无激活行);
    /// 钳制范围 ±10s 与 LocalLyricOffsetStore.clamped 同源, 恒等值 no-op
    /// 不触发重算。
    mutating func setLyricOffset(_ seconds: Double) {
        let clamped = LocalLyricOffsetStore.clamped(seconds)
        guard clamped != lyricOffset else { return }
        lyricOffset = clamped
        updateLyricIndex()
    }

    mutating func play() { isPlaying = true }
    mutating func pause() { isPlaying = false }

    mutating func seek(progress: Double) {
        guard progress.isFinite else { return }
        self.progress = min(max(progress, 0), 1)
        updateLyricIndex()
    }

    /// Adopts the player's real elapsed time so progress reflects actual playback
    /// instead of a timer's assumption — a stalled stream keeps progress still.
    mutating func sync(seconds: Double) {
        guard seconds.isFinite, seconds >= 0 else { return }
        seek(progress: duration > 0 ? min(seconds, duration) / duration : 0)
    }

    private mutating func updateLyricIndex() {
        // feat 345: now 侧加偏移。负偏移可让 seconds 为负——二分自然命中
        // lower=0 → index=-1 (无激活行), 不做 max(0,...) 钳 (钳了会让行 0
        // 在 elapsed=0 恰被点亮, 与"intro 无激活行"语义冲突)。
        let seconds = progress * duration + lyricOffset
        var lower = 0
        var upper = lyricTimes.count
        while lower < upper {
            let middle = lower + (upper - lower) / 2
            if lyricTimes[middle] <= seconds {
                lower = middle + 1
            } else {
                upper = middle
            }
        }
        // No line is active during the intro, including after a rewind.
        lyricIndex = lower - 1
    }

    /// Pure end-of-track decision: which queue index to play when the active
    /// item finishes, or nil to stop. Repeat-one answers the same index —
    /// meaning restart in place. Transport skips use `.off` or `.all`.
    static func repeatAdvance(mode: RepeatMode, index: Int, count: Int) -> Int? {
        switch mode {
        case .one: return count > 0 ? index : nil
        case .all: return count > 0 ? (index + 1) % count : nil
        case .off: return index + 1 < count ? index + 1 : nil
        }
    }

    /// 手动传输键（上一首/下一首按钮）的推进语义：任何重复模式开启时队尾
    /// 环绕回首曲——repeat-one 只约束自动续播原地重启，不该锁死手动跳轨
    /// （YTM 同语义：重复开着，next 按钮永远可按并绕回队首）；repeat-off
    /// 队尾止步。上一键共用此折算（首曲 .off 就地重启，.one/.all 环绕到
    /// 尾曲）。
    static func manualSkipAdvance(mode: RepeatMode, index: Int, count: Int) -> Int? {
        repeatAdvance(mode: mode == .off ? .off : .all, index: index, count: count)
    }

    /// 失败面的人话文案：已知 B 站降级形状各给对应指引（need_login 墙、
    /// gaia 挑战），未知错误（URLError/解码外溢）归网络一条。raw debug
    /// 形状只进 stdout，不上 UI。
    static func failureText(for error: Error) -> String {
        switch error as? BiliDirectError {
        case .needLogin: return biliLoginHint
        case .badNavResponse, .badSearchResponse, .badPageListResponse, .badSubtitleResponse,
             .badViewResponse, .badStatResponse, .badCommentsResponse, .badSpaceResponse,
             .badRelatedResponse, .badRankingResponse, .badFavResponse, .badLikedResponse,
             .badHistoryResponse, .badBvid, .badQRResponse:
            return "风控可能拦下了这次请求，稍后再试"
        case .qrCookiesMissing: return "登录已确认但凭据保存失败，请重试扫码或改用手动粘贴"
        case nil: return "网络请求失败，请检查网络后重试"
        }
    }

    static let biliLoginHint = "请在「播放设置」中打开「账号」，扫码登录 B 站后重试。"

    /// 播放失败的自动跳过（YTM's auto-skip on playback failure）：失败曲不
    /// 重播，直接队列下一首；到队尾或连续失败达熔断线返回 nil 停住。
    /// 熔断（bailout）防的是系统性故障——风控全拦或断网时把整队空烧，
    /// 连续三首失败就亮横幅交给用户，而不是静默吞掉一队。
    static let failureBailoutLimit = 3

    static func failureAdvance(index: Int, count: Int, consecutiveFailures: Int) -> Int? {
        guard consecutiveFailures < failureBailoutLimit else { return nil }
        let next = index + 1
        return next < count ? next : nil
    }

    /// YouTube Music's "Play next" from a catalog row (search/chart/
    /// related): where a brand-new track slots. It lands directly after the
    /// playing row so it becomes the 接下来 row; nil when there is no
    /// playing row (an empty queue) and the caller falls back to a plain
    /// append. Pure so the core test layer can pin the position.
    static func insertNextPosition(count: Int, playing: Int) -> Int? {
        guard count > 0, (0..<count).contains(playing) else { return nil }
        return playing + 1
    }

    /// The play-next confirmation (YTM's play-next snackbar): names the
    /// track that now sounds next. Pure so the core test layer pins the
    /// wording.
    static func nextUpToast(title: String) -> String {
        "下一首播放：\(title)"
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

    /// 41's removal snackbar wording (YTM's remove-from-queue toast): names
    /// the row that just left. Pure so the core test layer pins the wording.
    static func removalToast(title: String) -> String {
        "已从队列中移出：\(title)"
    }

    /// 60's batch remove-from-queue (the 曲库 multi-select 移出 pill): the
    /// survivor permutation dropping every index in `removing` at once,
    /// keeping the invariant the single-row removal upholds — the playing
    /// row always survives. nil when removing is empty, any index is out of
    /// range, or the playing row is targeted. Pure so the core test layer
    /// pins the refusals.
    static func queueRemovalPlan(total: Int, playing: Int, removing: Set<Int>) -> [Int]? {
        guard total > 1, (0..<total).contains(playing),
              !removing.isEmpty,
              removing.allSatisfy({ (0..<total).contains($0) }),
              !removing.contains(playing) else { return nil }
        return (0..<total).filter { !removing.contains($0) }
    }

    /// 60's batch removal wording (the single-row toast names one row): a
    /// batch names the size instead. Pure so the core test layer pins it.
    static func batchRemovalToast(count: Int) -> String {
        "已移出 \(count) 首"
    }

    /// 72's batch-like wording (the queue multiselect 点赞 pill): the
    /// single-row menu's 点赞 toast is a bare flip, so a batch names the
    /// size. Pure so the core test layer pins it. feat 185: the like
    /// domain speaks B站点赞 plainly — 收藏 copy is 178's fav folder.
    static func batchLikeToast(count: Int) -> String {
        "已点赞 \(count) 首"
    }

    /// feat 206's batch play-next wording (the queue multiselect 下一首
    /// 播放 pill): a batch names the size like the 60 removal pill. Pure
    /// so the core test layer pins it.
    static func batchPlayNextToast(count: Int) -> String {
        "已将 \(count) 首移到下一首"
    }

    /// feat 251's playlist removal wording (the queue family names 已移出,
    /// the playlist domain speaks 已从歌单移除). Pure so the core test
    /// layer pins it.
    static func playlistRemoveToast(removed: Int) -> String {
        "已从歌单移除 \(removed) 首"
    }

    /// feat 251 歌单移除撤销的子序列门: 撤销 pill 只在移除之后歌单再无
    /// 任何其他改动时武装 — 当前行恰为快照前行剔除被移除键后的残序。
    /// 重排/追加/二次改动都会使门落空 (pill 静默消失), 整表写回因此不
    /// 吞旁路修改。键集语义与 store.remove 的 removeAll 对齐: 同键重复
    /// 行视作一并移除。Pure so the core test layer pins it.
    static func playlistUndoEligible(current: [String], before: [String], removed: Set<String>) -> Bool {
        current == before.filter { !removed.contains($0) }
    }

    /// feat 303 去重撤销的形状门: 与 251 的键集全删不同, 去重保首个出现
    /// 删掉后面的 — removed 键在 before 里的第一次出现必须活下来。未删除
    /// 键的重复行照旧全保留 (store 从不擅自去重)。重排/追加/二次改动同
    /// 样落空。Pure so the core test layer pins it.
    static func playlistDedupeEligible(current: [String], before: [String], removed: Set<String>) -> Bool {
        var seen: Set<String> = []
        var expected: [String] = []
        for key in before {
            if removed.contains(key) && !seen.insert(key).inserted { continue }
            expected.append(key)
        }
        return current == expected
    }

    /// feat 303's removed set: exactly the keys whose identity already
    /// appeared earlier in `before` — keep-first means the first sight
    /// survives and every later sighting is dropped. Keys without a
    /// resolvable identity are untouchable (the store skips them too).
    /// Generic so the model can hand its MediaID resolver without
    /// dragging DemoTrack into the pure layer.
    static func playlistDedupeRemovedKeys<ID: Hashable>(before: [String], identity: (String) -> ID?) -> Set<String> {
        var seen: Set<ID> = []
        var removed: Set<String> = []
        for key in before {
            guard let id = identity(key) else { continue }
            if !seen.insert(id).inserted { removed.insert(key) }
        }
        return removed
    }

    /// feat 303 去重撤销 pill 的措辞 (toast 文案与 pill message 同源, 251
    /// 的 playlistRemoveToast 同族 — 歌单域说 移除, 不说 已移出)。
    static func playlistDedupeToast(removed: Int) -> String {
        "去重完成：移除 \(removed) 首重复"
    }

    /// 251 门与 303 门的调度: deduped 旗选门, 调用侧 (playlistUndoOffer)
    /// 不感知形状。纯函数, 双门各自被 core 钉测。
    static func playlistUndoOfferEligible(current: [String], before: [String], removed: Set<String>, deduped: Bool) -> Bool {
        deduped
            ? playlistDedupeEligible(current: current, before: before, removed: removed)
            : playlistUndoEligible(current: current, before: before, removed: removed)
    }

    /// feat 307 历史删除撤销的门: 撤销只补缺口——被删键仍不在当前表里
    /// 才认 (窗口内重播过同一行 = 已有更新的记录, 撤销不得用旧时间戳
    /// 踩掉它)。纯函数, 调用侧 (historyUndoOffer) 传 live 表。
    static func historyUndoOfferEligible(current: [String: Double], removed: Set<String>) -> Bool {
        removed.allSatisfy { current[$0] == nil }
    }

    /// feat 307 撤销条文案: 与 251/303 歌单域的 playlistRemoveToast
    /// 同族的回执措辞, 历史域说 条播放记录。
    static func historyUndoMessage(count: Int) -> String {
        "已删除 \(count) 条播放记录"
    }

    /// feat 308 删除歌单撤销的门: 被删歌单名仍缺席 (5 秒窗口内用户重建
    /// 了同名歌单, 快照即过期, 不亮条) 才认。与 307 历史门同构——撤销只
    /// 补缺口。纯函数, 调用侧 (playlistDeleteUndoOffer) 传 live 名集。
    static func playlistDeleteUndoOfferEligible(currentNames: Set<String>, deleted: String) -> Bool {
        !currentNames.contains(deleted)
    }

    /// feat 308 撤销条文案: 251/303/307 撤销回执同族, 歌单域说 首。
    static func playlistDeleteUndoMessage(name: String, count: Int) -> String {
        "已删除「\(name)」（\(count) 首）"
    }

    /// feat 314 合并删源撤销条文案: 撤销族第十成员。数的是并入目标的落表
    /// 行数, 撤销恢复的是源歌单本体 (已并入目标的行保留——合并是建设性
    /// 复制, 撤销只管破坏面)。
    static func mergeDeleteUndoMessage(source: String, target: String, count: Int) -> String {
        "已合并「\(source)」进「\(target)」（并入 \(count) 首），源歌单已删除"
    }

    /// feat 309 清除搜索记录撤销的文案: 撤销族第五成员。整段清空无缺口
    /// 可言, 门退化为快照非空 (清的就是空表 = 无可撤销), 归调用侧 guard。
    static func searchClearUndoMessage(count: Int) -> String {
        "已清除 \(count) 条搜索记录"
    }

    /// feat 322 单条删除搜索记录撤销的文案: 撤销族第十五成员, 与 309 共用
    /// 同一槽与 pill (317 单槽多写同构), 回显被删词条; 撤销保位插回原行。
    static func searchRowDeleteUndoMessage(term: String) -> String {
        "已删除搜索记录「\(term)」"
    }

    /// feat 311 清除识曲记录撤销的文案: 撤销族第七成员, 309 同构——整段
    /// 清空无缺口可言, 门退化为快照非空, 归调用侧 guard。
    static func shazamClearUndoMessage(count: Int) -> String {
        "已清除 \(count) 条识曲记录"
    }

    /// feat 334 重置收听统计的撤销文案: 302 同族计数形——统计页清零后回
    /// 显撤销条, 快照行数即曲目种数 (uniqueTracks 同口径, 重复播放不虚报)。
    static func statsResetUndoMessage(count: Int) -> String {
        "已重置 \(count) 首歌曲的收听统计"
    }

    /// feat 323 单条删除识曲记录撤销的文案: 撤销族第十六成员, 与 311 清除
    /// 共用同一槽与 pill (317 单槽多写同构), 回显行展示名——标题行回显
    /// 标题, verdict 行 (无标题的失败/没听出) 回显判词; 编辑态多选兜底
    /// 走计数形 (317 单行/多行同构)。
    static func shazamRowDeleteUndoMessage(count: Int, title: String?, verdict: String?) -> String {
        if count == 1 {
            let title = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let verdict = verdict?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let name = !title.isEmpty ? title : (!verdict.isEmpty ? verdict : "识曲记录")
            return "已删除识曲记录「\(name)」"
        }
        return "已删除 \(count) 条识曲记录"
    }

    /// feat 325 歌单自定义封面移除撤销: 撤销族第十八成员, 68 破坏面
    /// (菜单「恢复默认封面」) 补齐。只有真摘除 (镜像原有自定义、写后
    /// 为空) 才值得亮条; 窗口内重新设置新封面会让恢复盖掉更新动作,
    /// 门退化为镜像缺席 (251/303 的 absent-key 同族)。
    static func playlistCoverUndoEligible(existing: String?, updated: String?) -> Bool {
        existing != nil && updated == nil
    }

    static func playlistCoverUndoMessage(name: String) -> String {
        "已移除歌单「\(name)」的自定义封面"
    }

    /// feat 331 歌单自定义封面更换撤销: 撤销族第二十二成员, 325 的姊妹
    /// 面。68 的另两条破坏路径 (手填 URL 表单、相册选图) 直调 setPlaylistCover
    /// 零撤销——镜像已有自定义封面时换成新图是真实销毁面。资格 = 原有
    /// 自定义 + 写后仍有效 + 值确实变了; 写空串 (净零移除) 归 325 菜单门
    /// 不在此灯。
    static func playlistCoverReplaceEligible(existing: String?, updated: String?) -> Bool {
        guard let existing, let updated else { return false }
        return existing != updated
    }

    static func playlistCoverReplaceMessage(name: String) -> String {
        "已更换歌单「\(name)」的自定义封面"
    }

    /// feat 326 孤儿封面文件的应删名单: 相册封面每次重设都写一张新的
    /// Caches/playlist-covers/<uuid>.png (316), 摘除/歌单删除撤销过期
    /// 等路径只动行不动文件, 旧代 PNG 由此滞留。此处按「目录清单 + 现役
    /// 封面行值」求应删文件名: 归属任何现役 file:// 行的文件全部豁免,
    /// 目录外路径的行不参与判生死, 其余按名字序返回。纯函数, 调用侧
    /// (store 扫除, 只在进程启动跑) 照单删。
    static func orphanCoverFileNames(fileNames: [String], coverValues: [String], directoryPath: String) -> [String] {
        let directoryPrefix = directoryPath.hasSuffix("/") ? directoryPath : directoryPath + "/"
        var living: Set<String> = []
        for value in coverValues where value.hasPrefix("file://") {
            let path = String(value.dropFirst("file://".count))
            guard path.hasPrefix(directoryPrefix) else { continue }
            let name = String(path.dropFirst(directoryPrefix.count))
            guard !name.isEmpty, !name.contains("/") else { continue }
            living.insert(name)
        }
        return fileNames.filter { !living.contains($0) }.sorted()
    }

    /// feat 312 清空下载队列撤销的文案: 撤销族第八成员, 309/311 同构——
    /// 队列是会话级单份, 整段清空无缺口可言, 门退化为快照非空。
    static func downloadQueueClearUndoMessage(count: Int) -> String {
        "已清空 \(count) 条排队下载"
    }

    /// feat 317 单行取消下载撤销的文案: 撤销族第十一成员, 与 312 清空共用
    /// 同一槽与 pill (307 单槽双写同构), 只换回显措辞——单行回显曲目名,
    /// 多行兜底走计数形。
    static func downloadQueueCancelUndoMessage(count: Int, title: String?) -> String {
        if count == 1, let title, !title.isEmpty {
            return "已取消「\(title)」的排队下载"
        }
        return "已取消 \(count) 条排队下载"
    }

    /// feat 319 单行缓存删除撤销的文案: 撤销族第十二成员, 与 312/317 共用
    /// 同一槽与 pill (307 单槽多写同构), 回显曲目名——删的是已落盘文件,
    /// 撤销 = 快照回种重下载。
    static func cacheRowDeleteUndoMessage(title: String) -> String {
        "已删除「\(title)」的缓存"
    }

    /// feat 320 批量删除缓存撤销的文案: 撤销族第十三成员, 与 312/317/319
    /// 共用同一槽与 pill (307 单槽多写同构), 批量面走计数形 (317 多行兜底
    /// 同构), 单行面已由 319 回显曲目名。
    static func cacheBatchDeleteUndoMessage(count: Int) -> String {
        "已删除 \(count) 首的缓存"
    }

    /// feat 321 清除全部缓存撤销的文案: 撤销族第十四成员, 与 312/317/319/320
    /// 共用同一槽与 pill (307 单槽多写同构)。回显沿用原 toast 措辞——全清
    /// 面无计数可言 (快照只含可恢复的库源行, 孤儿文件俱灭是终局), 静态字面
    /// 免去计数与销毁面的漂移。
    static func cacheWipeUndoMessage() -> String {
        "已清除全部缓存"
    }

    /// feat 330 配额调整撤销的文案: 撤销族第二十一成员, 与 312/317/319/
    /// 320/321/328 共用同一槽与 pill (307 单槽多写同构)。配额下调的确认
    /// 驱逐讲计数形 (320 同构)——被驱逐行折回库源快照可少于弹窗计数 (孤
    /// 儿文件无库源, 俱灭是终局)。撤销 = 快照回种重下载, 恢复即重入 275
    /// 排水腿。
    static func cacheQuotaChangeUndoMessage(count: Int) -> String {
        "已按新配额移出 \(count) 首缓存"
    }

    /// feat 328 失败记录移出撤销的文案: 撤销族第二十成员, 与 312/317/319/
    /// 320/321 共用同一槽与 pill (307 单槽多写同构), 回显面 317 同构——
    /// 单行回显曲目名, 整段清空走计数形。失败清单是会话级账面, 撤销 =
    /// 快照补缺回账。
    static func downloadFailureUndoMessage(count: Int, title: String?) -> String {
        if count == 1, let title, !title.isEmpty {
            return "已移出「\(title)」的失败记录"
        }
        return "已移出 \(count) 条失败记录"
    }

    /// feat 313 收藏夹退订撤销的文案: 撤销族第九成员, 309/311/312 同构——
    /// 退订是单绑定级联 (fid→歌单名), 门退化为绑定快照非空, 归调用侧
    /// guard; 文案回显被退订的收藏夹挂在哪份歌单下。
    static func favUnsubscribeUndoMessage(name: String) -> String {
        "已取消订阅「\(name)」的收藏夹同步"
    }

    /// feat 310 删除分组撤销的门: 被删分组名仍缺席 (5 秒窗口内用户重建
    /// 了同名分组, 快照即过期, 不亮条) 才认。与 308 歌单门同构——撤销只
    /// 补缺口。纯函数, 调用侧 (groupDeleteUndoOffer) 传现役组名集。
    static func groupDeleteUndoOfferEligible(currentGroups: Set<String>, deleted: String) -> Bool {
        !currentGroups.contains(deleted)
    }

    /// feat 310 撤销条文案: 251/303/307/308/309 撤销回执同族, 分组域说
    /// 个歌单——散组丢的是成员绑定, 不是行。
    static func groupDeleteUndoMessage(name: String, count: Int) -> String {
        "已删除分组「\(name)」（\(count) 个歌单）"
    }

    /// feat 206's batch play-next plan (the queue multiselect 下一首播放
    /// pill): the selected rows keep their relative order and land right
    /// after the playing row, everything else holding their positions. The
    /// plan folds in playback-order space — the 60/63/204 family — so a
    /// shuffle queue moves the same rows while the model's applyQueueOrder
    /// remaps the cursor and shuffledOrder. A selected playing row stays
    /// put (it can't move; only the others go). nil when the moving
    /// selection is empty or the playing row is missing from the order
    /// (refuse the whole batch, 31/60 mirror contract).
    static func queuePlayNextPlan(order: [Int], playing: Int, selection: Set<Int>) -> (order: [Int], moved: Int)? {
        guard order.contains(playing) else { return nil }
        let moving = order.filter { selection.contains($0) && $0 != playing }
        guard !moving.isEmpty else { return nil }
        var result: [Int] = []
        result.reserveCapacity(order.count)
        for row in order {
            if row != playing, selection.contains(row) { continue }
            result.append(row)
            if row == playing {
                result.append(contentsOf: moving)
            }
        }
        return (result, moving.count)
    }

    /// feat 250's batch move-to-end wording (the queue multiselect 移到底
    /// 部 pill): a batch names the size like the 206 play-next pill. Pure
    /// so the core test layer pins it.
    static func batchMoveEndToast(count: Int) -> String {
        "已将 \(count) 首移到队列末尾"
    }

    /// feat 250's batch move-to-end plan (the queue multiselect 移到底部
    /// pill): the selected rows keep their relative order and sink to the
    /// very end of the queue, everything else holding their positions — the
    /// one relocate primitive 206 didn't cover (its rows land right after
    /// the playing row instead). The plan folds in playback-order space —
    /// the 60/63/204/206 family — so a shuffle queue moves the same rows
    /// while the model's applyQueueOrder remaps the cursor and
    /// shuffledOrder. A selected playing row stays put (it can't move;
    /// only the others go). nil when the moving selection is empty or the
    /// playing row is missing from the order (refuse the whole batch, 31/60
    /// mirror contract).
    static func queueBatchMovePlan(order: [Int], playing: Int, selection: Set<Int>) -> (order: [Int], moved: Int)? {
        guard order.contains(playing) else { return nil }
        let moving = order.filter { selection.contains($0) && $0 != playing }
        guard !moving.isEmpty else { return nil }
        let movingSet = Set(moving)
        var result = order.filter { !movingSet.contains($0) }
        result.append(contentsOf: moving)
        return (result, moving.count)
    }

    /// feat 263's batch move-to-top wording (the queue multiselect 移到顶
    /// 部 pill): a batch names the size like 250's move-to-end twin.
    static func batchMoveTopToast(count: Int) -> String {
        "已将 \(count) 首移到队列顶部"
    }

    /// feat 263's batch move-to-top plan (the queue multiselect 移到顶部
    /// pill): 250's move-to-end twin — the selected rows keep their
    /// relative order and rise to the very front of the queue, everything
    /// else holding their positions. Same playback-order fold and the same
    /// contracts as 250: a selected playing row stays put (it can't move;
    /// only the others go), and nil when the moving selection is empty or
    /// the playing row is missing from the order (refuse the whole batch,
    /// 31/60 mirror contract). A selection already sitting at the head
    /// folds to the identity order — the model's reorder gate surfaces
    /// that instead of re-arming an undo pill.
    static func queueBatchMoveToTopPlan(order: [Int], playing: Int, selection: Set<Int>) -> (order: [Int], moved: Int)? {
        guard order.contains(playing) else { return nil }
        let moving = order.filter { selection.contains($0) && $0 != playing }
        guard !moving.isEmpty else { return nil }
        let movingSet = Set(moving)
        var result = order.filter { !movingSet.contains($0) }
        result.insert(contentsOf: moving, at: 0)
        return (result, moving.count)
    }

    /// feat 185: B站点赞列表逐页早停的纯判定。空页立停是唯一硬规则;
    /// total(信封 count)≤0 视作未知——只认空页,不按 0 行装整卷拉完;
    /// 攒够(或超过)声明的 total 立停。返回 true=翻页结束。
    static func likedPageDone(accumulated: Int, total: Int, pageRows: Int) -> Bool {
        if pageRows == 0 { return true }
        if total > 0 && accumulated >= total { return true }
        return false
    }

    /// 61's batch download plan (the multiselect sheet's third pill): the
    /// same validation shape as queueRemovalPlan minus the playing-row
    /// constraint — a download only reads the queue and never touches
    /// playback, so the playing row may be downloaded, a one-row queue may
    /// be downloaded in full, and no row is off limits. nil when the
    /// selection is empty or any index is out of range (the 31/60 mirror
    /// contract: refuse the whole batch rather than silently trim it).
    /// Pure index math so the core test layer pins the refusals.
    static func batchDownloadPlan(total: Int, selection: Set<Int>) -> [Int]? {
        guard total > 0,
              !selection.isEmpty,
              selection.allSatisfy({ (0..<total).contains($0) }) else { return nil }
        return (0..<total).filter { selection.contains($0) }
    }

    /// 61's batch download wording: names the requested size, counting
    /// cached rows too (the funnel short-circuits those instantly — the
    /// toast says "requested", not "fetched"). Pure so the core test layer
    /// pins it.
    static func batchDownloadToast(count: Int) -> String {
        "已加入 \(count) 首下载"
    }

    /// 48's 清空队列 (YTM's clear-queue entry in the queue menu): only the
    /// playing row survives — the queue always keeps the track that's
    /// sounding, the same invariant removal upholds. Pure index math so the
    /// core test layer pins the refusals; nil when there is nothing to clear.
    static func clearedSurvivors(count: Int, playing: Int) -> [Int]? {
        guard count > 1, (0..<count).contains(playing) else { return nil }
        return [playing]
    }

    /// 63's queue dedupe plan (the queue sheet's 去重 button): duplicate row
    /// indices to remove, keyed on bvid. Every key keeps one surviving
    /// copy, and the playing row always keeps its slot — if the sounding
    /// track repeats an earlier row, the earlier twin is the redundant one
    /// and goes instead. Later repeats of any other key drop on the usual
    /// first-occurrence rule. Empty set for a single-row queue, a unique
    /// queue, or a defensive out-of-range cursor. Pure index math so the
    /// core test layer pins the matrix; the removal itself rides the 60
    /// removeQueueIndices funnel, which remaps the cursor and guards the
    /// playing row on its own.
    static func queueDeduplicationPlan<Key: Hashable>(keys: [Key], current: Int) -> Set<Int> {
        guard keys.count > 1, (0..<keys.count).contains(current) else { return [] }
        var seen: Set<Key> = [keys[current]]
        var duplicates = Set<Int>()
        for (index, key) in keys.enumerated() where index != current {
            if key == keys[current] || !seen.insert(key).inserted {
                duplicates.insert(index)
            }
        }
        return duplicates
    }

    /// 63's dedupe wording: names the removed-row count (the removal itself
    /// already notes 已移出 N 首 through the 60 funnel). Pure so the core
    /// test layer pins the wording.
    static func deduplicationToast(count: Int) -> String {
        "已去重 \(count) 首"
    }

    /// 98's playlist dedupe plan (the playlist detail menu's 去重 action):
    /// duplicate row indices to remove from one playlist's bvids, keyed on
    /// the bvid string itself. The queue template's keep-the-playing-row
    /// rule does not apply — a playlist is decoupled from the playback
    /// queue (the dedupe touches the store's array only, never the queue),
    /// so every key keeps its first occurrence and later repeats drop on
    /// the plain first-occurrence rule. Empty set for a one-row or empty
    /// playlist, a unique list, or anything that has nothing to collapse.
    /// Pure index math so the core test layer pins the matrix; the removal
    /// itself rides LocalPlaylistStore.deduplicate, which notes the count.
    static func playlistDeduplicationPlan(bvids: [String]) -> Set<Int> {
        var seen: Set<String> = []
        var duplicates = Set<Int>()
        for (index, bvid) in bvids.enumerated() where !seen.insert(bvid).inserted {
            duplicates.insert(index)
        }
        return duplicates
    }

    /// 48's clear-queue toast wording (YTM's queue-cleared toast): names
    /// how many rows left. Pure so the core test layer pins the wording.
    static func clearQueueToast(removed: Int) -> String {
        "已清空队列：移出 \(removed) 首"
    }

    static func playedPrefix(count: Int, playing: Int) -> Range<Int>? {
        guard (0..<count).contains(playing), playing > 0 else { return nil }
        return 0..<playing
    }

    /// Foundation-only equivalent of SwiftUI's move. The destination is an
    /// offset in the original collection, before any rows are removed.
    static func moved<T>(_ items: [T], from source: IndexSet, to destination: Int) -> [T] {
        guard !source.isEmpty, destination >= 0, destination <= items.count,
              source.allSatisfy({ $0 < items.count }) else { return items }
        let insertion = destination - source.count(in: 0..<destination)
        var reordered = Array(items.indices.lazy.filter { !source.contains($0) }.map { items[$0] })
        reordered.insert(contentsOf: source.map { items[$0] }, at: insertion)
        return reordered
    }

    /// feat 49 画面比例 (B站's fullscreen video fit/fill): the AVPlayerLayer
    /// gravity cycles 适应全屏 (fit, black bars) → 裁切填充 (fill, edge crop)
    /// and back. Pure so the core test layer pins the cycle, the labels and
    /// the sanitizer's foreign-value fallback.
    static let videoGravityModes: [String] = ["fit", "fill"]

    static func nextVideoGravity(after current: String) -> String {
        if let index = videoGravityModes.firstIndex(of: current) {
            return videoGravityModes[(index + 1) % videoGravityModes.count]
        }
        return videoGravityModes[0]
    }

    static func videoGravityLabel(for mode: String) -> String {
        mode == "fill" ? "画面 裁切填充" : "画面 适应全屏"
    }

    static func sanitizedVideoGravity(_ raw: String) -> String {
        videoGravityModes.contains(raw) ? raw : videoGravityModes[0]
    }

    /// feat 50 封面主色渐变's saturation-weighted average: each RGBA pixel
    /// votes with its channel spread (max − min), so a thumb's dominant hue
    /// drowns out the letterbox grays — a full-red sample lands exactly on
    /// #ff0000 while all-gray samples still average honestly. Pure so the
    /// core test layer pins the aggregation.
    static func averagePixelColor(_ pixels: [UInt8]) -> String {
        guard pixels.count >= 4 else { return "" }
        var sumR = 0.0, sumG = 0.0, sumB = 0.0, sumWeight = 0.0
        for offset in stride(from: 0, to: pixels.count - 3, by: 4) {
            let r = Double(pixels[offset])
            let g = Double(pixels[offset + 1])
            let b = Double(pixels[offset + 2])
            let weight = max(max(r, g, b) - min(r, g, b), 1)
            sumR += r * weight
            sumG += g * weight
            sumB += b * weight
            sumWeight += weight
        }
        guard sumWeight > 0 else { return "" }
        let r = Int(min((sumR / sumWeight).rounded(), 255))
        let g = Int(min((sumG / sumWeight).rounded(), 255))
        let b = Int(min((sumB / sumWeight).rounded(), 255))
        return String(format: "#%02x%02x%02x", r, g, b)
    }

    /// The backdrop's sanitize: only well-formed #rrggbb hex survives; a
    /// mangled stored value (or a seed "" from UserDefaults) falls back to
    /// the neutral default instead of wedging the gradient. Pure so the
    /// core test layer pins the filter.
    static func sanitizedBackdrop(_ raw: String) -> String {
        let pattern = "^#[0-9a-fA-F]{6}$"
        guard raw.count == 7 else { return "" }
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return "" }
        let range = NSRange(raw.startIndex..<raw.endIndex, in: raw)
        return regex.firstMatch(in: raw, range: range) != nil ? raw.lowercased() : ""
    }

    static func backdropLabel(for hex: String) -> String {
        hex.isEmpty ? "背景 默认" : "背景 主色"
    }

    /// feat 51 A-B 段落循环's replay gate: the playback clock asks this
    /// each tick — a fully armed loop (both points set, in order) whose
    /// end the current ratio has crossed rewinds the seek head to the
    /// start point, anything else (unarmed, one-armed, inverted, or
    /// not-yet-crossed) keeps the playhead free. The `>=` crossing means
    /// the end point itself fires the rewind instead of sliding past it
    /// between two 0.5s ticks. Pure so the core test layer pins the gate.
    static func abLoopEndpoint(current: Double, start: Double?, end: Double?) -> Double? {
        guard let start, let end else { return nil }
        guard start < end, current >= end else { return nil }
        return start
    }

    /// The A-B pair's sanitize: both points must be finite ratios inside
    /// [0, 1]; a lone point survives (the armed-A waiting state), but an
    /// inverted pair (start >= end) collapses to unarmed so a mangled
    /// write can neither wedge the loop nor fire it every tick. Pure so
    /// the core test layer pins the filter.
    static func sanitizedABLoop(start: Double?, end: Double?) -> (Double?, Double?) {
        func clamped(_ value: Double?) -> Double? {
            guard let value, value.isFinite else { return nil }
            return min(max(value, 0), 1)
        }
        let s = clamped(start)
        let e = clamped(end)
        guard let s, let e else { return (s, e) }
        return s < e ? (s, e) : (nil, nil)
    }

    /// The chip's label, mirroring the 画面/校时 chips: unarmed reads the
    /// plain name, a lone A reads the waiting ratio, a full loop reads the
    /// window. Pure so the core test layer pins the copy.
    static func abLoopLabel(start: Double?, end: Double?) -> String {
        switch (start, end) {
        case (nil, nil): return "A-B 循环"
        case (let s?, nil): return "A-B A:\(Int((s * 100).rounded()))%"
        case (let s?, let e?): return "A-B \(Int((s * 100).rounded()))-\(Int((e * 100).rounded()))%"
        default: return "A-B 循环"
        }
    }

    /// feat 53 进度条缓冲段's ratio: loaded time ranges arrive as
    /// (start, end) second pairs and the bar paints "buffered from 0" as
    /// one light segment, so only ranges that actually cover 0 (or begin
    /// negative and clamp to it) contribute their farthest end — a range
    /// born after a mid-track seek says nothing about the bytes before
    /// its start. Malformed rows (NaN, inverted) are dropped, the
    /// surviving end clamps to the duration, and no duration or no
    /// covering range reads 0. Pure so the core test layer pins it.
    static func bufferedFraction(ranges: [(Double, Double)], duration: Double) -> Double {
        guard duration > 0, duration.isFinite else { return 0 }
        var farthest: Double = 0
        for (start, end) in ranges {
            guard start.isFinite, end.isFinite, start < end, start <= 0 else { continue }
            farthest = max(farthest, min(end, duration))
        }
        return farthest / duration
    }

    /// Keep the first eligible occurrence in recommendation order.
    static func recommendations<Row>(_ rows: [Row], excluding: Set<String>, limit: Int,
                                     bvid: (Row) -> String) -> [Row] {
        var seen = excluding
        var result: [Row] = []
        for row in rows {
            if result.count == limit { break }
            if seen.insert(bvid(row)).inserted { result.append(row) }
        }
        return result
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

    /// feat 96's remaining-view summary: how much queue is still ahead of
    /// the playing row — YTM's "45 min left" header beside the total.
    /// Rounds to whole minutes exactly like queueSummary, with one honest
    /// difference: a remainder under the half-minute line says so instead
    /// of rounding to zero. Non-finite or negative clocks clamp to 0,
    /// never a crash at Int(NaN).
    /// Pure so the core test layer can pin the rounding and the clamps.
    static func queueRemainder(count: Int, totalSeconds: Double) -> String {
        guard count > 0 else { return "" }
        let seconds = totalSeconds.isFinite ? max(0, totalSeconds) : 0
        let minutes = Int((seconds / 60).rounded())
        guard minutes > 0 else { return "接下来 \(count) 首 · 不足 1 分钟" }
        let hours = minutes / 60
        let rest = minutes % 60
        if hours == 0 { return "接下来 \(count) 首 · \(rest) 分钟" }
        if rest == 0 { return "接下来 \(count) 首 · \(hours) 小时" }
        return "接下来 \(count) 首 · \(hours) 小时 \(rest) 分钟"
    }

    /// The append actions' confirmation (YTM's add-to-queue snackbar): the
    /// one honest line counting the rows an append lined up, nil so an
    /// empty append stays silent instead of toasting about nothing.
    /// Pure so the core test layer can pin the count and the silence.
    static func appendedToast(count: Int) -> String? {
        guard count > 0 else { return nil }
        return "已把 \(count) 首加入队列"
    }

    /// feat 260's append-time duplicate feedback, first half: how many of
    /// the incoming rows repeat a key the queue already carries. 63's
    /// dedupe and enqueueNext both key the queue on mediaID, so the
    /// overlap counts on the same key. Rows repeated inside the incoming
    /// batch count individually — the toast counts rows, and each repeat
    /// is honestly already-in-queue. Pure so the core test layer pins the
    /// counts.
    static func appendOverlapCount<Key: Hashable>(existing: [Key], incoming: [Key]) -> Int {
        guard !incoming.isEmpty else { return 0 }
        let inQueue = Set(existing)
        return incoming.filter { inQueue.contains($0) }.count
    }

    /// feat 260's append confirmation: the two existing shapes (接下来播放
    /// for the play-next line, appendedToast for the plain append) gain a
    /// 「N 首已在队列」 tail when the overlap is non-empty — 全部已在队列
    /// when every incoming row repeats the queue, a per-row count
    /// otherwise. nil stays nil for an empty append; a defensive overlap
    /// above the row count keeps the plain line instead of lying. Pure so
    /// the core test layer pins the wording.
    static func appendToast(count: Int, overlap: Int, next: Bool) -> String? {
        guard count > 0 else { return nil }
        let base = next ? "接下来播放 \(count) 首" : appendedToast(count: count)!
        guard overlap > 0, overlap <= count else { return base }
        return overlap == count ? "\(base)(全部已在队列)" : "\(base)(\(overlap) 首已在队列)"
    }

    static func radioSourceCaption(seedTitle: String?) -> String? {
        let trimmed = (seedTitle ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return "接续播放中 · \(trimmed)"
    }

    /// feat 262: the queue-origin row's caption. A takeover without a
    /// known source (nil or blank) hides the row instead of inventing
    /// one; a named source reads 「来自 〈name〉」.
    static func queueOriginCaption(origin: String?) -> String? {
        let trimmed = (origin ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return "来自 \(trimmed)"
    }

    /// Sleep-timer fade span: the loudness starts ramping down this many
    /// seconds before the deadline.
    static let sleepFadeSpan: Double = 30

    /// Sleep-timer armed caption (feat 244): the text the player bar shows
    /// next to the moon while the timer runs. The minute-based timer rounds
    /// the remaining time up so the caption stays stable for a whole
    /// minute; a deadline that already passed but whose tick has not fired
    /// yet (suspended app catching up) says 即将停止; the 播完本曲 arm has
    /// its own wording; the feat 282 播完队列 arm likewise; nothing armed
    /// shows nothing. Pure so the core test layer pins the wording.
    static func sleepArmedCaption(deadline: Date?, stopAfterTrack: Bool, stopAfterQueue: Bool = false, now: Date) -> String? {
        if let deadline {
            let remaining = deadline.timeIntervalSince(now)
            if remaining > 0 { return "剩余 \(Int(ceil(remaining / 60))) 分钟" }
            return "即将停止"
        }
        if stopAfterTrack { return "播完本曲停止" }
        if stopAfterQueue { return "播完队列停止" }
        return nil
    }

    /// feat 282 播完队列 arm's firing rule: it only stops playback when
    /// the queue has truly run out. Loop modes never exhaust the queue —
    /// repeat-one circles the current track and repeat-all wraps around —
    /// so the flag simply stays armed while a loop mode runs. Pure so the
    /// core test layer pins the decision without a player stack.
    static func stopAfterQueueFires(repeatMode: RepeatMode, hasNext: Bool) -> Bool {
        repeatMode == .off && !hasNext
    }

    /// feat 283 缓存用量仪表: YTM Downloads 页的用量面 —「已用 X / 上限 Y」
    /// 文案加 0...1 进度比。字节标签由调用方经 StreamCache.formattedSize
    /// 单一真源预格式化，核心层只做拼装与比例，不持 formatter。
    enum CacheUsageMeter {
        /// 有上限时返回 used/quota（超限截满 1），空缓存 0；不限（quota<=0）
        /// 没有可视上限，返回 nil 让界面不画条。Pure so the core test layer
        /// pins the ratio and the boundary shapes.
        static func fillRatio(usedBytes: Int, quotaBytes: Int) -> Double? {
            guard quotaBytes > 0 else { return nil }
            guard usedBytes > 0 else { return 0 }
            return min(Double(usedBytes) / Double(quotaBytes), 1)
        }

        /// 文案形态：不限→「已用 X」；有上限→「已用 X / Y」。nil 上限与不
        /// 限同形，调用方省得再判一遍。Pure so the core test layer pins the
        /// wording.
        static func caption(usedLabel: String, quotaLabel: String?) -> String {
            if let quotaLabel { return "已用 \(usedLabel) / \(quotaLabel)" }
            return "已用 \(usedLabel)"
        }
    }

    /// feat 284 缓存清除二次确认: 「清除缓存」「清理孤儿缓存」都是一键
    /// 不可逆 (文件直删无撤销)，识曲历史清空却有 confirmationDialog——
    /// 破坏性倒挂。确认弹窗文案在此纯拼装: 全清带首数与用量，孤儿带首数。
    /// Pure so the core test layer pins the wording.
    enum CacheWipeKind {
        case all
        case orphans
    }

    enum CacheWipePrompt {
        /// 弹窗标题。全清固定问句；孤儿带首数让用户知道要删几首。
        static func confirmTitle(kind: CacheWipeKind, count: Int) -> String {
            switch kind {
            case .all: return "清除全部缓存？"
            case .orphans: return "清理 \(count) 首孤儿缓存？"
            }
        }

        /// 弹窗说明。全清列出首数与总用量（usedLabel 由调用方经
        /// StreamCache.formattedSize 预格式化，nil 兜底「未知大小」）；
        /// 孤儿解释判定来源。Pure so the core test layer pins the wording.
        static func confirmMessage(kind: CacheWipeKind, usedLabel: String?, count: Int) -> String {
            switch kind {
            case .all:
                return "将删除 \(count) 首已下载缓存（\(usedLabel ?? "未知大小")），不可恢复。"
            case .orphans:
                return "这些视频已不在曲库、歌单或历史中，删除后不可恢复。"
            }
        }

        /// 确认键文案与菜单项同词，让两处入口的词汇一致。
        static func actionLabel(kind: CacheWipeKind) -> String {
            switch kind {
            case .all: return "清除缓存"
            case .orphans: return "清理孤儿缓存"
            }
        }
    }

    enum CacheSelectionDeletePrompt {
        /// feat 295 缓存页多选的批量删除弹窗文案单源 (CacheWipePrompt
        /// 同族)。标题带首数让用户确认删多少; 说明只讲真实销毁面
        /// (所选曲目落盘缓存), 不夸大到配额或队列。Pure so the core
        /// test layer pins the wording.
        static func confirmTitle(count: Int) -> String {
            return "删除 \(count) 首所选缓存？"
        }

        static func confirmMessage(count: Int) -> String {
            return "将删除所选 \(count) 首已下载缓存，不可恢复。"
        }

        /// 确认键文案与行左滑菜单项同词 (删除缓存), 两处入口的词汇一致。
        static func actionLabel() -> String {
            return "删除缓存"
        }
    }

    enum CacheQuotaChangePrompt {
        /// feat 330 配额调整二次确认的弹窗文案单源 (CacheWipePrompt 同族,
        /// 284 范式破坏性倒挂再应用): 配额 picker 直选小档 = 同步驱逐超出
        /// 新上限的全部下载 (refresh(enforceQuota:) 旧序直删), 而更轻的
        /// 行左滑删除/批量删除/全清都挂闸可撤——破坏梯度倒挂。标题固定
        /// 问句 (284 全清同款单态); 说明带新档 label 与驱逐行数讲真实销
        /// 面不夸大到队列; 确认键回显选择措辞「调整到 <label>」(284
        /// 判例: 确认键与入口词汇一致)。Pure so the core test layer
        /// pins the wording.
        static func confirmTitle() -> String {
            return "调整缓存上限？"
        }

        static func confirmMessage(newLabel: String, count: Int) -> String {
            return "新配额 \(newLabel) 下将移出 \(count) 首已下载缓存，超出部分从最旧开始。"
        }

        static func actionLabel(newLabel: String) -> String {
            return "调整到 \(newLabel)"
        }
    }

    enum HistoryClearPrompt {
        /// feat 286 清除播放历史二次确认的弹窗文案单源 (CacheWipePrompt
        /// 同族)。标题固定问句; 说明带条数让用户知道要丢多少记录。
        static func confirmTitle() -> String {
            return "清除全部最近播放？"
        }

        static func confirmMessage(count: Int) -> String {
            return "将清除 \(count) 条最近播放记录（含分 P 定位），不可恢复。"
        }

        /// 确认键文案与菜单项同词，两处入口的词汇一致。
        static func actionLabel() -> String {
            return "清除最近播放"
        }
    }

    enum PlaylistDeletePrompt {
        /// feat 287 删除歌单二次确认的弹窗文案单源 (HistoryClearPrompt
        /// 同族)。标题带歌单名让用户确认删的是哪份；说明只讲真实销毁面
        /// (歌单本体+全部曲目+页序)，封面/排序键按名留存不连带，不夸大。
        static func confirmTitle(name: String) -> String {
            return "删除歌单「\(name)」？"
        }

        static func confirmMessage() -> String {
            return "将删除这份歌单及其全部曲目，不可恢复。"
        }

        /// 确认键文案与菜单项同词，单入口的词汇一致。
        static func actionLabel() -> String {
            return "删除歌单"
        }
    }

    enum GroupDeletePrompt {
        /// feat 288 删除分组二次确认的弹窗文案单源 (PlaylistDeletePrompt
        /// 同族)。标题带分组名让用户确认删的是哪个组；说明只讲真实销毁面
        /// (分组本体+成员绑定)，组内歌单本体存活只是移回未分组，不夸大。
        static func confirmTitle(name: String) -> String {
            return "删除分组「\(name)」？"
        }

        static func confirmMessage() -> String {
            return "将删除这个分组，组内歌单移回未分组，分组结构不可恢复。"
        }

        /// 确认键文案与菜单项同词，单入口的词汇一致。
        static func actionLabel() -> String {
            return "删除分组"
        }
    }

    enum SearchHistoryClearPrompt {
        /// feat 289 清除搜索记录二次确认的弹窗文案单源 (HistoryClearPrompt
        /// 同族)。标题固定问句；说明带条数让用户知道要丢多少记录——单条
        /// ✕ (swipe 删除) 只动一条，这里一键清空整段。
        static func confirmTitle() -> String {
            return "清除全部搜索记录？"
        }

        static func confirmMessage(count: Int) -> String {
            return "将清除 \(count) 条搜索记录，不可恢复。"
        }

        /// 确认键文案与菜单项同词，单入口的词汇一致。
        static func actionLabel() -> String {
            return "清除搜索记录"
        }
    }

    enum DownloadQueueClearPrompt {
        /// feat 290 清空下载队列二次确认的弹窗文案单源 (284 范式同族)。左滑
        /// 单条取消只动一条，这里一键清空整段排队；正在下载的曲目不受影响。
        static func confirmTitle() -> String {
            return "清空下载队列？"
        }

        static func confirmMessage(count: Int) -> String {
            return "将清空 \(count) 条排队曲目，正在下载的曲目不受影响。"
        }

        /// 确认键文案与菜单项同词，单入口的词汇一致。
        static func actionLabel() -> String {
            return "清空队列"
        }
    }

    /// feat 292 合并删除二次确认的 pending 闸载体。闸带源/目标两个字段，
    /// 用 struct 而非元组：可选元组不能裸比较（c31cb6b 判例），nil 之外
    /// 的判等无谓地难写；struct 的字段名还能进日志。
    struct MergeDeleteGate {
        let from: String
        let into: String
    }

    enum MergeDeletePrompt {
        /// feat 292 合并歌单「合并后删除本歌单」二次确认的弹窗文案单源
        /// (284 范式同族)。不勾删除的合并是纯建设性动作不挂闸；勾上后
        /// 确认即毁掉源歌单本体，破坏面才出现。标题回显源歌单名让用户
        /// 确认删的是哪份。
        static func confirmTitle(name: String) -> String {
            return "合并「\(name)」并删除该歌单？"
        }

        static func confirmMessage() -> String {
            return "将把它的全部曲目并入目标歌单，然后删除源歌单，不可恢复。"
        }

        /// 确认键与开关「合并后删除本歌单」同词族，单入口的词汇一致。
        static func actionLabel() -> String {
            return "合并并删除"
        }
    }

    /// feat 301 收藏夹退订二次确认的闸载体 (MergeDeleteGate 同族 struct
    /// 避可选元组裸比较——fid+歌单名两字段打包)。闸携带名字，弹窗标题能
    /// 回显退的是哪份同步。
    struct FavUnsubscribeGate {
        let fid: String
        let playlistName: String
    }

    enum HistoryBatchDeletePrompt {
        /// feat 300 历史批量删除二次确认的弹窗文案单源 (HistoryClearPrompt
        /// 同族)。说明带条数让用户知道要丢多少行。
        static func confirmTitle(count: Int) -> String {
            return "删除 \(count) 条最近播放记录？"
        }

        static func confirmMessage() -> String {
            return "将删除选中的全部记录（含分 P 定位），不可恢复。"
        }

        /// 确认键与多选条删除按钮同词，两处入口的词汇一致。
        static func actionLabel() -> String {
            return "删除"
        }
    }

    enum LikedBatchUnlikePrompt {
        /// feat 318 喜欢页批量移出二次确认的弹窗文案单源 (HistoryBatchDeletePrompt
        /// 同族)。标题回显条数让用户知道要丢多少首，说明讲真实销毁面 (本地
        /// 喜欢镜像与 B 站点赞一起取消，恢复要逐首重新点赞)，不夸大。
        static func confirmTitle(count: Int) -> String {
            return "移出 \(count) 首喜欢的歌曲？"
        }

        static func confirmMessage() -> String {
            return "将移出选中的全部歌曲并取消对应 B 站点赞，恢复需逐首重新点赞，不可恢复。"
        }

        /// 确认键与多选条移出按钮同词，两处入口的词汇一致。
        static func actionLabel() -> String {
            return "移出"
        }
    }

    enum FavUnsubscribePrompt {
        /// feat 301 收藏夹退订二次确认的弹窗文案单源。标题回显歌单名，
        /// 说明讲真实销毁面 (绑定映射+盖戳，重订阅要重新配对)，不夸大。
        static func confirmTitle(name: String) -> String {
            return "取消订阅「\(name)」的收藏夹同步？"
        }

        static func confirmMessage() -> String {
            return "将解除绑定并清除同步状态，再次订阅需重新配对，不可恢复。"
        }

        /// 确认键与行侧滑/菜单取消订阅行同词，两处入口的词汇一致。
        static func actionLabel() -> String {
            return "取消订阅"
        }
    }

    enum ShazamHistoryClearPrompt {
        /// feat 302 识曲历史清空二次确认的弹窗文案单源 (HistoryClearPrompt
        /// 同族)。说明带条数让用户知道要丢多少条。
        static func confirmTitle() -> String {
            return "清空识曲历史？"
        }

        static func confirmMessage(count: Int) -> String {
            return "将清空 \(count) 条识曲记录，不可恢复。"
        }

        /// 确认键与「清空」按钮同词，单入口的词汇一致。
        static func actionLabel() -> String {
            return "清空"
        }
    }

    /// feat 334 重置收听统计二次确认的弹窗文案单源 (ShazamHistoryClearPrompt
    /// 同族)。说明区分清零对象——只清累计次数, 播放时间戳记录不动 (统计页
    /// 时段/趋势卡走时间戳, 是播放记录非统计计数)。
    enum StatsResetPrompt {
        static func confirmTitle() -> String {
            return "重置收听统计？"
        }

        static func confirmMessage(count: Int) -> String {
            return "将清零 \(count) 首歌曲的累计播放次数，不可恢复（时段与趋势记录保留）。"
        }

        /// 确认键与菜单按钮同词，单入口的词汇一致 (284 范式)。
        static func actionLabel() -> String {
            return "重置收听统计"
        }
    }

    /// Sleep-timer fade curve: full loudness until `fadeSpan` seconds remain
    /// on the deadline, then a linear ramp to silence as it passes. The app
    /// applies this straight to the AVPlayers so the persisted volume never
    /// records the ramp-down. Pure so the core test layer can pin the curve.
    static func fadeVolume(secondsRemaining: Double, fadeSpan: Double) -> Double {
        guard fadeSpan > 0 else { return 1 }
        return min(max(secondsRemaining, 0), fadeSpan) / fadeSpan
    }

    /// 曲间过渡 (YTM's crossfade) span choices: off, 3 s, 6 s — the same
    /// ladder the YTM settings sheet offers. Pure so the core test layer
    /// pins the set.
    static let crossfadeSpans: [Double] = [0, 3, 6]

    /// The 曲间过渡 chip's spelling ("关" when off, whole seconds otherwise).
    /// %g keeps fractional spans exact if the ladder ever grows. Pure so the
    /// core test layer pins the label.
    static func crossfadeLabel(_ span: Double) -> String {
        span <= 0 ? "关" : "\(String(format: "%g", span)) 秒"
    }

    /// Whether the fade-out ramp may arm: only with a span on and a
    /// remaining timeline that has dipped inside it while play is still
    /// running — a finished (or not-yet-started) track never arms. Pure so
    /// the core test layer pins the arming boundary.
    static func shouldStartCrossfade(secondsRemaining: Double, span: Double) -> Bool {
        guard span > 0 else { return false }
        return secondsRemaining > 0 && secondsRemaining <= span
    }

    /// Crossfade fade-in curve: silence at the head of the next track, a
    /// linear ramp up over the span, and full loudness from then on — a
    /// resume position already past the span lands at 1 immediately. Pure
    /// so the core test layer pins the curve.
    static func crossfadeInVolume(secondsElapsed: Double, span: Double) -> Double {
        guard span > 0 else { return 1 }
        return min(max(secondsElapsed, 0), span) / span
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
    /// semantics. Callers trim the query once before filtering the list.
    static func searchPasses(scope: SearchScope, title: String, artist: String, query: String) -> Bool {
        guard !query.isEmpty else { return true }
        switch scope {
        case .all:
            return title.localizedStandardContains(query) || artist.localizedStandardContains(query)
        case .title:
            return title.localizedStandardContains(query)
        case .artist:
            return artist.localizedStandardContains(query)
        }
    }

    /// 279 选歌单面板统一搜索: the picker sheets (加入歌单/移动/复制) filter
    /// their candidate rows with one predicate. A blank or whitespace query
    /// passes every playlist; otherwise the query must appear inside the
    /// playlist name, case- and diacritic-insensitively. Pure so the core
    /// test layer pins the semantics. Callers trim the query once before
    /// filtering the list.
    static func playlistPickerPasses(name: String, query: String) -> Bool {
        guard !query.isEmpty else { return true }
        return name.localizedStandardContains(query)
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

    /// feat 268 队列页搜索加歌 (YTM queue search's add-from-library tail):
    /// library rows passing the same queue-search predicate the match list
    /// uses, minus every row already in the queue (matched by mediaID — the
    /// add surface never offers duplicates). Returns library indices; an
    /// empty/whitespace query returns nothing so browsing never spills the
    /// whole catalog into the sheet. The title closure is the caller's
    /// display-title override seam, mirroring queueSortOrder. Pure so the core test layer pins
    /// the exclusion and the query gate.
    static func queueLibraryAddCandidates(
        library: [DemoTrack],
        queue: [DemoTrack],
        query: String,
        scope: SearchScope = .all,
        versionFilter: VersionFilter = .all,
        title: (DemoTrack) -> String = { $0.title }
    ) -> [Int] {
        guard !query.isEmpty else { return [] }
        let queued = Set(queue.map(\.mediaID))
        return library.indices.filter { index in
            let item = library[index]
            guard !queued.contains(item.mediaID) else { return false }
            return searchPasses(scope: scope, title: title(item), artist: item.artist, query: query)
                && versionPasses(version: item.version, filter: versionFilter)
        }
    }

    /// feat 269 队列页搜索加歌的站外搜索面 (YTM queue search's add-from-search
    /// face): the Bilibili hits fetched for the queue-sheet query, admitted to
    /// the "从搜索添加" tail section. Two gates, both keyed on bvid rather than
    /// mediaID: a hit has no cid until it is resolved at add time, so
    /// mediaID(bvid, cid) can never match a queue row — and re-adding the same
    /// bvid adds nothing no matter which part the queue row carries. Rows
    /// already in the queue fold out (the add surface never offers duplicates),
    /// duplicate bvids inside one batch collapse (the endpoint can repeat a hit
    /// across pages), and empty-bvid decode fallbacks never surface as broken
    /// rows. The query gate lives on the fetch side (an empty term fires no
    /// request); admission only rules on the relation between hits and the
    /// queue. Capped so a long tail can't flood the sheet. Pure so the core
    /// test layer pins the fold-outs, the collapse and the cap.
    static func queueCatalogAddAdmissions(hits: [BiliSearchItem], queue: [DemoTrack], limit: Int = 20) -> [BiliSearchItem] {
        let held = Set(queue.map(\.bvid))
        var seen = Set<String>()
        var out: [BiliSearchItem] = []
        out.reserveCapacity(min(hits.count, limit))
        for hit in hits where !hit.bvid.isEmpty && !held.contains(hit.bvid) {
            if seen.insert(hit.bvid).inserted {
                guard out.count < limit else { break }
                out.append(hit)
            }
        }
        return out
    }

    /// feat 312 清空下载队列撤销的合并计划: 5 秒窗口内重新排进的条目
    /// (用户手动加歌或 291 重试回队) 站前排, 快照条目只补当前缺席的。
    /// mediaID 判同 (队列唯一 id), 仍守 20 上限 (智能队列容量)。Pure so
    /// the core test layer pins the fold-outs, the dedupe and the cap.
    static func downloadQueueRestorePlan(
        snapshot: [DemoTrack], current: [DemoTrack], limit: Int = 20
    ) -> [DemoTrack] {
        var seen = Set(current.map(\.mediaID))
        var merged = current
        for row in snapshot where !seen.contains(row.mediaID) {
            seen.insert(row.mediaID)
            merged.append(row)
        }
        return merged.count > limit ? Array(merged.prefix(limit)) : merged
    }

    /// feat 327 批量移出撤销的标题恢复映射: 队列摘除行优先 (多选页行带
    /// 标题), 曲库次之, 两头缺席回 nil——store 的标题快照已被 remove 剥离,
    /// 五秒窗内尽力而为。与 294 批量点赞的行优先解析同形反向。Pure so
    /// the core test layer pins the fallback order.
    static func likedBatchUnlikeRestoreTitles(
        plan: [String], queueRows: [DemoTrack], libraryTitles: [String: String]
    ) -> [(bvid: String, title: String?)] {
        plan.map { bvid in
            (bvid, queueRows.first { $0.bvid == bvid }?.title ?? libraryTitles[bvid])
        }
    }

    /// 每日混合 (YTM's Daily Mix): a personal mix over the catalog built
    /// from local signals only — play counts (capped so one replayed
    /// track can't dominate), likes and listening recency — ranked by
    /// score, then rotated by the calendar-day seed so the order shifts
    /// daily without losing the ranking. Tracks never played, liked or
    /// recently heard score zero and stay out. Pure so the core test layer
    /// pins the scoring, the cap, the exclusions and the per-day rotation.
    static func dailyMix(counts: [String: Int], liked: Set<String>, recent: [String], catalogBvids: [String], daySeed: Int, limit: Int) -> [String] {
        var recency: [String: Int] = [:]
        for (index, bvid) in recent.enumerated() where recency[bvid] == nil { recency[bvid] = index }
        // The scoring pipeline stands alone: chaining more filters onto it
        // pushed the whole expression over the type-check cliff
        // (run 47114325153).
        let scored = catalogBvids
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

    /// 超级混音 (YTM's Supermix): a per-tap dice roll over the personal
    /// pool — liked tracks, played counts, listening recency and the
    /// radio's related material. Unlike dailyMix's ranked-then-daily-
    /// rotated list, the order here is a seeded shuffle: the same seed
    /// replays the same order (testable), a fresh seed is a fresh roll
    /// (YTM's every-tap-is-different). Related-only tracks with no local
    /// signal still enter the pool — the discovery half of the blend that
    /// dailyMix scores out. Pure so the core test layer pins the pool,
    /// the exclusions, the determinism and the cap.
    static func supermix(counts: [String: Int], liked: Set<String>, recent: [String], related: [String], catalogBvids: [String], shuffleSeed: UInt64, limit: Int) -> [String] {
        guard limit > 0 else { return [] }
        let recentIDs = Set(recent)
        let relatedIDs = Set(related)
        var pool = catalogBvids.filter { id in
            liked.contains(id) || (counts[id] ?? 0) > 0
                || recentIDs.contains(id) || relatedIDs.contains(id)
        }
        shuffle(&pool, seed: shuffleSeed)
        return Array(pool.prefix(limit))
    }

    static func libraryShuffleOrder(indices: [Int], seed: UInt64) -> [Int] {
        var order = indices
        shuffle(&order, seed: seed)
        return order
    }

    private static func shuffle<Element>(_ pool: inout [Element], seed: UInt64) {
        var state = seed &* 0x9E3779B97F4A7C15
        for index in stride(from: pool.count - 1, to: 0, by: -1) {
            state = (state ^ (state >> 30)) &* 0xBF58476D1CE4E5B9
            state = (state ^ (state >> 27)) &* 0x94D049BB133111EB
            state ^= state >> 31
            pool.swapAt(index, Int(state % UInt64(index + 1)))
        }
    }

    /// YouTube Music's playlist "Sort by": display-only reordering of the
    /// playlist's catalog indices. Custom keeps the stored order untouched;
    /// title and artist sort case-insensitively ascending, duration sorts
    /// shortest-first, and ties keep the stored order (Swift's sort is
    /// stable). Recent and plays ride the same bvid stats the library sheet
    /// uses (history order / play-count descending, title ties) and degrade
    /// to title-ascending when the stats are absent. Pure so the core test
    /// layer pins each key's ordering.
    static func playlistSorted(_ rows: [(index: Int, title: String, artist: String, duration: Double)], key: PlaylistSortKey, bvids: [String] = [], counts: [String: Int] = [:], recentBvids: [String] = []) -> [Int] {
        switch key {
        case .custom:
            return rows.map(\.index)
        case .title:
            return rows.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }.map(\.index)
        case .artist:
            return rows.sorted { $0.artist.localizedCaseInsensitiveCompare($1.artist) == .orderedAscending }.map(\.index)
        case .duration:
            return rows.sorted { $0.duration < $1.duration }.map(\.index)
        case .recent:
            // The history order is the newest-first walk the model already
            // serves, so a lower rank means "played more recently". Rows the
            // history never touched trail the ones it did and then fall back
            // to title-ascending. The bvid for a row is looked up by its
            // catalog index in the parallel bvids array.
            var rank: [String: Int] = [:]
            for (position, bvid) in recentBvids.enumerated() { rank[bvid] = position }
            let recentRank: (Int) -> (Int, Bool) = { index in
                guard bvids.indices.contains(index), let hit = rank[bvids[index]] else { return (Int.max, false) }
                return (hit, true)
            }
            return rows.sorted {
                let left = recentRank($0.index)
                let right = recentRank($1.index)
                if left.1 != right.1 { return left.1 }
                if left.0 != right.0 { return left.0 < right.0 }
                return $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
            }.map(\.index)
        case .plays:
            let playCount: (Int) -> Int = { index in
                bvids.indices.contains(index) ? counts[bvids[index]] ?? 0 : 0
            }
            return rows.sorted {
                let left = playCount($0.index)
                let right = playCount($1.index)
                if left != right { return left > right }
                return $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
            }.map(\.index)
        }
    }

    /// Playlist multi-select (YTM's 长按进入多选): the checked rows resolve
    /// to queue indices for the batch actions (播放选中/移除/加队列). The
    /// checkmarks live in a Set — tap order is meaningless — so the action
    /// order is the playlist's stored sequence, never the sorted or filtered
    /// display the checks were made in. The projection runs against the
    /// stored rows, so a filter-hidden row can't slip in even if a stale
    /// selection index survives a query change, and an index that left the
    /// playlist between check and action drops silently instead of crashing.
    /// Pure so the core test layer pins the ordering and the drop rules.
    static func batchQueueIndices(rows: [(index: Int, title: String, artist: String, duration: Double)], selected: Set<Int>) -> [Int] {
        guard !selected.isEmpty else { return [] }
        return rows.compactMap { selected.contains($0.index) ? $0.index : nil }
    }

    /// Queue multi-select's 收藏 pill (YTM's Add to liked songs in the
    /// queue multiselect): only-add semantics, never flip. The plan names
    /// the checked rows' tracks that are not liked yet, in queue order and
    /// deduped (a repeated bvid in the queue likes once); already-liked
    /// rows drop out so a batch over liked rows is an empty plan, not a
    /// mass unlike. Out-of-range indices (a stale selection after a
    /// removal) drop silently like batchQueueIndices's. Pure so the core
    /// test layer pins the only-add rule, the dedupe and the drop.
    static func batchLikePlan(bvids: [String], selected: Set<Int>, liked: Set<String>) -> [String] {
        guard !selected.isEmpty else { return [] }
        var seen = Set<String>()
        var plan: [String] = []
        for index in selected.sorted() where index >= 0 && index < bvids.count {
            let bvid = bvids[index]
            guard !liked.contains(bvid), seen.insert(bvid).inserted else { continue }
            plan.append(bvid)
        }
        return plan
    }

    /// feat 294 喜欢页多选的批量移出计划 (batchUnlikePlan): batchLikePlan
    /// 的 only-remove 对偶——计划只收已赞的选中键, 未赞键与重复键静默
    /// 掉 (批量移出对未赞行是 no-op, 不是反向翻转), 顺序沿传入序保序
    /// (行投影已按列表序排过)。纯函数, core 车道钉 only-remove 规则。
    static func batchUnlikePlan(bvids: [String], liked: Set<String>) -> [String] {
        var seen = Set<String>()
        var plan: [String] = []
        for bvid in bvids where liked.contains(bvid) && seen.insert(bvid).inserted {
            plan.append(bvid)
        }
        return plan
    }

    /// feat 296 缓存页清单投影: 缓存行的展示面 (id/标题/字节) 折成轻量
    /// 行, 查询词只收标题命中 (大小写不敏感、首尾空白剥净后空串不过滤),
    /// 排序档 size = 现行默认序 (groupedSummaries 已按字节降序), title =
    /// 标题升序 (平局沿输入序稳定), recent = 缓存时间新者前排 (feat 298,
    /// 296 档平局沿输入序同判)。title 档用 LibrarySort 同族的
    /// localizedCaseInsensitiveCompare (50509457413 判例: 显式 zh_CN
    /// locale 的 compare 把汉字排在拉丁前——ICU zh 脚本重排, 两面钉测
    /// 期望全炸), 回归家族已绿成语。纯函数, core 车道钉规则。
    struct CacheListRow: Equatable {
        let id: StreamCache.TrackID
        let title: String
        let bytes: Int
        /// feat 298 recent 档的排序键 = 组内最新缓存文件时间 (TrackSummary
        /// modified 同源); 带缺省值让旧构造点 (296/297 钉测) 零改动编译。
        var modified: Date = .distantPast
    }

    enum CacheListSort: String, CaseIterable, Equatable {
        case size, title, recent

        var label: String {
            switch self {
            case .size: return "按大小"
            case .title: return "按标题"
            case .recent: return "按时间"
            }
        }
    }

    static func cacheListPlan(_ rows: [CacheListRow], query: String, sort: CacheListSort) -> [CacheListRow] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var out = rows
        if !needle.isEmpty {
            out = out.filter { $0.title.lowercased().contains(needle) }
        }
        guard sort != .size else { return out }
        var indexed = Array(out.enumerated())
        switch sort {
        case .title:
            indexed.sort { left, right in
                let cmp = left.element.title.localizedCaseInsensitiveCompare(right.element.title)
                if cmp != .orderedSame { return cmp == .orderedAscending }
                return left.offset < right.offset
            }
        case .recent:
            indexed.sort { left, right in
                if left.element.modified != right.element.modified { return left.element.modified > right.element.modified }
                return left.offset < right.offset
            }
        case .size:
            break
        }
        return indexed.map { $0.element }
    }

    /// feat 295 缓存页多选的批量删除计划 (batchUnlikePlan 同族): 只收
    /// 真正还在盘上的选中键, 不在盘的静默掉 (选择后又被并发清理/自动
    /// 配额淘汰的行是 no-op, 不计入确认弹窗口径), 顺序沿传入序保序
    /// (行投影已按列表序排过)。纯函数, core 车道钉 only-cached 规则。
    static func batchCacheRemovePlan(_ ids: [StreamCache.TrackID], cached: Set<StreamCache.TrackID>) -> [StreamCache.TrackID] {
        var seen = Set<StreamCache.TrackID>()
        var plan: [StreamCache.TrackID] = []
        for id in ids where cached.contains(id) && seen.insert(id).inserted {
            plan.append(id)
        }
        return plan
    }

    /// feat 297 缓存页播放全部的成队计划 (batchCacheRemovePlan 同族
    /// only-cached 纪律): 只收曲库可解析的缓存行——孤儿/已在库中删除
    /// 的行没有可用的曲目身份, 静默跳过 (绝不入队假身份), 顺序沿传入
    /// 序保序 (播放全部吃当前搜索+排序投影, 投影已定序)。空集空出。
    /// 纯函数, core 车道钉 only-playable 规则。
    static func cachePlaybackPlan(_ rows: [CacheListRow], playable: Set<StreamCache.TrackID>) -> [StreamCache.TrackID] {
        rows.filter { playable.contains($0.id) }.map { $0.id }
    }

    /// 86's brightness drag (Bilibili's 视频封面左半纵向滑动): a drag
    /// qualifies only from the stage's left half with vertical dominance,
    /// so 73's horizontal skip (which guards dx > dy at its own end) and
    /// the hold-to-speed never race it for the same stroke. Double-only
    /// parameters: this file stays Foundation-only for the core swiftc
    /// lane, and the view converts CGFloat at the call site.
    static func brightnessDragQualifies(startX: Double, width: Double, translationX: Double, translationY: Double) -> Bool {
        guard width > 0, startX < width / 2, abs(translationY) > abs(translationX) else { return false }
        return true
    }

    /// The level a brightness drag lands on: a full-height swipe spans 80%
    /// of the range (one flick shouldn't jump dark-to-max), upward
    /// brightens, and the result clamps to [0, 1]. A degenerate container
    /// height returns the anchor untouched — identity, not a guess.
    static func brightnessDragTarget(anchor: Double, translationY: Double, containerHeight: Double) -> Double {
        guard containerHeight > 0 else { return anchor }
        let delta = (-translationY / containerHeight) * 0.8
        return min(max(anchor + delta, 0), 1)
    }

    /// 87's volume drag (Bilibili's 视频封面右半纵向滑动): the mirror of
    /// 86's brightness gate on the right half — a drag qualifies only from
    /// the stage's right half with vertical dominance. The exact midline
    /// answers the right half, so the two gates partition the stage with no
    /// dead zone and no overlap, and the double-tap seek keeps its two
    /// still taps because a drag needs 24pt of movement first. Double-only
    /// parameters: this file stays Foundation-only for the core swiftc
    /// lane, and the view converts CGFloat at the call site.
    static func volumeDragQualifies(startX: Double, width: Double, translationX: Double, translationY: Double) -> Bool {
        guard width > 0, startX >= width / 2, abs(translationY) > abs(translationX) else { return false }
        return true
    }

    /// The level a volume drag lands on: the mirror of 86's brightness
    /// curve — a full-height swipe spans 80% of the range (one flick
    /// shouldn't jump silent-to-max), upward raises the volume, and the
    /// result clamps to [0, 1]. A degenerate container height returns the
    /// anchor untouched — identity, not a guess.
    static func volumeDragTarget(anchor: Double, translationY: Double, containerHeight: Double) -> Double {
        guard containerHeight > 0 else { return anchor }
        let delta = (-translationY / containerHeight) * 0.8
        return min(max(anchor + delta, 0), 1)
    }

    /// 88's pinch-to-zoom (Bilibili's 双指缩放画面): the scale a
    /// magnification lands on — the gesture-start anchor times the
    /// cumulative magnification, clamped to [1, 3] so the frame never
    /// shrinks below its natural size or blows past three times. The zoom
    /// never gates against the other artwork gestures: a pinch is its own
    /// stroke, and the drags and taps simply ignore magnify events.
    /// Double-only parameters: this file stays Foundation-only for the
    /// core swiftc lane, and the view converts CGFloat at the call site.
    static func videoZoomClamped(anchor: Double, magnification: Double) -> Double {
        min(max(anchor * magnification, 1), 3)
    }

    /// B站同族手势收尾: 全屏横向拖动调节进度。拖动中画面中央弹时间气泡
    /// (当前 → 目标), 松手才落地一次 seek — 拖动中不跳变是站面手感。
    /// - dragSeconds: 接触点→秒的映射, 锚在按下的 x, 整屏宽拖满 =
    ///   整条视频时长 (与起始进度无关, B站手感); 零宽/零时长退化 0。
    /// - scrubTarget: elapsed+offset 夹回 [0, duration] 的落点, 片头片尾
    ///   越界静默钳边界 (同 sanitized 家族); 非有限时长退化 0。
    /// - scrubBubble: 气泡文本, 负偏移正向共用 "0:12 → 0:25" 一套, 走
    ///   共享 clockText (过小时滚 h:mm:ss)。
    static func dragSeconds(anchorX: Double, currentX: Double, width: Double, duration: Double) -> Double {
        guard width > 0, duration > 0 else { return 0 }
        return (currentX - anchorX) / width * duration
    }

    static func scrubTarget(elapsed: Double, offset: Double, duration: Double) -> Double {
        let duration = duration.isFinite ? max(duration, 0) : 0
        let elapsed = elapsed.isFinite ? max(elapsed, 0) : 0
        return min(max(elapsed + offset, 0), duration)
    }

    static func scrubBubble(elapsed: Double, offset: Double, duration: Double) -> String {
        clockText(elapsed) + " → " + clockText(scrubTarget(elapsed: elapsed, offset: offset, duration: duration))
    }

    /// The Songs library sheet's sort orders (YTM's Library → Songs):
    /// title, most-recent play, or play count.
    enum LibrarySort: String, CaseIterable {
        case title, recent, plays

        /// 排序 pills 的循环源(nil=「默认」置首)。显式类型锚点收编
        /// [nil]+allCases 内联并集——49828107483 两处 body 推断超预算的
        /// 负荷源, 使用点只留单符号引用。
        static let pillCandidates: [LibrarySort?] = [nil] + LibrarySort.allCases

        var label: String {
            switch self {
            case .title: return "按标题"
            case .recent: return "按最近播放"
            case .plays: return "按播放次数"
            }
        }
    }

    /// The Songs library sheet (YTM's Library → Songs): queue indices that
    /// survive the same query filter as the playlist page plus the
    /// liked-only toggle, then ordered by the pick. Title sorts like the
    /// playlist page; recent puts the most-recent play first and trails
    /// never-played rows in title order; plays ranks count-descending with
    /// title ties. Pure so the core test layer pins every order and both
    /// filters.
    static func libraryRows(rows: [(index: Int, title: String, artist: String, duration: Double)],
                            bvids: [String],
                            counts: [String: Int],
                            recentBvids: [String],
                            likedBvids: Set<String>,
                            query: String,
                            likedOnly: Bool,
                            sort: LibrarySort,
                            includeRow: (Int) -> Bool = { _ in true }) -> [Int] {
        let candidates = playlistFiltered(rows, query: query).compactMap { row -> Int? in
            if likedOnly && !likedBvids.contains(bvids[row.index]) { return nil }
            guard includeRow(row.index) else { return nil }
            return row.index
        }
        switch sort {
        case .title:
            return candidates.sorted { rows[$0].title.localizedCaseInsensitiveCompare(rows[$1].title) == .orderedAscending }
        case .recent:
            let rank = Dictionary(uniqueKeysWithValues: recentBvids.enumerated().map { ($1, $0) })
            return candidates.sorted { left, right in
                let l = rank[bvids[left]], r = rank[bvids[right]]
                if let a = l, let b = r, a != b { return a < b }
                if l != nil && r == nil { return true }
                if l == nil && r != nil { return false }
                return rows[left].title.localizedCaseInsensitiveCompare(rows[right].title) == .orderedAscending
            }
        case .plays:
            return candidates.sorted { left, right in
                let l = counts[bvids[left]] ?? 0, r = counts[bvids[right]] ?? 0
                if l != r { return l > r }
                return rows[left].title.localizedCaseInsensitiveCompare(rows[right].title) == .orderedAscending
            }
        }
    }

    static func libraryVisibleIndices(rows: [(index: Int, title: String, artist: String, duration: Double)],
                                      bvids: [String],
                                      counts: [String: Int],
                                      recentBvids: [String],
                                      likedBvids: Set<String>,
                                      query: String,
                                      likedOnly: Bool,
                                      sort: LibrarySort,
                                      downloadedOnly: Bool = false,
                                      isDownloaded: (Int) -> Bool = { _ in false }) -> [Int] {
        libraryRows(rows: rows, bvids: bvids, counts: counts, recentBvids: recentBvids,
                    likedBvids: likedBvids, query: query, likedOnly: likedOnly, sort: sort,
                    includeRow: { !downloadedOnly || isDownloaded($0) })
    }

    /// 曲目排序视图 (feat 247 造于艺人页, 现役宿主=合集详情页歌曲排序):
    /// libraryRows 的同族排序视图, 但 sort 可选——nil = 目录原序不重排。
    /// 行的 index 是传入序列的自序 (0..n), 调用方把结果映射回自己的
    /// 原始下标。纯函数, core 钉测三序全不同。
    static func artistSongRows(rows: [(index: Int, title: String, artist: String, duration: Double)],
                               bvids: [String],
                               counts: [String: Int],
                               recentBvids: [String],
                               sort: LibrarySort?) -> [Int] {
        guard let sort else { return rows.map { $0.index } }
        return libraryRows(rows: rows, bvids: bvids, counts: counts, recentBvids: recentBvids,
                           likedBvids: [], query: "", likedOnly: false, sort: sort)
    }

    // MARK: - feat 211 曲库字母索引条

    /// The index-bar letter a library title belongs to: the first
    /// non-whitespace character, uppercased when it is an ASCII letter;
    /// everything else (CJK, digits, symbols) folds to "#". The isASCII
    /// guard is load-bearing — some non-ASCII letters uppercase into ASCII
    /// ("ß" → "SS") and must stay in "#". Pure so the core test layer pins
    /// the classification.
    static func libraryLetterBucket(for title: String) -> String {
        guard let first = title.first(where: { !$0.isWhitespace }),
              first.isASCII,
              let upper = first.uppercased().first,
              ("A"..."Z").contains(upper) else { return "#" }
        return String(upper)
    }

    /// The letters the index bar shows for these titles: deduplicated,
    /// first-appearance order. The library sorts by code points in .title
    /// sort, so first-appearance order is also alphabetical there (CJK
    /// titles sort after ASCII, putting "#" last naturally). Pure so the
    /// core test layer pins the ordering.
    static func libraryIndexLetters(for titles: [String]) -> [String] {
        var seen = Set<String>()
        var letters: [String] = []
        for title in titles {
            let bucket = libraryLetterBucket(for: title)
            if seen.insert(bucket).inserted { letters.append(bucket) }
        }
        return letters
    }

    /// The visible-row index a jump to `letter` lands on: the first row
    /// whose bucket matches, nil when the letter has no rows (the bar only
    /// renders letters that exist, but a stale tap can still ask). Pure so
    /// the core test layer pins the first-row semantics.
    static func libraryIndexAnchor(for letter: String, titles: [String]) -> Int? {
        titles.firstIndex { libraryLetterBucket(for: $0) == letter }
    }

    /// The letter under a drag point on the bar: the y position maps
    /// proportionally onto the letter list and clamps to the ends, nil for
    /// an empty or zero-height bar. Segment boundaries (y exactly at
    /// height * k/count) select the *following* letter — the top edge of a
    /// segment belongs to it. Pure so the core test layer pins the mapping.
    static func libraryIndexLetter(atY y: Double, height: Double, letters: [String]) -> String? {
        guard !letters.isEmpty, height > 0 else { return nil }
        let clamped = min(max(y, 0), height)
        let index = Int((clamped / height) * Double(letters.count))
        return letters[min(max(index, 0), letters.count - 1)]
    }

    /// feat 218 收藏夹订阅同步管理页: fav-folder subscriptions were only
    /// reachable as per-playlist menu rows (取消订阅/手动同步) — the binding
    /// itself (which fid, how stale) had no listing, so the page exists to
    /// list and unbind. The binding store is the source of truth; the
    /// playlist-name set only supplies an existence flag — a binding whose
    /// list vanished still lists (unbinding is the page's own action, not
    /// a data loss). Code-point sort by playlist name keeps the
    /// deterministic order the smoke assertions rely on (ties fall back to
    /// the fid). The sync stamp renders relative to an injected now so the
    /// core pins stay clock-free. Plain-value inputs (the tuples mirror
    /// the store's Binding) keep this file standalone in the core test
    /// lane. Pure so the core test layer pins the listing.
    struct FavSyncRow: Equatable {
        let fid: String
        let playlistName: String
        let syncedText: String
        let listExists: Bool
    }

    static func favSyncRows(bindings: [(fid: String, playlistName: String, syncedAt: Date)], playlistNames: [String], now: Date) -> [FavSyncRow] {
        let names = Set(playlistNames)
        return bindings.sorted { ($0.playlistName, $0.fid) < ($1.playlistName, $1.fid) }.map { binding in
            FavSyncRow(fid: binding.fid,
                       playlistName: binding.playlistName,
                       syncedText: favSyncRelativeText(now: now, syncedAt: binding.syncedAt),
                       listExists: names.contains(binding.playlistName))
        }
    }

    /// Relative sync-stamp text in fixed coarse buckets (a listing only
    /// needs "how stale", not a timestamp): a never-synced binding reads
    /// 从未同步, then 刚刚 / N 分钟前 / N 小时前 / N 天前, and anything
    /// past a month degrades to 很久未同步 — each boundary sits on the
    /// exclusive side, so exactly 60s reads "1 分钟前", not "刚刚". Pure so
    /// the core test layer pins the buckets with an injected clock.
    static func favSyncRelativeText(now: Date, syncedAt: Date) -> String {
        guard syncedAt != .distantPast else { return "从未同步" }
        let delta = max(0, now.timeIntervalSince(syncedAt))
        if delta < 60 { return "刚刚" }
        if delta < 3600 { return "\(Int(delta / 60)) 分钟前" }
        if delta < 86400 { return "\(Int(delta / 3600)) 小时前" }
        if delta < 86400 * 30 { return "\(Int(delta / 86400)) 天前" }
        return "很久未同步"
    }

    /// The management entry's label: the bare title when empty, the count
    /// badge once anything is bound. Pure so the entry
    /// and the page header agree.
    static func favSyncsTitle(count: Int) -> String {
        count == 0 ? "收藏夹订阅" : "收藏夹订阅 · \(count)"
    }

    /// Playlist-page search (YTM's 在此播放列表中搜索): the displayed rows
    /// whose title or artist contains the query, case-insensitively, keeping
    /// the sort's order. Whitespace around the query is trimmed and an empty
    /// query passes every row through. Pure so the core test layer pins the
    /// matching.
    static func playlistFiltered(_ rows: [(index: Int, title: String, artist: String, duration: Double)], query: String) -> [(index: Int, title: String, artist: String, duration: Double)] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return rows }
        return rows.filter { searchPasses(scope: .all, title: $0.title, artist: $0.artist, query: trimmed) }
    }

    /// Playlist m3u export (the interop sibling of the JSON backup): a
    /// standard EXTM3U document — a #EXTM3U header, a #PLAYLIST name
    /// line, then per row an #EXTINF seconds line (the "artist - title"
    /// convention) followed by the share URL, so any m3u reader (VLC,
    /// foobar2000) can rebuild the list outside the app. A non-positive
    /// duration exports as -1, the standard's unknown marker; a newline
    /// inside a title or artist would break the row's two-line shape, so
    /// both flatten to spaces. Pure so the core test layer pins the
    /// layout, the unknown-duration rule and the flattening.
    static func playlistM3U(name: String, rows: [(title: String, artist: String, duration: Double, url: String)]) -> String {
        var document = "#EXTM3U\n#PLAYLIST:\(name)\n"
        for row in rows {
            let seconds = row.duration > 0 ? Int(row.duration.rounded()) : -1
            let title = row.title.replacingOccurrences(of: "\n", with: " ")
            let artist = row.artist.replacingOccurrences(of: "\n", with: " ")
            document += "#EXTINF:\(seconds),\(artist) - \(title)\n\(row.url)\n"
        }
        return document
    }

    /// One m3u URL line's bilibili id (the import half of playlistM3U):
    /// the segment after a case-insensitive "/video/" up to the next
    /// "/", "?" or "#", so a query suffix, a trailing path or a fragment
    /// never leaks into the id. Hosts are not checked — the parser reads
    /// the id wherever the line came from, and catalog equality is the
    /// only gate that decides a match. Returns nil for anything that is
    /// not a BV-prefixed id (av numbers, bare words, other paths),
    /// because the catalog only speaks bvid. Pure so the core test layer
    /// pins the extraction and the rejections.
    static func bvid(fromURL url: String) -> String? {
        guard let marker = url.range(of: "/video/", options: .caseInsensitive) else { return nil }
        let rest = String(url[marker.upperBound...])
        let end = rest.firstIndex(where: { $0 == "/" || $0 == "?" || $0 == "#" })
        let segment = end.map { String(rest[..<$0]) } ?? rest
        return segment.hasPrefix("BV") && segment.count > 2 ? segment : nil
    }

    /// m3u import (feat 75, the other half of the 74 export): scans a
    /// whole document back into ordered, deduplicated bvids. "#" lines
    /// (#EXTM3U, #PLAYLIST, #EXTINF) and blanks are the format's
    /// structure and carry nothing this side needs; every other
    /// non-blank line is a URL. Keep the first occurrence of each track,
    /// including its part when the URL was exported with a CID fragment.
    static func m3uTrackKeys(text: String) -> [String] {
        var seen = Set<String>()
        var keys: [String] = []
        for rawLine in text.components(separatedBy: "\n") {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty, !line.hasPrefix("#") else { continue }
            guard let bvid = bvid(fromURL: line) else { continue }
            let reference = URLComponents(string: line)?.fragment.flatMap { PlaylistTrackReference("\(bvid)#\($0)") }
            let key = reference?.key ?? bvid
            if seen.insert(key).inserted { keys.append(key) }
        }
        return keys
    }

    /// The #PLAYLIST directive's value (the export side's name line read
    /// back): the first directive line with a non-blank remainder,
    /// trimmed, so the importer names the list what the document named
    /// it. nil when no such line exists — the importer then falls back
    /// to the file name. Pure so the core test layer pins the first
    /// non-blank rule and the trim.
    static func m3uPlaylistName(text: String) -> String? {
        for rawLine in text.components(separatedBy: "\n") {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.hasPrefix("#PLAYLIST:") {
                let name = String(line.dropFirst("#PLAYLIST:".count)).trimmingCharacters(in: .whitespacesAndNewlines)
                if !name.isEmpty { return name }
            }
        }
        return nil
    }

    /// Fav subscription sync (feat 76, the recurring sibling of the 65
    /// import): partitions one folder pull against a playlist's current
    /// rows. Fetched rows already in the list fold out — they are the
    /// sync's no-ops — and intra-folder repeats keep their first
    /// occurrence like the m3u scan, so one bvid can never join a list
    /// twice through two passes. Pure so the core test layer pins the
    /// split and the dedup.
    struct FavSyncPlan: Equatable {
        var newItems: [BiliSearchItem]
        var skippedCount: Int
    }

    static func favSyncPlan(existing: [String], fetched: [BiliSearchItem]) -> FavSyncPlan {
        let listed = Set(existing)
        var seen = Set<String>()
        var newItems: [BiliSearchItem] = []
        var skipped = 0
        for item in fetched {
            guard seen.insert(item.bvid).inserted else { continue }
            if listed.contains(item.bvid) {
                skipped += 1
            } else {
                newItems.append(item)
            }
        }
        return FavSyncPlan(newItems: newItems, skippedCount: skipped)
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

    /// The playlists page's grouping partition (YTM's playlist folders):
    /// live lists split into their group blocks — group names
    /// name-ascending so every render agrees, members inside a block keep
    /// the page's own order (pins leading, then name-ascending), and
    /// everything ungrouped (or bound to a group no live list remembers,
    /// which folds out of the read) keeps that order too. A collapsed
    /// group (feat 83) keeps its block slot and header but folds its
    /// member rows away; an unknown collapsed name is inert. A custom
    /// order (feat 84) leads the blocks: only names that actually exist,
    /// duplicate order entries keep their first slot, and the unnamed
    /// groups trail in code-point order — the bare default [] reads
    /// exactly like the pre-84 sort. Pure so the core test layer pins
    /// both partitions' orders, the stale-binding fold, the collapse,
    /// and the order lead.
    static func playlistGroupsPartition(
        playlists: [(name: String, bvids: [String])],
        groups: [String: String],
        collapsed: Set<String> = [],
        order: [String] = []
    ) -> (grouped: [(group: String, names: [String])], ungrouped: [String]) {
        var byGroup: [String: [String]] = [:]
        var ungrouped: [String] = []
        for list in playlists {
            if let group = groups[list.name], !group.isEmpty {
                byGroup[group, default: []].append(list.name)
            } else {
                ungrouped.append(list.name)
            }
        }
        var seen = Set<String>()
        let leading = order.filter { byGroup[$0] != nil && seen.insert($0).inserted }
        let trailing = byGroup.keys.sorted().filter { !seen.contains($0) }
        return (
            grouped: (leading + trailing).map {
                (group: $0, names: collapsed.contains($0) ? [] : (byGroup[$0] ?? []))
            },
            ungrouped: ungrouped
        )
    }

    /// The custom group order's move (feat 84): one step up or down the
    /// *effective* order — the stored order's live names first, then the
    /// unnamed groups in code-point order — materialized back to a full
    /// order array. Unknown/blank groups and an edge move (first up, last
    /// down, a lone group) stay inert with nil; nil never rewrites the
    /// store. Pure so the core test layer pins the effective-order build
    /// and every inert case.
    static func playlistGroupsMovedOrder(
        order: [String],
        allGroups: [String],
        group: String,
        up: Bool
    ) -> [String]? {
        let trimmed = group.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, allGroups.contains(trimmed) else { return nil }
        let live = allGroups.sorted()
        var seen = Set<String>()
        let leading = order.filter { live.contains($0) && seen.insert($0).inserted }
        let trailing = live.filter { !seen.contains($0) }
        let effective = leading + trailing
        guard let index = effective.firstIndex(of: trimmed) else { return nil }
        if up {
            guard index > 0 else { return nil }
            var moved = effective
            moved.swapAt(index, index - 1)
            return moved
        } else {
            guard index < effective.count - 1 else { return nil }
            var moved = effective
            moved.swapAt(index, index + 1)
            return moved
        }
    }

    /// The playlists page's drag-reorder (feat 217): only the ungrouped
    /// section participates. The stored order is that section's custom
    /// arrangement; pinned lists stay locked to its head (the store
    /// already leads them) and unnamed lists close in the base order.
    /// Dead entries drop out and a first slot wins, so a stale order
    /// never resurrects a deleted list or double-books one. Grouped
    /// members keep feat 84's own block order — dragging here never
    /// shuffles inside group blocks.
    static func playlistPageDisplayOrder(
        names: [String],
        pinned: Set<String>,
        order: [String]
    ) -> [String] {
        let locked = names.filter { pinned.contains($0) }
        let free = names.filter { !pinned.contains($0) }
        var seen = Set<String>()
        let leading = order.filter { free.contains($0) && seen.insert($0).inserted }
        let trailing = free.filter { !seen.contains($0) }
        return locked + leading + trailing
    }

    /// One drag on the playlists page materialized to the order array to
    /// store. `from`/`to` are row indices in the rendered (display) list,
    /// `to` the same insertion coordinate SwiftUI's onMove reports and
    /// the shared moved() reconciles. A source pinned row, a destination
    /// inside the pinned head, a same-slot drop, and any out-of-range
    /// index stay inert with nil — nil never rewrites the store.
    static func playlistPageMovedOrder(
        names: [String],
        pinned: Set<String>,
        order: [String],
        from: Int,
        to: Int
    ) -> [String]? {
        let display = playlistPageDisplayOrder(names: names, pinned: pinned, order: order)
        guard from >= 0, from < display.count,
              to >= 0, to <= display.count,
              from != to else { return nil }
        guard !pinned.contains(display[from]) else { return nil }
        let lockedCount = display.filter { pinned.contains($0) }.count
        guard to >= lockedCount else { return nil }
        let moved = PlaybackState.moved(display, from: IndexSet([from]), to: to)
        return moved == display ? nil : moved
    }

    /// 歌单页网格视图 (feat 219) 的 tile 列数:宽容器 (iPad 分栏 pane、
    /// 大横屏) 三列,其余两列。门语义是 >= 600 → 3——恰好 600 落宽侧,
    /// 599 落窄侧。nil (宽度尚未测量)、非有限值 (NaN/∞,GeometryReader
    /// 首帧的哨兵) 与非正值一律回落两列,和 CGFloat 转换铁律同门:core
    /// 收 Double?,视图在调用点喂 proxy.size.width。
    static func playlistGridColumns(width: Double?) -> Int {
        guard let width, width.isFinite, width >= 600 else { return 2 }
        return 3
    }

    /// 组内播放's wanted-list (feat 81): one playlist group's members'
    /// tracks flattened in page order — the playlists array's own order,
    /// the same order the section renders — with each member keeping its
    /// list order. A blank group name and unknown groups fold to [];
    /// duplicates across members survive the flatten on purpose:
    /// playlistOrder owns the dedupe and the catalog fold-out.
    /// Pure so the core test layer pins the flatten and the composition.
    static func playlistGroupBvids(
        playlists: [(name: String, bvids: [String])],
        groups: [String: String],
        group: String
    ) -> [String] {
        guard !group.isEmpty else { return [] }
        return playlists.filter { groups[$0.name] == group }.flatMap { $0.bvids }
    }

    /// The video-mount gate shared by YTM's two suppression controls: the
    /// user's 视频播放 toggle is the base — off never mounts the video
    /// stream, so its bytes are never fetched — and 数据节省 covers it on
    /// an expensive path (cellular/hotspot) regardless of the toggle. A
    /// Wi-Fi path with both controls off returns false and playback is
    /// untouched. Pure so the core test layer pins both gates' precedence.
    static func videoSuppressed(videoOn: Bool, dataSaverOn: Bool, isExpensive: Bool) -> Bool {
        if !videoOn { return true }
        return dataSaverOn && isExpensive
    }

    /// feat 243 低电量自动省流: the system low-power switch arms the same
    /// mount gate as the user's 数据节省 toggle — either being true reads
    /// as "saver armed", so both `videoSuppressed` and `dataSaverAudioID`
    /// keep their existing precedence and only this fold is new. Pure so
    /// the core test layer pins the OR without re-pinning the gates.
    static func dataSaverArmed(dataSaverOn: Bool, isLowPower: Bool) -> Bool {
        return dataSaverOn || isLowPower
    }

    /// The 数据节省 audio pick: on an expensive path the request biases to
    /// the ladder's cheapest tier regardless of the user's remembered 音质
    /// choice (YTM forces low audio quality on mobile networks); Wi-Fi
    /// keeps the user's pick. A nil lowID (unknown ladder) keeps whatever
    /// was requested. Pure so the core test layer pins the override.
    static func dataSaverAudioID(dataSaverOn: Bool, isExpensive: Bool, requested: Int?, lowID: Int?) -> Int? {
        guard dataSaverOn, isExpensive else { return requested }
        return lowID ?? requested
    }

    /// 171 蜂窝独立音质档: an explicit cellular tier applies only while
    /// the active network posture is expensive (YTM's "Audio quality on
    /// mobile networks"); nil reads as "follow the Wi-Fi tier". The
    /// result feeds dataSaverAudioID as its requested tier, so the data
    /// saver keeps the final say on the same link. Pure so the core test
    /// layer pins the whole fallback chain.
    static func resolvedStreamAudioID(requested: Int?, cellular: Int?, isExpensive: Bool) -> Int? {
        guard isExpensive, let cellular else { return requested }
        return cellular
    }

    /// 56-nerdstats buffer health (YTM's "Stats for nerds" Buffer Health
    /// row): the seconds of already-buffered stream remaining past the
    /// playhead. Buffers that end behind the playhead count as zero; a
    /// known duration clamps the health to the unplayed tail so a buffer
    /// past the end never inflates the row, while an unknown/zero duration
    /// (no resolve yet, or a live stream) leaves the raw value untouched.
    /// Pure so the core layer pins the exhaustion, clamp and unknown cases.
    static func nerdBufferHealth(now: Double, bufferedEnd: Double?, duration: Double) -> Double {
        guard let bufferedEnd else { return 0 }
        let raw = bufferedEnd - now
        guard raw > 0 else { return 0 }
        guard duration > 0, now < duration else { return raw }
        return min(raw, duration - now)
    }

    // MARK: - feat 57 CC 字幕

    /// Keep archive order so the last covering cue wins when captions overlap.
    static let subtitleCueCap = 2000

    static func sanitizedSubtitles(_ raw: [SubtitleCue]) -> [SubtitleCue] {
        var cleaned: [SubtitleCue] = []
        cleaned.reserveCapacity(min(raw.count, subtitleCueCap))
        for cue in raw {
            let text = cue.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty, cue.from.isFinite, cue.to.isFinite, cue.to > cue.from else { continue }
            cleaned.append(SubtitleCue(from: cue.from, to: cue.to, text: text))
            if cleaned.count >= subtitleCueCap { break }
        }
        return cleaned
    }

    /// 覆盖 `now` 的 cue 文本 —— 档案序里最后一个包含它的窗口, 间隙与
    /// 窗口外读 nil, 非有限播放头读 nil。
    static func subtitleCueAt(_ cues: [SubtitleCue], now: Double) -> String? {
        guard now.isFinite else { return nil }
        return cues.last { $0.from <= now && now < $0.to }?.text
    }
}

/// feat 57 CC 字幕: 玩家端点报回的一条字幕 —— 半开 [from, to) 窗口与其
/// 文本, 秒数走视频时钟。
struct SubtitleCue: Equatable {
    let from: Double
    let to: Double
    let text: String
}

/// Check the ordering once per archive, not on each playback frame.
struct SubtitleTimeline {
    private let cues: [SubtitleCue]
    private let sequential: Bool
    var isEmpty: Bool { cues.isEmpty }

    init(_ cues: [SubtitleCue]) {
        self.cues = cues
        sequential = zip(cues, cues.dropFirst()).allSatisfy { previous, next in previous.to <= next.from }
    }

    func text(at seconds: Double) -> String? {
        guard seconds.isFinite else { return nil }
        guard sequential else { return PlaybackState.subtitleCueAt(cues, now: seconds) }
        var low = 0
        var high = cues.count
        while low < high {
            let mid = low + (high - low) / 2
            if cues[mid].to <= seconds { low = mid + 1 } else { high = mid }
        }
        guard low < cues.count, cues[low].from <= seconds else { return nil }
        return cues[low].text
    }

    /// 整条 cue 版 text(at:): 叠加层双语行需要 cue.from 作译文表键
    /// (译文行秒数在 Model 加载时已吸附到主轨行秒=cue.from, 同表直查)。
    func cue(at seconds: Double) -> SubtitleCue? {
        guard seconds.isFinite else { return nil }
        guard sequential else { return cues.last { $0.from <= seconds && seconds < $0.to } }
        var low = 0
        var high = cues.count
        while low < high {
            let mid = low + (high - low) / 2
            if cues[mid].to <= seconds { low = mid + 1 } else { high = mid }
        }
        guard low < cues.count, cues[low].from <= seconds else { return nil }
        return cues[low]
    }
}

// MARK: - feat 59 响度归一化

/// BS.1770-4 综合响度测量的纯数学件: K 加权滤波、400ms 窗/100ms 步的块
/// 功率累积、双门限门控与增益换算。解码壳 (切片 B) 流式喂帧, 本体不依赖
/// AVFoundation, 核心车道可直接钉测。切片 A 只落数学与存储, 播放路径零改。
enum LoudnessMath {
    /// 目标综合响度: 流媒体常规基准 -14 LUFS。
    static let targetLUFS = -14.0
    /// 增益钳位: 超出 ±12dB 宁可不动 (过冲削波/欠冲无感)。
    static let maxGainDB = 12.0
    /// 绝对门: 块响度低于 -70 LUFS 视为静音, 不参与统计。
    private static let absoluteGateLUFS = -70.0
    /// 相对门: 绝对门过门块的平均功率以下 10 LU 的块不参与综合值。
    private static let relativeGateLU = -10.0
    /// BS.1770-4 参考偏移: 1kHz 满幅方波对齐用常数。
    private static let referenceOffset = -0.691

    /// 综合响度 (LUFS) = 门控后块均方功率的对数均值。无块过绝对门
    /// (纯静音/流短于 400ms) 返 nil —— 调用方按"未测"降级, 恒等 amp=1。
    static func integratedLUFS(blockMeanSquares: [Double]) -> Double? {
        guard !blockMeanSquares.isEmpty else { return nil }
        let absoluteGatePower = pow(10.0, (absoluteGateLUFS - referenceOffset) / 10.0)
        let absoluteGated = blockMeanSquares.filter { $0 > absoluteGatePower }
        guard !absoluteGated.isEmpty else { return nil }
        let ungatedMean = absoluteGated.reduce(0, +) / Double(absoluteGated.count)
        let relativeThreshold = ungatedMean * pow(10.0, relativeGateLU / 10.0)
        let finalGated = absoluteGated.filter { $0 > relativeThreshold }
        guard !finalGated.isEmpty else { return nil }
        return referenceOffset + 10.0 * log10(finalGated.reduce(0, +) / Double(finalGated.count))
    }

    /// 增益 = 目标 − 实测, 钳位 ±maxGainDB; 未测/非有限恒等 0dB (amp=1)。
    static func normalizationGain(measured: Double?, target: Double = targetLUFS) -> Double {
        guard let measured, measured.isFinite else { return 0 }
        return min(max(target - measured, -maxGainDB), maxGainDB)
    }

    /// dB → 线性幅度 (10^(db/20)), 乘进 player.volume 的那份因子。
    static func linearAmp(from db: Double) -> Float {
        Float(pow(10.0, db / 20.0))
    }
}

// MARK: - feat 155 跳过静音

/// 静音区间检测的纯数学件: 窗口均方数组 → 合并后的静音区间, 以及播放
/// 位置的跳转裁决。与 LoudnessMath 同族——解码壳 (AudioMeasurement) 喂窗口
/// 均方, 本体不依赖 AVFoundation, 核心车道直接钉测。
enum SilenceDetection {
    /// 一段静音区间 (秒), [start, end) 左闭右开, 恒 start < end。
    struct Window: Equatable {
        let start: Double
        let end: Double
    }

    /// 静音判据: 窗口均方功率低于此值 (≈ -80 dBFS 全刻度) 算静音,
    /// 严格小于——恰在门上的窗按响亮算。
    static let thresholdLinear = 1e-4
    /// 区间入选下限: 短于该时长的静音不值得 seek (2s, 与 YTM 同量级)。
    static let minimumSeconds = 2.0
    /// seek 落点余量: 跳到窗尾后 0.25s, 吸收 seek 欠冲避免逐拍回跳。
    static let seekEpsilon = 0.25

    /// 窗口均方数组 → 合并后的静音区间。窗口 i 覆盖
    /// [i*windowSeconds, (i+1)*windowSeconds); 相邻静音窗合并成一段;
    /// 时长 < minimumSeconds 的丢弃; windowSeconds ≤ 0 / 空输入 → 空;
    /// 非 finite 均方按响亮算 (防御性)。
    static func windows(meanSquares: [Double], windowSeconds: Double,
                        threshold: Double = thresholdLinear,
                        minimumSeconds: Double = minimumSeconds) -> [Window] {
        guard windowSeconds > 0, !meanSquares.isEmpty else { return [] }
        var out: [Window] = []
        var runStart: Int?
        func flush(_ endExclusive: Int) {
            guard let s = runStart else { return }
            if Double(endExclusive - s) * windowSeconds >= minimumSeconds {
                out.append(Window(start: Double(s) * windowSeconds,
                                  end: Double(endExclusive) * windowSeconds))
            }
            runStart = nil
        }
        for (i, ms) in meanSquares.enumerated() {
            if ms.isFinite && ms < threshold {
                if runStart == nil { runStart = i }
            } else {
                flush(i)
            }
        }
        flush(meanSquares.count)
        return out
    }

    /// 播放位置裁决: t 落在某个窗内 → seek 目标 = 窗尾 + epsilon
    /// (吸收欠冲); 窗外/非 finite t → nil。左闭右开: t == end 不算窗内,
    /// 落点在窗尾及以后即停, 不构成回环。
    static func skipTarget(atSeconds t: Double, in windows: [Window]) -> Double? {
        guard t.isFinite else { return nil }
        for w in windows where t >= w.start && t < w.end {
            return w.end + seekEpsilon
        }
        return nil
    }
}

/// K 加权双二阶级联 (BS.1770-4 Annex): 高架 + RLB 高通, 系数按标准公式
/// 随采样率现算 (B 站音频 44.1k/48k 均覆盖)。每声道持一个实例, 逐样本
/// 喂入; 差分方程为 y[n] = b0x[n] + b1x[n-1] + b2x[n-2] − a1y[n-1] − a2y[n-2]。
struct LoudnessKFilter {
    private let shelfB0: Double, shelfB1: Double, shelfB2: Double
    private let shelfA1: Double, shelfA2: Double
    private let rlbA1: Double, rlbA2: Double
    // 状态: 第一级输入历史 hx, 输出历史 wy; 第二级输入历史 wx (=第一级输出),
    // 输出历史 vy。
    private var hx1 = 0.0, hx2 = 0.0, wy1 = 0.0, wy2 = 0.0
    private var wx1 = 0.0, wx2 = 0.0, vy1 = 0.0, vy2 = 0.0

    init(sampleRate: Double) {
        let shelfF0 = 1681.974450955533
        let shelfGainDB = 3.999843853973347
        let shelfQ = 0.7071752369554196
        let k = tan(.pi * shelfF0 / sampleRate)
        let vh = pow(10.0, shelfGainDB / 20.0)
        let vb = pow(vh, 0.4996667741545416)
        let a0 = 1.0 + k / shelfQ + k * k
        shelfB0 = (vh + vb * k / shelfQ + k * k) / a0
        shelfB1 = 2.0 * (k * k - vh) / a0
        shelfB2 = (vh - vb * k / shelfQ + k * k) / a0
        shelfA1 = 2.0 * (k * k - 1.0) / a0
        shelfA2 = (1.0 - k / shelfQ + k * k) / a0
        let rlbF0 = 38.13547087602444
        let rlbQ = 0.5003270373238773
        let hpK = tan(.pi * rlbF0 / sampleRate)
        let hpDen = 1.0 + hpK / rlbQ + hpK * hpK
        rlbA1 = 2.0 * (hpK * hpK - 1.0) / hpDen
        rlbA2 = (1.0 - hpK / rlbQ + hpK * hpK) / hpDen
    }

    /// 过滤一个样本, 返回加权后的值。
    mutating func apply(_ x: Double) -> Double {
        let w = shelfB0 * x + shelfB1 * hx1 + shelfB2 * hx2 - shelfA1 * wy1 - shelfA2 * wy2
        hx2 = hx1; hx1 = x; wy2 = wy1; wy1 = w
        let v = w + -2.0 * wx1 + wx2 - rlbA1 * vy1 - rlbA2 * vy2
        wx2 = wx1; wx1 = w; vy2 = vy1; vy1 = v
        return v
    }
}

/// 400ms 窗 / 100ms 步的块功率累积器: 流式喂帧, 环形缓冲滑窗, 只在整窗
/// 处发射 (尾部不足 400ms 的残窗按标准丢弃)。通道权重全 1.0, 跨通道平方
/// 和由调用方并入 framePower。
struct LoudnessBlockAccumulator {
    private let windowFrames: Int
    private let hopFrames: Int
    private var ring: [Double]
    private var powerSum = 0.0
    private var fed = 0
    private(set) var blockMeanSquares: [Double] = []

    init(sampleRate: Double) {
        let n = max(Int((0.4 * sampleRate).rounded()), 1)
        windowFrames = n
        hopFrames = min(max(Int((0.1 * sampleRate).rounded()), 1), n)
        ring = [Double](repeating: 0, count: n)
    }

    /// 喂一帧的跨通道平方和 (Σ_channel v²)。解码循环每帧调用。
    mutating func feed(framePower: Double) {
        if fed >= windowFrames { powerSum -= ring[fed % windowFrames] }
        ring[fed % windowFrames] = framePower
        powerSum += framePower
        if fed >= windowFrames - 1 && (fed - (windowFrames - 1)) % hopFrames == 0 {
            blockMeanSquares.append(powerSum / Double(windowFrames))
        }
        fed += 1
    }
}

/// feat 108 队列自动排序: YTM 队列菜单 "Sort by" 的三键自动排序
/// (标题/艺人/时长), 与既有的手动拖拽模式互为两翼。纯函数在播放顺序
/// 空间上算稳定排列 (元素是队列索引的 queuePlaybackOrder), 返回值直接
/// 交给 applyQueueOrder, 游标随行迁移与 shuffle 簿记集中在共享重排路径。
enum QueueSortKey {
    case title
    case artist
    case duration
}

extension PlaybackState {
    /// 稳定排序: order 是播放顺序序列, 键取自对应行; 等值键以播放位置
    /// 作并列决胜, 重复行保持原相对顺序。字符串键走码点比较 (feat 68
    /// 先例: 中文按码点而非拼音; 拉丁与 CJK 的先后与 locale 序一致),
    /// 时长键数值比较。空 order 给空排列, 单行恒 [0]。
    static func queueSortOrder(rows: [DemoTrack], order: [Int], by key: QueueSortKey,
                               title: (DemoTrack) -> String = { $0.title }) -> [Int] {
        let keyed = order.enumerated().map { (position: $0, index: $1) }
        switch key {
        case .title:
            let titles = rows.map(title)
            return keyed.sorted { (titles[$0.index], $0.position) < (titles[$1.index], $1.position) }.map { $0.index }
        case .artist:
            return keyed.sorted { (rows[$0.index].artist, $0.position) < (rows[$1.index].artist, $1.position) }.map { $0.index }
        case .duration:
            return keyed.sorted { (rows[$0.index].duration, $0.position) < (rows[$1.index].duration, $1.position) }.map { $0.index }
        }
    }

    /// feat 315: 队列文本导出——首行总览带曲目数, 每行「序号. 行文本」,
    /// 行文本 (「标题 - 艺人」) 由调用侧拼, 纯函数只管表格式。空队列返
    /// 空串, 调用侧以 disabled 门挡住。
    static func queueExportText(rows: [String]) -> String {
        guard !rows.isEmpty else { return "" }
        var lines = ["播放队列 (\(rows.count) 首)"]
        for (i, row) in rows.enumerated() {
            lines.append("\(i + 1). \(row)")
        }
        return lines.joined(separator: "\n")
    }
}

// MARK: - feat 113 快捷指令参数化播放的桥路由

/// 播放固定源的种类：raw 值与 AppIntents 侧的 AppEnum 对齐（同一字符串
/// 过桥），core 不 import AppIntents。
enum ShortcutSource: String, Equatable {
    case supermix, liked, libraryShuffle
}

/// 快捷指令桥里的查询词折成的路由。AppIntents 只能写桥字符串（跨进程
/// 唯一通道，同 PlayMusicIntent 的先例），所以「播放歌单 X / 播放固定
/// 源 Y」都编码成前缀字符串；消费端先走这层纯函数折路由再执行，纯
/// 函数钉测覆盖每个分支与漂移形状。
enum ShortcutRoute: Equatable {
    /// 无前缀的普通查询词：队内标题命中跳播，未命中搜索起播（现行为）。
    case plain(text: String)
    case playlist(name: String)
    case source(ShortcutSource)
    /// source 前缀后跟无效 raw（旧桥残留/手写值）：单列出来让消费端
    /// note 降级，不脑补成某个默认源。
    case unknownSource(raw: String)

    static func route(_ query: String) -> ShortcutRoute {
        if query.hasPrefix("playlist:") {
            let name = String(query.dropFirst("playlist:".count))
            return name.isEmpty ? .plain(text: query) : .playlist(name: name)
        }
        if query.hasPrefix("source:") {
            let raw = String(query.dropFirst("source:".count))
            if raw.isEmpty { return .plain(text: query) }
            if let source = ShortcutSource(rawValue: raw) { return .source(source) }
            return .unknownSource(raw: raw)
        }
        return .plain(text: query)
    }
}

/// feat 177 (扫码登录): passport 二维码登录的三个纯解码面，Foundation
/// 纯，L1 零网络可钉。generate/poll 都只消费 data 节点（code 顶层是
/// 平台成功位，非 0 时 data 可能缺失，generate 的有效载荷总在 data）。
/// code 数字/字符串双兼容照家族规则（B 站各端点漂移同款）。
struct BiliQRCodePayload: Equatable {
    var qrURL: String
    var key: String

    /// /x/passport-login/web/qrcode/generate 的 data 节点：url 是二维码
    /// 内容（含 https://passport.bilibili.com 前缀），qrcode_key 是轮询
    /// 凭据。url 空、key 空任一即坏形态返回 nil，不编造。
    static func decode(_ data: Data) -> BiliQRCodePayload? {
        guard let payload = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let dataNode = payload["data"] as? [String: Any],
              let url = dataNode["url"] as? String, !url.isEmpty,
              let key = dataNode["qrcode_key"] as? String, !key.isEmpty else { return nil }
        return BiliQRCodePayload(qrURL: url, key: key)
    }
}

/// poll 轮询响应的最小域：code 语义按现行 web qrcode login 端点——
/// 86101 未扫码、86090 已扫码未确认、86038 已失效、0 登录成功。
/// message 是服务端短句，UI 直接展示不脑补。
struct BiliQRLoginState: Equatable {
    var code: Int
    var message: String

    static func decode(_ data: Data) -> BiliQRLoginState? {
        guard let payload = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let dataNode = payload["data"] as? [String: Any] else { return nil }
        let raw = dataNode["code"]
        var code: Int?
        if let i = raw as? Int { code = i }
        if let s = raw as? String, let i = Int(s) { code = i }
        guard let c = code else { return nil }
        let message = (dataNode["message"] as? String) ?? (dataNode["msg"] as? String) ?? ""
        return BiliQRLoginState(code: c, message: message)
    }

    /// 状态机：confirmed 落凭据停轮询，expired 换码重生成，waiting/
    /// scanned 继续轮询，其余全 unknown（带服务端 message 出 note 证据）。
    var phase: BiliQRLoginPhase {
        switch code {
        case 0: return .confirmed
        case 86038: return .expired
        case 86090: return .scanned
        case 86101: return .waiting
        default: return .unknown(message)
        }
    }
}

/// 等价于 poll 的 code 但不含数值——UI 分支只看这里，钉测枚举每支。
enum BiliQRLoginPhase: Equatable {
    case waiting
    case scanned
    case confirmed
    case expired
    case unknown(String)
}

// MARK: - feat 181 快捷指令查询当前播放

/// feat 181 查询当前播放的快照面。写侧：模型每次 updateNowPlaying
/// （播/停/切歌/模式翻转）把当前曲目落一份 UserDefaults 快照；读侧：
/// PlaybackInfoIntent 不开前台直接读同一 standard 域（桥形状与
/// shortcutPendingQuery 同构，方向反转——那边写这边读）。纯函数把
/// 「快照陈旧却声称在播」的边界收敛成人话：App 可能已被杀，陈旧
/// 快照不许咬定正在播放。
struct PlaybackInfoSnapshot: Codable, Equatable {
    var title: String
    var artist: String
    var isPlaying: Bool
    /// 快照落盘时刻（epoch 秒）。陈旧判定只对这颗时间戳做减法。
    var at: TimeInterval

    /// 陈旧窗：年龄达到它仍声称在播的快照降级为「可能还在」。
    /// 严格阈值语义，钉测取值避开恰等边界（钉测事故一次就够）。
    static let freshnessWindow: TimeInterval = 900

    /// 三支人话：title 空白（无快照/没放过）→ 没有正在播放；暂停态
    /// 不吃陈旧窗（暂停语义不随 App 存亡漂移）；正播按年龄分
    /// 「正在播放」/「可能还在播放」。
    func text(now: TimeInterval = Date().timeIntervalSince1970) -> String {
        let t = title.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return "没有正在播放的曲目" }
        let body = "《\(t)》· \(artist)"
        if isPlaying {
            if now - at >= Self.freshnessWindow { return "可能还在播放\(body)" }
            return "正在播放\(body)"
        }
        return "已暂停\(body)"
    }
}

/// 快照的 UserDefaults I/O：JSON 编解码 + 键名集中。defaults 参数照
/// LocalSearchHistory 家族形状，钉测走隔离 suite。
enum LocalNowPlayingInfo {
    static let storageKey = "shortcut_now_playing_snapshot"

    static func save(title: String, artist: String, isPlaying: Bool, at: TimeInterval = Date().timeIntervalSince1970, defaults: UserDefaults = .standard) {
        let snapshot = PlaybackInfoSnapshot(title: title, artist: artist, isPlaying: isPlaying, at: at)
        if let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: storageKey)
        }
    }

    static func snapshot(defaults: UserDefaults = .standard) -> PlaybackInfoSnapshot? {
        guard let data = defaults.data(forKey: storageKey) else { return nil }
        return try? JSONDecoder().decode(PlaybackInfoSnapshot.self, from: data)
    }

    /// 读侧唯一入口：nil 快照经由 text() 的空白标题支收敛成同一句，
    /// 文案单一真源，不在 intent 侧分叉。
    static func infoText(now: TimeInterval = Date().timeIntervalSince1970, defaults: UserDefaults = .standard) -> String {
        let empty = PlaybackInfoSnapshot(title: "", artist: "", isPlaying: false, at: 0)
        return snapshot(defaults: defaults)?.text(now: now) ?? empty.text(now: now)
    }
}

// MARK: - feat 182 收藏夹订阅后台自动同步 (BGAppRefresh)

/// 76 订阅同步的后台送达腿：绑定语义本来就是 auto-synced playlist
/// (76 代码注释锚)，缺的只是不打开 App 也跑的那一刀。调度策略纯函数
/// 建在绑定各自的 syncedAt 上(同步路径回写戳,零新增也盖章),零绑定或
/// 关闸都不值得申请后台唤醒。BGAppRefreshTask 的系统预算通常一天几次，
/// 6h 是保守下限——门只决定要不要申请，跑不跑仍由系统掷骰。
enum FavSyncSchedule {
    /// 两次同步的最小间隔；恰好 6h 整算陈账(>= 语义)。
    static let minInterval: TimeInterval = 6 * 3600

    /// 挑出超过 minInterval 没回写戳的绑定。吃 Binding 而非裸时间戳，
    /// 让 fid 序(all() 的确定性序)原样传给跑侧。
    static func stale(_ bindings: [LocalFavSubStore.Binding], now: Date, minInterval: TimeInterval = FavSyncSchedule.minInterval) -> [LocalFavSubStore.Binding] {
        bindings.filter { now.timeIntervalSince($0.syncedAt) >= minInterval }
    }

    /// 总闸：开关开且至少一条绑定陈账才申请唤醒。
    static func shouldRun(_ bindings: [LocalFavSubStore.Binding], now: Date, autoOn: Bool) -> Bool {
        autoOn && !stale(bindings, now: now).isEmpty
    }
}

// MARK: - feat 183 听歌识曲 (ShazamKit)

/// 识曲结果的平面化裁定。ShazamKit 类型(SHManagedSession/SHMatch/
/// SHMediaItem)全封在 app target 的 SongRecognizer wrapper 里，core
/// 只见 (title, artist, errorMessage) 三元——真识别腿与 CI 种子腿
/// 共用同一套裁定：搜索词统一产出，成功判词归 nil。
enum SongMatchPlan {
    struct Outcome {
        var title: String?
        var artist: String?
        var errorMessage: String?
    }

    /// CI 种子腿的形状解析："标题|艺人" / "err|说明" / "__nomatch__"。
    /// 与真腿同落 Outcome，只差数据来源。
    static func parseSeed(_ seed: String) -> Outcome {
        let s = seed.trimmingCharacters(in: .whitespacesAndNewlines)
        if s == "__nomatch__" {
            return Outcome(title: nil, artist: nil, errorMessage: nil)
        }
        if s.hasPrefix("err|") {
            let message = String(s.dropFirst(4)).trimmingCharacters(in: .whitespacesAndNewlines)
            return Outcome(title: nil, artist: nil, errorMessage: message.isEmpty ? "服务不可用" : message)
        }
        if let bar = s.firstIndex(of: "|") {
            let title = String(s[..<bar]).trimmingCharacters(in: .whitespacesAndNewlines)
            let artist = String(s[s.index(after: bar)...]).trimmingCharacters(in: .whitespacesAndNewlines)
            return Outcome(title: title.isEmpty ? nil : title,
                           artist: artist.isEmpty ? nil : artist,
                           errorMessage: nil)
        }
        return Outcome(title: s.isEmpty ? nil : s, artist: nil, errorMessage: nil)
    }

    /// 搜索词：「标题 艺人」(标题在前艺人消歧，中文场景)。标题空/全
    /// 空白 = nil(没得搜)；trim 承重——SHMediaItem 字段可能带尾空白。
    static func searchText(_ outcome: Outcome) -> String? {
        let title = (outcome.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return nil }
        let artist = (outcome.artist ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return artist.isEmpty ? title : "\(title) \(artist)"
    }

    /// 三支人话判词：可搜词 = 成功面不吃文案；失败带说明；无 match 落
    /// 「没听出」。成功单一定义走 searchText 非 nil，识别成功但字段
    /// 全空的形状自动归未识别，不会出现空白结果卡。
    static func verdictText(_ outcome: Outcome) -> String? {
        if searchText(outcome) != nil { return nil }
        if let message = outcome.errorMessage?.trimmingCharacters(in: .whitespacesAndNewlines), !message.isEmpty {
            return "识别失败：\(message)"
        }
        return "没听出这是什么歌"
    }

    /// feat 186 识曲历史：识别产出→历史条目。可搜=标题艺人快照落行、
    /// verdict 空缺；不可搜=判词文案进 verdict、标题艺人不落(历史行
    /// 复用同一判词面)。没听出与失败都是事件，一并记录——历史的
    /// 意义是「我识别过什么」。
    static func historyEntry(_ outcome: Outcome,
                             timestamp: Double = Date().timeIntervalSince1970) -> SongMatchHistoryEntry {
        if let verdict = verdictText(outcome) {
            return SongMatchHistoryEntry(title: nil, artist: nil, verdict: verdict, timestamp: timestamp)
        }
        return SongMatchHistoryEntry(title: outcome.title, artist: outcome.artist,
                                     verdict: nil, timestamp: timestamp)
    }

    /// feat 212 选夹收进的三支 toast 文案：成功带夹名=「已收进收藏夹
    /// 「X」」、成功无夹名(默认收藏夹腿)=「已收进 B 站收藏夹」；失败
    /// 沿 178 两面(未登录/拒单)。夹名 trim 承重，空白夹名自动归默认面
    /// ——空字符串夹名不该出现在人话里。
    static func favFolderToast(ok: Bool, needLogin: Bool, folderTitle: String?) -> String {
        if ok {
            let name = (folderTitle ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return name.isEmpty ? "已收进 B 站收藏夹" : "已收进收藏夹「\(name)」"
        }
        return needLogin ? "未登录 B 站，无法收藏" : "B 站收藏被拒（风控或网络）"
    }
}

/// feat 272 路由变化语义: AVAudioSession.RouteChangeReason 的顶层纯函
/// 数投影 (core 车道不 import AVFoundation, 观察者侧负责 rawValue 映射)。
enum RouteChangeSemantic {
    case oldDeviceUnavailable
    case deviceConnected
    case unrelated
}

/// feat 272 回连自动恢复门: 纯函数裁决路由回连是否应恢复播放。判
/// 定与写入分离, 期望四元组 (isOn/autoPausedByDeviceLoss/isPlaying/
/// shouldResume) 由调用方逐项供给, 钉测零状态。
///
/// 规则 (与 155 一样逐维单例枚举):
/// 1. 开关关 → 不恢复。默认关 (unexpected audio 险), 用户显式开启才
///    参与裁决。
/// 2. 无自动暂停旗 → 不恢复。旗只在「本会话内因旧设备消失而自动暂
///    停」时武装; 冷启动、手动暂停、被来电打断都不武装——回连恢复
///    只回滚自家动作, 不翻任何别的暂停 (YTM 参考行为)。
/// 3. 已在播放 → 不恢复。旗武装后用户可能已手动点播放; 消费即清旗,
///    重复 route 事件 (AirPods 稳定后多次 newDeviceAvailable 抖动) 不
///    能再触发第二次。
/// 4. 全过 → 恢复 (调用方清旗 + remotePlay)。
struct DeviceResumePlan {
    static func shouldResumeOnRouteConnect(isOn: Bool,
                                           autoPausedByDeviceLoss: Bool,
                                           isPlaying: Bool) -> Bool {
        guard isOn else { return false }
        guard autoPausedByDeviceLoss else { return false }
        return !isPlaying
    }
}

/// feat 273 网络状态变化语义: NWPathMonitor 的顶层纯函数投影 (core
/// 车道不 import Network, 观察者侧负责 status 投影)。
enum NetworkChangeSemantic {
    case wentOffline
    case recovered
    case unrelated

    static func project(wasAvailable: Bool, isNowAvailable: Bool) -> NetworkChangeSemantic {
        if wasAvailable && !isNowAvailable { return .wentOffline }
        if !wasAvailable && isNowAvailable { return .recovered }
        return .unrelated
    }
}

/// feat 273 断网恢复自动续播门: 纯函数裁决网络恢复是否应恢复播放。
/// 判定与写入分离, 期望四元组 (isOn/autoPausedByNetworkLoss/isPlaying/
/// shouldResume) 由调用方逐项供给, 钉测零状态。与 DeviceResumePlan 同构
/// (272 家族), 三门逐维单例:
/// 1. 开关关 → 不恢复。默认关 (自动重试挂载可能再撞风控/计费网危险,
///    playsync-default-off 判例), 用户显式开启才参与裁决。
/// 2. 无断网自动暂停旗 → 不恢复。旗只在「本会话内因断网解析失败而自
///    动暂停」时武装 (failPlayback 且离线); 手动暂停、片尾停止、风控
///    降级面都不武装——恢复续播只回滚自家动作, 不翻任何别的暂停。
/// 3. 已在播放 → 不恢复。旗武装后用户可能已手动点播放; 消费即清旗,
///    重复 recovered 事件 (路径抖动) 不能再触发第二次。
/// 4. 全过 → 恢复 (调用方清旗 + remotePlay, isResolveFailed 重试面由
///    togglePlayback 既有 retry 腿处理)。
struct NetworkResumePlan {
    static func shouldResumeOnNetworkRecovery(isOn: Bool,
                                              autoPausedByNetworkLoss: Bool,
                                              isPlaying: Bool) -> Bool {
        guard isOn else { return false }
        guard autoPausedByNetworkLoss else { return false }
        return !isPlaying
    }

    /// feat 273 旗武装面: 解析失败收尾 (failPlayback) 时是否种自动暂停
    /// 旗。三条件: 确实在播 (用户主动触发的播放腿, 而非静默预备)、当时
    /// 离线 (线上失败走既有熔断腿, 与断网面无关)、stop-after 未武装
    /// (用户已声明片尾停, 恢复续播违背其意图)。
    static func shouldArmNetworkLossPause(wasPlaying: Bool,
                                          isNetworkAvailable: Bool,
                                          isStopAfterArmed: Bool) -> Bool {
        wasPlaying && !isNetworkAvailable && !isStopAfterArmed
    }
}
