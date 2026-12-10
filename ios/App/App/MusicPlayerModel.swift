import SwiftUI
import AVFoundation
import ActivityKit
import MediaPlayer
import UIKit
import Observation
import Combine
import CoreImage.CIFilterBuiltins
import Network

/// Root navigation tabs (YTM's bottom tab bar: 首页/搜索/曲库, 图4). The
/// old library/search sheets became tabs; the original presenting flags
/// survive as computed bridges so the smoke harness, menus, quick actions
/// and widget commands keep driving the same flags untouched.
enum MusicTab: Hashable {
    case home, search, library
}

@MainActor @Observable
final class MusicPlayerModel {
    enum PlaybackMode: String, CaseIterable, Identifiable {
        case audio = "Song"
        case video = "Video"
        var id: String { rawValue }
    }

    var track = DemoTrack.bilibiliSample
    var mode: PlaybackMode = .audio {
        didSet {
            // 88: a zoomed frame belongs to the video stage only —
            // leaving video mode folds the zoom back to the natural size.
            if case .audio = mode, videoZoom != 1.0 { videoZoom = 1.0 }
        }
    }
    // Keep time updates from invalidating views observing only transport state or lyrics.
    @ObservationIgnored private var playbackState = PlaybackState(
        duration: DemoTrack.bilibiliSample.duration,
        lyricTimes: DemoTrack.bilibiliSample.lyrics.map(\.seconds)
    ) {
        didSet {
            if progress != playbackState.progress { progress = playbackState.progress }
            if isPlaying != playbackState.isPlaying { isPlaying = playbackState.isPlaying }
            if duration != playbackState.duration { duration = playbackState.duration }
            if currentLyricIndex != playbackState.lyricIndex { currentLyricIndex = playbackState.lyricIndex }
            if lyricOffset != playbackState.lyricOffset { lyricOffset = playbackState.lyricOffset }
        }
    }
    private(set) var progress: Double = 0
    private(set) var isPlaying = false
    private(set) var duration = DemoTrack.bilibiliSample.duration
    private(set) var currentLyricIndex = 0
    private var lyricOffset: Double = 0
    var isLyricsPresented = false
    var isQueuePresented = false
    /// feat 100: 歌词面统一真源 — worker 种子歌词优先, 空则回落 B站 CC
    /// 字幕行。LyricsView 的 ForEach 与 active-line 都吃这一份, 行序与
    /// 时间轴天然同源(adoptSubtitleLyrics 重挂的就是同一数组的时间戳)。
    var lyricsFace: [LyricLine] { track.lyrics.isEmpty ? subtitleLyrics : track.lyrics }
    /// Root tab selection (YTM bottom tab bar, 图4).
    var selectedTab: MusicTab = .home
    /// feat 99 (YTM's real home): which surface the 首页 tab shows.
    /// true = the full player column (the pre-99 home tab), false = the
    /// YTM home feed (快乐开始 tiles + shelves). Cold boot lands on the
    /// feed like YTM; the smoke tour's boot captures ride the harness
    /// presenting the player before its first marker. The flag survives
    /// tab switches — search/library are siblings of the player surface,
    /// not replacements, so returning to 首页 re-reveals whatever was up.
    var isPlayerPresented = false
    /// The Songs library presenting flag — now the root 曲库 tab. The
    /// guarded setter keeps "dismiss" from yanking the user off a tab
    /// they are not on (probe restore order runs flags in sequence).
    var isLibraryPresented: Bool {
        get { selectedTab == .library }
        set { if newValue { selectedTab = .library } else if selectedTab == .library { selectedTab = .home } }
    }
    /// The History page (YTM's History) presenting flag: a sheet over the
    /// library, entered from the library's 播放历史 row.
    var isHistoryPresented = false
    /// The 稍后听 page (YTM's Listen Later) presenting flag: a sheet over
    /// the library, entered from the library's 稍后听 row — same shape as
    /// the History flag above.
    var isListenLaterPresented = false
    /// The 收藏夹导入 sheet (feat 65, no YTM counterpart): a sheet over
    /// the library, entered from the library's 导入收藏夹 row — same
    /// shape as the History flag above.
    var isFavImportPresented = false
    /// The 喜欢的歌曲 page (YTM's Likes playlist): a sheet over the
    /// library, entered from the library's 喜欢的歌曲 row — same shape as
    /// the Listen Later flag above.
    var isLikedPresented = false
    /// The library artists browse sheet (YTM's Library → Artists tab, feat
    /// 78): a sheet over the library, entered from the library's 艺人 row —
    /// the artistGroups rows over the queue resolved to ArtistDetailView.
    var isLibraryArtistsPresented = false
    /// The library albums browse sheet (YTM's Library → Albums tab, feat
    /// 78): the albums sibling of the artists flag above.
    var isLibraryAlbumsPresented = false
    /// 31-playlist-select's harness-only detail sheet: the root presents
    /// PlaylistDetailView directly (the library sheet's own detail state is
    /// unreachable from the probe, and the smoke chain's tail surface is
    /// clean, so a root sheet needs no stacking).
    var isPlaylistDetailHarnessPresented = false
    /// The append actions' transient confirmation (YTM's add-to-queue
    /// snackbar): the root view renders it, and the player retires it
    /// itself so no page owns a dismissal timer.
    var appendToast: String?

    /// The fullscreen overlay's comments for the current video.
    var danmaku: [Danmaku] = []

    /// feat 57 CC 字幕: the fullscreen caption overlay's cues for the
    /// current video, and the persisted on/off switch (YTM shows captions
    /// by default once an archive carries them).
    var subtitleCues: [SubtitleCue] = []
    /// feat 100: B站 CC/AI 字幕生成的歌词行(worker 种子歌词为空时的兜底
    /// 歌词面); 会话态, 曲目切换即清。只在此 bvid 的种子歌词为空时填充。
    private(set) var subtitleLyrics: [LyricLine] = []
    private(set) var isSubtitlesOn = UserDefaults.standard.object(forKey: "subtitle_cc_on") as? Bool ?? true

    /// Shows the confirmation and retires it two seconds later. The
    /// identity check keeps a slow clear from eating a newer toast.
    func showAppendToast(_ text: String) async {
        appendToast = text
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        if appendToast == text { appendToast = nil }
    }

    var playbackSpeed: Double = 1.0

    /// The 倍速 menu's pick: stores the rate and reasserts it on whatever
    /// is sounding right now, so a mid-song change takes immediately. A
    /// paused player only stores — applying would unpause it. The choice
    /// is persisted so the next launch opens at the same rate.
    func setPlaybackSpeed(_ speed: Double) {
        playbackSpeed = speed
        LocalPlaybackModeStore.save(speed: speed)
        if isPlaying, activePlayer.currentItem != nil { activePlayer.rate = Float(speed) }
        updateNowPlaying()
        note("speed \(PlaybackState.playbackSpeedLabel(speed))")
    }

    /// Press-and-hold 2x (YouTube Music's hold gesture): a temporary rate
    /// while the thumb is down. Release restores the persisted pick, so a
    /// hold never rewrites the 倍速 menu's choice. No rate change while
    /// paused — applying would have no sound to speed up anyway.
    private(set) var isHoldSpeedActive = false
    func setHoldSpeed(on: Bool) {
        guard on != isHoldSpeedActive, activePlayer.currentItem != nil else { return }
        isHoldSpeedActive = on
        let rate = on ? 2.0 : playbackSpeed
        if isPlaying { activePlayer.rate = Float(rate) }
        updateNowPlaying()
        note("hold speed \(on ? "on" : "off")")
    }

    /// 86's brightness drag (Bilibili's 左半纵向滑动): dragging up/down
    /// over the video cover's left half moves the screen brightness while
    /// the finger is down. The anchor is the screen's actual brightness at
    /// drag start — the system owns brightness between launches, so the
    /// app mirrors it live instead of persisting its own drifting copy.
    /// A failed gate never starts the drag, keeping 73's horizontal skip
    /// untouched; once started, the stroke keeps adjusting until release
    /// even if the finger drifts sideways.
    private(set) var isBrightnessAdjusting = false
    private(set) var screenBrightness: Double = 0.5
    private var brightnessAnchor: Double = 0.5

    func applyBrightnessDrag(gateActive: Bool, translationY: Double, containerHeight: Double) {
        if !isBrightnessAdjusting {
            guard gateActive, !isVolumeAdjusting else { return }
            isBrightnessAdjusting = true
            brightnessAnchor = Double(UIScreen.main.brightness)
            note("brightness drag started")
        }
        screenBrightness = PlaybackState.brightnessDragTarget(anchor: brightnessAnchor, translationY: translationY, containerHeight: containerHeight)
        UIScreen.main.brightness = CGFloat(screenBrightness)
    }

    func endBrightnessDrag() {
        guard isBrightnessAdjusting else { return }
        isBrightnessAdjusting = false
        note("brightness at \(Int(screenBrightness * 100))%")
    }

    /// 87's volume drag (Bilibili's 右半纵向滑动): dragging up/down over
    /// the video cover's right half moves the playback volume while the
    /// finger is down. The anchor is the persisted user volume at drag
    /// start, and every event writes the model's `volume` property — its
    /// didSet persists to LocalVolumeStore and syncs both players, the
    /// same write the volume slider makes; an active sleep-fade or
    /// crossfade ramp self-heals on its next absolute-value tick. A
    /// failed gate never starts the drag, keeping 73's horizontal skip
    /// untouched; once started, the stroke keeps adjusting until release
    /// even if the finger drifts. The start guards are mutually exclusive
    /// with the brightness drag's — a brightness stroke drifting across
    /// the midline never starts volume, and a volume stroke drifting left
    /// never starts brightness, so one stroke answers exactly one owner.
    private(set) var isVolumeAdjusting = false
    private var volumeAnchor: Double = 1.0

    func applyVolumeDrag(gateActive: Bool, translationY: Double, containerHeight: Double) {
        if !isVolumeAdjusting {
            guard gateActive, !isBrightnessAdjusting else { return }
            isVolumeAdjusting = true
            volumeAnchor = Double(volume)
            note("volume drag started")
        }
        volume = Float(PlaybackState.volumeDragTarget(anchor: volumeAnchor, translationY: translationY, containerHeight: containerHeight))
    }

    func endVolumeDrag() {
        guard isVolumeAdjusting else { return }
        isVolumeAdjusting = false
        note("volume at \(Int(volume * 100))%")
    }

    /// 88's pinch-to-zoom (Bilibili's 双指缩放画面): pinching the video
    /// stage scales the frame between 1x and 3x. The anchor is the zoom
    /// at stroke start, and every event multiplies it by the gesture's
    /// cumulative magnification through the clamped core function. The
    /// zoom persists after release — Bilibili keeps a zoomed frame while
    /// you watch — until the mode leaves video, where the didSet on
    /// `mode` folds it back to the natural size. A first event of exactly
    /// 1.0 (the gesture's resting value) never starts the stroke, and
    /// outside video mode the pinch is inert.
    private(set) var isVideoZooming = false
    private(set) var videoZoom: Double = 1.0
    private var videoZoomAnchor: Double = 1.0

    func applyVideoZoom(magnification: Double) {
        if !isVideoZooming {
            guard mode == .video, magnification != 1 else { return }
            isVideoZooming = true
            videoZoomAnchor = videoZoom
            note("video zoom started")
        }
        videoZoom = PlaybackState.videoZoomClamped(anchor: videoZoomAnchor, magnification: magnification)
    }

    func endVideoZoom() {
        guard isVideoZooming else { return }
        isVideoZooming = false
        note("video zoom at \(Int(videoZoom * 100))%")
    }

    /// feat 71 无痕播放: session-scoped off-record flag — a fresh launch
    /// always starts recording again, so a forgotten toggle can never
    /// silently hollow out a whole day's stats. The gate inside recordPlay
    /// reads `IncognitoGate`, which stops the tally, the history row and
    /// the server report together; nothing is back-filled when the mode
    /// turns off, and the pending-plays outbox keeps flushing reports that
    /// were parked before the toggle (those starts predate the request).
    private(set) var isIncognitoOn = false
    func setIncognitoPlayback(_ on: Bool) {
        guard on != isIncognitoOn else { return }
        isIncognitoOn = on
        note("incognito \(on ? "on" : "off")")
    }

    /// Downloads management (YouTube Music's downloads page): one sheet
    /// listing every cached track with per-row removal.
    var isCacheManagerPresented = false
    /// 歌曲分享卡片 (Apple Music 风格的封面图卡): 菜单入口置位, sheet
    /// 预览 ImageRenderer 渲好的卡再 ShareLink 出去。
    var isShareCardPresented = false
    /// 我的回顾 (YouTube Music's Recap): 菜单入口置位, sheet 读纯
    /// ListenStats 聚合渲染三张数字卡与 Top 曲目。
    var isRecapPresented = false
    /// 56-nerdstats 播放诊断 (YTM ⋮ → Stats for nerds): 菜单入口置位,
    /// sheet 渲染 model 组装好的引擎状态行列表。
    var isNerdStatsPresented = false
    /// 回顾分享卡片: RecapSheet 内的分享入口置位, sheet 把同一组
    /// ListenStats 聚合渲成 390×520 分享图再 ShareLink 出去。
    var isRecapSharePresented = false
    /// 歌词分享卡片 (YTM 的 share-lyrics): LyricsView 的工具行入口置位,
    /// sheet 把当前行窗口渲成 390×520 分享图再 ShareLink 出去。
    var isLyricCardPresented = false
    /// Playback modes the transport row drives: shuffle picks a random
    /// neighbor, repeat cycles off → all → one like Apple Music.
    var repeatMode: RepeatMode = .all
    var isShuffle = false
    /// 自动连播 (YouTube Music's Start radio): when repeat-off reaches the
    /// queue end, related videos extend the queue and playback rolls on.
    private(set) var isRadioOn = false
    /// The bvids the radio extension appended, so a catalog refresh can
    /// re-attach them instead of evaporating the whole rail.
    private var radioBvids: Set<String> = []
    /// Lyrics font scale (LyricScale.steps), persisted like the quality.
    var lyricScale: Double = 1.0
    /// 外观 choice (LocalColorSchemeStore.Option), loaded with the other
    /// persisted prefs; the home root maps it to a live ColorScheme.
    var appearance: LocalColorSchemeStore.Option = .dark
    /// App-level loudness (0...1) applied to both players, styled like the
    /// volume slider YouTube Music sits under the transport controls. The
    /// choice persists across launches (YouTube Music remembers it too).
    var volume: Float = 1.0 {
        didSet {
            let clamped = min(max(volume, 0), 1)
            if clamped != volume { volume = clamped }
            LocalVolumeStore.save(Double(clamped))
            syncPlayerVolume(factor: 1)
        }
    }
    /// feat 59 响度均衡开关 (settings Toggle, LocalLoudnessPrefStore 持久化,
    /// 默认关)。切换时当前曲增益立即重算经咽喉重写。
    private(set) var isLoudnessNormalizationOn = LocalLoudnessPrefStore.isOn()
    /// 当前播放曲目的线性归一化增益: 测得→目标−实测 钳 ±12dB 换算, 未测/
    /// 关闭恒 1。不持久化——换曲时 prepareTrack/adoptAutoAdvance 从
    /// LocalLoudnessStore 重算, 启动首曲同路。
    private(set) var loudnessAmp: Float = 1.0
    private(set) var queue: [DemoTrack] = [.bilibiliSample] {
        didSet {
            // The Up Next queue persists on every mutation, so an offline
            // relaunch reopens the last session's queue. The catalog refresh
            // overwrites it on healthy online starts.
            guard !queue.isEmpty else { return }
            LocalQueueStore.save(tracks: queue, index: queueIndex)
        }
    }
    private(set) var queueIndex = 0 {
        didSet {
            LocalQueueStore.saveIndex(queueIndex)
        }
    }
    /// Per-track play tally driving the UI. Seeded from the local UserDefaults
    /// counter, refreshed on every play, and filled in from the catalog's
    /// server-side play_count so a fresh device still shows history.
    private(set) var playCounts: [String: Int] = [:]
    var elapsedSeconds: Double { progress * duration }
    /// feat 53 进度条缓冲段: the active item's loaded ranges compressed
    /// into (start, end) second pairs and fed through the core ratio.
    /// AVPlayer isn't @Observable, so the bar refreshes on the 0.5s sync
    /// tick's progress writes instead of its own KVO — 0.5s granularity
    /// is exactly how the system scrubber reads anyway.
    var bufferedProgress: Double {
        // The harness lane pins the bar width directly (the no-stream
        // contract); production always sees nil and reads the live ranges.
        if let pinned = harnessBufferedOverride { return pinned }
        let ranges = activePlayer.currentItem?.loadedTimeRanges.map { range -> (Double, Double) in
            let r = range.timeRangeValue
            return (r.start.seconds, r.start.seconds + r.duration.seconds)
        } ?? []
        return PlaybackState.bufferedFraction(ranges: ranges, duration: duration)
    }
    /// 56-nerdstats 诊断行 (YTM "Stats for nerds" 的等宽行列表): 组装走
    /// model 是因为 AVPlayer 对与资产 URL 都私有在这层, 视图只渲染文本。
    /// Assembled on read (not cached) so the sheet shows the live engine
    /// state at present time, same spirit as bufferedProgress above.
    var nerdDiagnosticLines: [String] {
        var lines: [String] = []
        lines.append("曲目 \(track.title)")
        let assetURL = (activePlayer.currentItem?.asset as? AVURLAsset)?.url
        let host = assetURL?.host ?? "未挂流"
        lines.append("源 \(host)")
        // The loopback proxy host means the stream rides StreamProxy's
        // header-injection lane; anything else hits the CDN directly.
        lines.append("挂载 \(host == "127.0.0.1" ? "本地代理" : host == "未挂流" ? "未挂流" : "直连")")
        lines.append("音质 \(BilibiliStreamResolver.qualityLabel(for: preferredAudioQuality) ?? "默认")")
        let ranges = activePlayer.currentItem?.loadedTimeRanges.map { range -> (Double, Double) in
            let r = range.timeRangeValue
            return (r.start.seconds, r.start.seconds + r.duration.seconds)
        } ?? []
        let bufferedEnd = ranges.max(by: { $0.1 < $1.1 })?.1
        let now = elapsedSeconds
        let health = PlaybackState.nerdBufferHealth(now: now, bufferedEnd: bufferedEnd, duration: playbackState.duration)
        lines.append(String(format: "缓冲 %.1fs", health))
        let statusName = isBuffering ? "缓冲中" : Self.controlStatusName(activePlayer.timeControlStatus)
        lines.append("状态 \(statusName)")
        lines.append("视频 \(isVideoPlaybackOn ? "开" : "关") · 数据节省 \(isDataSaverOn ? "开" : "关")")
        lines.append(String(format: "位置 %.0f/%.0f 秒", now, playbackState.duration))
        return lines
    }
    let audioPlayer: AVQueuePlayer
    let videoPlayer: AVPlayer
    /// Newest-first diagnostics lines shown on the player screen; keeps a
    /// failing build debuggable without Xcode attached.
    var diagnostics = "boot"
    private let catalog = MusicCatalog()
    private var watchers: Set<AnyCancellable> = []
    private var itemWatchers: [String: Set<AnyCancellable>] = [:]
    /// append item(队列预挂曲)的独立失败监听,键 = item 的
    /// ObjectIdentifier。摘除点(ended 消费/failed 摘除/视频挂载接管)
    /// 顺带清条目;键值复用最多误清一条可重建的订阅,无行为害。
    private var appendWatchers: [ObjectIdentifier: AnyCancellable] = [:]
    /// 阶段2无缝切曲底座: item→曲身登记表。AVPlayerItem 是引用类型, 以
    /// ObjectIdentifier 为主键映射回 DemoTrack — proxy URL 不可反查(CDN
    /// upgcxcode 路径不含 bvid/cid), ended/status 回调靠查表识别曲身。
    /// 卸载不清理条目: 挂载间隙的回调仍要能识别旧曲; 键随 item 释放失活
    /// (地址复用风险可接受, 表只喂诊断与阶段2守卫)。
    private var itemTracks: [ObjectIdentifier: DemoTrack] = [:]
    private var backups: [String: [URL]] = [:]
    private var trackSelection = UUID()
    private var streamRequest: UUID?
    private let didRestoreQueue: Bool

    init() {
        let restored = LocalQueueStore.queue()
        didRestoreQueue = restored?.isEmpty == false
        audioPlayer = AVQueuePlayer()
        videoPlayer = AVPlayer()
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        installLockScreenControls()
        observeAudioSessionInterruptions()
        playCounts = LocalPlayCounter.counts()
        localPlayCounts = playCounts
        likedBvids = LocalLikeStore.liked()
        dislikedBvids = LocalDislikeStore.disliked()
        trackAliases = LocalAliasStore.all()
        playlistCovers = LocalPlaylistCoverStore.all()
        blockedArtists = LocalBlockedArtistStore.blockedArtists()
        followedArtists = LocalFollowedArtistStore.followedArtists()
        danmakuKeywords = LocalDanmakuKeywordStore.keywords()
        recentBvids = LocalPlayHistory.recentBvids()
        listenLaterBvids = LocalListenLater.entries()
        isWatchHistoryPaused = LocalPlayHistory.isPaused()
        reloadRadioSeeds()
        preferredVideoQuality = LocalQualityStore.quality()
        preferredAudioQuality = LocalAudioQualityStore.quality()
        isRadioOn = LocalRadioStore.isOn()
        repeatMode = LocalPlaybackModeStore.repeatMode()
        isShuffle = LocalPlaybackModeStore.isShuffleOn()
        playbackSpeed = LocalPlaybackModeStore.playbackSpeed()
        if let savedVolume = LocalVolumeStore.volume() { volume = Float(savedVolume) }
        lyricScale = LocalLyricScaleStore.scale() ?? 1.0
        appearance = LocalColorSchemeStore.option()
        playlists = LocalPlaylistStore.playlists()
        isPrecacheWifiOnly = LocalPrecacheStore.wifiOnly()
        isDataSaverOn = LocalDataSaverStore.isOn()
        isVideoPlaybackOn = LocalVideoPlaybackStore.isOn()
        crossfadeSeconds = LocalCrossfadeStore.seconds()
        startNetworkMonitor()
        // Session queue restore: an offline relaunch opens with the previous
        // Up Next instead of the lone sample; a healthy catalog refresh
        // replaces this queue moments later (it stays authoritative online).
        if let restored, !restored.isEmpty {
            let savedIndex = LocalQueueStore.index() ?? 0
            queue = restored
            queueIndex = restored.indices.contains(savedIndex) ? savedIndex : 0
        }
        refreshCacheStats()
        prepareTrack(queue[queueIndex])
        for (label, player) in [("audio", audioPlayer), ("video", videoPlayer)] {
            player.publisher(for: \.timeControlStatus).receive(on: DispatchQueue.main).sink { [weak self, weak player] status in
                guard let player, player.timeControlStatus == status else { return }
                guard let self else { return }
                if self.activePlayer === player { self.isBuffering = status == .waitingToPlayAtSpecifiedRate }
                self.note("\(label) ctl=\(Self.controlStatusName(status))")
            }.store(in: &watchers)
        }
        // The reliable end-of-track signal: payload duration and the real
        // stream length can disagree by fractions of a second, and a progress
        // poll that never reaches 1.0 silently kills repeat and auto-advance.
        NotificationCenter.default.publisher(for: .AVPlayerItemDidPlayToEndTime)
            .sink { [weak self] notification in
                guard let item = notification.object as? AVPlayerItem else { return }
                Task { @MainActor in
                    guard let self else { return }
                    guard self.isPlaying, item === self.activePlayer.currentItem else {
                        // 双兼容分支: 自动 advance 先行于通知。currentItem 已是
                        // append 的下一曲(登记表可识别且仍在 UI 旧曲位), UI 直接
                        // adopt — 不重挂不 pause。currentItem 查表失败(unmapped/
                        // 不在 queue)保持钉测 note 原样观测。
                        if self.isPlaying, item !== self.activePlayer.currentItem,
                           let cur = self.activePlayer.currentItem,
                           let mapped = self.itemTracks[ObjectIdentifier(cur)],
                           let index = self.queue.firstIndex(where: { $0.bvid == mapped.bvid && $0.cid == mapped.cid }),
                           self.queue.indices.contains(index), index != self.queueIndex {
                            self.note("ended race, adopting \(mapped.bvid)")
                            self.adoptAutoAdvance(at: index)
                        } else if self.isPlaying, item !== self.activePlayer.currentItem {
                            let ended = self.itemTracks[ObjectIdentifier(item)]?.bvid ?? "unmapped"
                            let cur = self.activePlayer.currentItem.flatMap { self.itemTracks[ObjectIdentifier($0)]?.bvid } ?? "nil"
                            self.note("ended race ended=\(ended) cur=\(cur)")
                        }
                        return
                    }
                    // 通知先到: 队列里有 append 的下一曲且未 arm stop-after 时,
                    // 摘除播完 item 让 next 顶上, UI 走 adopt — 不依赖 AVQueuePlayer
                    // 的自发 advance, 也不走 handleTrackEnd 的重挂路径。
                    if item === self.audioPlayer.currentItem, self.audioPlayer.items().count > 1,
                       !self.isStopAfterTrackArmed, let next = self.upcomingIndex, next != self.queueIndex {
                        self.appendWatchers[ObjectIdentifier(item)] = nil
                        self.audioPlayer.remove(item)
                        self.note("item ended, adopting queued next")
                        self.adoptAutoAdvance(at: next)
                        return
                    }
                    self.note("item ended")
                    self.handleTrackEnd()
                }
            }.store(in: &watchers)
    }

    /// Prepends a timestamped diagnostics line, keeping the overlay bounded.
    /// Internal so the harness probe views (LyricsView.onAppear) can also
    /// report through the overlay: stdout capture has been flaky (ipa-62),
    /// the diagnostics bar is the reliable evidence channel.
    func note(_ text: String) {
        let stamp = Int(Date().timeIntervalSince1970) % 1000
        let previous = diagnostics.split(separator: "\n").prefix(4)
        diagnostics = "\(stamp)s \(text)" + (previous.isEmpty ? "" : "\n" + previous.joined(separator: "\n"))
    }

