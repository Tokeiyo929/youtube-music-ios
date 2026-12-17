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
/// feat 257: rawValue is the persisted wire spelling inside
/// LocalPlaylistSortStore's name→key dict; decode drops unknown values.
enum PlaylistSortKey: String { case custom, title, artist, duration }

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
    /// 时长。durations 按 queue 下标取值, 越界下标按 0 跳过; currentIndex
    /// 不在 order 内(空队列或游标越出)按剩余 0 处理。语义全部由纯函数
    /// 钉测背书, UI 只渲染 label。
    static func queueDurationSummary(order: [Int], durations: [Double], currentIndex: Int)
        -> (total: Double, remaining: Double) {
        var total = 0.0
        var remaining = 0.0
        var seenCurrent = false
        for index in order {
            let seconds = durations.indices.contains(index) ? max(durations[index], 0) : 0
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

    /// feat 266 队列已播行淡显 (YTM 队列已播行的灰色视觉态对应物):
    /// 行号严格小于在播游标即已播; 在播行与接续行不算已播, 游标 0
    /// (未接管/队首在播) 无已播概念。UI 只渲染, 判定真源在此。
    static func queueRowPlayed(_ index: Int, playingIndex: Int) -> Bool {
        guard playingIndex > 0 else { return false }
        return index < playingIndex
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
             .badBvid, .badQRResponse:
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

    /// YouTube Music's "Play next": an index permutation moving `target` to
    /// directly after `playing`. Returns nil when the move is a no-op (the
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
        let movingSet = Set(moving)
        var result: [Int] = []
        for row in order {
            if movingSet.contains(row) { continue }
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

    /// The admission gate for radio candidates: a related track joins the
    /// queue tail only when it is not already queued. Order-preserving so
    /// the related list's recommendation ranking survives the filter. Pure
    /// so the core test layer pins it.
    static func radioAdmissions(bvids: [String], queued: Set<String>) -> [String] {
        bvids.filter { !queued.contains($0) }
    }

    /// feat 130 歌单推荐补全（YTM 的 "Suggest songs for this playlist"）：
    /// 相关推荐候选进详情页「猜你想加入」shelf 的准入漏斗。同 bvid 只留
    /// 首条；已在歌单/已在队列两面剔除——歌单自己的行与用户刚入队的行
    /// 不该再被"推荐"回来；然后截到 limit。保序：relatedVideos 的推荐
    /// 排位穿过漏斗存活。Pure so the core test layer pins it.
    static func playlistSuggestionAdmissions(bvids: [String], existing: Set<String>, queued: Set<String>, limit: Int = 8) -> [String] {
        guard limit > 0 else { return [] }
        var seen: Set<String> = []
        var out: [String] = []
        for bvid in bvids {
            guard seen.insert(bvid).inserted else { continue }
            guard !existing.contains(bvid), !queued.contains(bvid) else { continue }
            out.append(bvid)
            if out.count >= limit { break }
        }
        return out
    }

    /// YTM 的屏蔽歌手（队列行长按 → 屏蔽歌手）：自动推进跳过被屏蔽歌
    /// 手的行。以 repeatAdvance 的首候选为起点向后扫一整圈（.all 的绕回
    /// 由取模归位，不引入二次 wrap），第一个未屏蔽行胜出；整队全屏蔽
    /// 返回 nil，交给原有的队尾停住逻辑。手动切歌不走这里——用户显式
    /// 的下一首不该被拦截。行号超出 artists 的行按未屏蔽处理，旧目录
    /// 的短歌手表不误杀。Pure so the core test layer pins it.
    static func blockedAdvance(startingAt: Int?, count: Int, artists: [String], blocked: Set<String>, wraps: Bool = true) -> Int? {
        guard let first = startingAt, count > 0 else { return nil }
        let lower = ((first % count) + count) % count
        for step in 0..<(wraps ? count : count - lower) {
            let raw = lower + step
            let index = raw >= count ? raw - count : raw
            let artist = index < artists.count ? artists[index] : ""
            if !blocked.contains(artist) { return index }
        }
        return nil
    }

    /// feat 54 关注歌手（YTM 的订阅频道 → 曲库"我的关注"筛选）：queue
    /// 行里 artist 被关注的下标，保持入参行序（曲库自身已有排序，桶只
    /// 过滤不重排）。关注集为空或行 artist 为空串时该行不入选——空串
    /// 是旧目录短表的占位，不该让"全部行"在关注筛选下幸存。Pure so the
    /// core test layer pins the bucket.
    static func followedIndices(artists: [String], followed: Set<String>) -> [Int] {
        guard !followed.isEmpty else { return [] }
        return artists.indices.filter { followed.contains(artists[$0]) }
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

    /// feat 261's playing-from caption (YTM 的 "Playing from" 对应物):
    /// the radio row grows the seed track's title — 接续播放中 · 〈title〉.
    /// A nil/blank seed keeps nil so pre-261 persisted state (a bool-only
    /// store) and a queue-less arm render the bare caption exactly as
    /// before. Pure so the core test layer pins the wording.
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
    /// its own wording; nothing armed shows nothing. Pure so the core test
    /// layer pins the wording.
    static func sleepArmedCaption(deadline: Date?, stopAfterTrack: Bool, now: Date) -> String? {
        if let deadline {
            let remaining = deadline.timeIntervalSince(now)
            if remaining > 0 { return "剩余 \(Int(ceil(remaining / 60))) 分钟" }
            return "即将停止"
        }
        if stopAfterTrack { return "播完本曲停止" }
        return nil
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
    /// whole catalog into the sheet. The title closure rides alias display
    /// names, mirroring queueSortOrder. Pure so the core test layer pins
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

    /// 历史页「播放全部」(YTM history play-all, feat 270): 历史 bvid 键按
    /// 最近播放优先 (时间戳降序, 同刻并列 bvid 升序保确定性) 解析回曲库行
    /// ——库外孤儿键 (历史快照残行) 折出, 空历史/空库恒空。纯函数使 core
    /// 测试钉折叠与 recency 排序; Model 的 playHistoryAll 以此为真源。
    static func historyPlaybackTracks(historyKeys: [String: Double], library: [DemoTrack]) -> [DemoTrack] {
        let byBvid = Dictionary(library.map { ($0.bvid, $0) }, uniquingKeysWith: { a, _ in a })
        return historyKeys
            .filter { byBvid[$0.key] != nil }
            .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
            .compactMap { byBvid[$0.key] }
    }

    /// 搜索页热搜榜 (feat 271): 端点原样序 (heat 降序) 进, 折叠面出——
    /// 空白词折出、批内重复保首位、命中最近搜索的词折出 (空闲页已为该词
    /// 渲染过一行, 同词双现是噪音), cap 保端点截断。纯函数使 core 测试
    /// 钉折叠/去重/cap; 搜索页空闲态以此为准入真源。
    static func hotSearchTerms(terms: [String], recentSearches: [String], limit: Int = 10) -> [String] {
        let held = Set(recentSearches.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) })
        var seen = Set<String>()
        var out: [String] = []
        for raw in terms {
            let term = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !term.isEmpty, !held.contains(term), seen.insert(term).inserted else { continue }
            guard out.count < limit else { break }
            out.append(term)
        }
        return out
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

    /// 73's double-tap on the now-playing artwork: audio mode likes the
    /// playing track no matter which half was tapped, while video mode
    /// keeps YouTube Music's double-tap seek, the left half rewinding 10
    /// seconds and the right jumping 10 forward. The mode gate is what
    /// lets both gestures share the artwork without colliding. Pure so
    /// the core test layer pins the routing.
    enum DoubleTapCoverAction: Equatable {
        case like
        case seekBack
        case seekForward
    }

    static func doubleTapCoverAction(isAudio: Bool, inLeftHalf: Bool) -> DoubleTapCoverAction {
        isAudio ? .like : (inLeftHalf ? .seekBack : .seekForward)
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
                            followedArtists: Set<String>? = nil,
                            includeRow: (Int) -> Bool = { _ in true }) -> [Int] {
        let candidates = playlistFiltered(rows, query: query).compactMap { row -> Int? in
            if likedOnly && !likedBvids.contains(bvids[row.index]) { return nil }
            if let followedArtists, !followedArtists.contains(row.artist) { return nil }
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
                                      followedArtists: Set<String>,
                                      query: String,
                                      likedOnly: Bool,
                                      followedOnly: Bool,
                                      sort: LibrarySort,
                                      downloadedOnly: Bool = false,
                                      isDownloaded: (Int) -> Bool = { _ in false }) -> [Int] {
        libraryRows(rows: rows, bvids: bvids, counts: counts, recentBvids: recentBvids,
                    likedBvids: likedBvids, query: query, likedOnly: likedOnly, sort: sort,
                    followedArtists: followedOnly ? followedArtists : nil,
                    includeRow: { !downloadedOnly || isDownloaded($0) })
    }

    /// feat 247 艺人页歌曲排序: libraryRows 的同族排序视图, 但 sort 可
    /// 选——nil = 库目录序 (艺人页引入时的原序, 不重排)。行的 index 是
    /// 传入序列的自序 (0..n), 调用方把结果映射回自己的原始下标。纯函数,
    /// core 钉测三序全不同。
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

    /// feat 214 我的关注列表页 (YTM's library 关注 section): the followed
    /// set is the source of truth and library artist rows only supply a
    /// per-artist track count — an artist followed with no cached tracks
    /// still lists with count 0 (unfollow is the page's own action, not a
    /// data loss). Code-point sort keeps the deterministic order the smoke
    /// assertions rely on; LibrarySort's 码点序 idiom matches. Pure so the
    /// core test layer pins the merge.
    struct FollowedArtistRow: Equatable {
        let name: String
        let trackCount: Int
    }

    static func followedArtistRows(followed: Set<String>, libraryArtists: [String]) -> [FollowedArtistRow] {
        var counts: [String: Int] = [:]
        for artist in libraryArtists { counts[artist, default: 0] += 1 }
        return followed.sorted().map { FollowedArtistRow(name: $0, trackCount: counts[$0] ?? 0) }
    }

    /// The library entry's label mirrors the 喜欢的歌曲 row: the bare title
    /// when empty, the count badge once there is anything to list. Pure so
    /// the entry and the page header agree.
    static func followedArtistsTitle(count: Int) -> String {
        count == 0 ? "我的关注" : "我的关注 · \(count)"
    }

    /// feat 215 屏蔽歌手管理页: the blocklist was previously reachable only
    /// through the queue row's menu toggle — a blocked artist with no queued
    /// track had no way back, so the page exists to list and unblock. The
    /// blocked set is the source of truth; rows reuse the 关注 page's merge
    /// so each row shows how many library tracks the block touches.
    /// Code-point sort (same comparator family) keeps the deterministic
    /// order the smoke assertions rely on. Pure so the core test layer pins
    /// the listing.
    static func blockedArtistRows(blocked: Set<String>, libraryArtists: [String]) -> [FollowedArtistRow] {
        followedArtistRows(followed: blocked, libraryArtists: libraryArtists)
    }

    /// The management entry's label mirrors 我的关注: the bare title when
    /// empty, the count badge once anything is blocked. Pure so the entry
    /// and the page header agree.
    static func blockedArtistsTitle(count: Int) -> String {
        count == 0 ? "屏蔽的歌手" : "屏蔽的歌手 · \(count)"
    }

    /// feat 216 单曲别名管理页 (YTM's library "Local tracks" family): the
    /// alias store has always been editable only through the queue row's
    /// menu — once set, an alias with no queued track had no listing and
    /// no way back, so the page exists to list and restore. The alias
    /// store is the source of truth; library titles supply the original
    /// name each row covers, empty when the track is not cached (the
    /// alias still lists — restoring is the page's own action, not data
    /// loss). Code-point sort by alias keeps the deterministic order the
    /// smoke assertions rely on (ties on identical aliases fall back to
    /// the bvid so the order stays total). Pure so the core test layer
    /// pins the listing.
    struct AliasRow: Equatable {
        let bvid: String
        let alias: String
        let originalTitle: String
    }

    static func aliasRows(aliases: [String: String], libraryTitles: [String: String]) -> [AliasRow] {
        aliases.sorted { ($0.value, $0.key) < ($1.value, $1.key) }.map { bvid, alias in
            AliasRow(bvid: bvid, alias: alias, originalTitle: libraryTitles[bvid] ?? "")
        }
    }

    /// The management entry's label mirrors 我的关注: the bare title when
    /// empty, the count badge once anything is aliased. Pure so the entry
    /// and the page header agree.
    static func aliasesTitle(count: Int) -> String {
        count == 0 ? "单曲别名" : "单曲别名 · \(count)"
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

    /// The management entry's label mirrors 单曲别名: the bare title when
    /// empty, the count badge once anything is bound. Pure so the entry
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

    /// Album share text (feat 157, the album page's sibling of the
    /// playlist share): the same numbered "title - artist" export with a
    /// 「name」 header — only the header's kind word differs, so a
    /// receiving friend reads 专辑 instead of 歌单. An empty album
    /// shares the header alone. Pure so the core test layer pins the
    /// layout next to its playlist sibling.
    static func albumShareText(name: String, rows: [(title: String, artist: String)]) -> String {
        let body = rows.enumerated().map { index, row in
            "\(index + 1). \(row.title) - \(row.artist)"
        }.joined(separator: "\n")
        return body.isEmpty ? "专辑「\(name)」" : "专辑「\(name)」\n" + body
    }

    /// Artist share text (feat 158, the artist page's sibling of the
    /// album share): the same numbered "title - artist" export with a
    /// 「name」 header — only the header's kind word differs, so a
    /// receiving friend reads 艺人 instead of 专辑. An empty artist
    /// shares the header alone. Pure so the core test layer pins the
    /// layout next to its album sibling.
    static func artistShareText(name: String, rows: [(title: String, artist: String)]) -> String {
        let body = rows.enumerated().map { index, row in
            "\(index + 1). \(row.title) - \(row.artist)"
        }.joined(separator: "\n")
        return body.isEmpty ? "艺人「\(name)」" : "艺人「\(name)」\n" + body
    }

    /// Season share text (feat 159, the season page's sibling of the
    /// artist share): the same numbered "title - artist" export with a
    /// 「name」 header — only the header's kind word differs, so a
    /// receiving friend reads 合集 instead of 艺人. An empty season
    /// shares the header alone. Pure so the core test layer pins the
    /// layout next to its artist sibling.
    static func seasonShareText(name: String, rows: [(title: String, artist: String)]) -> String {
        let body = rows.enumerated().map { index, row in
            "\(index + 1). \(row.title) - \(row.artist)"
        }.joined(separator: "\n")
        return body.isEmpty ? "合集「\(name)」" : "合集「\(name)」\n" + body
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

    /// One lyric line's share card (YTM's long-press-a-line share): the
    /// quoted line, then the track identity, then a "listen at m:ss" stamp
    /// so the recipient knows where in the song the line lands. Pure so
    /// the core test layer pins the layout. A blank line (instrumental
    /// markers) still shares — the stamp keeps the card self-explanatory.
    static func lyricShareText(line: String, track: String, artist: String, at seconds: Double) -> String {
        let stamp = clockText(seconds)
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

    /// 相似歌手 shelf (feat 220, YTM 艺人页「可能喜欢的歌手」):从本机
    /// 已有数据给一位歌手排共现榜——歌单共现(与 seed 同一张歌单的每位
    /// 歌手 +2,取先遇到的歌单名作证据文案)与同日共听(同一天也听过
    /// 的每位歌手 +1,无歌单证据时文案「同日收听」)。零网络零外部
    /// 数据源:这面 shelf 只是把用户已经在听的组合折出来。去重键与
    /// 曲库 artistIndices 同门按大小写折叠;seed 自己、屏蔽歌手与空
    /// 名一律不入榜;排序先按分降序再按名字码点升序(拉丁前 CJK,两种
    /// 词典序在这条界上一致);limit 非正防御性返回空。Pure so the core
    /// test layer pins every scoring and ordering face.
    struct SimilarArtistRow: Equatable {
        let name: String
        let score: Int
        let viaText: String
        /// 真歌单名还是「同日收听」哨兵——UI 前缀靠它分流, 不做字符串比对
        /// (歌单名撞哨兵名的歧义面)。
        let viaIsPlaylist: Bool
    }

    static func similarArtistRows(
        seed: String,
        playlists: [(name: String, artists: [String])],
        dayArtistSets: [[String]],
        blocked: Set<String>,
        limit: Int = 12
    ) -> [SimilarArtistRow] {
        let seedKey = seed.lowercased()
        struct Candidate {
            var name: String
            var score: Int
            var playlistName: String?
        }
        var byKey: [String: Candidate] = [:]
        var order: [String] = []
        func credit(_ raw: String, points: Int, playlistName: String?) {
            let key = raw.lowercased()
            guard !key.isEmpty, key != seedKey, !blocked.contains(key) else { return }
            if var existing = byKey[key] {
                existing.score += points
                if existing.playlistName == nil { existing.playlistName = playlistName }
                byKey[key] = existing
            } else {
                byKey[key] = Candidate(name: raw, score: points, playlistName: playlistName)
                order.append(key)
            }
        }
        for playlist in playlists {
            let distinct = Set(playlist.artists.map { $0.lowercased() })
            guard distinct.contains(seedKey) else { continue }
            // 一张歌单是一份证据: 同名歌手在该歌单里重复只记一次, 首见拼写留名。
            var seen = Set<String>()
            for artist in playlist.artists where !artist.lowercased().isEmpty {
                guard seen.insert(artist.lowercased()).inserted else { continue }
                credit(artist, points: 2, playlistName: playlist.name)
            }
        }
        for day in dayArtistSets {
            let distinct = Set(day.map { $0.lowercased() })
            guard distinct.contains(seedKey) else { continue }
            // 一天同样是一份证据, 同日内重复收听不叠加。
            var seen = Set<String>()
            for artist in day where !artist.lowercased().isEmpty {
                guard seen.insert(artist.lowercased()).inserted else { continue }
                credit(artist, points: 1, playlistName: nil)
            }
        }
        return order.compactMap { key -> SimilarArtistRow? in
            guard let candidate = byKey[key] else { return nil }
            return SimilarArtistRow(
                name: candidate.name,
                score: candidate.score,
                viaText: candidate.playlistName ?? "同日收听",
                viaIsPlaylist: candidate.playlistName != nil
            )
        }
        .sorted {
            if $0.score != $1.score { return $0.score > $1.score }
            return $0.name < $1.name
        }
        .prefix(limit > 0 ? limit : 0)
        .map { $0 }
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

/// feat 213 播放速度：YTM 四档 0.5/1/1.5/2。菜单是持久档位的唯一写入者，
/// 所以持久值只接受恰在清单的档位——脏输入（NaN、越界、近似值）一律
/// 回 1.0，不做就近钳制：用户没点过的档位不该从坏存储里长出来。
enum PlaybackSpeedPlan {
    static let tiers: [Double] = [0.5, 1.0, 1.5, 2.0]

    static func sanitizeTier(_ raw: Double) -> Double {
        tiers.contains(raw) ? raw : 1.0
    }

    /// hold-2x 优先于用户档位（setHoldSpeed 的临时压倒语义）；松开落回
    /// 用户档。倍率只在这里折算，调用侧不重复写三目。
    static func effectiveRate(isHoldActive: Bool, tier: Double) -> Float {
        isHoldActive ? 2.0 : Float(tier)
    }

    /// 菜单行文案：整值档位不带小数（1x 而非 1.0x）。只吃 sanitize 过
    /// 的档位——NaN 的形状不在此契约内。
    static func tierLabel(_ tier: Double) -> String {
        tier == tier.rounded() ? "\(Int(tier))x" : "\(tier)x"
    }
}
/// feat 239 订阅 UP主新投稿的增量计算：上次见底集对照本轮 pubdate 行，
/// 不在 seen 的 bvid 即新增。首拍（seen 空）只登记不通知——检查轮第一
/// 次跑不该把历史投稿全当新鲜（未读水位语义）。updatedSeen 取本轮行的
/// bvid 前缀快照，行序=接口 pubdate 序，不重排。
struct ArtistNewPostDelta: Equatable {
    let newPosts: [BiliSearchItem]
    let updatedSeen: [String]
}

enum ArtistNewPostPlan {
    /// 登记水位上限：检查轮只拉一页（约 30 行），50 富余两轮快照量，
    /// 防无界增长。
    static let seenCapacity = 50

    static func delta(seen: Set<String>, rows: [BiliSearchItem]) -> ArtistNewPostDelta {
        let watermark = rows.prefix(seenCapacity).map(\.bvid)
        guard !seen.isEmpty else {
            return ArtistNewPostDelta(newPosts: [], updatedSeen: watermark)
        }
        return ArtistNewPostDelta(newPosts: rows.filter { !seen.contains($0.bvid) },
                                  updatedSeen: watermark)
    }
}

/// feat 240 订阅新投稿通知点按直达: 系统通知的 userInfo 只携带艺人名
/// 与 mid, 解析是纯函数住 core 车道 (钉测同域 artistNewPostChecks);
/// 运行时壳 (deliver/consumePending/delegate) 引 App 侧类型, 住
/// QuickActions 同族 extension。
enum NewPostTapRoute {
    static let nameKey = "newPostArtistName"
    static let midKey = "newPostArtistMid"

    /// 形状容差: 名字缺失或空一律 nil (点按无落点, 静默——通知是增强
    /// 面); mid 兼容 NSNumber (直投) 与字符串 (userInfo 序列化漂移) 双
    /// 形状, 垃圾串归 nil mid 保留名字——落点的 self-resolve 腿可按名
    /// 字补齐, 绝不猜 0。
    static func parse(_ userInfo: [AnyHashable: Any]?) -> (name: String, mid: UInt64?)? {
        guard let name = userInfo?[nameKey] as? String, !name.isEmpty else { return nil }
        let mid: UInt64?
        if let n = userInfo?[midKey] as? NSNumber {
            mid = n.uint64Value
        } else if let s = userInfo?[midKey] as? String {
            mid = UInt64(s)
        } else {
            mid = nil
        }
        return (name, mid)
    }
}