    /// Test-only entry for the queue capture: closes the lyrics sheet first
    /// (two sheets cannot share the root presentation context), then opens
    /// the queue once the dismissal has settled, mirroring the lyrics
    /// entry's flag check so a stuck presentation shows up in evidence.
    func harnessOpenQueue() {
        note("queue sheet requested")
        isLyricsPresented = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            guard let self else { return }
            isQueuePresented = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                let up = self.isQueuePresented == true
                print("HARNESS queue flag check: up=\(up) obj=\(ObjectIdentifier(self))"); fflush(stdout)
            }
        }
    }

    /// Test-only: asks the queue sheet to scroll to the 最近播放 history
    /// block before the 04 marker, so the smoke capture shows the
    /// 今天/昨天/本周/更早 grouping instead of the queue top. The QueueView
    /// observes this flag and scrolls through its own proxy.
    var harnessScrollHistory = false

    /// Test-only entry driving the flag above from the smoke chain. Seeds
    /// the history store first (line 385's resume prefers a played bvid, and
    /// the 04-queue capture needs the 最近播放 block non-empty), then flags
    /// the scroll.
    func harnessScrollToHistory() {
        harnessSeedHistory()
        note("history scroll requested")
        harnessScrollHistory = true
    }

    /// Test-only: asks the re-presented queue sheet to open in its search
    /// filter state — a query plus a selected 版本 chip — so the sixth
    /// smoke capture proves the version chips and their narrowed subset.
    /// The QueueView reads the flag at onAppear (the same contract as
    /// harnessScrollHistory: no post-presentation state change).
    var harnessQueueFilter = false

    /// Test-only entry for the sixth capture: flags the filter, closes the
    /// queue sheet if it is still up under the dismissed fullscreen cover
    /// (a stale presentation would swallow the re-present as a no-op and
    /// onAppear would never fire), then reuses the queue presentation flow.
    func harnessOpenFilteredQueue() {
        harnessQueueFilter = true
        isQueuePresented = false
        harnessOpenQueue()
    }

    /// 搜索页 presenting flag（YTM top bar 的放大镜）— 现在是根 搜索 tab，
    /// 桥到 selectedTab；harness 注入闭包依旧驱动同一个旗。
    var isSearchPresented: Bool {
        get { selectedTab == .search }
        set { if newValue { selectedTab = .search } else if selectedTab == .search { selectedTab = .home } }
    }

    /// Test-only: the seventh capture seeds a real query, so the smoke
    /// shot shows the wbi-signed result list rather than the empty state.
    /// The search view reads this at onAppear (the same contract as
    /// harnessQueueFilter: state exists before the sheet presents).
    var harnessSearchQuery: String?

    /// Test-only entry for the seventh capture: the queue sheet closes
    /// first (one presentation context at the root), then the search sheet
    /// presents with the seed waiting at onAppear.
    func harnessOpenSearch() {
        note("search sheet requested")
        isQueuePresented = false
        // Seed before the sheet presents: onAppear must see it (the
        // harnessQueueFilter contract). A query this common keeps the
        // capture deterministic on CI.
        harnessSearchQuery = "周杰伦"
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            self?.isSearchPresented = true
        }
    }

    /// Test-only: the search view parks its decoded hits here so the eighth
    /// capture can drive the production enqueue path from the model — the
    /// view's own + button is unreachable from the harness.
    var harnessSearchResults: [BiliSearchItem]?

    /// Test-only: 53-buffered-bar's buffered-bar width override (nil reads
    /// the live AVPlayer as always). The bar's fraction arithmetic is
    /// core-pinned via bufferedFraction, so the smoke capture only needs to
    /// prove the ScrubSlider renders the trailing capsule at the modeled
    /// width — pinning that through a real stream was the lane's one
    /// production playSearchResult mount, and under the CI CDN gauntlet a
    /// failed resolve left the failure surface contaminating every later
    /// window (run 47819551512: 53/55/56 black, 57 the bare player). The
    /// no-stream contract from harnessShowSampleHead: mirror only the
    /// presentation side.
    var harnessBufferedOverride: Double?

    /// Test-only: the History page's onAppear reads this into its local
    /// search query (the 06-queue-filter pattern — the probe can't type
    /// into the presented sheet, so it arms the flag before presenting).
    /// The history-search probe clears it during the net-zero restore.
    var harnessHistorySearchQuery: String?

    /// Test-only: 31-playlist-select's drill pair. The probe names the
    /// seeded playlist and arms the drill before the harness sheet
    /// presents; PlaylistDetailView's onAppear consumes the drill into
    /// 多选 with the first two rows checked (the probe can't reach the
    /// detail view's local selection state).
    var harnessPlaylistDetailName = ""
    var harnessPlaylistSelectDrill = false
    /// 85-description's test-only drill: the probe arms the flag while the
    /// detail sheet presents; PlaylistDetailView's onAppear consumes it by
    /// pre-filling the draft and raising 编辑描述 (the probe can't reach the
    /// view's local alert state).
    var harnessPlaylistDescriptionDrill = false
    /// 60-library-multiselect's test-only drill: LibraryView's onAppear
    /// consumes the drill into 多选 with the first two visible rows checked
    /// (the probe can't reach the view's local selection state).
    var harnessLibrarySelectDrill = false
    /// 72-queue-multiselect's test-only drill: QueueView's onAppear consumes
    /// the drill into 多选 with the first two queue rows checked (same
    /// reachability limit as the library drill — the selection lives on the
    /// sheet's local state).
    var harnessQueueSelectDrill = false

    /// Test-only entry for the eighth capture: enqueue the first search hit
    /// through appendSearchResult (the real bvid→pagelist→cid→queue chain)
    /// and report the queue verdict on stdout, where the smoke console and
    /// CI can correlate it with the 08-enqueue screenshot's checkmark.
    func harnessEnqueueSearchHit() {
        note("search-hit enqueue requested")
        guard let hit = harnessSearchResults?.first else {
            print("HARNESS enqueue: no search results parked"); fflush(stdout)
            return
        }
        Task { [weak self] in
            guard let self else { return }
            await appendSearchResult(hit)
            let queued = queue.contains(where: { $0.bvid == hit.bvid })
            print("HARNESS enqueue verdict: queued=\(queued) bvid=\(hit.bvid) queueCount=\(queue.count)"); fflush(stdout)
            note("search-hit \(queued ? "queued" : "missed") \(hit.bvid)")
        }
    }

    /// Test-only entry for the ninth capture: dismisses the search sheet
    /// and plays the parked first hit through playSearchResult (the row-tap
    /// semantics), reporting the playback verdict on stdout so the smoke
    /// console and CI can correlate it with the 09-rowplay screenshot.
    func harnessPlaySearchHit() {
        note("search-hit play requested")
        guard let hit = harnessSearchResults?.first else {
            print("HARNESS rowplay: no search results parked"); fflush(stdout)
            return
        }
        isSearchPresented = false
        Task { [weak self] in
            guard let self else { return }
            await playSearchResult(hit)
            print("HARNESS rowplay verdict: playing=\(track.bvid) index=\(queueIndex) duration=\(Int(track.duration))s"); fflush(stdout)
            note("rowplay \(track.bvid)")
        }
    }

    /// Test-only entry for smoke 22: the search/radio drills leave the queue
    /// head on a lyrics-less search track (47603161461: TRÍ KHÔN lyrics=0),
    /// so the immersive capture plants the LRC-carrying sample track at
    /// index 0. Runs inside the model because the queue setter is
    /// private(set) — the probe only sees the published reads.
    func harnessShowSampleHead() {
        queue.insert(.bilibiliSample, at: 0)
        // 47609266479 铁证: play(at:0) mounts the sample's item, and under
        // the CI CDN gauntlet it resolved to a dead stream — watchItem's
        // status subscriber burned through the backup CDNs and
        // failureAdvance auto-skipped to the first playable row (index 2),
        // with zero trackEnd prints (handleTrackEnd never ran). Any play
        // path is a gamble on the runner's WAF dice; the immersive render
        // only reads track.lyrics (LyricsView has no isPlaying dependency),
        // so mirror play's synchronous side — track + resetTimeline, no
        // stream mount, no item — and let the paused sample show its lines.
        queueIndex = 0
        track = .bilibiliSample
        resetTimeline(for: .bilibiliSample)
        print("HARNESS showSampleHead: track=\(track.title) lyrics=\(track.lyrics.count) index=\(queueIndex) count=\(queue.count)"); fflush(stdout)
    }

    /// feat 38 evidence lane (-autoIpadShot): the pane's List only renders
    /// the rows after the playing one, and a fresh launch holds a
    /// single-row queue, so 47644795990's 31-ipad-split capture showed a
    /// blank body under the pane header. Seed a multi-row queue through the
    /// same no-stream contract as harnessShowSampleHead — copies of the
    /// sample with distinct titles and bumped cids (the pane's List ids on
    /// element.cid need distinct values) — mounted paused, so the capture
    /// shows four tappable rows beside the player column.
    func harnessSeedIpadPane() {
        let base = DemoTrack.bilibiliSample
        queue = (0..<5).map { i -> DemoTrack in
            guard i > 0 else { return base }
            return DemoTrack(
                title: "样例接续 \(i)",
                // 33-block-artist needs two distinct artist names to skip;
                // every other harness probe only pins titles and counts.
                artist: i == 1 ? "接续歌手甲" : (i == 2 ? "接续歌手乙" : base.artist),
                album: base.album,
                artworkURL: base.artworkURL,
                lyrics: base.lyrics,
                bilibiliURL: base.bilibiliURL,
                bvid: base.bvid,
                cid: base.cid + UInt64(i),
                duration: base.duration,
                playCount: base.playCount,
                version: base.version,
                lyricsTranslation: base.lyricsTranslation
            )
        }
        queueIndex = 0
        track = base
        resetTimeline(for: base)
        print("HARNESS ipad pane seed: index=\(queueIndex) count=\(queue.count)"); fflush(stdout)
    }

    /// Test-only snapshot for 52-clear-played: hands the probe the pre-state
    /// queue array, cursor and sounding track as opaque values (Any?, never
    /// re-typed at capture) so the later restore can write them back
    /// untouched — same contract as harnessSeedRecap's store restore.
    func harnessSnapshotQueue() -> (rows: Any?, index: Int, track: Any?) {
        (queue, queueIndex, track)
    }

    /// Test-only queue seeding for 52-clear-played: plants a five-row queue
    /// with the cursor parked on row 2 so the played prefix is non-empty,
    /// all without mounting a stream (the smoke contract — the sounding
    /// track is untouched; the row titles stay ASCII because
    /// swiftui-cjk-minimumscalefactor drops glyphs under compression, and
    /// the capture sits in the queue sheet's toolbar chip row). The seed
    /// rides the same persisted didSet path every queue mutation uses.
    func harnessSeedQueue() {
        let base = DemoTrack.bilibiliSample
        queue = (0..<5).map { i -> DemoTrack in
            DemoTrack(
                title: "row\(i)",
                artist: base.artist,
                album: base.album,
                artworkURL: base.artworkURL,
                lyrics: base.lyrics,
                bilibiliURL: base.bilibiliURL,
                bvid: base.bvid,
                cid: base.cid + UInt64(i * 100),
                duration: base.duration,
                playCount: base.playCount,
                version: base.version,
                lyricsTranslation: base.lyricsTranslation
            )
        }
        queueIndex = 2
        print("HARNESS queue seed: index=\(queueIndex) count=\(queue.count)"); fflush(stdout)
    }

    /// Test-only queue seeding for 62-shuffle-all: plants six rows sharing
    /// the bilibiliSample's real cid — the exact identity 03-lyrics mounts
    /// successfully — so playLibraryShuffled's takeover play(at: 0) walks
    /// the same proven resolve route (a failed mount would let trackEnd's
    /// failure advance chain-jump the freshly seeded queue). Titles stay
    /// ASCII row0..row5 so the set-identity assertion has distinct members.
    func harnessSeedShuffleQueue() {
        let base = DemoTrack.bilibiliSample
        queue = (0..<6).map { i -> DemoTrack in
            DemoTrack(
                title: "row\(i)",
                artist: base.artist,
                album: base.album,
                artworkURL: base.artworkURL,
                lyrics: base.lyrics,
                bilibiliURL: base.bilibiliURL,
                bvid: base.bvid,
                cid: base.cid,
                duration: base.duration,
                playCount: base.playCount,
                version: base.version,
                lyricsTranslation: base.lyricsTranslation
            )
        }
        queueIndex = 0
        print("HARNESS shuffle queue seed: index=\(queueIndex) count=\(queue.count) cid=\(base.cid)"); fflush(stdout)
    }

    /// Test-only seed for 63-dedupe: six stream-free rows (cid=0, distinct
    /// ASCII titles) where row 2 repeats row 0's bvid — the single duplicate
    /// the 去重 plan collapses. The playing cursor parks at 0 so the
    /// surviving copy is the sounding row and the removal never touches the
    /// player; the rest of the rows carry throwaway bvids so the post-dedupe
    /// uniqueness assertion has exactly five distinct keys after the fold.
    func harnessSeedDedupeQueue() {
        let base = DemoTrack.bilibiliSample
        queue = (0..<6).map { i -> DemoTrack in
            DemoTrack(
                title: "row\(i)",
                artist: base.artist,
                album: base.album,
                artworkURL: base.artworkURL,
                lyrics: base.lyrics,
                bilibiliURL: base.bilibiliURL,
                bvid: (i == 0 || i == 2) ? base.bvid : "BVdedupe\(i)",
                cid: 0,
                duration: base.duration,
                playCount: base.playCount,
                version: base.version,
                lyricsTranslation: base.lyricsTranslation
            )
        }
        queueIndex = 0
        print("HARNESS dedupe queue seed: index=\(queueIndex) count=\(queue.count) dupAt=2"); fflush(stdout)
    }

    /// Test-only seed for 65-fav-import: three stream-free rows (cid=0)
    /// whose bvids are exactly the import items' shared keys — every
    /// resolved import row rides applyFavImport's already-queued skip, so
    /// the store half runs with zero mount legs and the queue must come
    /// out unchanged. The playing cursor parks at 0 like the dedupe seed.
    func harnessSeedFavImportQueue() {
        let base = DemoTrack.bilibiliSample
        queue = (0..<3).map { i -> DemoTrack in
            DemoTrack(
                title: "fav\(i)",
                artist: base.artist,
                album: base.album,
                artworkURL: base.artworkURL,
                lyrics: base.lyrics,
                bilibiliURL: base.bilibiliURL,
                bvid: "BVfav\(i)",
                cid: 0,
                duration: base.duration,
                playCount: base.playCount,
                version: base.version,
                lyricsTranslation: base.lyricsTranslation
            )
        }
        queueIndex = 0
        print("HARNESS fav import queue seed: index=\(queueIndex) count=\(queue.count)"); fflush(stdout)
    }

    /// Test-only reload for 65-fav-import: the probe deletes its playlist
    /// straight through LocalPlaylistStore, so the in-memory playlists need
    /// the private reload path rerun after those direct store mutations.
    func harnessRefreshPlaylists() {
        refreshPlaylists()
    }

    /// Test-only restore for 52-clear-played: writes the captured Any?
    /// pre-state back (falling back to the default queue when nothing was
    /// captured), reinstates the cursor, and re-mounts the sounding track's
    /// timeline snapshot without a play call.
    func harnessRestoreQueue(storedRows: Any?, storedIndex: Int, storedTrack: Any?) {
        if let rows = storedRows as? [DemoTrack] {
            queue = rows
        } else {
            queue = [.bilibiliSample]
        }
        queueIndex = storedIndex
        if let restored = storedTrack as? DemoTrack {
            track = restored
            resetTimeline(for: restored)
        }
        print("HARNESS queue restore: index=\(queueIndex) count=\(queue.count)"); fflush(stdout)
    }

    /// Test-only seed for 66-liked-page: three rows sharing
    /// bilibiliSample's real cid so the playLikedSongs mount leg resolves
    /// (the sample's stream is the one guaranteed playable in CI), with
    /// distinct bvids the probe likes one by one. The playing cursor parks
    /// at 0 like the fav-import seed.
    func harnessSeedLikedQueue() {
        let base = DemoTrack.bilibiliSample
        queue = (0..<3).map { i -> DemoTrack in
            DemoTrack(
                title: "like\(i)",
                artist: base.artist,
                album: base.album,
                artworkURL: base.artworkURL,
                lyrics: base.lyrics,
                bilibiliURL: base.bilibiliURL,
                bvid: "BVlike\(i)",
                cid: base.cid,
                duration: base.duration,
                playCount: base.playCount,
                version: base.version,
                lyricsTranslation: base.lyricsTranslation
            )
        }
        queueIndex = 0
        print("HARNESS liked queue seed: index=\(queueIndex) count=\(queue.count)"); fflush(stdout)
    }

    /// Test-only seed for 78-library browse: 4 rows in 2 artists x 2
    /// albums so both LibraryArtistsPage and LibraryAlbumsPage show two
    /// grouped rows. No play() is ever called in the probe, so the cids
    /// need no mount leg — they are offset per row for distinctness.
    func harnessSeedBrowseQueue() {
        let base = DemoTrack.bilibiliSample
        queue = (0..<4).map { i -> DemoTrack in
            // 显式类型注解的 let 切断闭包泛型上下文:裸尾表达式 DemoTrack(
            // ...) 与 map 重载组合把类型检查拖进指数爆炸 (CI 868:9 超时),
            // 括号分治救不了,声明式分治才是铁招。
            let artist: String = (i < 2 ? "Seed Artist One" : "Seed Artist Two")
            let album: String = (i % 2 == 0 ? "Seed Album One" : "Seed Album Two")
            return DemoTrack(
                title: "browse\(i)",
                artist: artist,
                album: album,
                artworkURL: base.artworkURL,
                lyrics: base.lyrics,
                bilibiliURL: base.bilibiliURL,
                bvid: base.bvid,
                cid: base.cid + UInt64(i),
                duration: base.duration,
                playCount: base.playCount,
                version: base.version,
                lyricsTranslation: base.lyricsTranslation
            )
        }
        queueIndex = 0
        print("HARNESS browse queue seed: index=\(queueIndex) count=\(queue.count)"); fflush(stdout)
    }

    /// Test-only defense for 66-liked-page: the like store (entries + title
    /// snapshots) persists across launches, so the probe wipes both tables
    /// and resets the mirror before seeding — cross-launch residue must not
    /// shift the order assertions.
    func harnessClearLikes() {
        LocalLikeStore.clearAll()
        likedBvids = LocalLikeStore.liked()
        print("HARNESS likes cleared: count=\(likedBvids.count)"); fflush(stdout)
    }

    /// 本地歌曲别名 (feat 67) 单一出口:别名优先,缺席回退原名。渲染点
    /// 不再各自查 store,改名后镜像刷新让所有挂着的行重求值。
    func displayName(for bvid: String, fallback: String) -> String {
        trackAliases[bvid] ?? fallback
    }

    /// 行菜单「重命名」:落盘 + 刷镜像。别名与原名相同或 trim 后空串 →
    /// 净零移除(store 语义),UI 读回原名。
    func setTrackAlias(_ alias: String, for bvid: String, original: String) {
        LocalAliasStore.setAlias(alias, for: bvid, original: original)
        trackAliases = LocalAliasStore.all()
    }

    /// 行菜单「恢复原名」:摘除别名 + 刷镜像。
    func removeTrackAlias(for bvid: String) {
        LocalAliasStore.removeAlias(for: bvid)
        trackAliases = LocalAliasStore.all()
    }

    /// Test-only: clears aliases before seeding — cross-launch residue must
    /// not shift the assertions.
    func harnessClearAliases() {
        LocalAliasStore.clearAll()
        trackAliases = LocalAliasStore.all()
        print("HARNESS aliases cleared: count=\(trackAliases.count)"); fflush(stdout)
    }

    /// 歌单自定义封面 (feat 68) 单一出口:自定义 URL 优先,缺席回退
    /// 自动拼贴(nil = 无自定义)。渲染点不各自查 store,改名迁移后
    /// 镜像刷新让行和 hero 同步重求值。
    func playlistCoverURL(for name: String) -> URL? {
        playlistCovers[name].flatMap(URL.init(string:))
    }

    /// 菜单「自定义封面」:落盘 + 刷镜像。URL 串 trim 后空 → 净零移除
    /// (store 语义),UI 读回自动拼贴。
    @discardableResult
    func setPlaylistCover(_ urlString: String, for name: String) -> String? {
        let effective = LocalPlaylistCoverStore.set(urlString, for: name)
        playlistCovers = LocalPlaylistCoverStore.all()
        note("playlist \(name) cover set")
        return effective
    }

    /// 菜单「恢复默认封面」:摘除自定义 + 刷镜像。
    func removePlaylistCover(for name: String) {
        LocalPlaylistCoverStore.remove(for: name)
        playlistCovers = LocalPlaylistCoverStore.all()
        note("playlist \(name) cover reset")
    }

    /// Test-only: clears playlist covers before seeding — cross-launch
    /// residue must not shift the assertions.
    func harnessClearPlaylistCovers() {
        LocalPlaylistCoverStore.clearAll()
        playlistCovers = LocalPlaylistCoverStore.all()
        print("HARNESS playlist covers cleared: count=\(playlistCovers.count)"); fflush(stdout)
    }

    /// Test-only entry for the smoke tour: opens the lyrics sheet from the
    /// harness and reports back through the overlay, so the 03-lyrics capture
    /// proves both that the request fired and that the flag stuck.
    func harnessPresentLyrics() {
        print("HARNESS model entry: player=\(ObjectIdentifier(self))"); fflush(stdout)
        note("lyrics sheet requested")
        isLyricsPresented = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            let up = self?.isLyricsPresented == true
            // The overlay can scroll below the fold when a later note lands
            // (ipa-61), so the flag verdict belongs on stdout too.
            print("HARNESS flag check: up=\(up) obj=\(self.map { "\(ObjectIdentifier($0))" } ?? "released")"); fflush(stdout)
            self?.note("lyrics flag=\(up ? "up" : "down")")
        }
    }

    /// Test-only entries for the 23-recap probe: the view cannot write the
    /// private(set) mirrors, so the model owns both directions. Seed writes
    /// both stores through the same paths recordPlay maintains and refreshes
    /// the mirrors from them; restore writes the captured store objects back
    /// untouched (Any?, never re-typed) and reinstates the captured mirror
    /// snapshot.
    func harnessSeedRecap(tally: [String: Int], history: [String: Double]) {
        let defaults = UserDefaults.standard
        defaults.set(tally, forKey: LocalPlayCounter.storageKey)
        defaults.set(history, forKey: LocalPlayHistory.storageKey)
        playCounts = LocalPlayCounter.counts()
        localPlayCounts = playCounts
        recentBvids = LocalPlayHistory.recentBvids()
    }

    func harnessRestoreRecap(storedTally: Any?, storedHistory: Any?,
                             mirrorCounts: [String: Int], mirrorLocal: [String: Int], mirrorRecent: [String]) {
        let defaults = UserDefaults.standard
        if let storedTally { defaults.set(storedTally, forKey: LocalPlayCounter.storageKey) }
        else { defaults.removeObject(forKey: LocalPlayCounter.storageKey) }
        if let storedHistory { defaults.set(storedHistory, forKey: LocalPlayHistory.storageKey) }
        else { defaults.removeObject(forKey: LocalPlayHistory.storageKey) }
        playCounts = mirrorCounts
        localPlayCounts = mirrorLocal
        recentBvids = mirrorRecent
    }

    /// Test-only entries for the 26-history-page probe: seeds the
    /// play-history store with caller-forged timestamps (the bucketing
    /// needs 昨天/本周/更早 entries a fresh CI install never has) and
    /// refreshes the recentBvids mirror the page's sections derive from;
    /// restore writes the captured store object back untouched and
    /// reinstates the mirror.
    func harnessSeedHistoryPage(entries: [String: Double]) {
        UserDefaults.standard.set(entries, forKey: LocalPlayHistory.storageKey)
        recentBvids = LocalPlayHistory.recentBvids()
    }

    func harnessRestoreHistoryPage(storedHistory: Any?, storedPics: Any? = nil, mirrorRecent: [String]) {
        let defaults = UserDefaults.standard
        if let storedHistory { defaults.set(storedHistory, forKey: LocalPlayHistory.storageKey) }
        else { defaults.removeObject(forKey: LocalPlayHistory.storageKey) }
        // The cover snapshot table rides the same restore (feature 30's
        // seeded orphan row writes picsKey) — absent pre-state clears it.
        if let storedPics { defaults.set(storedPics, forKey: LocalPlayHistory.picsKey) }
        else { defaults.removeObject(forKey: LocalPlayHistory.picsKey) }
        recentBvids = mirrorRecent
    }

    /// Test-only supermix seeding: writes the like store and the play
    /// tally through the same paths the UI uses, then refreshes every
    /// mirror supermixBvids reads (likes, counts, recency). Restoring is
    /// the caller's job via the saved pre-state (a like is its own
    /// inverse: toggle twice).
    func harnessSeedSupermix(likedBvid: String, tallyBvid: String, tallyCount: Int) {
        if !likedBvids.contains(likedBvid) { LocalLikeStore.toggle(likedBvid) }
        likedBvids = LocalLikeStore.liked()
        var tally = LocalPlayCounter.counts()
        tally[tallyBvid] = tallyCount
        UserDefaults.standard.set(tally, forKey: LocalPlayCounter.storageKey)
        playCounts = LocalPlayCounter.counts()
        localPlayCounts = playCounts
    }

    /// Test-only supermix restore: the view cannot write the private(set)
    /// mirrors (CI 47618376981 — probe-side raw assignment is a compile
    /// error, the same class as 7ef11eb), so the model owns the revert.
    /// The caller passes the captured pre-state: the like un-toggles only
    /// if the seed added it (a like is its own inverse), both count
    /// mirrors reinstate the saved snapshot, and the roll counter returns
    /// to zero.
    func harnessRestoreSupermix(likedBvid: String, wasLiked: Bool,
                                mirrorCounts: [String: Int], mirrorLocal: [String: Int]) {
        if !wasLiked && likedBvids.contains(likedBvid) { LocalLikeStore.toggle(likedBvid) }
        likedBvids = LocalLikeStore.liked()
        playCounts = mirrorCounts
        localPlayCounts = mirrorLocal
        supermixRolls = 0
    }

    /// Test-only entry for the smoke tour's share capture: the share chip is
    /// a SwiftUI Menu holding ShareLink, and a Menu cannot be opened
    /// programmatically — so the tour presents the same system share sheet
    /// ShareLink opens, with the same bilibili URL, on the key window's
    /// topmost view controller. The 11-share capture then freezes the
    /// sheet's URL preview.
    func harnessPresentShare() {
        note("share sheet requested")
        var topVC = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene }).first?.keyWindow?
            .rootViewController
        while let presented = topVC?.presentedViewController { topVC = presented }
        // Every hop: run 47484157154 found a bare UIViewController above the
        // search sheet that the first-level probe never showed; the full chain
        // names it if the share capture fails again.
        var chain: [String] = []
        var hop = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene }).first?.keyWindow?
            .rootViewController
        while let next = hop?.presentedViewController {
            chain.append(String(describing: type(of: next)))
            hop = next
        }
        print("HARNESS share: chain=\(chain.joined(separator: " -> ")) top=\(String(describing: type(of: topVC))) url=\(track.bilibiliURL.absoluteString)"); fflush(stdout)
        let sheet = UIActivityViewController(activityItems: [track.bilibiliURL], applicationActivities: nil)
        topVC?.present(sheet, animated: true) {
            print("HARNESS share sheet presented"); fflush(stdout)
        }
    }

    /// Test-only close for the smoke tour: after 11-share the presentation
    /// stack is root → search sheet → bare controller → share sheet, and
    /// 12-comments presents the SwiftUI comment sheet whose binding lives
    /// on the player content — it cannot present while ANY sheet is up, so
    /// one dismissal is not enough (run 47486005576: dismissing the top
    /// removed the share sheet and left the search sheet holding the
    /// window, and the present was silently refused). Drains the whole
    /// stack instead, one animated dismissal per layer; each completion
    /// gates the next, so no layer can race or shadow the drain, and the
    /// harness's present only fires once root has nothing presented.
    func harnessDismissTop(completion: (() -> Void)? = nil) {
        func walk() -> UIViewController? {
            var topVC = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene }).first?.keyWindow?
                .rootViewController
            while let presented = topVC?.presentedViewController { topVC = presented }
            return topVC
        }
        func drain(_ remaining: Int) {
            guard remaining > 0, let root = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene }).first?.keyWindow?
                .rootViewController, root.presentedViewController != nil else {
                print("HARNESS dismiss drained"); fflush(stdout)
                completion?()
                return
            }
            let topVC = walk()
            print("HARNESS dismiss: top=\(String(describing: type(of: topVC)))"); fflush(stdout)
            topVC?.dismiss(animated: true) {
                print("HARNESS dismiss top done"); fflush(stdout)
                drain(remaining - 1)
            }
        }
        drain(4)
    }

    /// Test-only seed for the smoke tour's fullscreen capture: the adopted
    /// sample cid's real archive is empty (probe showed 0 comments), so the
    /// 05-fullscreen shot would prove nothing about the overlay. Seeds a
    /// synthetic comment every 3 seconds — whichever moment the capture
    /// lands on, one or two are mid-flight on screen — with one top-fixed
    /// entry in six so the shot also proves mode rendering. Text is ASCII:
    /// SwiftUI chips drop CJK glyphs when squeezed. No-ops outside
    /// -autoSmoke, so real launches keep their real archive.
    func harnessSeedDanmaku() {
        guard ProcessInfo.processInfo.arguments.contains("-autoSmoke") else { return }
        let modes = [1, 1, 1, 1, 1, 5]
        let colors = [16777215, 16711680, 65280, 65535]
        var seeded: [Danmaku] = []
        // Six comments at second 0 — one per lane (consecutive list indices
        // round-robin the lane grid) — so the capture proves every lane and
        // both modes even when CI buffering kept the clock near zero the
        // whole tour (run 47144469724's video sat at 0:00 until the very
        // end, leaving one comment on screen).
        for index in 0..<6 {
            seeded.append(Danmaku(seconds: 0,
                                  mode: modes[index % modes.count],
                                  color: colors[index % colors.count],
                                  text: String(format: "DM%02d", index)))
        }
        var second = 3.0
        while second < playbackState.duration {
            let index = 6 + Int(second / 3)
            seeded.append(Danmaku(seconds: second,
                                  mode: modes[index % modes.count],
                                  color: colors[index % colors.count],
                                  text: String(format: "DM%02d", index)))
            second += 3
        }
        danmaku = seeded
        note("danmaku seeded n=\(seeded.count)")
    }

    /// Test-only seed for the smoke tour's 57-captions capture: the sample
    /// archive's real CC list is empty (probe would show no cue), so the
    /// shot would prove nothing about the overlay. Seeds ASCII lines every
    /// 2.5 s across the whole duration so any capture moment lands on one.
    /// No-ops outside -autoSmoke.
    func harnessSeedSubtitles() {
        guard ProcessInfo.processInfo.arguments.contains("-autoSmoke") else { return }
        var seeded: [SubtitleCue] = []
        var second = 0.0
        var index = 0
        while second < playbackState.duration {
            seeded.append(SubtitleCue(from: second,
                                      to: min(second + 2.5, playbackState.duration),
                                      text: String(format: "CC%02d", index)))
            second += 2.5
            index += 1
        }
        subtitleCues = seeded
        note("subtitles seeded n=\(seeded.count)")
    }

    /// Test-only restore for the captions probe: real archives already
    /// return [] through the fetch path, so clearing the in-memory seed
    /// drops the overlay without touching the persisted switch — the next
    /// real load re-fetches through loadSubtitlesIfNeeded.
    func harnessClearSubtitles() {
        subtitleCues = []
        note("subtitles seed cleared")
    }

    /// Test-only seed for the smoke tour's queue capture: the 04-queue shot
    /// opens on the 最近播放 block, but a fresh CI install has never played
    /// anything, so LocalPlayHistory is empty and the section folds away —
    /// leaving nothing for the convergent crawl to land on. Seeds every
    /// queued bvid into the history store, spread across the four grouping
    /// buckets (今天/昨天/本周/更早) with midnight-safe offsets so a run
    /// started right after 00:00 cannot push a 今天 entry over into 昨天.
    /// Refreshes the observed mirror so the sheet renders the rows at
    /// presentation. No-ops outside -autoSmoke, so real installs keep their
    /// real history.
    func harnessSeedHistory() {
        guard ProcessInfo.processInfo.arguments.contains("-autoSmoke") else { return }
        let day: TimeInterval = 86400
        let now = Date()
        var seeded = 0
        for (index, track) in queue.enumerated() {
            let offset: TimeInterval
            switch index % 4 {
            case 0: offset = -(Double(index % 3) + 1)          // 今天: seconds back
            case 1: offset = -day - Double(index % 5) * 60     // 昨天
            case 2: offset = -3 * day - Double(index % 6) * 60 // 7天内 → 周X
            default: offset = -(20 + Double(index % 8)) * day  // 7天外 → 日期
            }
            LocalPlayHistory.record(bvid: track.bvid, at: now.addingTimeInterval(offset), title: track.title, pic: track.artworkURL.absoluteString)
            seeded += 1
        }
        recentBvids = LocalPlayHistory.recentBvids()
        note("history seeded n=\(seeded)")
        print("HARNESS history seeded n=\(seeded)"); fflush(stdout)
    }

    private func replaceItem(_ item: AVPlayerItem?, on player: AVPlayer, label: String, track: DemoTrack? = nil) {
        itemWatchers[label] = nil
        if let item, let track { itemTracks[ObjectIdentifier(item)] = track }
        player.replaceCurrentItem(with: item)
        guard let item else { return }
        let position = CMTime(seconds: elapsedSeconds, preferredTimescale: 600)
        if elapsedSeconds > 0 { player.seek(to: position) }
        if player === activePlayer, isPlaying { player.rate = Float(playbackSpeed) }

        var subscriptions: Set<AnyCancellable> = []
        item.publisher(for: \.status).receive(on: DispatchQueue.main).sink { [weak self, weak player, weak item] status in
            guard let self, let player, let item, item === player.currentItem else { return }
            self.note("\(label) status=\(Self.itemStatusName(status)) err=\(item.error?.localizedDescription ?? "none")")
            // A ready item means this track survived the CDN gauntlet —
            // the consecutive-failure tally resets, so a later run of
            // dead tracks starts counting from zero again.
            guard status == .failed else {
                if status == .readyToPlay { self.consecutiveResolveFailures = 0 }
                return
            }
            if let next = self.backups[label]?.first {
                self.backups[label]?.removeFirst()
                self.note("\(label) switching to backup CDN")
                self.replaceItem(self.mediaItem(for: next), on: player, label: label, track: track)
            } else if player === self.activePlayer {
                // Every backup exhausted (YTM's auto-skip on failure): the
                // dead track does not replay — the queue moves on, until
                // the bailout limit stops the burn with the banner.
                self.consecutiveResolveFailures += 1
                let next = PlaybackState.failureAdvance(
                    index: self.queueIndex, count: self.queue.count,
                    consecutiveFailures: self.consecutiveResolveFailures)
                if let next {
                    self.note("resolve failed \(self.consecutiveResolveFailures)x, skipping to next")
                    Task { await self.play(at: next) }
                } else {
                    self.isResolveFailed = true
                    // The queue stalls here with nothing playing: end any
                    // live ramp so the banner's retry opens full loudness.
                    self.isCrossfadeFadingOut = false
                    self.isCrossfadeFadingIn = false
                    self.restoreCrossfadeLoudness()
                }
            }
        }.store(in: &subscriptions)
        item.publisher(for: \.loadedTimeRanges)
            .compactMap { $0.first?.timeRangeValue.duration.seconds }
            .filter { $0.isFinite }
            .prefix(1)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.note("\(label) buffered \(Int($0))s") }
            .store(in: &subscriptions)
        itemWatchers[label] = subscriptions
    }

    private static func controlStatusName(_ status: AVPlayer.TimeControlStatus) -> String {
        switch status {
        case .paused: return "paused"
        case .waitingToPlayAtSpecifiedRate: return "waiting"
        case .playing: return "playing"
        @unknown default: return "unknown"
        }
    }

    private static func itemStatusName(_ status: AVPlayerItem.Status) -> String {
        switch status {
        case .unknown: return "unknown"
        case .readyToPlay: return "ready"
        case .failed: return "FAILED"
        @unknown default: return "?"
        }
    }

    func loadCatalog() async {
        let selection = trackSelection
        let restoreBvid = didRestoreQueue ? nil : recentBvids.first
        async let initialStreams: Void = refreshBilibiliStreams()
        var remote = await catalog.load(note: note)
        if remote.isEmpty, !Task.isCancelled {
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { remote = await catalog.load(note: note) }
        }
        if !remote.isEmpty, !Task.isCancelled {
            let canSelect = trackSelection == selection && !isPlaying && progress == 0
            let wanted = canSelect ? restoreBvid ?? track.bvid : track.bvid
            if let adopted = remote.first(where: { $0.bvid == wanted }) ?? (canSelect && !didRestoreQueue ? remote.first : nil) {
                if adopted.bvid == track.bvid, adopted.cid == track.cid {
                    let seconds = elapsedSeconds
                    let playing = isPlaying
                    track = adopted
                    resetTimeline(for: adopted)
                    playbackState.sync(seconds: seconds)
                    if playing { playbackState.play() }
                    loadArtworkIfNeeded()
                    updateNowPlaying()
                } else if canSelect {
                    prepareTrack(adopted)
                }
            }
            applyCatalog(remote)
            await refreshBilibiliStreams()
            kickPrecache()
            kickPendingPlays()
        }
        await initialStreams
    }

    func loadDanmakuIfNeeded() async {
        let cid = track.cid
        guard cid != 0, danmaku.isEmpty else { return }
        let comments = await catalog.loadDanmaku(cid: cid, note: note)
        guard !Task.isCancelled, track.cid == cid, danmaku.isEmpty else { return }
        danmaku = comments
    }

    /// feat 57 CC 字幕: 跟 danmaku 同一生命周期 — 曲目切换的 .task(id:)
    /// 唤起, 失败静默留空(存档无 CC 是常态)。同一 bvid 重播不清不重拉。
    /// feat 100: 拉到的 cue 顺带喂歌词面 — 种子歌词为空时字幕行就是歌词
    /// (时间轴随当前播放进度无缝重挂, active-line 与显示行同源)。
    func loadSubtitlesIfNeeded() async {
        let bvid = track.bvid
        guard bvid != "0", subtitleCues.isEmpty else { return }
        let cues = await catalog.loadSubtitles(bvid: bvid, note: note)
        guard !Task.isCancelled, track.bvid == bvid, subtitleCues.isEmpty else { return }
        subtitleCues = cues
        adoptSubtitleLyrics(cues)
    }

    /// feat 100: cue → 歌词行进歌词面。种子歌词非空时不生成(worker 数据
    /// 优先); 生成后重挂播放态时间轴——progress/isPlaying/offset 原样回填,
    /// 播放头不动, 只是 lyricTimes 换成字幕行的时间戳。
    private func adoptSubtitleLyrics(_ cues: [SubtitleCue]) {
        guard track.lyrics.isEmpty, !cues.isEmpty else { return }
        subtitleLyrics = LyricLine.lines(fromSubtitleCues: cues)
        let wasPlaying = playbackState.isPlaying
        let elapsed = playbackState.progress * playbackState.duration
        playbackState = PlaybackState(duration: track.duration, lyricTimes: subtitleLyrics.map(\.seconds))
        playbackState.setLyricOffset(LocalLyricOffsetStore.offset(bvid: track.bvid))
        playbackState.sync(seconds: elapsed)
        if wasPlaying { playbackState.play() }
        note("subtitle lyrics n=\(subtitleLyrics.count)")
    }

    private func resetTimeline(for track: DemoTrack) {
        playbackState = PlaybackState(duration: track.duration, lyricTimes: track.lyrics.map(\.seconds))
        playbackState.setLyricOffset(LocalLyricOffsetStore.offset(bvid: track.bvid))
    }

    private func prepareTrack(_ target: DemoTrack) {
        trackSelection = UUID()
        streamRequest = nil
        stopSyncTimer()
        audioPlayer.pause()
        videoPlayer.pause()
        replaceItem(nil, on: audioPlayer, label: "audio")
        replaceItem(nil, on: videoPlayer, label: "video")
        backups.removeAll()
        if track.cid != target.cid {
            danmaku = []
            // 字幕按 bvid 归属(archive 级), 曲目/分P 同 bvid 保留复用。
            if track.bvid != target.bvid { subtitleCues = []; subtitleLyrics = [] }
        }
        track = target
        resetTimeline(for: target)
        isResolveFailed = false
        isBuffering = false
        qualityLabel = nil
        selectedVideoQuality = nil
        videoTiers = []
        // feat 59 响度均衡换曲重算: 新曲增益取 LocalLoudnessStore, 未测恒 1;
        // 重写经咽喉 (此曲暂暂停挂载, 写入零副作用, 与旧曲尾态解耦)。
        loudnessAmp = LocalLoudnessStore.linearAmp(bvid: target.bvid, cid: target.cid, enabled: isLoudnessNormalizationOn)
        syncPlayerVolume(factor: 1)
        let cached = StreamCache.fileURL(for: target.bvid, cid: target.cid, kind: "audio")
        if StreamCache.has(cached) {
            replaceItem(AVPlayerItem(url: cached), on: audioPlayer, label: "audio", track: target)
            note("audio from cache")
        }
        loadArtworkIfNeeded()
        updateNowPlaying()
        SpotlightIndexer.donate(target)
    }

    private func refreshBilibiliStreams(force: Bool = false) async {
        let target = track
        guard target.cid != 0 else {
            isResolveFailed = activePlayer.currentItem == nil
            return
        }
        guard force || (streamRequest == nil && videoPlayer.currentItem == nil && !isResolveFailed) else { return }
        let request = UUID()
        streamRequest = request
        defer { if streamRequest == request { streamRequest = nil } }
        let quality = preferredVideoQuality
        // The change guard compares the user's remembered 音质 pick against
        // its own snapshot; the 数据节省 plan biases only the id sent to the
        // resolver (dataSaverAudioID), so a pick change mid-resolve still
        // aborts exactly like the pre-saver code did.
        let audioQuality = preferredAudioQuality
        let saverAudio = PlaybackState.dataSaverAudioID(dataSaverOn: isDataSaverOn, isExpensive: pathIsExpensive, requested: audioQuality, lowID: BilibiliStreamResolver.dataSaverLowAudioID)
        // The mount gate folds both controls: the user's video toggle is
        // the base and 数据节省 covers it on an expensive path.
        let suppressVideo = PlaybackState.videoSuppressed(videoOn: isVideoPlaybackOn, dataSaverOn: isDataSaverOn, isExpensive: pathIsExpensive)
        await StreamProxyServer.shared.start()
        guard !Task.isCancelled, streamRequest == request else { return }
        let stream = await catalog.resolveStream(bvid: target.bvid, cid: target.cid, preferredVideoID: quality, preferredAudioID: saverAudio, note: note)
        guard !Task.isCancelled, streamRequest == request, preferredVideoQuality == quality, preferredAudioQuality == audioQuality else { return }
        guard let stream else {
            isResolveFailed = true
            note("stream resolution failed")
            return
        }

        // The chip describes what is playing; a suppressed resolve plays
        // audio only, so the video tier label clears instead of lying.
        qualityLabel = suppressVideo ? nil : BilibiliStreamResolver.qualityLabel(for: stream.qualityID)
        selectedVideoQuality = stream.qualityID
        videoTiers = stream.videoTiers
        selectedAudioQuality = stream.audioQualityID
        audioTiers = stream.audioTiers
        // The 音质 pick re-resolves while a healthy audio item is playing;
        // without the pending flag the guard below would keep the old kbps
        // tier because "the item exists" is normally the warm-transition
        // optimization. The flag is spent on the first swap after it.
        let audioMustSwap = audioPlayer.currentItem == nil
            || audioPlayer.currentItem?.status == .failed
            || isPendingAudioSwap
        if let audio = stream.audioURL, audioMustSwap {
            isPendingAudioSwap = false
            backups["audio"] = stream.audioBackups.filter { $0 != audio }
            replaceItem(mediaItem(for: audio), on: audioPlayer, label: "audio", track: target)
            Task { await downloadAudio(for: target, resolvedURL: audio) }
        }
        // A suppressed gate (video toggle off, or 数据节省 on an expensive
        // path) never mounts the video stream, so its bytes are never
        // fetched; the player returns to audio mode because a mode without
        // a mounted video item cannot play.
        if suppressVideo {
            if mode == .video { mode = .audio }
        } else if let video = stream.videoURL {
            // 视频挂载接管切曲路径后, 队列里的 append item 会在自动接续
            // 时失同步(视频流不走队列), 摘除退回原路重挂 — 与
            // appendNextItem 的视频挂载态守卫互为闭环。
            removeAppendedQueueItems()
            backups["video"] = stream.videoBackups.filter { $0 != video }
            replaceItem(mediaItem(for: video), on: videoPlayer, label: "video", track: target)
        }
        isResolveFailed = activePlayer.currentItem == nil || activePlayer.currentItem?.status == .failed
        updateNowPlaying()
        note("items replaced")
        Task { [weak self] in await self?.warmNextTrack() }
    }

    /// Re-runs the mount gate on the current track: the video toggle (and
    /// any future in-place policy change) swaps the stream right now — a
    /// suppressed re-resolve unmounts the video and the player returns to
    /// audio mode. The resolve's own snapshot guards drop a superseded
    /// attempt if another resolve is already in flight.
    func reapplyMountGate() async {
        await refreshBilibiliStreams(force: true)
    }

    /// Warms the next queue row's audio so the transition plays instantly
    /// (YouTube Music's seamless next): resolve its stream now, while this
    /// track still plays, and download the audio into the cache the player
    /// already serves from. Shuffle hides the real next row, so it warms
    /// nothing; a failed resolve or download just leaves the next play to
    /// stream as before.
    private func warmNextTrack() async {
        guard !isShuffle, let next = upcomingIndex, next != queueIndex else { return }
        guard !isStopAfterTrackArmed else { return }
        guard await downloadAudio(for: queue[next]) else { return }
        appendNextItem(at: next)
    }

    /// 阶段2切片2 逐曲 append:预热命中缓存后把下一曲音频 item 挂进
    /// audioPlayer 队尾,曲终由队列自动接续,跳过 replaceItem 重挂的
    /// 硬间隙。队列永 ≤2;视频挂载态不 append(自动接续只推进音频,
    /// 视频流会失同步),未命中缓存或任一守卫不满足就退化为原路重挂
    /// — 无缝只在预热命中时成立,渐进增强。
    private func appendNextItem(at index: Int) {
        guard queue.indices.contains(index) else { return }
        guard videoPlayer.currentItem == nil, activePlayer === audioPlayer else { return }
        guard audioPlayer.items().count <= 1 else { return }
        let next = queue[index]
        let destination = StreamCache.fileURL(for: next.bvid, cid: next.cid, kind: "audio")
        guard StreamCache.has(destination) else { return }
        let item = AVPlayerItem(url: destination)
        itemTracks[ObjectIdentifier(item)] = next
        audioPlayer.insert(item, after: audioPlayer.currentItem)
        note("appended next")
        // append item 的独立失败监听:guard 放宽到"在队列里"——原
        // replaceItem 守卫(item === currentItem)会静默吞掉预挂曲的
        // 失败。失败即摘除,曲终退化为原路重挂;不触发 failureAdvance,
        // 那条链只归在播曲的 KVO 管(切片2设计修正)。
        let key = ObjectIdentifier(item)
        appendWatchers[key] = item.publisher(for: \.status).receive(on: DispatchQueue.main).sink { [weak self, weak item] status in
            guard let self, let item else { return }
            guard status == .failed, self.audioPlayer.items().contains(item) else { return }
            self.note("appended item failed, removing")
            self.audioPlayer.remove(item)
            self.appendWatchers[ObjectIdentifier(item)] = nil
        }
    }

    private func mediaItem(for remote: URL) -> AVPlayerItem {
        if let local = StreamProxyServer.shared.proxyURL(for: remote) {
            return AVPlayerItem(asset: AVURLAsset(url: local))
        }
        let options: [String: Any] = ["AVURLAssetHTTPHeaderFieldsKey": StreamProxyServer.injectedHeaders]
        return AVPlayerItem(asset: AVURLAsset(url: remote, options: options))
    }

    func togglePlayback() {
        if playbackState.isPlaying {
            saveResumePosition()
            playbackState.pause()
            audioPlayer.pause()
            videoPlayer.pause()
            stopSyncTimer()
            // Pausing mid-ramp is user intent: the resume plays full loudness
            // and the tick re-arms a fade-out only if the timeline still sits
            // inside the span.
            isCrossfadeFadingOut = false
            isCrossfadeFadingIn = false
            restoreCrossfadeLoudness()
        } else {
            if progress >= 1 { seek(0) }
            applyStoredResumeIfNeeded()
            startPlayback()
            if activePlayer.currentItem == nil { Task { await refreshBilibiliStreams() } }
        }
        updateNowPlaying()
    }

    /// Reopening a parked track from the big play button (or the lock-screen
    /// remote) should continue where it left off, exactly like tapping its
    /// queue row does. Only a playhead still at zero applies the store — a
    /// real pause keeps its position, and a finished track has no stored
    /// offset left to apply.
    private func applyStoredResumeIfNeeded() {
        guard playbackState.progress <= 0.001 else { return }
        guard let resume = LocalResumePosition.resumeOffset(
            saved: LocalResumePosition.position(for: track.bvid), duration: track.duration
        ) else { return }
        note("resume at \(Int(resume))s")
        seek(resume / max(track.duration, 1))
    }

    private func startPlayback() {
        playbackState.play()
        if activePlayer.currentItem != nil { activePlayer.rate = Float(playbackSpeed) }
        stopSyncTimer()
        syncTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.syncFromPlayer() }
        }
    }

    private func stopSyncTimer() {
        syncTimer?.invalidate()
        syncTimer = nil
    }

    // MARK: Queue navigation (shuffle / repeat / previous / next)

    /// Manual skips always wrap like Apple Music; automatic advance at track
    /// end respects the repeat mode instead.
    func skipForward() async {
        guard !queue.isEmpty else { return }
        await play(at: nextIndex(wrapping: true))
    }

    func skipBackward() async {
        if playbackState.progress * duration > 3 { seek(0); return }
        guard !queue.isEmpty else { return }
        await play(at: (queueIndex - 1 + queue.count) % queue.count)
    }

    /// feat 93: 播放控制 Widget 的命令落地 (YTM widget transport tap)。
    /// widgetURL 送达 App 后由 onOpenURL 调用; smoke probe 走同一方法,
    /// 让解析→执行的裁决只活在这一个函数里。
    func applyWidgetCommand(_ command: WidgetCommand) {
        switch command {
        case .openQueue:
            isQueuePresented = true
        case .openSearch:
            isSearchPresented = true
        case .playPause:
            togglePlayback()
        case .next:
            Task { await skipForward() }
        case .previous:
            Task { await skipBackward() }
        case .track(let bvid, let t):
            // feat 94 链接直达: Spotlight 续播同一入口 — 队内命中就地播,
            // 未命中补行再播 (title 空 → 行名回退 bvid)。feat 97 带进度
            // 分享: t 是顺路的寻址装饰 — 命中且带 t 时落秒跳转, 其余形态
            // 照旧落轨 (装饰不该拦下 94 的命令)。
            Task { await acceptSpotlight(bvid: bvid, title: "", seekSeconds: t) }
        }
    }

    /// feat 94 分享链接: row menu's 复制链接 — clipboard gets the canonical
    /// watch URL (TrackLink.url) and the shared bottom toast confirms it.
    /// The pasteboard write is synchronous, so the copy lands even when the
    /// toast is swallowed by a presented sheet above it.
    func copyTrackLink(bvid: String) {
        UIPasteboard.general.string = TrackLink.url(for: bvid)
        note("track link copied: \(bvid)")
        Task { await showAppendToast("链接已复制") }
    }

    /// feat 97 带进度分享: the playing row's 复制进度链接 — same toast, but
    /// the clipboard URL carries the current clock as ?t= when a whole
    /// second or more is on it (a nil clock keeps the bare 94 link).
    func copyTrackLink(bvid: String, at seconds: Double?) {
        let url = TrackLink.url(for: bvid, at: seconds)
        UIPasteboard.general.string = url
        note("track link copied: \(bvid) at \(url)")
        Task { await showAppendToast("链接已复制") }
    }

    // MARK: feat 95 视频画面截图

    /// The captured frame feeding the fullscreen share overlay.
    /// Session-local on the model — never persisted, so a relaunch never
    /// resurrects a stale screenshot — and owned here so the overlay's
    /// close button and the harness probe mutate through the same channel
    /// (probe bodies reach only model surface, never view-local state).
    var capturedFrame: UIImage?

    /// The pixel sink attached to the current item. Recreated per item:
    /// copyPixelBuffer only yields buffers this output itself saw decode
    /// for that item, so an item swap orphans the old sink.
    private var frameOutput: AVPlayerItemVideoOutput?

    /// Attach the pixel sink to the current item (idempotent — the
    /// fullscreen cover's onAppear and the capture button both call
    /// this). Attached early, the player keeps a decode queue primed for
    /// the output; a sink bolted on at capture time can find nothing at
    /// the clock and copy nil.
    func attachFrameOutput() {
        guard let item = videoPlayer.currentItem else { return }
        if let output = frameOutput, item.outputs.contains(output) { return }
        let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        ])
        item.add(output)
        frameOutput = output
    }

    /// feat 95 截图: sample the pixel sink at the player's current clock
    /// and park the UIImage in capturedFrame for the share overlay.
    /// Returns the image so the button can distinguish the empty sink;
    /// the note chain (the core filename formatter's clock half) is the
    /// probe channel, the overlay itself the user-visible surface.
    @discardableResult
    func captureVideoFrame() -> UIImage? {
        attachFrameOutput()
        guard let output = frameOutput, videoPlayer.currentItem != nil else {
            note("frame capture failed: no sink")
            return nil
        }
        let now = videoPlayer.currentTime()
        guard let buffer = output.copyPixelBuffer(forItemTime: now, itemTimeForDisplay: nil) else {
            note("frame capture failed: no buffer")
            return nil
        }
        let ciImage = CIImage(cvPixelBuffer: buffer)
        let context = CIContext(options: [.workingColorSpace: NSNull()])
        guard let cgImage = context.createCGImage(ciImage, from: ciImage.extent) else {
            note("frame capture failed: render")
            return nil
        }
        let image = UIImage(cgImage: cgImage)
        capturedFrame = image
        note("frame captured " + FrameCapture.fileName(bvid: track.bvid, seconds: elapsedSeconds))
        return image
    }

    /// Queue drag-to-reorder from the sheet's List (Up Next style). The
    /// playing row keeps its identity: the move is replayed over an index
    /// permutation so queueIndex follows the same track, not the position.
    func moveQueue(from source: IndexSet, to destination: Int) {
        let order = PlaybackState.moved(Array(queue.indices), from: source, to: destination)
        guard let playing = order.firstIndex(of: queueIndex) else { return }
        queue = order.map { queue[$0] }
        queueIndex = playing
        // A reorder shifts positions, so the removal undo's stored index no
        // longer means what it said — retire the offer with the reorder.
        queueRemovalUndo = nil
        note("queue reordered ->\(destination)")
    }

    /// Up Next's 清除: drops every row after the playing one so a radio or
    /// 连播 session ends at the current track. Rows belonging to a 歌单 or
    /// 我喜欢的音乐 stay — those pages map onto the queue by bvid, so
    /// removing them would fold the playlist out of its own page until the
    /// catalog refresh rebuilds the queue.
    func clearUpNext() {
        guard queue.indices.contains(queueIndex), queueIndex + 1 < queue.count else { return }
        let keep = likedBvids.union(playlists.flatMap { $0.bvids })
        let tail = queue[(queueIndex + 1)...].filter { keep.contains($0.bvid) }
        queue = Array(queue[...queueIndex]) + tail
        note("up next cleared, \(tail.count) kept")
    }

    /// The queue indices whose rows 歌单/我喜欢的音乐 pages own — the same
    /// protection clearUpNext grants the tail, mirrored onto the played
    /// prefix for 52's trim: those pages map onto the queue by bvid, so a
    /// dropped row folds its page out of itself until the refresh rebuilds.
    private var protectedQueueIndices: Set<Int> {
        let keep = likedBvids.union(playlists.flatMap { $0.bvids })
        return Set(queue.indices.filter { keep.contains(queue[$0].bvid) })
    }

    /// 52's 清除已播 (the queue toolbar's played-prefix trim): every row
    /// before the playing one leaves, with the same 歌单/我喜欢的音乐
    /// protection clearUpNext grants the tail. The playing cursor lands on
    /// the trimmed order's own playing position (survivors.firstIndex),
    /// the same removal reasoning removeQueue follows. No undo: the
    /// snackbar's single-row snapshot cannot express a batch, and the
    /// toolbar's other destructive taps are all reversible siblings.
    /// Returns the toast wording for the snackbar, nil when the pure gate
    /// refused (playing at 0 means no played prefix exists).
    @discardableResult
    func clearPlayed() -> String? {
        guard let survivors = PlaybackState.playedSurvivors(count: queue.count,
                                                             playing: queueIndex,
                                                             keep: protectedQueueIndices),
              queue.count - survivors.count > 0 else { return nil }
        let removed = queue.count - survivors.count
        let kept = survivors.count - (queue.count - queueIndex)
        queue = survivors.map { queue[$0] }
        queueIndex = survivors.firstIndex(of: queueIndex) ?? queueIndex
        let toast = PlaybackState.clearPlayedToast(removed: removed, kept: kept)
        note(toast)
        return toast
    }

    /// 队列里的 append item(阶段2 无缝预热)只在自动接续语义成立时
    /// 存活:视频挂载接管、播完本曲 arm、切入单曲循环都要摘掉它,让
    /// 曲终落回 handleTrackEnd 的原路决策 — 否则 AVQueuePlayer 自发
    /// advance + 双兼容分支 adopt 会绕过 repeatMode。
    private func removeAppendedQueueItems() {
        for extra in audioPlayer.items() where extra !== audioPlayer.currentItem {
            appendWatchers[ObjectIdentifier(extra)] = nil
            audioPlayer.remove(extra)
        }
    }

    func cycleRepeatMode() {
        repeatMode = switch repeatMode {
        case .off: .all
        case .all: .one
        case .one: .off
        }
        LocalPlaybackModeStore.save(repeat: repeatMode)
        // 单曲循环靠曲终 handleTrackEnd 的 seek(0) 重播;先前 .off/.all
        // 下 warmNextTrack 预挂的 next item 若还挂着,曲终会被队列自发
        // advance 劫持成前进 — 切到 .one 时摘除。
        if repeatMode == .one {
            removeAppendedQueueItems()
        }
        note("repeat \(repeatMode)")
    }

    func toggleShuffle() {
        isShuffle.toggle()
        LocalPlaybackModeStore.save(shuffle: isShuffle)
        note("shuffle \(isShuffle ? "on" : "off")")
    }

    func play(at index: Int) async {
        guard queue.indices.contains(index) else { return }
        // The handoff consumes a running fade-out and, when one was live (a
        // natural end), opens the incoming track with the fade-in ramp
        // pinned at silence; a plain pick mid-track hard-cuts at full
        // loudness, like YTM's crossfade.
        let wasFadingOut = isCrossfadeFadingOut
        isCrossfadeFadingOut = false
        isCrossfadeFadingIn = wasFadingOut
        if wasFadingOut {
            syncPlayerVolume(factor: 0)
        } else {
            restoreCrossfadeLoudness()
        }
        // Park the outgoing track's position before leaving it; resume stores
        // survive relaunches so reopening a long track continues where it left.
        saveResumePosition()
        queueIndex = index
        prepareTrack(queue[index])
        recordPlay(bvid: track.bvid)
        note("switch \(track.bvid)")
        applyStoredResumeIfNeeded()
        startPlayback()
        updateNowPlaying()
        await refreshBilibiliStreams()
    }

    /// Display read for the play tally; @Observable tracks the playCounts
    /// mutation so rows and the player chip update live.
    func playCount(for bvid: String) -> Int { playCounts[bvid] ?? 0 }

    /// The row the automatic track-end advance would pick (repeat-aware);
    /// nil at the queue end with repeat off. The queue sheet badges it as
    /// 接下来, mirroring YouTube Music's NEXT marker.
    var upcomingIndex: Int? {
        PlaybackState.repeatAdvance(mode: repeatMode, index: queueIndex, count: queue.count)
    }

    /// YouTube Music's history management: wipes the local recent-play
    /// list, so the queue sheet's 最近播放 section folds away. Play tallies
    /// and likes stay untouched — this only clears the "when" record.
    func clearPlayHistory() {
        LocalPlayHistory.clearAll()
        recentBvids = LocalPlayHistory.recentBvids()
        note("history cleared")
    }

    /// YouTube Music's per-row history 删除: drops one bvid from the
    /// recent-play record without touching its neighbours' clocks, so the
    /// bucket boundaries in the 最近播放 sections hold. Re-reads
    /// recentBvids so the queue sheet re-derives its history groups.
    func removePlayHistory(bvid: String) {
        LocalPlayHistory.remove(bvid: bvid)
        recentBvids = LocalPlayHistory.recentBvids()
        note("history removed \(bvid)")
    }

    /// Harness-only idempotency: writes a removed entry back at its original
    /// timestamp (recordPlay would bump the play counter) and re-derives
    /// recentBvids so the next smoke round sees the seeded history. The
    /// title and cover snapshots ride along — remove strips both, so
    /// restore must reinstate them for the net-zero contract to hold.
    func restorePlayHistory(bvid: String, at date: Date, title: String? = nil, pic: String? = nil) {
        LocalPlayHistory.record(bvid: bvid, at: date, title: title, pic: pic)
        recentBvids = LocalPlayHistory.recentBvids()
        note("history restored \(bvid)")
    }

    /// Mirrors LocalRadioSeeds so SwiftUI observes changes; radioSeedBvids
    /// keeps the 曲库's 电台 section newest-first without re-sorting per
    /// render. Store stays the truth — every mutation re-reads it.
    private(set) var radioSeeds: [String: LocalRadioSeeds.Entry] = [:]
    private(set) var radioSeedBvids: [String] = []

    func isSeededRadio(_ bvid: String) -> Bool { radioSeeds[bvid] != nil }

    /// 电台种子 toggle (YTM's 加入电台 from the library row menu): flips
    /// one bvid's membership and keeps the mirror current.
    func toggleRadioSeed(bvid: String, title: String) {
        LocalRadioSeeds.toggle(bvid: bvid, title: title)
        reloadRadioSeeds()
        note("radio seed \(isSeededRadio(bvid) ? "on" : "off") \(bvid)")
    }

    /// Single-entry seed removal (the 曲库电台 row menu): same contract as
    /// history removal — an absent key is a silent no-op.
    func removeRadioSeed(bvid: String) {
        LocalRadioSeeds.removeOne(bvid: bvid)
        reloadRadioSeeds()
        note("radio seed removed \(bvid)")
    }

    /// 稍后听 toggle (the row menus): the store upserts on add (repeat
    /// add moves to top) and is a silent no-op on remove of an absent
    /// key. The title/cover snapshots are captured at add time — same
    /// record-time pattern as play history — so a later Listen-Later row
    /// whose track left the queue still renders fully.
    func toggleListenLater(track: DemoTrack) {
        let bvid = track.bvid
        if isInListenLater(bvid) {
            LocalListenLater.remove(bvid: bvid)
        } else {
            LocalListenLater.add(bvid: bvid,
                                 title: track.title,
                                 pic: track.artworkURL.absoluteString)
        }
        reloadListenLater()
        note("listen later \(isInListenLater(bvid) ? "on" : "off") \(bvid)")
    }

    /// Single-entry removal (the 稍后听 page row menu): absent key is a
    /// silent no-op, same contract as the radio-seed removal.
    func removeListenLater(bvid: String) {
        LocalListenLater.remove(bvid: bvid)
        reloadListenLater()
        note("listen later removed \(bvid)")
    }

    /// The whole-list clear (the 稍后听 page menu): entries and both
    /// snapshot tables go together, mirroring the store's clearAll.
    func clearListenLater() {
        LocalListenLater.clearAll()
        reloadListenLater()
        note("listen later cleared")
    }

    func isInListenLater(_ bvid: String) -> Bool {
        listenLaterBvids.contains(bvid)
    }

    private func reloadListenLater() {
        listenLaterBvids = LocalListenLater.entries()
    }

    /// 稍后听's play action: the same queue takeover as the daily mix —
    /// entries that are still in the queue land in stored order, play
    /// starts at 0. Entries that have left the queue are kept in the
    /// collection (a page without playback bootstrap is slice-3 scope);
    /// an all-missed collection takes over nothing.
    func playListenLater() async {
        let indices = PlaybackState.playlistOrder(catalogBvids: queue.map(\.bvid), wanted: listenLaterBvids)
        guard !indices.isEmpty else {
            note("listen later has no queued tracks yet")
            return
        }
        queue = indices.map { queue[$0] }
        queueIndex = 0
        await play(at: 0)
        note("listen later started q=\(queue.count)")
    }

    /// YouTube Music's likes page play button: takes over the queue with
    /// the liked rows in like order (newest first via LocalLikeStore's
    /// ordered projection), an empty collection notes instead of clobbering
    /// the queue — takeover isomorphic to playListenLater's.
    func playLikedSongs() async {
        let indices = PlaybackState.playlistOrder(catalogBvids: queue.map(\.bvid), wanted: LocalLikeStore.ordered())
        guard !indices.isEmpty else {
            note("liked songs has no queued tracks yet")
            return
        }
        queue = indices.map { queue[$0] }
        queueIndex = 0
        await play(at: 0)
        note("liked songs started q=\(queue.count)")
    }

    private func reloadRadioSeeds() {
        let all = LocalRadioSeeds.all()
        radioSeeds = all
        radioSeedBvids = all.sorted { $0.value.at > $1.value.at }.map(\.key)
    }

    /// Mirrors LocalPlayHistory's pause flag so the settings toggle and the
    /// queue-sheet banner observe it — SwiftUI re-renders on this property,
    /// not on the UserDefaults write behind it.
    private(set) var isWatchHistoryPaused = false

    /// YouTube Music's pause watch history: arms or lifts the store-level
    /// pause. Existing entries survive both ways; arming only freezes new
    /// plays out of the timeline.
    func setWatchHistoryPaused(_ paused: Bool) {
        LocalPlayHistory.setPaused(paused)
        isWatchHistoryPaused = paused
        note(paused ? "watch history paused" : "watch history resumed")
    }

    /// The raw when-did-I-play-this map, read live for the queue sheet's
    /// grouped History rows: the sheet renders each body pass, so a fresh
    /// read beats caching a tally the model would have to invalidate on
    /// every record.
    func historyTally() -> [String: Double] {
        LocalPlayHistory.all()
    }

    /// Listening-stats readouts (YouTube Music Recap spirit) for the
    /// overflow menu. playCounts already merges the remote catalog baseline
    /// with the local tally, so the numbers stay meaningful on a fresh
    /// install; the activity window reads the history store at call time so
    /// the menu reflects the latest plays without another observed field.
    var listenStatsTotal: Int { ListenStats.totalPlays(playCounts) }
    var listenStatsTop: [(bvid: String, count: Int)] { ListenStats.topTracks(playCounts, limit: 3) }
    func listenStatsActiveDays(window: Int) -> Int {
        ListenStats.activeDays(history: LocalPlayHistory.all(), now: Date(), window: window)
    }
    /// The recap sheet's listening-minutes card: durations resolve from the
    /// queue (every track this device has queued this session), so only
    /// those plays contribute — an unknown-duration entry would be a guess.
    var listenStatsDurations: [String: Double] {
        Dictionary(queue.map { ($0.bvid, Double($0.duration)) }, uniquingKeysWith: { first, _ in first })
    }
    var listenStatsMinutes: Int {
        ListenStats.totalMinutes(playCounts, durations: listenStatsDurations)
    }
    /// Top tracks expanded into renderable rows: the queue supplies title/
    /// artist/duration; a bvid that never queued renders as the raw id with
    /// no duration rather than an empty row, so the recap still counts it.
    var listenStatsTopRows: [(bvid: String, count: Int, title: String, artist: String, duration: Int?)] {
        let durations = listenStatsDurations
        return listenStatsTop.map { entry in
            let match = queue.first { $0.bvid == entry.bvid }
            return (entry.bvid, entry.count,
                    match?.title ?? String(entry.bvid.prefix(12)),
                    match?.artist ?? "",
                    durations[entry.bvid].map(Int.init))
        }
    }

    /// Local playlists (YouTube Music's Save to playlist): the observed
    /// mirror of LocalPlaylistStore, so the Save menu's ✓ marks and the
    /// queue sheet's 歌单 section follow every mutation.
    private(set) var playlists: [(name: String, bvids: [String])] = []

    private func refreshPlaylists() {
        playlists = LocalPlaylistStore.playlists()
    }

    func isInPlaylist(_ name: String) -> Bool {
        isInPlaylist(name, bvid: track.bvid)
    }

    func isInPlaylist(_ name: String, bvid: String) -> Bool {
        playlists.first(where: { $0.name == name })?.bvids.contains(bvid) ?? false
    }

    /// Save-menu toggle: adds or removes one track from one list. The
    /// one-argument forms target the playing row; queue rows pass their
    /// own bvid through the long-press menu.
    func togglePlaylist(_ name: String) {
        togglePlaylist(name, bvid: track.bvid)
    }

    func togglePlaylist(_ name: String, bvid: String) {
        let added = LocalPlaylistStore.toggle(bvid: bvid, name: name)
        refreshPlaylists()
        note("\(added ? "saved to" : "removed from") \(name)")
    }

    /// YTM's 新建歌单 from the save menu: creates the list and drops the
    /// current track in — a fresh list is never left empty.
    func createPlaylist(named name: String) {
        createPlaylist(named: name, bvid: track.bvid)
    }

    func createPlaylist(named name: String, bvid: String) {
        LocalPlaylistStore.create(name)
        LocalPlaylistStore.toggle(bvid: bvid, name: name)
        refreshPlaylists()
        note("playlist \(name) created")
    }

    /// Saves the whole Up Next as a playlist (the queue sheet's 保存为歌单):
    /// the list is created on the first save, later saves to the same name
    /// append only the tracks it lacks, so re-saving stays idempotent.
    /// Returns how many tracks joined, for the confirm toast.
    @discardableResult
    func saveQueueAsPlaylist(named name: String) -> Int {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !queue.isEmpty else { return 0 }
        LocalPlaylistStore.create(trimmed)
        let added = LocalPlaylistStore.append(bvids: queue.map(\.bvid), name: trimmed)
        refreshPlaylists()
        note("saved queue to \(trimmed) (+\(added))")
        return added
    }

    /// feat 79 多选加入歌单 (YTM's save-to-playlist over a batch): the
    /// multiselect toolbars' 加入歌单 funnel — append adds only the rows
    /// the list lacks (queue order wins), so re-saving the same selection
    /// stays idempotent (+0). Returns how many tracks joined, for the toast.
    @discardableResult
    func addIndicesToPlaylist(_ name: String, indices: Set<Int>) -> Int {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return 0 }
        let bvids = indices.filter { queue.indices.contains($0) }.sorted().map { queue[$0].bvid }
        guard !bvids.isEmpty else { return 0 }
        let added = LocalPlaylistStore.append(bvids: bvids, name: trimmed)
        refreshPlaylists()
        note("added \(added) to \(trimmed)")
        return added
    }

    func deletePlaylist(_ name: String) {
        LocalPlaylistStore.delete(name)
        refreshPlaylists()
        note("playlist \(name) deleted")
    }

    /// Playlist edit's 重命名: the store guards duplicates/blanks; here we
    /// just trim the draft like every other naming prompt does.
    func renamePlaylist(_ name: String, to newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        LocalPlaylistStore.rename(from: name, to: trimmed)
        // 自定义封面的键跟着歌单名走：改名丢封面是真实回归点(feat 68)。
        LocalPlaylistCoverStore.renameCover(from: name, to: trimmed)
        playlistCovers = LocalPlaylistCoverStore.all()
        refreshPlaylists()
        note("playlist \(name) renamed to \(trimmed)")
    }

    func reorderPlaylist(name: String, from offsets: IndexSet, to displayedDestination: Int) {
        let visibleBvids = Set(playlistIndices(name: name).map { queue[$0].bvid })
        LocalPlaylistStore.reorder(name: name, visibleBvids: visibleBvids, from: offsets, to: displayedDestination)
        refreshPlaylists()
        note("playlist \(name) reordered")
    }

    /// Playlist multi-select's 移除 (YTM's checked-row toolbar): strips
    /// every selected track from the stored list in one store write. The
    /// indices are the stored-order projection of the checked rows
    /// (batchQueueIndices); the queue itself never shrinks, so they stay
    /// valid through the write. Returns the removal count for the toast.
    @discardableResult
    func removePlaylistTracks(name: String, indices: [Int]) -> Int {
        let bvids = Set(indices.map { queue[$0].bvid })
        let removed = LocalPlaylistStore.remove(bvids: bvids, name: name)
        refreshPlaylists()
        note("playlist \(name) -\(removed) selected")
        return removed
    }

    /// Playlist edit's 合并: moves every source track into the target in
    /// source order (duplicates and blanks skipped by the store) and
    /// optionally drops the source in the same store write. Returns the
    /// join count for the toast.
    @discardableResult
    func mergePlaylist(from source: String, into target: String, deleteSource: Bool) -> Int {
        let added = LocalPlaylistStore.merge(from: source, into: target, deleteSource: deleteSource)
        refreshPlaylists()
        if deleteSource {
            note("merged \(source) into \(target) (+\(added)), source removed")
        } else {
            note("merged \(source) into \(target) (+\(added))")
        }
        return added
    }

    /// Playlist edit's 去重: runs the core plan (feat 98) through the
    /// store — first occurrence wins, later duplicates dropped — and
    /// returns the removal count for the toast. The queue never
    /// reorders; only stored rows shrink, so refreshed indices stay
    /// valid.
    @discardableResult
    func deduplicatePlaylist(_ name: String) -> Int {
        let removed = LocalPlaylistStore.deduplicate(name)
        refreshPlaylists()
        note("playlist \(name) deduplicated -\(removed)")
        return removed
    }

    /// Reads one list's pin flag straight from the store: the row menu's
    /// label and the row's badge both branch on it, and every toggle
    /// refreshes the mirror so row bodies re-evaluate.
    func isPlaylistPinned(_ name: String) -> Bool {
        PinnedPlaylistStore.isPinned(name)
    }

    /// Playlist row menu's 置顶/取消置顶 (feat 70): flips one list's pin
    /// flag and refreshes the mirror, whose read leads with the pinned
    /// group. Returns whether the list ended up pinned.
    @discardableResult
    func togglePlaylistPin(_ name: String) -> Bool {
        let pinned = PinnedPlaylistStore.toggle(name)
        refreshPlaylists()
        note(pinned ? "playlist \(name) pinned" : "playlist \(name) unpinned")
        return pinned
    }

    /// Reads one list's group binding (feat 80) straight from the store:
    /// the row menu's label and the page's section headers both branch on
    /// it.
    func playlistGroup(for name: String) -> String? {
        LocalPlaylistGroupStore.group(for: name)
    }

    /// Every group name with at least one live list behind it, for the
    /// row menu's 移入分组 submenu.
    var playlistGroupNames: [String] {
        LocalPlaylistGroupStore.names()
    }

    /// The full binding map (feat 80) straight from the store: the 歌单
    /// section's partition reads it, and every mutating path refreshes
    /// the playlists mirror so row bodies re-evaluate.
    var playlistGroups: [String: String] {
        LocalPlaylistGroupStore.all()
    }

    /// Playlist row menu's 移入分组 (feat 80, YTM's playlist folders):
    /// binds one list to a group — creating the group on first use — and
    /// refreshes the mirror so the section headers re-evaluate. A list
    /// already sitting in that group stays inert.
    func assignPlaylist(_ name: String, to group: String) {
        guard LocalPlaylistGroupStore.group(for: name) != group else { return }
        LocalPlaylistGroupStore.assign(name, to: group)
        refreshPlaylists()
        note("playlist \(name) grouped into \(group)")
    }

    /// Playlist row menu's 移出分组 (feat 80): drops one list's binding
    /// and refreshes the mirror. An ungrouped list is inert.
    func unassignPlaylist(_ name: String) {
        guard LocalPlaylistGroupStore.group(for: name) != nil else { return }
        LocalPlaylistGroupStore.unassign(name)
        refreshPlaylists()
        note("playlist \(name) ungrouped")
    }

    /// Reads one list's description (feat 85) straight from the store: the
    /// playlist page's hero branches on emptiness, so a missing description
    /// reads "" and the header simply hides the prose line.
    func playlistDescription(for name: String) -> String {
        LocalPlaylistDescriptionStore.text(for: name)
    }

    /// Playlist page's 编辑描述 (feat 85, YTM's playlist prose blurb):
    /// records the draft (blank clears) and refreshes the mirror so the
    /// hero re-evaluates. The store trims and caps the draft; unknown and
    /// blank list names are inert inside the store.
    func setPlaylistDescription(_ text: String, for name: String) {
        let cleared = LocalPlaylistDescriptionStore.normalize(text).isEmpty
        LocalPlaylistDescriptionStore.record(text, for: name)
        refreshPlaylists()
        note(cleared ? "playlist \(name) description cleared" : "playlist \(name) description set")
    }

    /// Group section menu's 折叠分组/展开分组 (feat 83): the collapsed
    /// group names ride UserDefaults so a folded block stays folded across
    /// launches — the partition folds a collapsed block's rows under its
    /// header. Renaming a group carries the flag to the new name; deleting
    /// one clears it.
    private(set) var collapsedPlaylistGroups: Set<String> =
        Set(UserDefaults.standard.stringArray(forKey: "collapsedPlaylistGroups") ?? [])

    func togglePlaylistGroupCollapsed(_ group: String) {
        if collapsedPlaylistGroups.contains(group) {
            collapsedPlaylistGroups.remove(group)
        } else {
            collapsedPlaylistGroups.insert(group)
        }
        persistCollapsedPlaylistGroups()
        note("playlist group \(group) \(collapsedPlaylistGroups.contains(group) ? "collapsed" : "expanded")")
    }

    private func persistCollapsedPlaylistGroups() {
        UserDefaults.standard.set(Array(collapsedPlaylistGroups), forKey: "collapsedPlaylistGroups")
    }

    /// Group section menu's 上移分组/下移分组 (feat 84): the custom order
    /// rides UserDefaults so the blocks keep their arrangement across
    /// launches — the partition leads the ordered blocks ahead of the
    /// code-point tail. Renaming a group carries the entry to the new
    /// name; deleting one clears it; an inert move (edge, unknown group)
    /// never rewrites the store.
    private(set) var playlistGroupOrder: [String] =
        UserDefaults.standard.stringArray(forKey: "playlistGroupOrder") ?? []

    func movePlaylistGroup(_ group: String, up: Bool) {
        guard let moved = PlaybackState.playlistGroupsMovedOrder(
            order: playlistGroupOrder,
            allGroups: LocalPlaylistGroupStore.names(),
            group: group,
            up: up
        ) else { return }
        playlistGroupOrder = moved
        persistPlaylistGroupOrder()
        refreshPlaylists()
        note("playlist group \(group) moved \(up ? "up" : "down")")
    }

    private func persistPlaylistGroupOrder() {
        UserDefaults.standard.set(playlistGroupOrder, forKey: "playlistGroupOrder")
    }

    /// Harness probe's order cleanup (跨 launch 残留铁律): a crashed run
    /// would leave the custom order pointing at names no longer assigned,
    /// so the smoke windows wipe it before their reorder legs.
    func resetPlaylistGroupOrder() {
        guard !playlistGroupOrder.isEmpty else { return }
        playlistGroupOrder = []
        persistPlaylistGroupOrder()
        refreshPlaylists()
    }

    /// Group section menu's 删除分组 (feat 80): every member folds back to
    /// ungrouped and the block vanishes, while the lists themselves stay.
    /// An unknown group is inert.
    func deletePlaylistGroup(_ group: String) {
        guard LocalPlaylistGroupStore.names().contains(group) else { return }
        LocalPlaylistGroupStore.remove(group)
        if collapsedPlaylistGroups.contains(group) {
            collapsedPlaylistGroups.remove(group)
            persistCollapsedPlaylistGroups()
        }
        if playlistGroupOrder.contains(group) {
            playlistGroupOrder.removeAll { $0 == group }
            persistPlaylistGroupOrder()
        }
        refreshPlaylists()
        note("playlist group \(group) deleted")
    }

    /// Group section menu's 重命名分组 (feat 82): rewrites every member's
    /// binding to the new name in one write — a group renamed onto an
    /// existing one merges into a single block at read time. A blank new
    /// name, a self-rename, and an unknown group stay inert.
    func renamePlaylistGroup(_ group: String, to new: String) {
        guard LocalPlaylistGroupStore.names().contains(group) else { return }
        let trimmed = new.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != group else { return }
        LocalPlaylistGroupStore.rename(group, to: new)
        if collapsedPlaylistGroups.contains(group) {
            collapsedPlaylistGroups.remove(group)
            collapsedPlaylistGroups.insert(trimmed)
            persistCollapsedPlaylistGroups()
        }
        if playlistGroupOrder.contains(group) {
            playlistGroupOrder = playlistGroupOrder.map { $0 == group ? trimmed : $0 }
            persistPlaylistGroupOrder()
        }
        refreshPlaylists()
        note("playlist group \(group) renamed to \(trimmed)")
    }

    /// Playlist multi-select's 加队列: joins the checked rows to Up Next in
    /// the playlist's stored order — the same resolved-rows append shape
    /// as appendPlaylist, so a row already queued duplicates like any
    /// other append.
    func appendIndicesToQueue(indices: [Int]) async {
        let rows = indices.map { queue[$0] }
        guard !rows.isEmpty else { return }
        queue.append(contentsOf: rows)
        if let toast = PlaybackState.appendedToast(count: rows.count) {
            await showAppendToast(toast)
        }
    }

    /// The queue indices a playlist maps to, in the playlist's own order —
    /// rows the catalog no longer carries fold out.
    func playlistIndices(name: String) -> [Int] {
        let wanted = playlists.first(where: { $0.name == name })?.bvids ?? []
        return PlaybackState.playlistOrder(catalogBvids: queue.map(\.bvid), wanted: wanted)
    }

    /// YouTube Music's playlist playback: the list takes over Up Next — the
    /// queue becomes the playlist's own catalog rows in the list's order, so
    /// advancing walks the list and repeat-all wraps inside it instead of the
    /// whole catalog. Rows the catalog no longer carries fold out
    /// (playlistOrder); the old radio context ends with the old queue.
    func playPlaylist(_ name: String) async {
        let indices = playlistIndices(name: name)
        guard let first = indices.first else {
            note("playlist \(name) empty in catalog")
            return
        }
        queue = indices.map { queue[$0] }
        queueIndex = 0
        await play(at: 0)
    }

    /// The playlist's plain-text export for the detail page's ShareLink:
    /// catalog rows in playlist order.
    func playlistShareText(_ name: String) -> String {
        let rows = playlistIndices(name: name).map {
            (title: queue[$0].title, artist: queue[$0].artist)
        }
        return PlaybackState.playlistShareText(name: name, rows: rows)
    }

    /// One .m3u temp file per non-empty playlist (CacheView's 歌单备份
    /// section gains the interop export): the JSON backup is the app's
    /// own round-trip format, the m3u is the generic one any reader (VLC,
    /// foobar2000) can open. Rows follow the playlist's stored order with
    /// non-catalog bvids folding out (playlistOrder, the same rule
    /// playPlaylist walks). A `/` or `:` in the playlist name flattens to
    /// a dash so the temp file always writes; playlist names are unique
    /// (rename refuses an existing target), so one pass needs no
    /// collision suffix.
    func playlistM3UFiles() -> [URL] {
        var urls: [URL] = []
        for entry in playlists where !entry.bvids.isEmpty {
            let indices = PlaybackState.playlistOrder(catalogBvids: queue.map(\.bvid), wanted: entry.bvids)
            let rows = indices.map { index -> (title: String, artist: String, duration: Double, url: String) in
                let track = queue[index]
                return (track.title, track.artist, track.duration, track.bilibiliURL.absoluteString)
            }
            let text = PlaybackState.playlistM3U(name: entry.name, rows: rows)
            let safe = entry.name.replacingOccurrences(of: "/", with: "-")
                .replacingOccurrences(of: ":", with: "-")
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("\(safe).m3u")
            guard let data = text.data(using: .utf8) else { continue }
            do {
                try data.write(to: url, options: .atomic)
                urls.append(url)
            } catch {
                note("m3u write failed: \(error.localizedDescription)")
            }
        }
        return urls
    }

    /// m3u 歌单导入 (feat 75, the import half of the 74 export): scans
    /// the picked text back into ordered bvids (PlaybackState.m3uBvids)
    /// and keeps only the ones the current queue already carries — an
    /// m3u can never invent catalog rows, and the skipped tally reports
    /// what folded out — then lands them in the named list through the
    /// same create/append merge the JSON backup walks (an existing name
    /// only gains tracks it lacks; append dedupes by itself). The name
    /// prefers the #PLAYLIST directive and falls back to the file name.
    /// Sync on purpose: matching is pure queue membership, no cid walks
    /// like the fav import. Zero matches creates no empty list and
    /// returns nil for the UI to report.
    @discardableResult
    func importM3U(text: String, fallbackName: String) -> (matched: Int, skipped: Int, joined: Int)? {
        let name = PlaybackState.m3uPlaylistName(text: text)
            ?? fallbackName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            note("m3u import unnamed")
            return nil
        }
        let wanted = PlaybackState.m3uBvids(text: text)
        let catalog = Set(queue.map(\.bvid))
        let matched = wanted.filter { catalog.contains($0) }
        guard !matched.isEmpty else {
            note("m3u import \(name): 0 of \(wanted.count) in catalog")
            return nil
        }
        let skipped = wanted.count - matched.count
        let joined: Int
        if LocalPlaylistStore.playlists().contains(where: { $0.name == name }) {
            joined = LocalPlaylistStore.append(bvids: matched, name: name)
        } else {
            LocalPlaylistStore.create(name)
            joined = LocalPlaylistStore.append(bvids: matched, name: name)
        }
        refreshPlaylists()
        note("m3u import \(name): +\(joined) of \(matched.count), \(skipped) skipped")
        return (matched.count, skipped, joined)
    }

    /// The playlist page's 随机播放: identical takeover with shuffle armed,
    /// so every advance jumps inside the list. Toggling off later is the
    /// player screen's own shuffle chip.
    func playPlaylistShuffled(_ name: String) async {
        if !isShuffle { toggleShuffle() }
        await playPlaylist(name)
    }

    /// The playlist page's 加入队列: the list's own rows line up at the
    /// queue's tail without touching playback, so the current song keeps
    /// playing while the list waits its turn. The indices snapshot into
    /// track values first — they name positions in the pre-append queue.
    func appendPlaylist(_ name: String) async {
        let rows = playlistIndices(name: name).map { queue[$0] }
        guard !rows.isEmpty else {
            note("playlist \(name) empty in catalog")
            return
        }
        queue.append(contentsOf: rows)
        if let toast = PlaybackState.appendedToast(count: rows.count) {
            await showAppendToast(toast)
        }
    }

    /// 组内播放 (feat 81): a playlist group's members' tracks take over
    /// Up Next, flattened in page order. The same takeover playPlaylist
    /// walks — the queue becomes the group's catalog rows, tracks the
    /// catalog no longer carries fold out and duplicates play once
    /// (playlistOrder over the flatten) — so advancing stays inside the
    /// group; the old radio context ends with the old queue.
    func playPlaylistGroup(_ group: String) async {
        let wanted = PlaybackState.playlistGroupBvids(
            playlists: playlists, groups: playlistGroups, group: group)
        let indices = PlaybackState.playlistOrder(catalogBvids: queue.map(\.bvid), wanted: wanted)
        guard let first = indices.first else {
            note("group \(group) empty in catalog")
            return
        }
        queue = indices.map { queue[$0] }
        queueIndex = 0
        await play(at: 0)
    }

    /// The group header's 加入队列: the same flatten lines up at the
    /// queue's tail without touching playback.
    func appendPlaylistGroup(_ group: String) async {
        let wanted = PlaybackState.playlistGroupBvids(
            playlists: playlists, groups: playlistGroups, group: group)
        let rows = PlaybackState.playlistOrder(catalogBvids: queue.map(\.bvid), wanted: wanted).map { queue[$0] }
        guard !rows.isEmpty else {
            note("group \(group) empty in catalog")
            return
        }
        queue.append(contentsOf: rows)
        if let toast = PlaybackState.appendedToast(count: rows.count) {
            await showAppendToast(toast)
        }
    }

    // MARK: 收藏夹导入 (feat 65)

    /// The import sheet's live status line ("第 2 页…"), nil when idle. The
    /// sheet reads it instead of a toast so a multi-page pull reports as it
    /// goes.
    private(set) var favImportStatus: String?

    /// feat 76 订阅: the last successful fav import's (fid, title), so the
    /// sheet can offer the subscription toggle without re-parsing the
    /// field — only the funnel knows which folder actually landed.
    private(set) var lastFavImport: (fid: String, title: String)?

    /// The playlists page's B 站收藏夹导入: a shared folder link or bare
    /// fid pulls page by page, and every valid row joins the catalog and
    /// the new playlist. Unrecognized input and a pull that returns
    /// nothing both note and return nil (the sheet's failure line); the
    /// fetch half stops at 5 pages (100 rows) so a huge folder can't run
    /// the network leg forever.
    @discardableResult
    func importBiliFavorites(input: String) async -> String? {
        guard let fid = BiliFav.parseFid(input) else {
            note("fav import bad input")
            return nil
        }
        let title = await BiliDirectClient.shared.favFolderTitle(fid: fid) ?? "收藏夹 \(fid)"
        var all: [BiliSearchItem] = []
        var total = 0
        for page in 1...5 {
            favImportStatus = "导入中 第 \(page) 页…"
            guard let leg = try? await BiliDirectClient.shared.favFolderItems(fid: fid, page: page) else {
                note("fav import page \(page) failed")
                break
            }
            total = leg.total
            all.append(contentsOf: leg.items)
            if all.count >= leg.total { break }
        }
        guard !all.isEmpty else {
            favImportStatus = nil
            note("fav import empty")
            return nil
        }
        let added = await applyFavImport(items: all, folderTitle: title)
        favImportStatus = nil
        lastFavImport = (fid: fid, title: title)
        note("fav import \(added) into \(title) (folder total \(total))")
        return "已导入 \(added) 首到《\(title)》"
    }

    /// The import's catalog+store half, callable without the network leg:
    /// rows resolve their missing cid through the same pagelist hop the
    /// search append uses, then join the queue (the catalog a playlist
    /// projects from) and their bvids join the playlist store. A row
    /// already in the queue only joins the playlist — queueing it twice
    /// would duplicate it like any other append; a row whose cid hop fails
    /// skips both ends, since a stored bvid without a catalog row is
    /// invisible anyway. Same-named playlist folds into the cloud-restore
    /// merge shape (create when new, append the missing bvids when not).
    /// The smoke probe drives this half directly, so the queue/store write
    /// chain stays testable with zero network.
    @discardableResult
    func applyFavImport(items: [BiliSearchItem], folderTitle: String) async -> Int {
        for item in items {
            if queue.contains(where: { $0.bvid == item.bvid }) {
                continue
            }
            guard let cid = try? await BiliDirectClient.shared.firstCID(bvid: item.bvid),
                  cid != 0 else {
                note("fav import no cid \(item.bvid)")
                continue
            }
            queue.append(Self.searchTrack(item, cid: cid, album: "收藏夹"))
        }
        let bvids = items.filter { item in queue.contains(where: { $0.bvid == item.bvid }) }.map(\.bvid)
        if bvids.isEmpty {
            note("fav import nothing resolved")
            return 0
        }
        let joined: Int
        if LocalPlaylistStore.playlists().contains(where: { $0.name == folderTitle }) {
            joined = LocalPlaylistStore.append(bvids: bvids, name: folderTitle)
        } else {
            LocalPlaylistStore.create(folderTitle)
            joined = LocalPlaylistStore.append(bvids: bvids, name: folderTitle)
        }
        refreshPlaylists()
        if bvids.count > joined {
            note("fav import \(bvids.count - joined) already listed")
        }
        return bvids.count
    }

    // MARK: 收藏夹订阅同步 (feat 76, YTM's auto-synced playlist)

    /// The import sheet's 订阅 toggle (via the funnel's lastFavImport) and
    /// the playlist menu's 取消订阅 row both land here — the store is the
    /// only state, so the wrappers stay one line each.
    func recordFavSubscription(fid: String, title: String) {
        LocalFavSubStore.record(fid: fid, playlistName: title)
        note("fav subscribe \(fid) → \(title)")
    }

    func removeFavSubscription(fid: String) {
        LocalFavSubStore.remove(fid)
        note("fav unsubscribe \(fid)")
    }

    /// The playlist menu's binding lookup (by name, since the menu only
    /// holds the list's name).
    func favSubscription(for name: String) -> LocalFavSubStore.Binding? {
        LocalFavSubStore.binding(for: name)
    }

    /// The sync's plan+write half, callable without the network leg (the
    /// smoke probe drives it directly): plans a folder pull against the
    /// playlist's rows, feeds the newcomers through applyFavImport (the
    /// same queue join + cid hop + create/append chain the first import
    /// used), and re-stamps the binding so a zero-addition pass still
    /// marks the list synced. A binding whose list vanished (renamed off
    /// store, deleted by hand) folds out here instead of re-creating a
    /// list — the delete/rename cascades normally move or drop it.
    @discardableResult
    func favSyncApply(items: [BiliSearchItem], playlistName: String) async -> Int {
        guard let binding = LocalFavSubStore.binding(for: playlistName) else {
            note("fav sync no binding \(playlistName)")
            return 0
        }
        let existing = LocalPlaylistStore.playlists()
            .first(where: { $0.name == playlistName })?.bvids ?? []
        let plan = PlaybackState.favSyncPlan(existing: existing, fetched: items)
        guard !plan.newItems.isEmpty else {
            LocalFavSubStore.record(fid: binding.fid, playlistName: playlistName)
            note("fav sync \(playlistName) nothing new (skipped \(plan.skippedCount))")
            return 0
        }
        let resolved = await applyFavImport(items: plan.newItems, folderTitle: playlistName)
        LocalFavSubStore.record(fid: binding.fid, playlistName: playlistName)
        note("fav sync \(playlistName) +\(resolved) (skipped \(plan.skippedCount))")
        return resolved
    }

    /// One full sync pass over every binding: pull the folder pages (the
    /// import's same 5-page cap), plan against the bound list, apply the
    /// newcomers. Returns the toast line for a manual sync; the library's
    /// appear runs the same pass silently (its nil/failure both note).
    /// CI's empty pull legs make each pass a no-op there, so the appear
    /// hook is smoke-safe.
    @discardableResult
    func syncFavSubscriptions() async -> String? {
        let bindings = LocalFavSubStore.all()
        guard !bindings.isEmpty else { return nil }
        var addedTotal = 0
        var syncedCount = 0
        for binding in bindings {
            guard LocalPlaylistStore.playlists().contains(where: { $0.name == binding.playlistName }) else {
                LocalFavSubStore.remove(binding.fid)
                note("fav sync stale binding \(binding.fid) → \(binding.playlistName)")
                continue
            }
            var fetched: [BiliSearchItem] = []
            for page in 1...5 {
                guard let leg = try? await BiliDirectClient.shared.favFolderItems(fid: binding.fid, page: page) else {
                    note("fav sync page \(page) failed \(binding.fid)")
                    break
                }
                fetched.append(contentsOf: leg.items)
                if fetched.count >= leg.total { break }
            }
            guard !fetched.isEmpty else { continue }
            addedTotal += await favSyncApply(items: fetched, playlistName: binding.playlistName)
            syncedCount += 1
        }
        let summary = syncedCount == 0 ? nil : "已同步 \(syncedCount) 个收藏夹，新增 \(addedTotal) 首"
        note("fav sync pass \(addedTotal) added over \(syncedCount)/\(bindings.count)")
        return summary
    }

    /// The artist page's rows: catalog indices whose artist matches the
    /// name case-insensitively, in catalog order.
    func artistIndices(_ name: String) -> [Int] {
        queue.indices.filter { queue[$0].artist.localizedCaseInsensitiveCompare(name) == .orderedSame }
    }

    /// The artist page's 播放全部: the same queue takeover as a playlist.
    func playArtist(_ name: String) async {
        let indices = artistIndices(name)
        guard let first = indices.first else {
            note("artist \(name) empty in catalog")
            return
        }
        queue = indices.map { queue[$0] }
        queueIndex = 0
        await play(at: 0)
    }

    /// The artist page's 随机播放: identical takeover with shuffle armed.
    func playArtistShuffled(_ name: String) async {
        if !isShuffle { toggleShuffle() }
        await playArtist(name)
    }

    /// The artist page's 开始电台 (YTM's artist-page Radio pill): one
    /// seeded die roll picks the start track from the artist's own rows —
    /// every tap lands a fresh start, the roll counter keeping back-to-back
    /// taps inside the same epoch second apart — then the shared radio
    /// takeover replaces the queue with that single track and extends
    /// beyond the artist through related songs. Unlike 随机播放 the
    /// artist's rows do not survive: the radio's related material, not a
    /// shuffled catalog, is what rolls on.
    func playArtistRadio(_ name: String) async {
        let indices = artistIndices(name)
        artistRadioRolls += 1
        let seed = UInt64(bitPattern: Int64(Date().timeIntervalSince1970)) &+ UInt64(artistRadioRolls)
        guard let seedIndex = PlaybackState.artistRadioSeed(indices: indices, seed: seed), seedIndex < queue.count else {
            note("artist \(name) empty in catalog")
            return
        }
        await seedRadio(from: queue[seedIndex])
    }

    /// The artist page's 加入队列: the artist's own rows line up at the
    /// queue's tail without touching playback, so the current song keeps
    /// playing while the artist waits its turn. The indices snapshot into
    /// track values first — they name positions in the pre-append queue.
    func appendArtist(_ name: String) async {
        let rows = artistIndices(name).map { queue[$0] }
        guard !rows.isEmpty else {
            note("artist \(name) empty in catalog")
            return
        }
        queue.append(contentsOf: rows)
        if let toast = PlaybackState.appendedToast(count: rows.count) {
            await showAppendToast(toast)
        }
    }

    /// The album page's rows: catalog indices whose album matches the
    /// name case-insensitively, in catalog order.
    func albumIndices(_ name: String) -> [Int] {
        queue.indices.filter { queue[$0].album.localizedCaseInsensitiveCompare(name) == .orderedSame }
    }

    /// The album page's 播放全部: the same queue takeover as a playlist.
    func playAlbum(_ name: String) async {
        let indices = albumIndices(name)
        guard let first = indices.first else {
            note("album \(name) empty in catalog")
            return
        }
        queue = indices.map { queue[$0] }
        queueIndex = 0
        await play(at: 0)
    }

    /// The album page's 随机播放: identical takeover with shuffle armed.
    func playAlbumShuffled(_ name: String) async {
        if !isShuffle { toggleShuffle() }
        await playAlbum(name)
    }

    /// The album page's 加入队列: the album's own rows line up at the
    /// queue's tail without touching playback, so the current song keeps
    /// playing while the album waits its turn. The indices snapshot into
    /// track values first — they name positions in the pre-append queue.
    func appendAlbum(_ name: String) async {
        let rows = albumIndices(name).map { queue[$0] }
        guard !rows.isEmpty else {
            note("album \(name) empty in catalog")
            return
        }
        queue.append(contentsOf: rows)
        if let toast = PlaybackState.appendedToast(count: rows.count) {
            await showAppendToast(toast)
        }
    }

    /// The search page's enqueue: a hit carries only bvid, so pagelist
    /// supplies the missing cid before the row can play (the same gap the
    /// related-radio lane fills with the view API).
    /// Spotlight continuation: a system-search hit on an indexed track
    /// jumps straight to it in the queue, or appends through the shared
    /// append path (dedupe + cid resolve + toast) and plays it when it was
    /// never queued. A no-op when the track already plays — unless a feat
    /// 97 timestamped link rides along, in which case the playing track
    /// seeks to the link's seconds instead (a whole-second or more; the
    /// seek clamps like the scrub does).
    func acceptSpotlight(bvid: String, title: String, seekSeconds: Int? = nil) async {
        guard bvid != track.bvid else {
            if let seekSeconds, seekSeconds >= 1 {
                note("track link seek: \(track.bvid) to \(seekSeconds)s")
                seekToTimestamp(seconds: seekSeconds)
            }
            return
        }
        if let index = queue.firstIndex(where: { $0.bvid == bvid }) {
            await play(at: index)
            return
        }
        await appendSearchResult(
            BiliSearchItem(
                bvid: bvid,
                title: title.isEmpty ? bvid : title,
                author: "",
                durationSeconds: 0,
                pic: nil,
                play: 0
            ),
            album: "Spotlight"
        )
        if let index = queue.firstIndex(where: { $0.bvid == bvid }) {
            await play(at: index)
        }
    }

    /// 快捷指令的消费端：桥里的查询词先按队内标题命中直跳（Spotlight
    /// 续播同一入口），未命中拉搜索第一行直接开播。消费即清，App 重启
    /// 也不会重放同一个查询。
    func consumeShortcutQuery() async {
        guard let query = UserDefaults.standard.string(forKey: "shortcutPendingQuery"), !query.isEmpty else { return }
        UserDefaults.standard.removeObject(forKey: "shortcutPendingQuery")
        note("shortcut query: \(query)")
        if let index = queue.firstIndex(where: { $0.title.localizedCaseInsensitiveContains(query) }) {
            await play(at: index)
            return
        }
        let rows = (try? await BiliDirectClient.shared.search(keyword: query)) ?? []
        guard let row = rows.first else {
            note("shortcut search empty: \(query)")
            return
        }
        await playSearchResult(row, album: "快捷指令")
    }

    func appendSearchResult(_ item: BiliSearchItem, knownCID: UInt64? = nil, album: String = "搜索") async {
        guard !queue.contains(where: { $0.bvid == item.bvid }) else {
            note("already queued \(item.bvid)")
            return
        }
        // 合集行的 cid 由 ugc_season 现成给出，直通跳过 pagelist；
        // 搜索行仍要现解。
        let resolved: UInt64?
        if let knownCID {
            resolved = knownCID
        } else {
            resolved = try? await BiliDirectClient.shared.firstCID(bvid: item.bvid)
        }
        guard let cid = resolved, cid != 0 else {
            note("no cid for \(item.bvid)")
            return
        }
        queue.append(Self.searchTrack(item, cid: cid, album: album))
        if let toast = PlaybackState.appendedToast(count: 1) {
            await showAppendToast(toast)
        }
    }

    /// The catalog rows' 下一首播放 (YTM's Play next from a result row): a
    /// hit already in the queue jumps to directly after the playing row
    /// (the same Up Next move the queue menu uses), an unqueued one
    /// resolves its missing cid then slots in without disturbing playback.
    /// An empty queue falls back to the plain append — there is no "next"
    /// to speak of yet.
    func playSearchResultNext(_ item: BiliSearchItem, knownCID: UInt64? = nil, album: String = "搜索") async {
        if let existing = queue.firstIndex(where: { $0.bvid == item.bvid }) {
            if existing == queueIndex {
                note("already playing \(item.bvid)")
                return
            }
            playNext(at: existing)
            if queue.indices.contains(queueIndex + 1) {
                await showAppendToast(PlaybackState.nextUpToast(title: queue[queueIndex + 1].title))
            }
            return
        }
        let resolved: UInt64?
        if let knownCID {
            resolved = knownCID
        } else {
            resolved = try? await BiliDirectClient.shared.firstCID(bvid: item.bvid)
        }
        guard let cid = resolved, cid != 0 else {
            note("no cid for \(item.bvid)")
            return
        }
        let track = Self.searchTrack(item, cid: cid, album: album)
        guard let position = PlaybackState.insertNextPosition(count: queue.count, playing: queueIndex) else {
            queue.append(track)
            if let toast = PlaybackState.appendedToast(count: 1) {
                await showAppendToast(toast)
            }
            return
        }
        queue.insert(track, at: position)
        note("play next \(track.title)")
        await showAppendToast(PlaybackState.nextUpToast(title: track.title))
    }

    /// The search page's row tap (YouTube Music plays on row tap; the +
    /// only queues): resolve the missing cid, reuse the queue entry when
    /// the hit is already there, then start playback through the same
    /// play(at:) path a queue row tap uses.
    func playSearchResult(_ item: BiliSearchItem, knownCID: UInt64? = nil, album: String = "搜索") async {
        let resolved: UInt64?
        if let knownCID {
            resolved = knownCID
        } else {
            resolved = try? await BiliDirectClient.shared.firstCID(bvid: item.bvid)
        }
        guard let cid = resolved, cid != 0 else {
            note("no cid for \(item.bvid)")
            return
        }
        let index: Int
        if let existing = queue.firstIndex(where: { $0.bvid == item.bvid }) {
            index = existing
        } else {
            queue.append(Self.searchTrack(item, cid: cid, album: album))
            index = queue.count - 1
        }
        await play(at: index)
    }

    /// The track shape shared by both search-page actions (row tap plays,
    /// plus-button queues). Search hits come from bilibili, not the
    /// classified catalog — no badge until a real one exists.
    private static func searchTrack(_ item: BiliSearchItem, cid: UInt64, album: String = "搜索") -> DemoTrack {
        let sample = DemoTrack.bilibiliSample
        return DemoTrack(
            title: item.title,
            artist: item.author,
            album: album,
            artworkURL: item.pic ?? sample.artworkURL,
            lyrics: [],
            bilibiliURL: URL(string: "https://www.bilibili.com/video/\(item.bvid)")!,
            bvid: item.bvid,
            cid: cid,
            duration: Double(item.durationSeconds),
            playCount: 0,
            version: "",
            lyricsTranslation: []
        )
    }

    /// The result rows' 开始电台 (YTM's Start radio from the row menu): the
    /// tapped track takes the queue over — the old radio context ends with
    /// the old queue — and its related songs line up behind it, with the
    /// radio toggle turned on so later advances keep extending. An
    /// unqueued hit resolves its missing cid through the same lane the
    /// other row actions use.
    func startSearchResultRadio(_ item: BiliSearchItem, knownCID: UInt64? = nil, album: String = "电台") async {
        let resolved: UInt64?
        if let knownCID {
            resolved = knownCID
        } else {
            resolved = try? await BiliDirectClient.shared.firstCID(bvid: item.bvid)
        }
        guard let cid = resolved, cid != 0 else {
            note("no cid for \(item.bvid)")
            return
        }
        let seed: DemoTrack
        if let existing = queue.firstIndex(where: { $0.bvid == item.bvid }) {
            seed = queue[existing]
        } else {
            seed = Self.searchTrack(item, cid: cid, album: album)
        }
        await seedRadio(from: seed)
    }

    /// The shared radio takeover: one track becomes the whole queue — the
    /// old radio context ends with the old queue — and its related songs
    /// line up behind it. Both the result-row menus (search hit) and the
    /// queue's track menu (queued track, cid already in hand) land here.
    /// Turning the toggle on seeds the tail itself; already-on radio
    /// still extends for this new seed.
    func seedRadio(from seed: DemoTrack) async {
        radioBvids.removeAll()
        queue = [seed]
        queueIndex = 0
        await play(at: 0)
        if !isRadioOn {
            setRadio(on: true)
        } else {
            await extendQueueWithRadio()
        }
        note("radio started from \(seed.bvid)")
    }

    /// The album page's siblings (YTM's "more from the artist"): the hero
    /// artist's other albums in first-seen order, the page's own album
    /// folded out by otherAlbumGroups.
    func albumSiblings(_ name: String, artist: String) -> [(name: String, count: Int)] {
        PlaybackState.otherAlbumGroups(
            albums: artistIndices(artist).map { queue[$0].album },
            excluding: name
        )
    }

    /// The artist/album pages' hero line (YTM's aggregate runtime): the
    /// group's own "N 首 · X 分钟" spelled by queueSummary, which those
    /// pages share with the queue title.
    func runtimeSummary(_ indices: [Int]) -> String {
        PlaybackState.queueSummary(
            count: indices.count,
            totalSeconds: indices.reduce(0) { $0 + queue[$1].duration }
        )
    }

    /// 每日混合's candidates: the pure mix over this queue from local
    /// signals, seeded by the calendar day so the order shifts daily.
    /// 换一批 (YTM's Daily Mix refresh): each tap advances the seed the mix
    /// rotates by, so the same scored candidates come back in a fresh order.
    var mixReshuffles = 0

    var dailyMixBvids: [String] {
        PlaybackState.dailyMix(
            counts: localPlayCounts, liked: likedBvids, disliked: dislikedBvids, recent: recentBvids,
            catalogBvids: queue.map(\.bvid),
            daySeed: Int(Date().timeIntervalSince1970 / 86400) + mixReshuffles, limit: 25
        )
    }

    /// 换一批's action: bump the rotation seed; the recomputed mix lands in
    /// a different order on the next observation.
    func reshuffleDailyMix() {
        mixReshuffles += 1
        note("mix reshuffle \(mixReshuffles)")
    }

    /// 每日混合's play action: the same queue takeover as a playlist — the
    /// mix becomes Up Next in its scored order.
    func playDailyMix() async {
        let indices = PlaybackState.playlistOrder(catalogBvids: queue.map(\.bvid), wanted: dailyMixBvids)
        guard !indices.isEmpty else {
            note("no mix yet — play or like something first")
            return
        }
        queue = indices.map { queue[$0] }
        queueIndex = 0
        await play(at: 0)
    }

    /// 超级混音's roll counter: every tap advances the seed, so the next
    /// observation is a fresh order — YTM's Supermix re-rolls per start,
    /// unlike the daily mix's once-per-day rotation.
    var supermixRolls = 0

    /// 77's artist-radio roll counter: same per-tap re-roll contract as
    /// supermixRolls, so two 开始电台 taps inside the same epoch second
    /// still seed different start tracks.
    var artistRadioRolls = 0

    /// 超级混音's pool: the dice roll over liked + counted + recent + the
    /// radio's related material. The seed folds the roll counter into the
    /// epoch second so consecutive taps within the same second still land
    /// different orders.
    var supermixBvids: [String] {
        PlaybackState.supermix(
            counts: localPlayCounts, liked: likedBvids, disliked: dislikedBvids, recent: recentBvids,
            related: Array(radioBvids), catalogBvids: queue.map(\.bvid),
            shuffleSeed: UInt64(bitPattern: Int64(Date().timeIntervalSince1970)) &+ UInt64(supermixRolls), limit: 30
        )
    }

    /// 换一批's action (YTM's Supermix refresh): bump the roll counter; the
    /// recomputed mix lands in a fresh order on the next observation.
    func rerollSupermix() {
        supermixRolls += 1
        note("supermix roll \(supermixRolls)")
    }

    /// 超级混音's play action: the same queue takeover as the daily mix —
    /// the roll becomes Up Next in shuffled order, and the counter bump
    /// before computing guarantees each tap is a genuinely new roll.
    func playSupermix() async {
        supermixRolls += 1
        let indices = PlaybackState.playlistOrder(catalogBvids: queue.map(\.bvid), wanted: supermixBvids)
        guard !indices.isEmpty else {
            note("no supermix yet — like, play or run the radio first")
            return
        }
        queue = indices.map { queue[$0] }
        queueIndex = 0
        await play(at: 0)
        note("supermix started q=\(queue.count) roll=\(supermixRolls)")
    }

    /// 曲库's roll counter: every tap advances the seed, so consecutive
    /// taps within the same second still land different orders (the
    /// supermix's roll pattern).
    var libraryShuffleRolls = 0

    /// 62's 全部随机播放 (YTM's Library Songs shuffle): the sheet's visible
    /// rows become Up Next in a freshly rolled order — the queue takeover
    /// the supermix and 热门 50 share, fed by the sheet's own projection.
    /// An empty pool (no rows match the current filters) is a no-op note.
    func playLibraryShuffled(indices: [Int]) async {
        guard !indices.isEmpty else {
            note("no library rows to shuffle — the filters emptied the sheet")
            return
        }
        libraryShuffleRolls += 1
        let order = PlaybackState.libraryShuffleOrder(
            indices: indices,
            seed: UInt64(bitPattern: Int64(Date().timeIntervalSince1970)) &+ UInt64(libraryShuffleRolls)
        )
        queue = order.map { queue[$0] }
        queueIndex = 0
        await play(at: 0)
        note("library shuffled q=\(queue.count) roll=\(libraryShuffleRolls)")
    }

    /// 热门 50's rows: the pure chart over this queue's play counts.
    var hotChartBvids: [String] {
        PlaybackState.hotChart(counts: localPlayCounts, catalogBvids: queue.map(\.bvid), limit: 50)
    }

    /// 热门 50's play action: the same queue takeover as the daily mix —
    /// the chart becomes Up Next in ranked order.
    func playHotChart() async {
        let indices = PlaybackState.playlistOrder(catalogBvids: queue.map(\.bvid), wanted: hotChartBvids)
        guard !indices.isEmpty else {
            note("chart is empty — play something first")
            return
        }
        queue = indices.map { queue[$0] }
        queueIndex = 0
        await play(at: 0)
    }

    /// Parks the current track's playhead in the resume store. Cheap enough
    /// to call on every progress tick — the store buckets writes internally.
    func saveResumePosition() {
        guard progress > 0, progress < 1 else { return }
        LocalResumePosition.saveBucketed(bvid: track.bvid, seconds: elapsedSeconds)
    }

    /// Mirrors LocalPlayHistory so the queue sheet observes changes; the
    /// store stays the source of truth across launches. The inline default
    /// keeps init's early self-calls legal before the load line.
    private(set) var recentBvids: [String] = []

    /// Mirrors LocalListenLater's ordered entries so the library entry and
    /// the 稍后听 page observe changes; array order IS the page order and
    /// the play order. Same inline-default pattern as recentBvids.
    private(set) var listenLaterBvids: [String] = []

    // MARK: Catalog refresh (Up Next pull to refresh)

    /// Re-fetches the worker's track list without disturbing playback: a
    /// failed load returns [] (the catalog never downgrades a working queue),
    /// and the playing row remaps by bvid so a mid-song refresh keeps its
    /// position. New videos from the worker show up without a relaunch.
    @discardableResult
    func refreshCatalog() async -> Bool {
        // A refresh implies reachability: retry the parked play reports too.
        kickPendingPlays()
        let fresh = await catalog.load(note: note)
        guard !fresh.isEmpty, !Task.isCancelled else { return false }
        applyCatalog(fresh)
        return true
    }

    private func applyCatalog(_ fresh: [DemoTrack]) {
        let freshBvids = fresh.map(\.bvid)
        let extras = Set(PlaybackState.radioExtras(currentBvids: queue.map(\.bvid), catalogBvids: freshBvids, radioBvids: radioBvids))
        let updated = DemoTrack.preservingCurrent(track, at: queueIndex, in: fresh + queue.filter { extras.contains($0.bvid) })
        queue = updated.tracks
        queueIndex = updated.index
        for item in fresh where playCounts[item.bvid] == nil {
            playCounts[item.bvid] = item.playCount
        }
        note("catalog refreshed \(fresh.count)")
    }

    /// YouTube Music's "Play next" from the Up Next context menu: moves the
    /// chosen row to directly after the playing row without disturbing
    /// playback.
    func playNext(at index: Int) {
        guard let order = PlaybackState.playedNext(count: queue.count, playing: queueIndex, target: index) else { return }
        queue = order.map { queue[$0] }
        queueIndex = order.firstIndex(of: queueIndex) ?? queueIndex
        // Same reorder reasoning as moveQueue: positions shift, the undo
        // snapshot's index goes stale.
        queueRemovalUndo = nil
        note("play next: \(queue[min(queueIndex + 1, queue.count - 1)].title)")
    }

    /// YouTube Music's "Add to queue" from the track context menu (图3): one
    /// more copy of the row's track lands at the queue's tail, playback
    /// untouched — YTM lets the same track wait twice, duplicates play once
    /// each. The row's own cid rides along, so zero resolution work; the
    /// shared append toast confirms the tail.
    func appendQueueItem(at index: Int) {
        guard queue.indices.contains(index) else { return }
        queue.append(queue[index])
        // Sync function: the toast rides a detached-look task like the
        // copy-link ones do (1616/1626).
        if let toast = PlaybackState.appendedToast(count: 1) {
            Task { await showAppendToast(toast) }
        }
    }

    /// YouTube Music's remove-from-queue (the Up Next swipe): drops one
    /// upcoming row without disturbing playback. The playing row is not
    /// removable — the queue always keeps the track that's sounding. Each
    /// removal arms the snackbar's undo snapshot, replacing any earlier one
    /// (YTM's 撤销 only reaches the latest removal).
    func removeQueue(at index: Int) {
        guard queue.indices.contains(index), index != queueIndex,
              let survivors = PlaybackState.removed(count: queue.count, playing: queueIndex, target: index) else { return }
        let title = queue[index].title
        let row = queue[index]
        queue = survivors.map { queue[$0] }
        queueIndex = survivors.firstIndex(of: queueIndex) ?? queueIndex
        queueRemovalUndo = QueueRemovalUndo(token: UUID(), index: index,
                                            postCount: queue.count, row: row)
        note("removed \(title)")
    }

    /// 60's batch remove (the 曲库 multi-select 移出 pill): a multi-select
    /// can include the sounding row, so it is silently dropped from the
    /// batch — the queue always keeps the track that's sounding — and a
    /// batch with nothing else left is refused with a note instead of a
    /// no-op. The undo pill is a single-removal affordance, so a batch
    /// drop is not armed for 撤销; one note names the size.
    func removeQueueIndices(indices: Set<Int>) {
        let removable = indices.subtracting([queueIndex])
        guard let survivors = PlaybackState.queueRemovalPlan(
            total: queue.count, playing: queueIndex, removing: removable) else {
            note("在播行不可移出")
            return
        }
        let titles = removable.map { queue[$0].title }
        queue = survivors.map { queue[$0] }
        queueIndex = survivors.firstIndex(of: queueIndex) ?? queueIndex
        note(PlaybackState.batchRemovalToast(count: titles.count))
    }

    /// 63's dedupe (the queue sheet's 去重 button): the pure plan names the
    /// duplicate rows and the 60 removeQueueIndices funnel does the actual
    /// removal — cursor remap, playing-row guard, persistence and the 撤销
    /// contract all stay in one place instead of a second removal path.
    /// A unique queue (or a single row) notes and returns nil so the button
    /// still gives feedback through the note chain.
    @discardableResult
    func deduplicateQueue() -> String? {
        guard !queue.isEmpty else { return nil }
        let plan = PlaybackState.queueDeduplicationPlan(
            keys: queue.map(\.bvid), current: queueIndex)
        guard !plan.isEmpty else {
            note("队列没有重复曲目")
            return nil
        }
        removeQueueIndices(indices: plan)
        let toast = PlaybackState.deduplicationToast(count: plan.count)
        note(toast)
        return toast
    }

    /// 61's batch download (the 曲库 multi-select 下载 pill): the same
    /// mirror contract as the removal pill — the pure plan gates the batch,
    /// here without the playing-row constraint since a download only reads
    /// the queue. Rows download one at a time through the single
    /// downloadAudio funnel (already-cached rows short-circuit, free-flow
    /// seeded rows with cid 0 return false without any network), so the
    /// loop stays a trickle like the Smart Downloads pass. The toast names
    /// the requested size; per-row failures stay silent exactly like the
    /// background warmup.
    func downloadSelected(indices: Set<Int>) {
        guard let plan = PlaybackState.batchDownloadPlan(
            total: queue.count, selection: indices) else { return }
        // Snapshot the rows synchronously: the loop outlives the tap and a
        // concurrent queue edit (移出 pill) could shift indices out of range.
        let rows = plan.map { queue[$0] }
        Task { [weak self] in
            for row in rows {
                guard let self else { return }
                _ = await self.downloadAudio(for: row)
            }
            self?.note(PlaybackState.batchDownloadToast(count: plan.count))
        }
    }

    /// YouTube Music's blocked artist (the queue row's long-press menu):
    /// flips an artist's block and reports the new state. Mirrors
    /// LocalBlockedArtistStore so SwiftUI observes changes; the auto-advance
    /// consults `blockedArtists` through blockedAdvance, while a manual
    /// skip is never intercepted.
    @discardableResult
    func toggleBlockedArtist(_ name: String) -> Bool {
        let blocked = LocalBlockedArtistStore.toggle(name)
        blockedArtists = LocalBlockedArtistStore.blockedArtists()
        note("blocked \(blocked ? "on" : "off") \(name)")
        return blocked
    }

    /// YouTube Music's subscribed channel (feat 54 关注歌手): flips an
    /// artist's follow and reports the new state. Mirrors
    /// LocalFollowedArtistStore so SwiftUI observes changes; the library's
    /// 我的关注 filter and the artist-page chip both consult `followedArtists`.
    @discardableResult
    func toggleFollowedArtist(_ name: String) -> Bool {
        let followed = LocalFollowedArtistStore.toggle(name)
        followedArtists = LocalFollowedArtistStore.followedArtists()
        note("followed \(followed ? "on" : "off") \(name)")
        return followed
    }

    /// B站's danmaku keyword block (the settings drawer's 屏蔽词): adds one
    /// trimmed, deduplicated word at the front of the persisted list and
    /// mirrors it for SwiftUI. The overlay's filter reads the mirror
    /// directly, so the very next comment already obeys.
    @discardableResult
    func addDanmakuKeyword(_ word: String) -> Bool {
        let added = LocalDanmakuKeywordStore.add(word)
        danmakuKeywords = LocalDanmakuKeywordStore.keywords()
        note("danmaku keyword add \(added) \(word)")
        return added
    }

    func removeDanmakuKeyword(_ word: String) {
        LocalDanmakuKeywordStore.remove(word)
        danmakuKeywords = LocalDanmakuKeywordStore.keywords()
        note("danmaku keyword remove \(word)")
    }

    /// feat 46 弹幕设置持久化: the drawer's 透明度/滚动速度 chips write
    /// through here — the same setters a harness probe drives — so every
    /// tap lands in UserDefaults and the next launch opens at the same
    /// step. Sanitized on the way in, so a value outside the stepped cycle
    /// can never wedge the walk or leak into the persisted key.
    func setDanmakuOpacity(_ value: Double) {
        let sanitized = DanmakuSettings.sanitizedOpacity(value)
        guard sanitized != danmakuOpacity else { return }
        danmakuOpacity = sanitized
        UserDefaults.standard.set(sanitized, forKey: "danmaku_opacity")
        note("danmaku opacity \(DanmakuSettings.opacityLabel(for: sanitized))")
    }

    func setDanmakuSpeed(_ value: Double) {
        let sanitized = DanmakuSettings.sanitizedSpeed(value)
        guard sanitized != danmakuSpeed else { return }
        danmakuSpeed = sanitized
        UserDefaults.standard.set(sanitized, forKey: "danmaku_speed")
        note("danmaku speed \(DanmakuSettings.speedLabel(for: sanitized))")
    }

    /// feat 90 弹幕显示区域: the drawer's area chip writes through here —
    /// the same setter a harness probe drives — so every tap lands in
    /// UserDefaults and the overlay's lane cap re-derives on the next
    /// sample frame.
    func setDanmakuAreaRatio(_ value: Double) {
        let sanitized = DanmakuSettings.sanitizedAreaRatio(value)
        guard sanitized != danmakuAreaRatio else { return }
        danmakuAreaRatio = sanitized
        UserDefaults.standard.set(sanitized, forKey: "danmaku_area_ratio")
        note("danmaku area \(DanmakuSettings.areaLabel(for: sanitized))")
    }

    /// feat 91 画面调节: the fullscreen cover's picture chip writes through
    /// here — the same setter a harness probe drives — so every tap lands
    /// in UserDefaults and the picture layer re-grades on the next render
    /// pass. The overlay text never re-grades with it.
    func setPictureFilter(_ filter: PlaybackState.PictureFilter) {
        guard filter != pictureFilter else { return }
        pictureFilter = filter
        UserDefaults.standard.set(filter.rawValue, forKey: "picture_filter")
        note("picture filter \(filter.rawValue)")
    }

    /// feat 57 CC 字幕开关: the settings drawer's chip writes through here,
    /// persisted so the next launch keeps the choice. YTM shows captions by
    /// default, so the initial value is on.
    func setSubtitlesOn(_ value: Bool) {
        guard value != isSubtitlesOn else { return }
        isSubtitlesOn = value
        UserDefaults.standard.set(value, forKey: "subtitle_cc_on")
        note("subtitles \(value ? "on" : "off")")
    }

    /// feat 48 弹幕校时: the drawer's 校时 chip writes through here — the
    /// same setter a harness probe drives — so the offset lands in
    /// UserDefaults and the overlay's clock shift re-derives on the next
    /// sample frame.
    func setDanmakuTimelineOffset(_ value: Double) {
        let sanitized = DanmakuSettings.sanitizedOffset(value)
        guard sanitized != danmakuTimelineOffset else { return }
        danmakuTimelineOffset = sanitized
        UserDefaults.standard.set(sanitized, forKey: "danmaku_offset")
        note("danmaku offset \(DanmakuSettings.offsetLabel(for: sanitized))")
    }

    /// feat 49 画面比例: the fullscreen controls' gravity chip writes
    /// through here — the same setter a harness probe drives — so the
    /// mode lands in UserDefaults and the video layer re-derives its
    /// AVPlayerLayer.gravity on the next updateUIView pass.
    func setVideoGravity(_ value: String) {
        let sanitized = PlaybackState.sanitizedVideoGravity(value)
        guard sanitized != videoGravity else { return }
        videoGravity = sanitized
        UserDefaults.standard.set(sanitized, forKey: "video_gravity")
        note("video gravity \(PlaybackState.videoGravityLabel(for: sanitized))")
    }

    /// feat 50 封面主色渐变: the cover sampler writes through here — the
    /// same setter a harness probe drives — so the tint lands in
    /// UserDefaults and the gradient layers re-derive their Color on the
    /// next render. A mangled stored value falls back to the neutral seed.
    func setDominantBackdrop(_ value: String) {
        let sanitized = PlaybackState.sanitizedBackdrop(value)
        guard sanitized != dominantBackdrop else { return }
        dominantBackdrop = sanitized
        UserDefaults.standard.set(sanitized, forKey: "dominant_backdrop")
        note("dominant backdrop \(PlaybackState.backdropLabel(for: sanitized))")
    }

    /// feat 51 A-B 段落循环: the chip drives the whole pair through here —
    /// the same setter a harness probe drives — so the window survives the
    /// sanitize as one atomic write and an inverted pair collapses to
    /// unarmed instead of firing the rewind every tick. A lone point
    /// survives as the armed waiting state. Not persisted: see the
    /// property comment.
    func setABLoop(start: Double?, end: Double?) {
        let pair = PlaybackState.sanitizedABLoop(start: start, end: end)
        guard pair.0 != abLoopStart || pair.1 != abLoopEnd else { return }
        abLoopStart = pair.0
        abLoopEnd = pair.1
        note("a-b loop \(PlaybackState.abLoopLabel(start: abLoopStart, end: abLoopEnd))")
    }

    /// feat 51's disarm: the chip's third state and the probe's net-zero
    /// restore both land here, so the label falls back to the plain name
    /// and the tick gate drops out of the clock.
    func clearABLoop() {
        guard abLoopStart != nil || abLoopEnd != nil else { return }
        abLoopStart = nil
        abLoopEnd = nil
        note("a-b loop cleared")
    }

    /// feat 50 封面主色渐变's sampler: the fresh cover votes in a 16×16
    /// RGBA raster through the pinned saturation-weighted average, and a
    /// well-formed hex lands in the persisted setter. Runs on the same
    /// MainActor turn as the artwork write, so the gradient and the cover
    /// never disagree about which track they paint.
    private func sampleDominantBackdrop(from image: UIImage) {
        guard let cgImage = image.cgImage else { return }
        let width = 16, height = 16
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        let hex = PlaybackState.averagePixelColor(pixels)
        guard !hex.isEmpty else { return }
        setDominantBackdrop(hex)
    }

    /// 41's removal undo (YTM's remove-from-queue snackbar): the one armed
    /// snapshot. Value-type `row` holds the dropped track; `postCount` is
    /// queue.count right after the removal, so any later mutation that
    /// changes the count (appends, clears, takeovers) silently invalidates
    /// the offer through `removalUndoOffer` — only pure reorders need their
    /// explicit retirement above.
    struct QueueRemovalUndo {
        let token: UUID
        /// The removed row's pre-removal index.
        let index: Int
        let postCount: Int
        let row: DemoTrack
    }

    private(set) var queueRemovalUndo: QueueRemovalUndo?

    /// What the snackbar may still act on: the snapshot only while the
    /// queue's count still matches the moment the removal landed.
    var removalUndoOffer: QueueRemovalUndo? {
        guard let undo = queueRemovalUndo, queue.count == undo.postCount else { return nil }
        return undo
    }

    /// The snackbar's 撤销: re-inserts the latest removed row at its
    /// original position and restores the playing cursor through the pure
    /// inverse, so the sounding row keeps sounding. One-shot — the snapshot
    /// retires whether or not the queue still accepts it. Returns the
    /// restored title for the probe's note chain, nil when the offer was
    /// already stale.
    @discardableResult
    func undoLastQueueRemoval() -> String? {
        guard let undo = queueRemovalUndo, queue.count == undo.postCount,
              let plan = PlaybackState.undoRemoval(count: queue.count, playing: queueIndex,
                                                   removedIndex: undo.index) else {
            queueRemovalUndo = nil
            return nil
        }
        queue.insert(undo.row, at: plan.insertAt)
        queueIndex = plan.playing
        queueRemovalUndo = nil
        note("undo: \(undo.row.title) restored at \(plan.insertAt)")
        return undo.row.title
    }

    /// The snackbar's own auto-retire: only the snapshot matching the timer
    /// that fired goes away, so a newer removal's pill survives an older
    /// timer's sleep (same identity guard as showAppendToast).
    func dismissRemovalUndo(token: UUID) {
        if queueRemovalUndo?.token == token { queueRemovalUndo = nil }
    }

    /// 48's clear-queue undo (the same snackbar, cleared version): the
    /// whole pre-clear queue rides the snapshot, so 撤销 restores every
    /// evicted row and the playing cursor in one shot. `postCount` works
    /// like QueueRemovalUndo's: any later mutation that changes the count
    /// silently invalidates the offer through `clearUndoOffer`.
    struct QueueClearUndo {
        let token: UUID
        let preRows: [DemoTrack]
        let preIndex: Int
        let postCount: Int
    }

    private(set) var queueClearUndo: QueueClearUndo?

    /// What the snackbar may still act on: the snapshot only while the
    /// queue's count still matches the moment the clear landed.
    var clearUndoOffer: QueueClearUndo? {
        guard let undo = queueClearUndo, queue.count == undo.postCount else { return nil }
        return undo
    }

    /// 48's 清空队列 (YTM's clear queue in the queue menu): only the playing
    /// row survives, the sounding track never drops — the same invariant
    /// removal upholds. Returns the toast wording for the snackbar, nil
    /// when the pure gate refused (a one-row queue has nothing to clear).
    @discardableResult
    func clearQueue() -> String? {
        guard let survivors = PlaybackState.clearedSurvivors(count: queue.count, playing: queueIndex),
              queue.count - survivors.count > 0 else { return nil }
        let removed = queue.count - survivors.count
        queueClearUndo = QueueClearUndo(token: UUID(), preRows: queue, preIndex: queueIndex,
                                        postCount: survivors.count)
        queue = survivors.map { queue[$0] }
        queueIndex = 0
        let toast = PlaybackState.clearQueueToast(removed: removed)
        note(toast)
        return toast
    }

    /// The snackbar's 撤销 for a clear: restores the whole pre-clear queue
    /// and cursor in one shot. One-shot — the snapshot retires whether or
    /// not the queue still accepts it. Returns the restored row count for
    /// the probe's note chain, nil when the offer was already stale.
    @discardableResult
    func undoLastQueueClear() -> String? {
        guard let undo = queueClearUndo, queue.count == undo.postCount else {
            queueClearUndo = nil
            return nil
        }
        let restored = undo.preRows.count
        queue = undo.preRows
        queueIndex = undo.preIndex
        queueClearUndo = nil
        note("undo: queue restored \(restored) rows")
        return "\(restored)"
    }

    /// The clear snackbar's own auto-retire (same identity guard as
    /// dismissRemovalUndo).
    func dismissClearUndo(token: UUID) {
        if queueClearUndo?.token == token { queueClearUndo = nil }
    }

    // MARK: Like toggle (YouTube Music's thumb) + share

    /// Mirrors LocalLikeStore so SwiftUI observes changes; the store stays
    /// the source of truth across launches. The inline default keeps init's
    /// early self-calls (lock-screen wiring) legal before the load line.
    private(set) var likedBvids: Set<String> = []
    /// Thumbs-downed tracks (YouTube Music's 不感兴趣): mirrors
    /// LocalDislikeStore so SwiftUI observes changes. A dislike unlikes
    /// and hides the track from the daily mix.
    private(set) var dislikedBvids: Set<String> = []
    /// Blocked artists (YouTube Music's queue-row 屏蔽歌手): mirrors
    /// LocalBlockedArtistStore so SwiftUI observes changes. The auto-advance
    /// drops their queue rows; a manual skip is never intercepted.
    private(set) var blockedArtists: Set<String> = []
    /// 本地歌曲别名 (feat 67): mirrors LocalAliasStore so SwiftUI observes
    /// changes; every title render site funnels through displayName(for:)
    /// which prefers the alias and falls back to the original title.
    private(set) var trackAliases: [String: String] = [:]
    /// 歌单自定义封面 (feat 68): mirrors LocalPlaylistCoverStore so
    /// SwiftUI observes changes; the playlist row and detail hero funnel
    /// through playlistCoverURL(for:) which prefers the custom URL and
    /// falls back to the first-rows collage.
    private(set) var playlistCovers: [String: String] = [:]
    /// feat 54 Followed artists (YTM's subscribed channels → the library's
    /// 我的关注 filter): mirrors LocalFollowedArtistStore so SwiftUI
    /// observes changes; the artist-page chip and the library filter both
    /// read this set.
    private(set) var followedArtists: Set<String> = []
    /// B站's danmaku 屏蔽词: mirrors LocalDanmakuKeywordStore so SwiftUI
    /// observes changes; the overlay filters any comment whose text
    /// contains one of these keywords.
    private(set) var danmakuKeywords: [String] = []
    /// feat 46 弹幕设置持久化: the drawer's opacity/speed ride the model
    /// (like the keyword block) so SwiftUI observes the drawer's taps and a
    /// harness probe can drive the same write path. Seeds sanitize whatever
    /// UserDefaults holds, so a mangled stored value opens at the B站
    /// default instead of wedging the cycle walk.
    private(set) var danmakuOpacity = DanmakuSettings.sanitizedOpacity(
        UserDefaults.standard.double(forKey: "danmaku_opacity"))
    private(set) var danmakuSpeed = DanmakuSettings.sanitizedSpeed(
        UserDefaults.standard.double(forKey: "danmaku_speed"))
    /// feat 90 弹幕显示区域: the drawer's area ratio persists like
    /// opacity/speed, so a relaunch keeps the squeezed band instead of
    /// re-opening fullscreen.
    private(set) var danmakuAreaRatio = DanmakuSettings.sanitizedAreaRatio(
        UserDefaults.standard.double(forKey: "danmaku_area_ratio"))
    /// feat 91 画面调节: the fullscreen picture's filter persists like the
    /// danmaku knobs, so a relaunch keeps the graded picture instead of
    /// reopening on 标准. A missing or foreign name sanitizes to 标准.
    private(set) var pictureFilter = PlaybackState.sanitizedPictureFilter(
        UserDefaults.standard.string(forKey: "picture_filter") ?? "")
    /// feat 48 弹幕校时: the drawer's timeline offset persists like
    /// opacity/speed, so a relaunch keeps the corrected sync instead of
    /// re-drifting every session.
    private(set) var danmakuTimelineOffset = DanmakuSettings.sanitizedOffset(
        UserDefaults.standard.double(forKey: "danmaku_offset"))
    /// feat 49 画面比例: the fullscreen controls' gravity chip ("适应全屏" /
    /// "裁切填充"). Seeds sanitize whatever UserDefaults holds like the
    /// danmaku knobs, so a mangled stored value opens at the fit default.
    private(set) var videoGravity = PlaybackState.sanitizedVideoGravity(
        UserDefaults.standard.string(forKey: "video_gravity") ?? "")
    /// feat 50 封面主色渐变: the player column's and fullscreen cover's
    /// gradient tint, sampled from the cover art. Seeds sanitize whatever
    /// UserDefaults holds like the danmaku knobs, so a mangled stored value
    /// opens at the neutral default.
    private(set) var dominantBackdrop = PlaybackState.sanitizedBackdrop(
        UserDefaults.standard.string(forKey: "dominant_backdrop") ?? "")
    /// feat 51 A-B 段落循环: the loop window in playhead ratios. Session
    /// state on purpose — not persisted like the danmaku/gravity knobs,
    /// because a loop window only makes sense against one track's clock,
    /// and a fresh track instance opens unarmed. Either point may hold
    /// alone (the armed-A waiting state); the setter sanitizes the pair.
    private(set) var abLoopStart: Double?
    private(set) var abLoopEnd: Double?
    /// 每日混合's personal signal: local tallies only. The playCounts dict
    /// mixes in server play_count seeds, and popularity is not "you played
    /// this" — the mix must stay personal.
    private(set) var localPlayCounts: [String: Int] = [:]

    var isLiked: Bool { likedBvids.contains(track.bvid) }

    func toggleLike() {
        let liked = LocalLikeStore.toggle(track.bvid, title: track.title)
        if liked {
            LocalDislikeStore.toggle(track.bvid) // liking clears the thumbs-down
            dislikedBvids = LocalDislikeStore.disliked()
        }
        likedBvids = LocalLikeStore.liked()
        note("like \(liked ? "on" : "off")")
        // A fresh like jumps the track to the head of the Smart Downloads
        // worklist, so warm it right away instead of waiting for next launch.
        if liked { kickPrecache() }
        syncFeedbackActive()
    }

    /// 73's double-tap-cover like (音频封面双击): only-add — a tap over an
    /// already-liked cover keeps the like instead of flipping it off, the
    /// same only-add promise as 72's batch pill, so accidental double taps
    /// never silently unlike. A fresh tap rides the single-row like path
    /// (store flip + thumbs-down clear + precache kick) untouched.
    func doubleTapLike() {
        guard !isLiked else { note("like already on"); return }
        toggleLike()
    }

    /// Like toggle from the queue row's long-press menu: flips any queue
    /// track, not just the playing one (YouTube Music's Up Next row menu).
    /// Same store, same Smart Downloads bump as the playing-row button.
    func toggleLike(bvid: String) {
        let liked = LocalLikeStore.toggle(bvid, title: queue.first { $0.bvid == bvid }?.title)
        if liked {
            LocalDislikeStore.toggle(bvid) // liking clears the thumbs-down
            dislikedBvids = LocalDislikeStore.disliked()
        }
        likedBvids = LocalLikeStore.liked()
        note("like \(liked ? "on" : "off")")
        if liked { kickPrecache() }
        syncFeedbackActive()
    }

    /// 72's batch-like (the queue multiselect 收藏 pill): only-add through
    /// the pinned plan — checked rows already liked drop out, so a batch
    /// over liked rows is an empty plan that notes instead of mass-unliking.
    /// The thumbs-down is deliberately untouched here: the single-row
    /// toggle's "liking clears the thumbs-down" is a flip, and flipping a
    /// not-disliked row would add the dislike — the batch keeps to its one
    /// promise. One store refresh, one precache kick and one sync at the
    /// end instead of one per row, and one note names the size.
    func likeQueueBvids(indices: Set<Int>) {
        let plan = PlaybackState.batchLikePlan(bvids: queue.map(\.bvid),
                                               selected: indices, liked: likedBvids)
        guard !plan.isEmpty else {
            note("所选曲目已在收藏中")
            return
        }
        for bvid in plan {
            LocalLikeStore.toggle(bvid, title: queue.first { $0.bvid == bvid }?.title)
        }
        likedBvids = LocalLikeStore.liked()
        note(PlaybackState.batchLikeToast(count: plan.count))
        kickPrecache()
        syncFeedbackActive()
    }

    var isDisliked: Bool { dislikedBvids.contains(track.bvid) }

    /// Thumbs-down (YouTube Music's 不感兴趣): records the dislike,
    /// unlikes the track, and — pressing the thumb on the playing track —
    /// advances to the next one, YTM's skip behavior. Tapping again
    /// un-dislikes without moving playback.
    func toggleDislike() {
        toggleDislike(bvid: track.bvid)
    }

    /// Thumbs-down from the queue row's long-press menu: any row can be
    /// disliked, not just the playing one. Only the playing track skips.
    func toggleDislike(bvid: String) {
        let disliked = LocalDislikeStore.toggle(bvid)
        dislikedBvids = LocalDislikeStore.disliked()
        syncFeedbackActive()
        if disliked {
            if likedBvids.contains(bvid) { toggleLike(bvid: bvid) }
            if bvid == track.bvid {
                note("dislike on, skipping")
                Task { await skipForward() }
            } else {
                note("disliked a row")
            }
        } else {
            note("dislike off")
        }
    }

    /// Jumps to a lyric line's timestamp (YouTube Music's tap-a-line-to-seek).
    /// Clamped against a zero duration; seek() keeps the playing state.
    func seekToLyric(seconds: Double) {
        seek((seconds + playbackState.lyricOffset) / duration)
    }

    /// feat 97 带进度分享: the timestamped link's landing seek — whole
    /// seconds on the playing track's clock, clamped against a zero or
    /// shorter duration so an overshooting ?t= lands at the tail instead
    /// of NaN-ing the progress (same clamp family as the scrub).
    func seekToTimestamp(seconds: Int) {
        guard duration > 0 else { return }
        seek(min(Double(seconds), duration) / duration)
    }

    /// Records one on-device play: the local UserDefaults tally plus a
    /// fire-and-forget report so the server keeps the shared count. Neither
    /// may hold playback back, so both are best-effort — a failed report
    /// parks in the outbox and retries on the next flush. feat 71 无痕
    /// 播放: the IncognitoGate table decides which channels see this
    /// start; incognito on stops all three and notes the skip so the
    /// smoke probe can see the gate fired.
    private func recordPlay(bvid: String) {
        guard !IncognitoGate.recordChannels(incognito: isIncognitoOn).isEmpty else {
            note("play-count skipped (incognito) \(bvid)")
            return
        }
        let local = LocalPlayCounter.increment(bvid: bvid)
        playCounts[bvid] = local
        localPlayCounts[bvid] = local
        // The title and cover snapshots are captured at record time (the
        // radio seeds' 标题落存储 pattern) so a later History row whose
        // track left the queue still shows its song and artwork, not a
        // raw BV id with a note icon.
        LocalPlayHistory.record(bvid: bvid,
                                title: queue.first(where: { $0.bvid == bvid })?.title,
                                pic: queue.first(where: { $0.bvid == bvid })?.artworkURL.absoluteString)
        recentBvids = LocalPlayHistory.recentBvids()
        note("play-count \(local) \(bvid)")
        Task {
            if await Self.reportPlay(bvid: bvid) == false {
                LocalPendingPlays.enqueue(bvid: bvid)
            }
        }
    }

    /// One server play report; HTTP 200 counts as delivered. Static so both
    /// recordPlay and the outbox flush share the same wire shape.
    private static func reportPlay(bvid: String) async -> Bool {
        var request = URLRequest(url: MusicCatalog.playsEndpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 8
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: ["bvid": bvid])
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse else { return false }
        _ = data
        return http.statusCode == 200
    }

    /// Retries the play reports that failed earlier: each pending entry
    /// posts once more and leaves the outbox on success. Called at init and
    /// after a catalog refresh; the local tally stays the display source
    /// either way, so a stalled flush never corrupts what the user sees.
    private var isFlushingPlays = false

    private func flushPendingPlays() async {
        guard !isFlushingPlays else { return }
        isFlushingPlays = true
        defer { isFlushingPlays = false }
        for bvid in LocalPendingPlays.pending() {
            if await Self.reportPlay(bvid: bvid) {
                LocalPendingPlays.removeOne(bvid: bvid)
            }
        }
    }

    /// Fires the outbox flush off the main flow (YouTube Music's deferred
    /// sync): init and refreshCatalog both kick it.
    func kickPendingPlays() {
        Task { await flushPendingPlays() }
    }

    private func nextIndex(wrapping: Bool) -> Int {
        guard queue.count > 1 else { return queueIndex }
        if isShuffle {
            var candidate = queueIndex
            while candidate == queueIndex { candidate = Int.random(in: 0..<queue.count) }
            return candidate
        }
        let next = queueIndex + 1
        return next < queue.count ? next : (wrapping ? 0 : queueIndex)
    }

    /// 阶段2切片2 自动接续的 UI 侧切曲: audioPlayer 队列已在播下一曲
    /// (append 模式), 这里只对齐 UI 状态 — 不 pause 不 replaceItem 不
    /// refreshStreams, 重挂会打断无缝本身。crossfade 交接不做(初版硬切
    /// restore, 真重叠 ramp 归阶段3统一), 歌词/弹幕/字幕按曲目归属重载,
    /// 时间轴重置后 applyStoredResumeIfNeeded(advance 从 0:00 起播,
    /// progress≈0 时命中 resume 即小跳, 语义与设计修正4一致)。
    private func adoptAutoAdvance(at index: Int) {
        guard queue.indices.contains(index) else { return }
        let target = queue[index]
        stopSyncTimer()
        // feat 59 响度均衡换曲重算, 先行于 restoreCrossfadeLoudness: 曲终
        // 自动接续不 pause 不 replaceItem, 咽喉恢复写入的首拍就带新曲增益。
        loudnessAmp = LocalLoudnessStore.linearAmp(bvid: target.bvid, cid: target.cid, enabled: isLoudnessNormalizationOn)
        restoreCrossfadeLoudness()
        backups.removeAll()
        if track.cid != target.cid {
            danmaku = []
            // 字幕按 bvid 归属(archive 级), 曲目/分P 同 bvid 保留复用。
            if track.bvid != target.bvid { subtitleCues = []; subtitleLyrics = [] }
        }
        track = target
        resetTimeline(for: target)
        isResolveFailed = false
        isBuffering = false
        qualityLabel = nil
        selectedVideoQuality = nil
        videoTiers = []
        queueIndex = index
        recordPlay(bvid: track.bvid)
        note("adopt switch \(track.bvid)")
        applyStoredResumeIfNeeded()
        startPlayback()
        loadArtworkIfNeeded()
        updateNowPlaying()
        SpotlightIndexer.donate(target)
        Task { await warmNextTrack() }
    }

    /// Repeat-one must restart from the head: play() on an item parked at its
    /// own end is a no-op, so the explicit seek is what makes it actually loop.
    /// Other modes follow the pure repeatAdvance decision, nil meaning stop.
    private func handleTrackEnd() {
        stopSyncTimer()
        playbackState.seek(progress: 1)
        playbackState.pause()
        audioPlayer.pause()
        videoPlayer.pause()
        updateNowPlaying()
        // A finished track restarts from the top on the next open.
        LocalResumePosition.remove(bvid: track.bvid)
        // 播完本曲 beats every advance path, including repeat-one replay.
        if isStopAfterTrackArmed {
            isStopAfterTrackArmed = false
            note("stopped after track")
            return
        }
        if repeatMode == .one {
            // 防御兜底: cycleRepeatMode 切入时已摘, 这里拦其他未来写入
            // 路径 — 队列挂着一个 next item 时, 重播完的 A 又会 advance。
            removeAppendedQueueItems()
            seek(0)
            startPlayback()
            return
        }
        // Shuffle keeps jumping to a random neighbor on auto-advance; the pure
        // decision covers the deterministic orders (all sequential, off).
        // Blocked artists filter the outcome — the auto path skips their
        // rows, a fully blocked queue hands nil to the stop logic.
        let advanceStart = (repeatMode == .all && isShuffle)
            ? nextIndex(wrapping: true)
            : PlaybackState.repeatAdvance(mode: repeatMode, index: queueIndex, count: queue.count)
        let next = PlaybackState.blockedAdvance(
            startingAt: advanceStart,
            count: queue.count,
            artists: queue.map(\.artist),
            blocked: blockedArtists
        )
        let selection = trackSelection
        Task {
            guard trackSelection == selection, !isPlaying else { return }
            if let next {
                await play(at: next)
            } else if isRadioOn {
                await extendQueueWithRadio()
                guard trackSelection == selection, !isPlaying, isRadioOn, repeatMode == .off else { return }
                if let next = PlaybackState.blockedAdvance(
                    startingAt: PlaybackState.repeatAdvance(mode: .off, index: queueIndex, count: queue.count),
                    count: queue.count,
                    artists: queue.map(\.artist),
                    blocked: blockedArtists
                ) {
                    await play(at: next)
                }
            } else {
                // The queue truly ended in the ramp's silence: hand the
                // players their full loudness back for the next session.
                isCrossfadeFadingOut = false
                isCrossfadeFadingIn = false
                restoreCrossfadeLoudness()
            }
        }
    }

    // MARK: 自动连播 (YouTube Music's Start radio)

    /// The toggle mirrors the overflow-menu item: persisted, and turning it
    /// on immediately seeds the queue tail so the next track end has
    /// something to advance into. Turning it off is inert — the queue stays.
    func setRadio(on: Bool) {
        guard isRadioOn != on else { return }
        isRadioOn = on
        LocalRadioStore.save(on)
        note("radio \(on ? "on" : "off")")
        if on {
            Task { await extendQueueWithRadio() }
        }
    }

    /// The lyrics font scale (YouTube Music's larger-lyrics setting):
    /// persisted, and the LyricsView reads it live per render.
    func setLyricScale(_ scale: Double) {
        guard LyricScale.steps.contains(scale), lyricScale != scale else { return }
        lyricScale = scale
        LocalLyricScaleStore.save(scale)
        note("lyric scale \(scale)")
    }

    /// The 外观 choice (YouTube Music's appearance setting): persisted, and
    /// the home root reads it live per render — the @Observable model is
    /// what re-tints the mounted player surface the moment it flips (the
    /// @AppStorage-in-ViewModifier route proved inert: 30-scheme froze the
    /// dark surface with the store already on light).
    func setAppearance(_ option: LocalColorSchemeStore.Option) {
        guard appearance != option else { return }
        appearance = option
        LocalColorSchemeStore.save(option)
        note("appearance \(option.label)")
    }

    /// Extends the queue with up to five related tracks, resolving a cid only when absent.
    func extendQueueWithRadio() async {
        guard isRadioOn, let source = queue.last else { return }
        let client = BiliDirectClient.shared
        guard let archives = try? await client.radioArchives(bvid: source.bvid) else {
            note("radio fetch failed")
            return
        }
        let queued = Set(queue.map(\.bvid))
        let candidates = archives.compactMap { archive in archive.item.map { (archive, $0) } }
        let admitted = Set(PlaybackState.radioAdmissions(
            bvids: candidates.map { $0.1.bvid }, queued: queued, disliked: dislikedBvids))
        var fresh: [DemoTrack] = []
        for (archive, item) in candidates.lazy.filter({ admitted.contains($0.1.bvid) }).prefix(5) {
            guard let cid = await client.radioCID(for: archive),
                  let url = URL(string: "https://www.bilibili.com/video/\(item.bvid)") else { continue }
            fresh.append(DemoTrack(
                title: item.title,
                artist: item.author,
                album: "自动连播",
                artworkURL: item.pic ?? DemoTrack.bilibiliSample.artworkURL,
                lyrics: [],
                bilibiliURL: url,
                bvid: item.bvid,
                cid: cid,
                duration: Double(item.durationSeconds),
                playCount: 0,
                version: "",
                lyricsTranslation: []
            ))
        }
        guard isRadioOn, queue.last?.bvid == source.bvid else { return }
        let existing = Set(queue.map(\.bvid))
        // Recheck both gates at landing: the queue and the dislike list can
        // both move while the fetch was in flight.
        fresh.removeAll { existing.contains($0.bvid) || dislikedBvids.contains($0.bvid) }
        guard !fresh.isEmpty else {
            note("radio found nothing new")
            return
        }
        fresh.forEach { radioBvids.insert($0.bvid) }
        queue.append(contentsOf: fresh)
        note("radio added \(fresh.count)")
    }

    func toggleMode() {
        let wasPlaying = isPlaying
        activePlayer.pause()
        mode = mode == .audio ? .video : .audio
        // The status watcher only fires on change; the freshly active player
        // may already sit in a buffering state, so recompute directly.
        isBuffering = activePlayer.timeControlStatus == .waitingToPlayAtSpecifiedRate
        isResolveFailed = streamRequest == nil && (activePlayer.currentItem == nil || activePlayer.currentItem?.status == .failed)
        seek(progress)
        if wasPlaying, activePlayer.currentItem != nil { activePlayer.rate = Float(playbackSpeed) }
        if isResolveFailed { Task { await retryStreams() } }
        // Mode flips change the idle-timer contract (video keeps the
        // screen awake, audio doesn't), and nothing else in the flip
        // pushes that state.
        updateNowPlaying()
    }

    func seek(_ value: Double) {
        playbackState.seek(progress: value)
        let time = CMTime(seconds: playbackState.progress * duration, preferredTimescale: 600)
        audioPlayer.seek(to: time)
        videoPlayer.seek(to: time)
        // A manual seek is user-intent loudness: any live ramp ends here and
        // the timeline re-evaluates from the new position on the next tick.
        isCrossfadeFadingOut = false
        isCrossfadeFadingIn = false
        restoreCrossfadeLoudness()
        updateNowPlaying()
    }

    /// 从头播放 (YTM's Restart song in the track menu): the playing row
    /// jumps back to zero. A paused player starts over audibly too — the
    /// restart itself carries the intent to listen — while the queue,
    /// mode and speed all stay untouched.
    func restartTrack() {
        seek(0)
        if !isPlaying { togglePlayback() }
    }

    /// Double-tap artwork seek (YouTube Music's video gesture): taps on the
    /// left half rewind 10 seconds, right half jump 10 seconds forward.
    /// Clamped at both ends; paused playback just moves the playhead.
    func seekRelative(_ seconds: Double) {
        let current = playbackState.progress * duration
        let next = min(max(current + seconds, 0), duration)
        guard abs(next - current) > 0.001 else { return }
        seek(next / duration)
        note("seek \(seconds > 0 ? "+" : "")\(Int(seconds))s")
    }

    /// 55-driving 驾驶层的拖动落点与 ±10s chips：秒值经 core 的
    /// drivingSeek（纯函数，clamp 双端 + 零时长 no-op）算回 0..1 进度，
    /// 再交 seek() 单写路径，不另开挂载/时序分支。
    func drivingSeek(_ seconds: Double) {
        let next = PlaybackState.drivingSeek(
            progress: playbackState.progress,
            durationSeconds: Int(duration),
            deltaSeconds: Int(seconds))
        guard abs(next - playbackState.progress) > 0.001 else { return }
        seek(next)
    }

    /// Lyrics calibration readout: an uncalibrated track shows the neutral
    /// word, a calibrated one the signed seconds. ASCII digits only.
    var lyricOffsetLabel: String {
        guard lyricOffset != 0 else { return "校准" }
        return String(format: "%+.1fs", lyricOffset)
    }

    /// Steps the per-track lyrics offset (the 提前/延后 nudges): the state
    /// recomputes the active line immediately and the choice persists for
    /// this track, dropping the entry when it lands back on zero.
    func adjustLyricOffset(_ seconds: Double) {
        playbackState.setLyricOffset(playbackState.lyricOffset + seconds)
        LocalLyricOffsetStore.save(offset: playbackState.lyricOffset, bvid: track.bvid)
        note("lyric offset \(String(format: "%+.1f", playbackState.lyricOffset))s")
    }

    private var activePlayer: AVPlayer { mode == .audio ? audioPlayer : videoPlayer }

    /// True when the last playurl resolve failed, so the player can surface
    /// a retry chip instead of leaving the user with a silent dead stream.
    private(set) var isResolveFailed = false

    /// How many tracks in a row exhausted every backup CDN before the auto
    /// skip kicked in. A ready item zeroes it; reaching the bailout limit
    /// parks the player on the banner instead of burning the whole queue.
    private(set) var consecutiveResolveFailures = 0

    /// The tier the currently loaded stream carries ("1080P"), straight from
    /// the playurl payload. Stays on the previous value when a refresh fails
    /// because the failed refresh left the old player items in place — the
    /// label describes what actually plays, not what was attempted.
    private(set) var qualityLabel: String?

    /// The qn id actually loaded (quality chip + menu checkmark).
    private(set) var selectedVideoQuality: Int?

    /// Every tier the last DASH resolve offered, for the quality menu;
    /// progressive payloads offer one fixed choice, so they leave it empty.
    private(set) var videoTiers: [BilibiliStream.Tier] = []

    /// The 音质 pick (the 音质 selector's DASH audio id): the audio
    /// selection mirrors preferredVideoQuality — persisted, and applied by
    /// re-resolving. The loaded tier surfaces through audioLabel so the
    /// chip describes what actually plays.
    private(set) var preferredAudioQuality: Int?
    private(set) var selectedAudioQuality: Int?
    private(set) var audioTiers: [BilibiliStream.Tier] = []

    /// The user's remembered tier (YouTube Music remembers your quality);
    /// nil means no preference and keeps the progressive-first default.
    private(set) var preferredVideoQuality: Int?

    /// Buffering state of the active player: the play button shows a
    /// spinner while AVPlayer waits on the CDN (waitingToPlayAtSpecifiedRate),
    /// so a stalled stream never reads as a frozen app. Sourced from the
    /// same timeControlStatus watcher that feeds the diagnostics.
    private(set) var isBuffering = false

    /// The player's thematic background: the artwork's average color darkened
    /// into the brand red (YouTube Music paints the player from the album
    /// art). nil keeps the fixed brand background when the art never loads.
    private(set) var themeColor: Color?

    /// Ambient backdrop source: the artwork downsampled for the blurred
    /// full-bleed layer behind the player (YTM's ambient mode). Kept as a
    /// small raster so the 56pt blur rasterizes a ~480px bitmap instead of
    /// the CDN original.
    private(set) var ambientArtwork: UIImage?

    /// Retry chip action: re-resolve streams for the current track. The
    /// playurl gate 403s signed URLs intermittently, so one tap usually
    /// brings the stream back without a relaunch.
    func retryStreams() async {
        guard isResolveFailed else { return }
        await refreshBilibiliStreams(force: true)
    }

    /// Quality menu action: remember the tier and re-resolve so the video
    /// player loads it. Nil returns to the default progressive choice.
    func setVideoQuality(_ id: Int?) {
        guard id != preferredVideoQuality else { return }
        preferredVideoQuality = id
        if let id { LocalQualityStore.save(id) } else { LocalQualityStore.clear() }
        note("quality → \(id.map(String.init) ?? "default")")
        Task { await refreshBilibiliStreams(force: true) }
    }

    /// 音质 menu action: same re-resolve contract as setVideoQuality — the
    /// persisted DASH audio id picks the kbps ladder tier, and nil returns
    /// to the payload's own first (highest) entry. The pending flag forces
    /// the audio item swap even though a healthy item is sounding; video
    /// needs no such flag because its replacement is unconditional.
    private var isPendingAudioSwap = false
    func setAudioQuality(_ id: Int?) {
        guard id != preferredAudioQuality else { return }
        preferredAudioQuality = id
        isPendingAudioSwap = true
        if let id { LocalAudioQualityStore.save(id) } else { LocalAudioQualityStore.clear() }
        note("audio quality → \(id.map(String.init) ?? "default")")
        Task { await refreshBilibiliStreams(force: true) }
    }

    // MARK: Offline cache stats (Smart Downloads management)

    /// Bytes on disk in Caches/streams; the overflow menu displays it and
    /// refreshed stats lag one play — the warm finishes asynchronously.
    private(set) var cacheBytesUsed = 0

    func refreshCacheStats() {
        let entries = StreamCache.directoryEntries()
        cacheBytesUsed = StreamCache.totalBytes(entries)
        cachedAudioCids = StreamCache.cachedAudioCids(from: entries)
    }

    private var cachedAudioCids: [String: Set<UInt64>] = [:]

    func isAudioCached(_ track: DemoTrack) -> Bool {
        cachedAudioCids[track.bvid]?.contains(track.cid) == true
    }

    /// Wipes every cached stream, matching the clear button in YouTube
    /// Music's downloads management.
    func clearStreamCache() {
        StreamCache.clearAll()
        LocalLoudnessStore.removeAll()
        refreshCacheStats()
        note("cache cleared")
    }

    // MARK: Smart pre-cache (Smart Downloads: liked first, then recent)

    private var isPrecaching = false
    /// Wi-Fi-only policy (YouTube Music's download setting): when on, the
    /// background pass parks itself on metered links; manual caching is
    /// never blocked.
    var isPrecacheWifiOnly = false {
        didSet {
            guard isPrecacheWifiOnly != oldValue else { return }
            LocalPrecacheStore.save(wifiOnly: isPrecacheWifiOnly)
        }
    }
    /// The 数据节省 toggle (YTM's Data saver). Arming mid-playback does not
    /// interrupt the current track — the plan re-applies at the next stream
    /// resolve, and the precache wifi-only gate already holds the warmup.
    var isDataSaverOn = false {
        didSet {
            guard isDataSaverOn != oldValue else { return }
            LocalDataSaverStore.save(on: isDataSaverOn)
            note("data saver → \(isDataSaverOn ? "on" : "off")")
        }
    }
    /// YTM's video toggle: off means the resolve plays audio only and the
    /// video stream is never mounted, so its bytes are never fetched.
    /// Unlike 数据节省 (a policy that re-applies at the next resolve), this
    /// one re-applies immediately through setVideoPlayback — YTM's toggle
    /// swaps the stream in place so the change lands on the current track.
    var isVideoPlaybackOn = true {
        didSet {
            guard isVideoPlaybackOn != oldValue else { return }
            LocalVideoPlaybackStore.save(on: isVideoPlaybackOn)
            note("video playback → \(isVideoPlaybackOn ? "on" : "off")")
        }
    }
    /// 曲间过渡 (YTM's crossfade): the span the automatic track handoff
    /// ramps across — the outgoing track fades to silence over its last
    /// span seconds, the next one opens silent and ramps up. Manual picks,
    /// seeks and pauses stay full-loudness hard cuts, like YTM's toggle.
    var crossfadeSeconds: Double = 0 {
        didSet {
            guard crossfadeSeconds != oldValue else { return }
            LocalCrossfadeStore.save(seconds: crossfadeSeconds)
            // A span change ends any live ramp cleanly at full loudness;
            // the next natural end picks the new span up.
            isCrossfadeFadingOut = false
            isCrossfadeFadingIn = false
            restoreCrossfadeLoudness()
            note("crossfade → \(PlaybackState.crossfadeLabel(crossfadeSeconds))")
        }
    }

    /// The toggle's user-facing setter: persists the pick and re-runs the
    /// mount gate in place. The re-resolve rides the resolve's own snapshot
    /// guards, so a pick change mid-flight still aborts exactly like the
    /// pre-toggle code did.
    func setVideoPlayback(_ on: Bool) {
        guard isVideoPlaybackOn != on else { return }
        isVideoPlaybackOn = on
        Task { [weak self] in await self?.reapplyMountGate() }
    }
    /// Live network posture for the precache gate, refreshed by
    /// NWPathMonitor; the default reads as "offline" until the first
    /// update lands.
    private var pathIsExpensive = false
    private var pathIsConstrained = false
    private var pathIsAvailable = false
    private let networkMonitor = NWPathMonitor()

    private func startNetworkMonitor() {
        networkMonitor.pathUpdateHandler = { [weak self] path in
            Task { @MainActor in
                guard let self else { return }
                self.pathIsExpensive = path.isExpensive
                self.pathIsConstrained = path.isConstrained
                self.pathIsAvailable = path.status == .satisfied
            }
        }
        networkMonitor.start(queue: .global(qos: .utility))
    }
    /// Upper bound on background warmups per pass; a cold start shouldn't
    /// fire twenty playurl resolves back to back at the CDN.
    static let precacheLimit = 20

    /// Warms the audio cache for liked tracks first, then recent history
    /// (Smart Downloads). Skips already-cached tracks and gaps resolves so
    /// the CDN sees a trickle, not a burst; a failed resolve just skips that
    /// track and the next pass tries again. Notes stay quiet — the on-screen
    /// overlay keeps only the last lines and must not be flooded by a task
    /// the user never asked for.
    func precacheAudio() async {
        guard !isPrecaching else { return }
        guard StreamCache.precacheAllowed(
            isExpensive: pathIsExpensive,
            isConstrained: pathIsConstrained,
            isAvailable: pathIsAvailable,
            wifiOnly: isPrecacheWifiOnly
        ) else {
            note("precache parked: network policy")
            return
        }
        isPrecaching = true
        defer { isPrecaching = false }
        let order = StreamCache.precacheOrder(
            liked: likedBvids.sorted(),
            recent: recentBvids,
            limit: Self.precacheLimit
        )
        for bvid in order {
            guard let index = queue.firstIndex(where: { $0.bvid == bvid }) else { continue }
            _ = await downloadAudio(for: queue[index])
            try? await Task.sleep(for: .seconds(2))
        }
    }

    private var pendingAudioDownloads: [URL: Task<Bool, Never>] = [:]

    /// 61's probe evidence: the funnel's in-flight count (the dictionary
    /// itself stays private to the lock-guarded state). The cid=0 rows
    /// short-circuit before touching it, so a seeded-queue batch must
    /// report 0 throughout — the net-zero network proof.
    var pendingDownloadCount: Int { pendingAudioDownloads.count }

    @discardableResult
    private func downloadAudio(for target: DemoTrack, resolvedURL: URL? = nil) async -> Bool {
        let destination = StreamCache.fileURL(for: target.bvid, cid: target.cid, kind: "audio")
        if StreamCache.has(destination) { return true }
        guard target.cid != 0 else { return false }
        if let pending = pendingAudioDownloads[destination] { return await pending.value }
        let download = Task {
            let audio: URL?
            if let resolvedURL {
                audio = resolvedURL
            } else {
                audio = await catalog.resolveStream(bvid: target.bvid, cid: target.cid)?.audioURL
            }
            guard let audio else { return false }
            return await StreamCache.download(from: audio, headers: StreamProxyServer.injectedHeaders, to: destination)
        }
        pendingAudioDownloads[destination] = download
        let ok = await download.value
        pendingAudioDownloads[destination] = nil
        if ok {
            refreshCacheStats()
            queueLoudnessAnalysis(for: target, file: destination)
        }
        return ok
    }

    /// feat 59 响度测量 hook: 缓存落地后一次性后台分析 (数据源唯一 =
    /// .audio 缓存文件, 已测曲目跳过)。解码失败静默——未测恒等降级。
    private func queueLoudnessAnalysis(for target: DemoTrack, file: URL) {
        guard LocalLoudnessStore.lufs(bvid: target.bvid, cid: target.cid) == nil else { return }
        let bvid = target.bvid
        let cid = target.cid
        let title = target.title
        Task.detached(priority: .utility) {
            guard let lufs = await LoudnessMeter.integratedLUFS(of: file) else { return }
            LocalLoudnessStore.save(bvid: bvid, cid: cid, lufs)
            await MainActor.run {
                self.note("响度 \(String(format: "%.1f", lufs)) LUFS「\(title)」")
                // 正在播这首(缓存先于挂载的预热曲): 立即应用新增益。
                if self.track.bvid == bvid && self.track.cid == cid {
                    self.loudnessAmp = LocalLoudnessStore.linearAmp(
                        bvid: bvid, cid: cid, enabled: self.isLoudnessNormalizationOn)
                    self.syncPlayerVolume(factor: 1)
                }
            }
        }
    }

    /// The queue row menu's 立即缓存: downloads this one track now instead of
    /// waiting for the background pass to reach it, with a note so the user
    /// sees the outcome — the pass itself stays quiet by design.
    func cacheTrack(at index: Int) async {
        guard queue.indices.contains(index) else { return }
        let target = queue[index]
        if await downloadAudio(for: target) {
            note("已缓存「\(target.title)」")
        } else {
            note("缓存失败 \(target.title)")
        }
    }

    /// Fires one precache pass off the main flow: catalog load and a fresh
    /// like both kick it, the guard inside makes reruns inert.
    func kickPrecache() {
        Task { await precacheAudio() }
    }

    // MARK: 歌单云备份 (myfood-worker 的 /api/music/playlists/backup)

    /// Uploads the current store's export text under the saved cloud
    /// token; the worker keeps one latest backup per token. Returns a
    /// one-line outcome for the CacheView row (nil = nothing to upload,
    /// no token, or transport failure — all noted).
    @discardableResult
    func uploadCloudBackup() async -> String? {
        guard let token = CloudBackupKey.token() else {
            note("cloud backup no token")
            return nil
        }
        guard let payload = PlaylistBackup.exportJSON() else { return nil }
        guard let result = await catalog.uploadBackup(token: token, payload: payload, note: note) else { return nil }
        return "云端已更新：\(result.lists) 个歌单，\(result.tracks) 首歌"
    }

    /// Fetches the stored backup text and runs the same merge import as
    /// the file path, so a stale cloud copy can never wipe newer local
    /// edits either. Returns a one-line outcome.
    @discardableResult
    func restoreCloudBackup() async -> String? {
        guard let token = CloudBackupKey.token() else {
            note("cloud restore no token")
            return nil
        }
        switch await catalog.restoreBackup(token: token, note: note) {
        case .notFound:
            return "云端还没有备份，先在别的设备上传"
        case .failed:
            return nil
        case .stored(let stored):
            guard let outcome = PlaylistBackup.importJSON(stored.payload) else {
                note("cloud restore unrecognized")
                return "云端备份无法识别"
            }
            return "恢复完成：新建 \(outcome.listsCreated) 个歌单，并入 \(outcome.listsMerged) 个，新增 \(outcome.tracksAdded) 首歌"
        }
    }

    // MARK: Sleep timer (YouTube Music's overflow menu)

    private(set) var sleepDeadline: Date?
    private var sleepTimer: Timer?
    /// Set once the deadline is inside the fade span and the players' live
    /// volume has started ramping down. The fade bypasses the `volume`
    /// property on purpose — the persisted loudness must survive the nap.
    private var isSleepFadeActive = false
    /// Bilibili's 播完本曲 option: no fixed deadline, playback pauses when
    /// the current track ends instead of advancing. Mutually exclusive with
    /// the minute-based timer — arming one disarms the other.
    private(set) var isStopAfterTrackArmed = false

    /// Arms (minutes > 0) or cancels (nil) the sleep timer. The final
    /// `sleepFadeSpan` seconds fade the players to silence before the
    /// deadline pauses playback, matching YouTube Music's sleep timer; the
    /// persisted loudness never records the ramp-down.
    func setSleepTimer(minutes: Double?) {
        sleepTimer?.invalidate()
        sleepTimer = nil
        restoreSleepFade()
        if minutes != nil, isStopAfterTrackArmed {
            isStopAfterTrackArmed = false
        }
        guard let minutes, minutes > 0 else {
            guard sleepDeadline != nil else { return }
            sleepDeadline = nil
            note("sleep timer off")
            return
        }
        sleepDeadline = Date().addingTimeInterval(minutes * 60)
        note("sleep timer \(Int(minutes))m")
        // Ticking instead of a one-shot: the fade needs a per-second hook
        // anyway, and a suspended app catches up on a missed deadline here.
        sleepTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.sleepTick() }
        }
    }

    /// Per-second sleep check: inside the fade span the players' live volume
    /// ramps down (without touching the persisted `volume`), and at the
    /// deadline the timer fires and playback pauses.
    private func sleepTick() {
        guard let deadline = sleepDeadline else {
            sleepTimer?.invalidate()
            sleepTimer = nil
            return
        }
        let remaining = deadline.timeIntervalSinceNow
        guard remaining > 0 else {
            restoreSleepFade()
            sleepTimerFired()
            return
        }
        guard remaining <= PlaybackState.sleepFadeSpan else { return }
        if !isSleepFadeActive {
            isSleepFadeActive = true
            note("sleep fade \(Int(PlaybackState.sleepFadeSpan))s")
        }
        syncPlayerVolume(factor: Float(PlaybackState.fadeVolume(secondsRemaining: remaining, fadeSpan: PlaybackState.sleepFadeSpan)))
    }

    /// Ends a running fade by handing the players their persisted loudness
    /// back. No-op when nothing was fading.
    private func restoreSleepFade() {
        guard isSleepFadeActive else { return }
        isSleepFadeActive = false
        syncPlayerVolume(factor: 1)
    }

    /// The 播完本曲 arm/cancel; true pauses at this track's natural end.
    func setStopAfterTrack(_ on: Bool) {
        guard isStopAfterTrackArmed != on else { return }
        isStopAfterTrackArmed = on
        if on {
            sleepTimer?.invalidate()
            sleepTimer = nil
            restoreSleepFade()
            sleepDeadline = nil
            // armed 后曲终必须停在原路 handleTrackEnd 的 stop 逻辑,
            // 摘除 append item 让通知先到分支不再 adopt。
            removeAppendedQueueItems()
        }
        note(on ? "stop after track" : "stop-after off")
    }

    private func sleepTimerFired() {
        sleepTimer?.invalidate()
        sleepTimer = nil
        restoreSleepFade()
        sleepDeadline = nil
        if playbackState.isPlaying {
            saveResumePosition()
            playbackState.pause()
            audioPlayer.pause()
            videoPlayer.pause()
            stopSyncTimer()
            // The scheduled pause is also a manual stop for the ramp's
            // purposes: the next session opens at full loudness.
            isCrossfadeFadingOut = false
            isCrossfadeFadingIn = false
            restoreCrossfadeLoudness()
            updateNowPlaying()
        }
        note("sleep timer fired")
    }

    /// Menu-side readiness: the 关闭 entry only appears while a timer or
    /// the stop-after-track flag runs.
    var isSleepTimerArmed: Bool { sleepDeadline != nil || isStopAfterTrackArmed }

    private var syncTimer: Timer?
    // 曲间过渡 one-shot arms: the fade-out arms once the remaining timeline
    // dips inside the span (the 0.5 s sync tick drives both ramps from
    // there), and the advance that consumes it arms the fade-in. Manual
    // paths restore full loudness and drop both arms — a ramp is an
    // automatic-handoff artifact, not a loudness the user picked.
    private var isCrossfadeFadingOut = false
    private var isCrossfadeFadingIn = false
    // Lock-screen integration state; behavior lives in the extension below.
    private var interruptionToken: NSObjectProtocol?
    private var routeChangeToken: NSObjectProtocol?
    private var cachedArtwork: MPMediaItemArtwork?
    private var artworkSource: URL?

    /// Progress mirrors the active player's real clock; a stalled or failed
    /// stream keeps the UI honest instead of drifting on a timer.
    private func syncFromPlayer() {
        guard isPlaying, activePlayer.timeControlStatus == .playing else { return }
        playbackState.sync(seconds: activePlayer.currentTime().seconds)
        // feat 51 A-B 段落循环's tick gate: a crossed armed end rewinds the
        // playhead to the loop start on this very tick. Early return — the
        // crossfade ramp and resume save below belong to the old position's
        // math, and seek already lands the new one. The rewound start sits
        // below the gate, so the next tick reads it as free play again.
        if let rewind = PlaybackState.abLoopEndpoint(current: playbackState.progress, start: abLoopStart, end: abLoopEnd) {
            seek(rewind)
            return
        }
        applyCrossfadeRamp()
        saveResumePosition()
        updateNowPlaying(fromTick: true)
    }

    /// The 0.5 s sync tick drives both 曲间过渡 ramps: the fade-out arms once
    /// the remaining timeline dips inside the span and steps down every tick
    /// (the same linear curve as the sleep-timer fade), while a consumed
    /// natural end leaves the fade-in armed and the next track's ticks step
    /// it back to full. Both ramps route through syncPlayerVolume (user
    /// volume × ramp factor × loudness amp) and never touch the persisted
    /// volume — the sleep-fade contract. The
    /// tick's isPlaying guard means a buffering fade-in simply waits until
    /// audio actually runs, and a resume position already past the span
    /// saturates to full on the first tick.
    private func applyCrossfadeRamp() {
        guard crossfadeSeconds > 0 else { return }
        if isCrossfadeFadingIn {
            let elapsed = playbackState.progress * duration
            let step = PlaybackState.crossfadeInVolume(secondsElapsed: elapsed, span: crossfadeSeconds)
            if step >= 1 {
                isCrossfadeFadingIn = false
                restoreCrossfadeLoudness()
            } else {
                syncPlayerVolume(factor: Float(step))
            }
            return
        }
        let remaining = (1 - playbackState.progress) * duration
        if isCrossfadeFadingOut {
            let step = PlaybackState.fadeVolume(secondsRemaining: remaining, fadeSpan: crossfadeSeconds)
            syncPlayerVolume(factor: Float(step))
            return
        }
        guard PlaybackState.shouldStartCrossfade(secondsRemaining: remaining, span: crossfadeSeconds) else { return }
        isCrossfadeFadingOut = true
        note("crossfade out (\(PlaybackState.crossfadeLabel(crossfadeSeconds)))")
    }

    /// feat 59 响度均衡咽喉: 两个 player 的物理音量写入点全数归一到这里,
    /// 最终值 = 用户音量 × 波形系数 (fade/ramp/step, 满幅恒 1) × 当前曲
    /// 归一化增益。ramp 期间换曲/切开关会用新 amp 顶掉旧 ramp 值, 下一个
    /// tick 的 ramp 公式按绝对值续写, 自愈。
    private func syncPlayerVolume(factor: Float) {
        let level = volume * factor * loudnessAmp
        audioPlayer.volume = level
        videoPlayer.volume = level
    }

    /// Hands both players their persisted loudness back after any ramp or
    /// manual path — the same both-player write the volume didSet does.
    private func restoreCrossfadeLoudness() {
        syncPlayerVolume(factor: 1)
    }

    /// feat 59 响度均衡开关: 持久化 + 当前曲即时重算经咽喉。测量不受开关
    /// 门控 (download 即测), 已测曲目切换后立即生效, 未测恒等无感。
    func setLoudnessNormalization(_ on: Bool) {
        guard isLoudnessNormalizationOn != on else { return }
        isLoudnessNormalizationOn = on
        LocalLoudnessPrefStore.save(on)
        loudnessAmp = LocalLoudnessStore.linearAmp(bvid: track.bvid, cid: track.cid, enabled: on)
        syncPlayerVolume(factor: 1)
        note(on ? "响度均衡开 (目标 \(Int(LocalLoudnessTargetStore.target())) LUFS)" : "响度均衡关")
    }

    /// feat 59 切片C 目标档位切换: 持久化 + 同 setLoudnessNormalization
    /// 路径即时重算; 已测曲目免重分析, 档位生效在读取侧换算。
    func setLoudnessTarget(_ value: Double) {
        guard LocalLoudnessTargetStore.choices.contains(value) else { return }
        guard value != LocalLoudnessTargetStore.target() else { return }
        LocalLoudnessTargetStore.save(value)
        loudnessAmp = LocalLoudnessStore.linearAmp(
            bvid: track.bvid, cid: track.cid, enabled: isLoudnessNormalizationOn)
        syncPlayerVolume(factor: 1)
        note("响度目标 → \(Int(value)) LUFS")
    }
}

// MARK: - feat 59 响度测量解码壳
//
// 把 .audio 缓存文件解码成样本流喂进 LoudnessMath: AVAudioFile 原生 float
// 格式读, 每声道一路 K 加权滤波, 逐帧跨通道平方和进块累积器。后台 utility
// 执行, 不碰播放路径; 文件读不到/解码中断/全静音(无块过绝对门)一律 nil,
// 调用方按"未测"恒等降级。
enum LoudnessMeter {
    static func integratedLUFS(of fileURL: URL) async -> Double? {
        await Task.detached(priority: .utility) {
            analyze(fileURL)
        }.value
    }

    private static func analyze(_ fileURL: URL) -> Double? {
        guard let file = try? AVAudioFile(forReading: fileURL) else { return nil }
        let format = file.processingFormat
        let channels = Int(format.channelCount)
        guard channels >= 1, format.sampleRate > 0, file.length > 0 else { return nil }
        var filters = (0..<channels).map { _ in LoudnessKFilter(sampleRate: format.sampleRate) }
        var accumulator = LoudnessBlockAccumulator(sampleRate: format.sampleRate)
        // 约 10 秒一块的读取粒度: 内存可控 (立体声 ~4MB), IO 次数不至于碎。
        let chunkFrames = min(file.length, AVAudioFramePosition(480_000))
        var position: AVAudioFramePosition = 0
        while position < file.length {
            let frames = AVAudioFrameCount(min(chunkFrames, file.length - position))
            guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
                  (try? file.read(into: buffer, frameCount: frames)) != nil,
                  buffer.frameLength > 0 else { return nil }
            let n = Int(buffer.frameLength)
            for i in 0..<n {
                var framePower = 0.0
                for c in 0..<channels {
                    let v = filters[c].apply(Double(buffer.floatChannelData![c][i]))
                    framePower += v * v
                }
                accumulator.feed(framePower: framePower)
            }
            position += AVAudioFramePosition(buffer.frameLength)
        }
        return LoudnessMath.integratedLUFS(blockMeanSquares: accumulator.blockMeanSquares)
    }
}

// MARK: - Lock screen (Now Playing + remote commands)
//
// Background audio needs more than UIBackgroundModes: the system expects the
// app to publish MPNowPlayingInfoCenter metadata and answer commands through
// MPRemoteCommandCenter, otherwise the lock screen has nothing to show and
// no way to pause. Interruptions (calls, Siri) must pause playback so state
// and the lock screen stay in sync.

extension MusicPlayerModel {
    /// Lock-screen elapsed time has to stay fresh: iOS renders its progress
    /// from the last published elapsed + rate, so an unrenewed value drifts.
    /// fromTick marks the 0.5 s player-clock sync — lock-screen metadata and
    /// the Live Activity only need play/pause/seek/track-change pushes, not
    /// every tick.
    private func updateNowPlaying(fromTick: Bool = false) {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPMediaItemPropertyAlbumTitle: track.album,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: playbackState.progress * duration,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying && !isBuffering && activePlayer.currentItem != nil ? playbackSpeed : 0,
        ]
        if let artwork = cachedArtwork { info[MPMediaItemPropertyArtwork] = artwork }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        if !fromTick { syncLiveActivity() }
        syncFeedbackActive()
        // Screen stays awake while video is sounding (every player app's
        // contract): a playing video with a locked screen is a black window.
        // updateNowPlaying fires on every play/pause and mode flip, so the
        // flag never outlives the state that wants it. Audio mode locks
        // freely — the lock screen is a control surface there.
        UIApplication.shared.isIdleTimerDisabled = mode == .video && isPlaying
        // Landscape rides on the same contract: the video page rotates,
        // everything else snaps back to portrait the moment the mode flips
        // (toggleMode calls updateNowPlaying, so the flag never goes stale).
        AppDelegate.isLandscapeAllowed = mode == .video
    }

    /// Mirrors the playing track into the Lock Screen / Dynamic Island via
    /// ActivityKit. One activity for the session: a track change updates the
    /// existing card instead of churning a new one (the system rate-limits
    /// starts), and ending is left to the user or the system's 8-hour cap —
    /// pausing keeps the card visible as a control surface, matching how the
    /// lock screen itself treats paused audio.
    private func syncLiveActivity() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            print("[liveActivity] areActivitiesEnabled=false — skip")
            return
        }
        let state = PlaybackActivityAttributes.ContentState(
            title: track.title,
            artist: track.artist,
            artworkURL: track.artworkURL,
            isVideo: mode == .video,
            rateStart: Date(),
            elapsed: playbackState.progress * duration,
            rate: isPlaying && !isBuffering && activePlayer.currentItem != nil ? playbackSpeed : 0,
            duration: duration
        )
        if let existing = Activity<PlaybackActivityAttributes>.activities.first {
            Task { await existing.update(ActivityContent(state: state, staleDate: nil)) }
        } else {
            do {
                let activity = try Activity<PlaybackActivityAttributes>.request(
                    attributes: PlaybackActivityAttributes(), content: ActivityContent(state: state, staleDate: nil)
                )
                print("[liveActivity] started id=\(activity.id.prefix(8)) title=\(track.title) rate=\(state.rate)")
            } catch {
                print("[liveActivity] request error: \(error)")
            }
        }
    }

    private func installLockScreenControls() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.remotePlay() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.remotePause() }
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent,
                  let self, duration > 0 else { return .commandFailed }
            let clamped = min(max(event.positionTime, 0), duration)
            Task { @MainActor in self.seek(clamped / self.duration) }
            return .success
        }
        // Lock-screen and headphone prev/next: the same wrap semantics as
        // the transport row's 上一首/下一首, so a press past the queue ends
        // up wrapped like Apple Music.
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in await self?.skipForward() }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in await self?.skipBackward() }
            return .success
        }
        // Lock-screen and headphone ±10s: the same clip the double-tap
        // artwork gesture drives, so headphone wearers get the nudge too.
        center.skipForwardCommand.preferredIntervals = [10]
        center.skipForwardCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.seekRelative(10) }
            return .success
        }
        center.skipBackwardCommand.preferredIntervals = [10]
        center.skipBackwardCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.seekRelative(-10) }
            return .success
        }
        // Lock-screen and headphone thumbs (Apple Music's feedback row):
        // like toggles the playing track, dislike carries the row's own
        // semantics — pressing it skips past the track, YTM's gesture.
        center.likeCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.toggleLike() }
            return .success
        }
        center.dislikeCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.toggleDislike() }
            return .success
        }
    }

    /// Mirrors the thumbs into the remote commands' active flags so the
    /// lock screen renders the like as lit, not just as a tappable button.
    private func syncFeedbackActive() {
        let center = MPRemoteCommandCenter.shared()
        center.likeCommand.isActive = likedBvids.contains(track.bvid)
        center.dislikeCommand.isActive = dislikedBvids.contains(track.bvid)
    }

    func remotePlay() {
        if !playbackState.isPlaying { togglePlayback() }
    }

    func remotePause() {
        if playbackState.isPlaying { togglePlayback() }
    }

    /// A call or Siri grab suspends the audio session; mirror that in the UI
    /// instead of pretending playback continues.
    private func observeAudioSessionInterruptions() {
        interruptionToken = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] notification in
            let raw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            guard let raw, AVAudioSession.InterruptionType(rawValue: raw) == .began else { return }
            Task { @MainActor in
                guard let self, self.playbackState.isPlaying else { return }
                self.note("audio session interrupted")
                self.togglePlayback()
            }
        }
        // Unplugged headphones / a dropped Bluetooth link must pause (every
        // player app's contract) instead of blasting the built-in speaker.
        // oldDeviceUnavailable is exactly that reason: the old output route
        // went away. Plugging in keeps playing, so only this reason pauses.
        routeChangeToken = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] notification in
            let raw = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
            guard raw == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue else { return }
            Task { @MainActor in
                guard let self, self.playbackState.isPlaying else { return }
                self.note("audio route lost, pausing")
                self.remotePause()
            }
        }
    }

    private func loadArtworkIfNeeded() {
        guard artworkSource != track.artworkURL else { return }
        artworkSource = track.artworkURL
        cachedArtwork = nil
        ambientArtwork = nil
        themeColor = nil
        updateNowPlaying()
        let source = track.artworkURL
        Task {
            guard let (data, response) = try? await URLSession.shared.data(from: source),
                  (response as? HTTPURLResponse)?.statusCode == 200,
                  let image = UIImage(data: data) else { return }
            let artwork = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
            let average = Self.artworkAverageColor(image)
            // Downsample once so the ambient backdrop's blur rasterizes a
            // small bitmap; the full-res original only feeds the color probe.
            let ratio = min(1, 480 / max(image.size.width, 1))
            let downscaled = CGSize(width: image.size.width * ratio, height: image.size.height * ratio)
            let small = UIGraphicsImageRenderer(size: downscaled).image { _ in
                image.draw(in: CGRect(origin: .zero, size: downscaled))
            }
            await MainActor.run {
                guard artworkSource == source else { return }
                cachedArtwork = artwork
                ambientArtwork = small
                themeColor = average.map { PlayerStyle.thematicBackground(from: $0) }
                sampleDominantBackdrop(from: image)
                updateNowPlaying()
            }
        }
    }

    /// One-pass CIAreaAverage over a 24×24 downsample, which keeps the
    /// kernel's cost trivial regardless of source resolution. Returns nil
    /// when CoreImage cannot produce a kernel output; the caller keeps the
    /// fixed brand background then. Static so a harness probe could call it
    /// without the whole model.
    static func artworkAverageColor(_ image: UIImage) -> UIColor? {
        let sample = UIGraphicsImageRenderer(size: CGSize(width: 24, height: 24)).image { _ in
            image.draw(in: CGRect(x: 0, y: 0, width: 24, height: 24))
        }
        guard let cgImage = sample.cgImage else { return nil }
        let ciImage = CIImage(cgImage: cgImage)
        guard let filter = CIFilter(name: "CIAreaAverage", parameters: [
            kCIInputImageKey: ciImage,
            kCIInputExtentKey: CIVector(cgRect: ciImage.extent),
        ]), let output = filter.outputImage else { return nil }
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = CIContext(options: [.workingColorSpace: NSNull()])
        context.render(
            output, toBitmap: &pixel, rowBytes: 4,
            bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
            format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB()
        )
        return UIColor(red: CGFloat(pixel[0]) / 255, green: CGFloat(pixel[1]) / 255, blue: CGFloat(pixel[2]) / 255, alpha: 1)
    }
}
