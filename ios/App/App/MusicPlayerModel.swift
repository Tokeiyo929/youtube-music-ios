import SwiftUI
import AVFoundation
import ActivityKit
import MediaPlayer
import UIKit
import Observation
import Combine
import CoreImage.CIFilterBuiltins
import Network
import BackgroundTasks

enum PlayerSheet: Identifiable {
    case queue, lyrics, cache, shareCard, recap, diagnostics, preferences, account, about
    case history, liked, favoritesImport, artists, albums, stats
    #if DEBUG
    case fixturePlaylist
    #endif
    case artist(String)
    case album(String)
    /// feat 119 Spotlight 曲库索引: a system-search hit on an indexed
    /// playlist row opens its detail page here — the same host
    /// playerDetailSheet gives the queue-family page sheets.
    case playlist(String)
    #if DEBUG
    case spaceVideos(String)
    #endif
    case season(BiliSeason)
    case pages(PagesSheetData)
    case comments(String)
    case related(String)

    var id: String {
        switch self {
        case .queue: "queue"
        case .lyrics: "lyrics"
        case .cache: "cache"
        case .shareCard: "shareCard"
        case .recap: "recap"
        case .diagnostics: "diagnostics"
        case .preferences: "preferences"
        case .account: "account"
        case .about: "about"
        case .history: "history"
        case .liked: "liked"
        case .favoritesImport: "favoritesImport"
        case .artists: "artists"
        case .albums: "albums"
        case .stats: "stats"
        #if DEBUG
        case .fixturePlaylist: "fixturePlaylist"
        #endif
        case let .artist(name): "artist-\(name)"
        case let .album(name): "album-\(name)"
        case let .playlist(name): "playlist-\(name)"
        #if DEBUG
        case let .spaceVideos(name): "spaceVideos-\(name)"
        #endif
        case .season: "season"
        case let .pages(data): "pages-\(data.bvid)"
        case let .comments(bvid): "comments-\(bvid)"
        case let .related(bvid): "related-\(bvid)"
        }
    }
}

@MainActor @Observable
final class MusicPlayerModel {
    enum PlaybackMode: String, CaseIterable, Identifiable {
        case audio = "Song"
        case video = "Video"
        var id: String { rawValue }
    }

    private(set) var track = DemoTrack.bilibiliSample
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
            if currentLyricIndex != playbackState.lyricIndex {
                currentLyricIndex = playbackState.lyricIndex
                // feat 180: the line just changed — this branch is the
                // only extra ActivityKit cadence (opt-in), so a blank
                // interlude line or toggle-off costs nothing.
                pushLockScreenLyric()
            }
            if lyricOffset != playbackState.lyricOffset { lyricOffset = playbackState.lyricOffset }
        }
    }
    private(set) var progress: Double = 0
    private(set) var isPlaying = false
    private(set) var duration = DemoTrack.bilibiliSample.duration
    private(set) var currentLyricIndex = 0
    private var lyricOffset: Double = 0
    var presentedSheet: PlayerSheet?

    private func setSheet(_ sheet: PlayerSheet, isPresented: Bool) {
        if isPresented { presentedSheet = sheet }
        else if presentedSheet?.id == sheet.id { presentedSheet = nil }
    }

    /// feat 112 (账号页): same model-side sheet contract as the other
    /// page sheets so the smoke probe can present the account page
    /// directly (播放设置入口用同一个旗)。
    var isAccountPresented: Bool {
        get { presentedSheet?.id == PlayerSheet.account.id }
        set { setSheet(.account, isPresented: newValue) }
    }

    /// 片5 (关于页): same model-side sheet contract as the account page —
    /// 播放设置入口置旗,smoke probe 直接呈现同一面。
    var isAboutPresented: Bool {
        get { presentedSheet?.id == PlayerSheet.about.id }
        set { setSheet(.about, isPresented: newValue) }
    }

    /// 片5 (封面放大): the zoom viewer is a cover-over-cover, not a
    /// PlayerSheet — the presenting artwork stage binds it, and the smoke
    /// probe raises the same flag the tap gesture sets.
    var isCoverZoomPresented = false

    /// feat 177 (扫码登录): AccountView 内部把 QR 页推上导航栈的旗 —
    /// 人点「扫码登录」入口和 smoke probe 走同一条 navigationDestination
    /// 呈现路径 (sheet-in-sheet 推进, 非独立 sheet, 不进 presentedSheet)。
    var isQRLoginPresented = false

    var shouldLoadSubtitles: Bool {
        (mode == .video && isSubtitlesOn) || (track.lyrics.isEmpty && presentedSheet?.id == PlayerSheet.lyrics.id)
    }

    var lyricsFace: [LyricLine] { track.lyrics.isEmpty ? subtitleLyrics : track.lyrics }
    var selectedTab: MusicTab = .home
    var isPlayerPresented = false
    /// feat 143 话题 chip 点击的带词跳转：置词后 showTab(.search)，搜索页
    /// 以 .task(id:) consume-on-read —— 消费即清，避免重复提交。
    var pendingSearchSeed: String?

    func showTab(_ tab: MusicTab) {
        presentedSheet = nil
        isPlayerPresented = false
        selectedTab = tab
    }

    var isLibraryPresented: Bool {
        get { selectedTab == .library }
        set { if newValue { showTab(.library) } else if selectedTab == .library { showTab(.home) } }
    }
    #if DEBUG
    var isPlaylistDetailHarnessPresented: Bool {
        get { presentedSheet?.id == PlayerSheet.fixturePlaylist.id }
        set { setSheet(.fixturePlaylist, isPresented: newValue) }
    }
    #endif

    /// The append actions' transient confirmation (YTM's add-to-queue
    /// snackbar): the root view renders it, and the player retires it
    /// itself so no page owns a dismissal timer.
    var appendToast: String?

    /// The fullscreen overlay's comments for the current video.
    var danmaku: [Danmaku] = []

    enum SubtitleLoadState {
        case idle, loading, loaded, failed
    }

    private(set) var subtitleCues: [SubtitleCue] = []
    private var subtitleLyrics: [LyricLine] = []
    private(set) var subtitleLoadState = SubtitleLoadState.idle
    @ObservationIgnored private var subtitleRequest: (id: UUID, task: Task<Void, Never>)?
    private(set) var isSubtitlesOn = UserDefaults.standard.object(forKey: "subtitle_cc_on") as? Bool ?? true

    /// Shows the confirmation and retires it two seconds later. The
    /// identity check keeps a slow clear from eating a newer toast.
    func showAppendToast(_ text: String) async {
        appendToast = text
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        if appendToast == text { appendToast = nil }
    }

    private(set) var playbackSpeed: Double = 1.0

    /// The 倍速 menu's pick: stores the rate and reasserts it on whatever
    /// is sounding right now, so a mid-song change takes immediately. A
    /// paused player only stores — applying would unpause it. The choice
    /// is persisted so the next launch opens at the same rate.
    func setPlaybackSpeed(_ speed: Double) {
        playbackSpeed = speed
        LocalPlaybackModeStore.save(speed: speed)
        startActivePlayerIfReady()
        updateNowPlaying()
        note("speed \(PlaybackState.playbackSpeedLabel(speed))")
    }

    /// Press-and-hold 2x (YouTube Music's hold gesture): a temporary rate
    /// while the thumb is down. Release restores the persisted pick, so a
    /// hold never rewrites the 倍速 menu's choice. No rate change while
    /// paused — applying would have no sound to speed up anyway.
    private(set) var isHoldSpeedActive = false
    func setHoldSpeed(on: Bool) {
        guard on != isHoldSpeedActive, !on || activePlayer.currentItem != nil else { return }
        isHoldSpeedActive = on
        startActivePlayerIfReady()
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

    /// Incognito playback omits entries from the device tally and listening history.
    private(set) var isIncognitoOn = false
    func setIncognitoPlayback(_ on: Bool) {
        guard on != isIncognitoOn else { return }
        isIncognitoOn = on
        note("incognito \(on ? "on" : "off")")
    }

    /// 回顾分享卡片: RecapSheet 内的分享入口置位, sheet 把同一组
    /// ListenStats 聚合渲成 390×520 分享图再 ShareLink 出去。
    var isRecapSharePresented = false
    /// 歌词分享卡片 (YTM 的 share-lyrics): LyricsView 的工具行入口置位,
    /// sheet 把当前行窗口渲成 390×520 分享图再 ShareLink 出去。
    var isLyricCardPresented = false
    var repeatMode: RepeatMode = .all
    private(set) var isShuffle = false
    /// 自动连播 (YouTube Music's Start radio): when repeat-off reaches the
    /// queue end, related videos extend the queue and playback rolls on.
    private(set) var isRadioOn = false
    /// Bvids the radio tail appended, so the supermix pool can still count
    /// discovery-only tracks that have no local like/count/recency signal.
    private var radioBvids: Set<String> = []
    @ObservationIgnored private var radioLoad: (id: UUID, revision: Int, task: Task<Void, Never>)?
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
    /// feat 155 跳过静音开关 (settings Toggle, LocalSkipSilencePrefStore
    /// 持久化, 默认关)。开启时播放 tick 逐拍查 LocalSilenceStore 裁决
    /// seek; 无区间数据恒不跳, 特性零风险。
    private(set) var isSkipSilenceOn = LocalSkipSilencePrefStore.isOn()
    /// feat 167 触感反馈开关 (LocalHapticsPrefStore 持久化, 默认开)。
    /// Haptics 动作位静态门读同一存储, 模型态只承载设置面呈现。
    private(set) var isHapticsOn = LocalHapticsPrefStore.isOn()
    private(set) var libraryTracks: [DemoTrack] = []
    @ObservationIgnored private var libraryOffsets: [DemoTrack.MediaID: Int] = [:]

    private var libraryFirstIndex: [String: Int] = [:]
    private var libraryBeforeFixture: [DemoTrack]?

    private(set) var queueRevision = 0
    // The shuffle order points to queue positions so identical tracks retain separate slots.
    private var shuffledOrder: [Int]?
    @ObservationIgnored private var persistedQueueID: String?
    // Each occurrence gets its own identity, including repeated copies of one track.
    private var queueRows = (tracks: [DemoTrack.bilibiliSample], ids: [UUID()])
    var queue: [DemoTrack] { queueRows.tracks }
    var queueRowIDs: [UUID] { queueRows.ids }
    private(set) var queueIndex = 0
    var currentQueueRowID: UUID { queueRowIDs[queueIndex] }
    private(set) var playCounts: [String: Int] = [:]
    var elapsedSeconds: Double { progress * duration }

    /// feat 184 逐字歌词扫光: continuous playback clock read straight off
    /// AVPlayer — the 0.5s sync tick granularity is too coarse for a
    /// per-character sweep. Reading the player doesn't fire @Observable,
    /// so the redraw cadence belongs to the view (the immersive active
    /// line's TimelineView). Same lyric coordinate system as
    /// updateLyricIndex: subtract lyricOffset before comparing against
    /// raw line timestamps. No ready item (NaN) falls back to the tick
    /// clock; both paths clamp to 0.
    var liveLyricSeconds: Double {
        let live = activePlayer.currentTime().seconds - lyricOffset
        if live.isFinite { return max(0, live) }
        let fallback = elapsedSeconds - lyricOffset
        return fallback.isFinite ? max(0, fallback) : 0
    }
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
        lines.append("音质 \(BilibiliStreamResolver.qualityLabel(for: preferredAudioQuality) ?? "默认") 蜂窝档 \(preferredCellularQuality.flatMap { BilibiliStreamResolver.qualityLabel(for: $0) } ?? "跟随")")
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
    private let audioPlayer: AVPlayer
    let videoPlayer: AVPlayer
    /// Newest-first diagnostics lines shown on the player screen; keeps a
    /// failing build debuggable without Xcode attached.
    var diagnostics = "boot"
    private let musicService = MusicService()
    private var archiveSnapshot: (bvid: String, archive: MusicService.PlayingArchive)?

    var playingArchive: MusicService.PlayingArchive? {
        guard archiveSnapshot?.bvid == track.bvid else { return nil }
        return archiveSnapshot?.archive
    }

    func loadPlayingArchive(bvid: String) async {
        guard !Task.isCancelled, bvid == track.bvid else { return }
        if let archive = playingArchive, !archive.pages.isEmpty { return }
        guard let archive = await musicService.loadPlayingArchive(for: track),
              !Task.isCancelled, bvid == track.bvid else { return }
        archiveSnapshot = (bvid, archive)
    }
    private var watchers: Set<AnyCancellable> = []
    private var itemWatchers: [String: Set<AnyCancellable>] = [:]
    private var backups: [String: [URL]] = [:]
    private(set) var trackSelection = UUID()
    private var playbackLookup: UUID?
    private struct StreamIntent: Equatable {
        let selection: UUID
        let mode: PlaybackMode
        let videoQuality: Int?
        let audioQuality: Int?
    }

    @ObservationIgnored private var streamLoad: (id: UUID, intent: StreamIntent, task: Task<Void, Never>)?
    private var seekRequest: UUID?
    private var requestedStartTime: Double?
    private var countedSelection: UUID?

    init() {
        let restored = LocalQueueStore.load()
        audioPlayer = AVPlayer()
        videoPlayer = AVPlayer()
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        installLockScreenControls()
        observeAudioSessionInterruptions()
        playCounts = LocalPlayCounter.counts()
        UserDefaults.standard.removeObject(forKey: "local_pending_play_reports")
        likedBvids = LocalLikeStore.liked()
        dislikedBvids = LocalDislikeStore.disliked()
        bilibiliFavBvids = LocalBiliFavStore.favoured()
        trackAliases = LocalAliasStore.all()
        playlistCovers = LocalPlaylistCoverStore.all()
        blockedArtists = LocalBlockedArtistStore.blockedArtists()
        followedArtists = LocalFollowedArtistStore.followedArtists()
        danmakuKeywords = LocalDanmakuKeywordStore.keywords()
        danmakuBlockedSenders = LocalDanmakuBlockedSenderStore.blockedSenders()
        recentBvids = LocalPlayHistory.recentBvids()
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
        lockScreenLyricsOn = LocalLockScreenLyricsStore.isOn()
        // feat 182: 缺读=on 的后台自动同步开关, init 直读不触发 didSet。
        favSyncAutoOn = (UserDefaults.standard.object(forKey: "favsync_auto_on") as? Bool) ?? true
        crossfadeSeconds = LocalCrossfadeStore.seconds()
        startNetworkMonitor()
        let savedLibrary = LocalLibraryStore.load()
        let loaded = savedLibrary ?? []
        let savedIDs = Set(loaded.map(\.mediaID))
        let oldTracks = (restored?.tracks ?? []).filter { !savedIDs.contains($0.mediaID) }
        let initial = DemoTrack.mergingCatalog(oldTracks, into: loaded, addingNewTracks: true)
        setLibrary(initial.isEmpty ? [.bilibiliSample] : initial, persist: !oldTracks.isEmpty)
        injectLocalImports()
        if let restored {
            queueRows = (restored.tracks, restored.tracks.map { _ in UUID() })
            queueIndex = restored.index
            persistedQueueID = restored.id
            if isShuffle { shuffledOrder = restored.shuffledOrder }
        }
        if isShuffle && shuffledOrder == nil {
            shuffledOrder = makeShuffleOrder(startingAt: queueIndex)
            if restored != nil { persistShuffleOrder() }
        }
        refreshCacheStats()
        prepareTrack(queue[queueIndex])
        for (label, player) in [("audio", audioPlayer), ("video", videoPlayer)] {
            player.publisher(for: \.timeControlStatus).receive(on: DispatchQueue.main).sink { [weak self, weak player] status in
                guard let player, player.timeControlStatus == status else { return }
                guard let self else { return }
                if self.activePlayer === player {
                    self.updateBuffering()
                    if status == .playing { self.recordAudiblePlay() }
                    self.updateNowPlaying()
                }
                self.note("\(label) ctl=\(Self.controlStatusName(status))")
            }.store(in: &watchers)
        }
        NotificationCenter.default.publisher(for: .AVPlayerItemDidPlayToEndTime)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] notification in
                guard let self, let item = notification.object as? AVPlayerItem,
                      item === self.activePlayer.currentItem, self.isPlaying,
                      self.seekRequest == nil else { return }
                self.handleTrackEnd()
            }.store(in: &watchers)
        // feat 120 锁屏/灵动岛播控桥: 进程一起来就把播控命令接上本模型——
        // AudioPlaybackIntent 后台执行不依赖视图挂载, 冷进程被按钮拉起时
        // 也是 App 结构体先构造、intent 后执行, 主线程串行保证 bind 先行。
        ActivityCommandBus.shared.bind { [weak self] raw in
            guard let self, let command = ActivityCommand.route(raw) else { return }
            applyActivityCommand(command)
        }
    }

    /// feat 120: Live Activity 按钮命令与锁屏系统遥控落同一批入口——
    /// play/pause 共享 togglePlayback, 下一首共享 skipForward; feat 121
    /// 补 prev 共享 skipBackward (桌面播控 Widget 的交互按钮同线串);
    /// feat 124 补 Siri 语音的确定性 play/pause——按当前态 no-op 而非
    /// toggle, 语音语义"继续"永不变成暂停。
    func applyActivityCommand(_ command: ActivityCommand) {
        switch command {
        case .playPause: togglePlayback()
        case .next: Task { await skipForward() }
        case .prev: Task { await skipBackward() }
        case .play: if !isPlaying { togglePlayback() }
        case .pause: if isPlaying { togglePlayback() }
        case .like: toggleLike()
        }
    }

    /// Prepends a timestamped diagnostics line, keeping the overlay bounded.
    /// Internal so the harness probe views (LyricsView.onAppear) can also
    /// report through the overlay: stdout capture has been flaky (ipa-62),
    /// the diagnostics bar is the reliable evidence channel.
    func note(_ text: String) {
        #if !DEBUG
        return
        #else
        let stamp = Int(Date().timeIntervalSince1970) % 1000
        let previous = diagnostics.split(separator: "\n").prefix(4)
        diagnostics = "\(stamp)s \(text)" + (previous.isEmpty ? "" : "\n" + previous.joined(separator: "\n"))
        #endif
    }

    /// Test-only entry for the queue capture: closes the lyrics sheet first
    /// (two sheets cannot share the root presentation context), then opens
    /// the queue once the dismissal has settled, mirroring the lyrics
    /// entry's flag check so a stuck presentation shows up in evidence.
    func harnessOpenQueue() {
        note("queue sheet requested")
        if presentedSheet?.id == PlayerSheet.lyrics.id { presentedSheet = nil }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            guard let self else { return }
            presentedSheet = .queue
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                let up = self.presentedSheet?.id == PlayerSheet.queue.id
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
        if presentedSheet?.id == PlayerSheet.queue.id { presentedSheet = nil }
        harnessOpenQueue()
    }

    /// 搜索页 presenting flag（YTM top bar 的放大镜）— 现在是根 搜索 tab，
    /// 桥到 selectedTab；harness 注入闭包依旧驱动同一个旗。
    var isSearchPresented: Bool {
        get { selectedTab == .search }
        set { if newValue { showTab(.search) } else if selectedTab == .search { showTab(.home) } }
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
        if presentedSheet?.id == PlayerSheet.queue.id { presentedSheet = nil }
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

    /// Test-only: 133-search-duration's duration-filter seed (the
    /// harnessSearchQuery contract — state exists before presentation,
    /// consumed exactly once at the search view's onAppear). nil leaves
    /// the 全部时长 default untouched.
    var harnessSearchDuration: Int?

    /// Test-only: feat 147's voice-search seed (the harnessSearchQuery
    /// contract, but consumed at the mic button instead of onAppear). The
    /// CI simulator has no mic and no speech authorization, so the probe
    /// drives the mic entry via the view's registered
    /// TestHarness.voiceSearchTrigger and the button routes the seeded
    /// transcript through the same cleanup→runSearch path as a final
    /// recognition result. nil leaves the real recognizer path untouched.
    var harnessVoiceTranscript: String?

    /// Test-only: feat 183's song-recognition seed (same family as
    /// harnessVoiceTranscript, consumed at its own button entry). The CI
    /// simulator has no mic and no ShazamKit service, so the entry routes
    /// the seeded "title|artist" / "err|reason" / "__nomatch__" shape
    /// through the same parse→verdict→card path as a real SHManagedSession
    /// result. nil leaves the real listener untouched.
    var harnessSongMatch: String?

    /// Test-only: 135-region-chart's region ranking seed (the
    /// harnessSearchQuery contract — armed before the chip tap,
    /// consumed exactly once by the region chip's load path). nil leaves
    /// the live ranking/region fetch untouched. The endpoint is guest-free
    /// (no wbi, no cookie), but CI's gaia shape for this family is
    /// unproven, so the smoke capture rides synthetic rows instead of the
    /// network leg.
    var harnessRegionRankRows: [BiliSearchItem]?

    /// Test-only: feat 156's best-match top-card seed (the
    /// harnessSearchQuery contract — state exists before presentation,
    /// consumed exactly once at the search view's onAppear). The query
    /// rides harnessBestMatchQuery; CI gaia downgrades the live search to
    /// an empty result, so the smoke capture rides synthetic rows instead
    /// of the network leg and the card renders straight from the seed.
    var harnessBestMatchRows: [BiliSearchItem]?
    var harnessBestMatchQuery: String?
    /// Test-only: 139 综合热门种子(nil=无种子,读侧正常拉取)。侧门直注
    /// 免网络腿,与 harnessRegionRankRows 同契约。
    var harnessPopularRows: [BiliSearchItem]?
    /// Test-only: 139 入站必刷种子,同上。
    var harnessPreciousRows: [BiliSearchItem]?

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
    #if DEBUG
    var harnessPlaylistDetailName = ""
    /// 106-follow-up's test-only seed: the probe presents the space-videos
    /// sheet with this mid so the follow header registers its trigger
    /// without the resolve network leg (CI has no SESSDATA; the follow
    /// button's not-logged-in branch is the deterministic surface).
    var harnessSpaceVideosMID: UInt64 = 0
    #endif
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
        replaceQueue(with: [.bilibiliSample] + queue, at: 0)
        // 47609266479 铁证: play(at:0) mounts the sample's item, and under
        // the CI CDN gauntlet it resolved to a dead stream — watchItem's
        // status subscriber burned through the backup CDNs and
        // failureAdvance auto-skipped to the first playable row (index 2),
        // with zero trackEnd prints (handleTrackEnd never ran). Any play
        // path is a gamble on the runner's WAF dice; the immersive render
        // only reads track.lyrics (LyricsView has no isPlaying dependency),
        // so mirror play's synchronous side — track + resetTimeline, no
        // stream mount, no item — and let the paused sample show its lines.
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
        let rows = (0..<5).map { i -> DemoTrack in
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
                version: base.version,
                lyricsTranslation: base.lyricsTranslation
            )
        }
        replaceQueue(with: rows, at: 0)
        seedFixtureLibrary()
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
    /// uses the same queue replacement as playlist playback.
    func harnessSeedQueue() {
        let base = DemoTrack.bilibiliSample
        let rows = (0..<5).map { i -> DemoTrack in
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
                version: base.version,
                lyricsTranslation: base.lyricsTranslation
            )
        }
        replaceQueue(with: rows, at: 2)
        seedFixtureLibrary()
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
        let rows = (0..<6).map { i -> DemoTrack in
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
                version: base.version,
                lyricsTranslation: base.lyricsTranslation
            )
        }
        replaceQueue(with: rows, at: 0)
        seedFixtureLibrary()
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
        let rows = (0..<6).map { i -> DemoTrack in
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
                version: base.version,
                lyricsTranslation: base.lyricsTranslation
            )
        }
        replaceQueue(with: rows, at: 0)
        seedFixtureLibrary()
        print("HARNESS dedupe queue seed: index=\(queueIndex) count=\(queue.count) dupAt=2"); fflush(stdout)
    }

    /// Test-only seed for 65-fav-import: three stream-free rows (cid=0)
    /// whose bvids are exactly the import items' shared keys — every
    /// resolved import row rides applyFavImport's already-queued skip, so
    /// the store half runs with zero mount legs and the queue must come
    /// out unchanged. The playing cursor parks at 0 like the dedupe seed.
    func harnessSeedFavImportQueue() {
        let base = DemoTrack.bilibiliSample
        let rows = (0..<3).map { i -> DemoTrack in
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
                version: base.version,
                lyricsTranslation: base.lyricsTranslation
            )
        }
        replaceQueue(with: rows, at: 0)
        seedFixtureLibrary()
        print("HARNESS fav import queue seed: index=\(queueIndex) count=\(queue.count)"); fflush(stdout)
    }

    /// Test-only reload for 65-fav-import: the probe deletes its playlist
    /// straight through LocalPlaylistStore, so the in-memory playlists need
    /// the private reload path rerun after those direct store mutations.
    func harnessRefreshPlaylists() {
        refreshPlaylists()
    }

    /// Test-only detail probe (143): decodes the caller-supplied view-response
    /// JSON and plants it on the sounding track's archive snapshot — CI has no
    /// network leg, so the detail card (and its topic chips) read from this
    /// snapshot instead of a live view call.
    func harnessSetArchiveDetailJSON(_ json: String) {
        guard let detail = BiliVideoDetail.decode(Data(json.utf8)) else {
            print("HARNESS archive detail decode failed"); fflush(stdout)
            return
        }
        archiveSnapshot = (track.bvid, MusicService.PlayingArchive(detail: detail, pages: detail.pages))
        let stamps = BiliVideoDetail.descTimestamps(detail.desc)
        print("HARNESS archive detail planted: tags=\(detail.tags.count) desc=\(detail.desc.count) stamps=\(stamps.map { String($0.seconds) }.joined(separator: ","))"); fflush(stdout)
    }

    /// Test-only restore for 52-clear-played: writes the captured Any?
    /// pre-state back (falling back to the default queue when nothing was
    /// captured), reinstates the cursor, and re-mounts the sounding track's
    /// timeline snapshot without a play call.
    private func seedFixtureLibrary() {
        if libraryBeforeFixture == nil { libraryBeforeFixture = libraryTracks }
        setLibrary(queue, persist: false)
    }

    func harnessRestoreQueue(storedRows: Any?, storedIndex: Int, storedTrack: Any?) {
        if let libraryBeforeFixture {
            setLibrary(libraryBeforeFixture, persist: false)
            self.libraryBeforeFixture = nil
        }
        replaceQueue(with: storedRows as? [DemoTrack] ?? [.bilibiliSample], at: storedIndex)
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
        let rows = (0..<3).map { i -> DemoTrack in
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
                version: base.version,
                lyricsTranslation: base.lyricsTranslation
            )
        }
        replaceQueue(with: rows, at: 0)
        seedFixtureLibrary()
        print("HARNESS liked queue seed: index=\(queueIndex) count=\(queue.count)"); fflush(stdout)
    }

    /// Test-only seed for 78-library browse: 4 rows in 2 artists x 2
    /// albums so both LibraryArtistsPage and LibraryAlbumsPage show two
    /// grouped rows. No play() is ever called in the probe, so the cids
    /// need no mount leg — they are offset per row for distinctness.
    func harnessSeedBrowseQueue() {
        let base = DemoTrack.bilibiliSample
        let rows = (0..<4).map { i -> DemoTrack in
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
                version: base.version,
                lyricsTranslation: base.lyricsTranslation
            )
        }
        replaceQueue(with: rows, at: 0)
        seedFixtureLibrary()
        print("HARNESS browse queue seed: index=\(queueIndex) count=\(queue.count)"); fflush(stdout)
    }

    /// Test-only seed for 164-library-stats: four rows with distinct
    /// synthetic bvids (BVstat0-3, same contract as harnessSeedLikedQueue)
    /// so the stats page's top-tracks ranking has four separate keys — the
    /// browse seed shares one bvid, which would collapse the ranking to a
    /// single row. Two artists x two albums keep the top-artists
    /// aggregation meaningful; no play() is ever called in the probe, so
    /// the cids need no mount leg.
    func harnessSeedStatsQueue() {
        let base = DemoTrack.bilibiliSample
        let rows = (0..<4).map { i -> DemoTrack in
            let artist: String = (i < 2 ? "Seed Artist One" : "Seed Artist Two")
            let album: String = (i % 2 == 0 ? "Seed Album One" : "Seed Album Two")
            return DemoTrack(
                title: "stat\(i)",
                artist: artist,
                album: album,
                artworkURL: base.artworkURL,
                lyrics: base.lyrics,
                bilibiliURL: base.bilibiliURL,
                bvid: "BVstat\(i)",
                cid: base.cid,
                duration: base.duration,
                version: base.version,
                lyricsTranslation: base.lyricsTranslation
            )
        }
        replaceQueue(with: rows, at: 0)
        seedFixtureLibrary()
        print("HARNESS stats queue seed: index=\(queueIndex) count=\(queue.count)"); fflush(stdout)
    }

    /// Test-only cursor move for 165-queue-duration: shifts the queue
    /// cursor without any mount leg (selectQueueIndex persists + syncs
    /// only) so the duration summary's remaining side can be re-read
    /// from a mid-row position inside the queue sheet.
    func harnessSetQueueIndex(_ index: Int) {
        selectQueueIndex(index)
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
        presentedSheet = .lyrics
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            let up = self?.presentedSheet?.id == PlayerSheet.lyrics.id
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
        recentBvids = LocalPlayHistory.recentBvids()
    }

    func harnessRestoreRecap(storedTally: Any?, storedHistory: Any?,
                             mirrorCounts: [String: Int], mirrorRecent: [String]) {
        let defaults = UserDefaults.standard
        if let storedTally { defaults.set(storedTally, forKey: LocalPlayCounter.storageKey) }
        else { defaults.removeObject(forKey: LocalPlayCounter.storageKey) }
        if let storedHistory { defaults.set(storedHistory, forKey: LocalPlayHistory.storageKey) }
        else { defaults.removeObject(forKey: LocalPlayHistory.storageKey) }
        playCounts = mirrorCounts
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
    }

    /// Test-only supermix restore: the view cannot write the private(set)
    /// mirrors (CI 47618376981 — probe-side raw assignment is a compile
    /// error, the same class as 7ef11eb), so the model owns the revert.
    /// The caller passes the captured pre-state: the like un-toggles only
    /// if the seed added it (a like is its own inverse), both count
    /// mirrors reinstate the saved snapshot, and the roll counter returns
    /// to zero.
    func harnessRestoreSupermix(likedBvid: String, wasLiked: Bool,
                                mirrorCounts: [String: Int]) {
        if !wasLiked && likedBvids.contains(likedBvid) { LocalLikeStore.toggle(likedBvid) }
        likedBvids = LocalLikeStore.liked()
        playCounts = mirrorCounts
        supermixRolls = 0
    }

    /// Test-only seed for 148-curated-stations: four library rows shaped
    /// for the curated pool rules (durations 120/299/300/301, tallies
    /// A:2/B:1/C:0/D:0) all sharing bilibiliSample's real cid so the
    /// station's mount leg resolves in CI; the library snapshot and count
    /// restore is harnessRestoreCuratedLibrary's job via the pre-state.
    func harnessSeedCuratedLibrary() {
        let base = DemoTrack.bilibiliSample
        let shapes: [(String, Double)] = [("stA", 120), ("stB", 299), ("stC", 300), ("stD", 301)]
        let rows = shapes.map { name, dur -> DemoTrack in
            DemoTrack(
                title: name,
                artist: base.artist,
                album: base.album,
                artworkURL: base.artworkURL,
                lyrics: base.lyrics,
                bilibiliURL: base.bilibiliURL,
                bvid: "BVcur\(name)",
                cid: base.cid,
                duration: dur,
                version: base.version,
                lyricsTranslation: base.lyricsTranslation
            )
        }
        if libraryBeforeFixture == nil { libraryBeforeFixture = libraryTracks }
        setLibrary(rows, persist: false)
        var tally = LocalPlayCounter.counts()
        tally["BVcurstA"] = 2
        tally["BVcurstB"] = 1
        UserDefaults.standard.set(tally, forKey: LocalPlayCounter.storageKey)
        playCounts = LocalPlayCounter.counts()
        print("HARNESS curated library seed: rows=\(rows.count) a=\(rows[0].duration) b=\(rows[1].duration) c=\(rows[2].duration) d=\(rows[3].duration)"); fflush(stdout)
    }

    /// Test-only restore for 148: the library snapshot goes back through
    /// the same setLibrary path the fixture seeded, the count mirror
    /// reinstates the caller's captured pre-state, and the roll counter
    /// returns to zero.
    func harnessRestoreCuratedLibrary(mirrorCounts: [String: Int]) {
        if let snapshot = libraryBeforeFixture {
            setLibrary(snapshot, persist: false)
            libraryBeforeFixture = nil
        }
        playCounts = mirrorCounts
        curatedStationRolls = 0
    }

    /// Test-only restore for 150: rememberTracks persisted the import rows
    /// into LocalLibraryStore (libraryBeforeFixture is nil on this lane), so
    /// the snapshot goes back through setLibrary with persist — unlike the
    /// curated fixture's persist:false. The ledger and copy directory are
    /// wiped for cross-launch cleanliness.
    func harnessRestoreLocalImports(preTracks: [DemoTrack]) {
        setLibrary(preTracks, persist: true)
        LocalImportStore.clear()
        let dir = LocalImportStore.importDirectory()
        if let leftovers = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) {
            for file in leftovers { try? FileManager.default.removeItem(at: file) }
        }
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
                                  text: String(format: "DM%02d", index),
                                  sender: String(format: "U%02d", index % 3)))
        }
        var second = 3.0
        while second < playbackState.duration {
            let index = 6 + Int(second / 3)
            seeded.append(Danmaku(seconds: second,
                                  mode: modes[index % modes.count],
                                  color: colors[index % colors.count],
                                  text: String(format: "DM%02d", index),
                                  sender: String(format: "U%02d", index % 3)))
            second += 3
        }
        danmaku = seeded
        note("danmaku seeded n=\(seeded.count)")
    }

    /// feat 169 弹幕列表合并相同内容: test-only — appends three repeats of
    /// the harness seed's DM00 comment at seconds 4/9/14, all inside the
    /// 30-second merge window of the seconds-0 head, so the merged list
    /// shows the DM00 row once with an x4 badge where the raw list shows
    /// four rows. Must run after harnessSeedDanmaku.
    func harnessSeedDanmakuDupes() {
        guard ProcessInfo.processInfo.arguments.contains("-autoSmoke") else { return }
        var seeded = danmaku
        for (index, second) in [4.0, 9.0, 14.0].enumerated() {
            seeded.append(Danmaku(seconds: second, mode: 1, color: 0xFFFFFF, text: "DM00", sender: "U0\(index % 3)"))
        }
        seeded.sort { $0.seconds < $1.seconds }
        danmaku = seeded
        note("danmaku dupes seeded n=\(seeded.count)")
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

    private func replaceItem(_ item: AVPlayerItem?, on player: AVPlayer, label: String) {
        itemWatchers[label] = nil
        if player === activePlayer { seekRequest = nil }
        player.currentItem?.cancelPendingSeeks()
        player.replaceCurrentItem(with: item)
        guard let item else { return }

        var subscriptions: Set<AnyCancellable> = []
        item.publisher(for: \.status).receive(on: DispatchQueue.main).sink { [weak self, weak player, weak item] status in
            guard let self, let player, let item, item === player.currentItem,
                  status == item.status else { return }
            self.note("\(label) status=\(Self.itemStatusName(status)) err=\(item.error?.localizedDescription ?? "none")")
            if status == .readyToPlay, player === self.activePlayer {
                self.adoptMediaDuration()
                self.updateBuffering()
            }
            guard status == .failed else { return }
            if player === self.audioPlayer, self.recoverCachedAudio(item) { return }
            if let next = self.backups[label]?.first {
                self.backups[label]?.removeFirst()
                self.note("\(label) switching to backup CDN")
                self.replaceItem(self.mediaItem(for: next), on: player, label: label)
            } else if player === self.activePlayer {
                self.failPlayback(advance: self.isPlaying)
            }
        }.store(in: &subscriptions)
        item.publisher(for: \.duration, options: [.new])
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self, weak player, weak item] _ in
                guard let self, let player, let item, player === self.activePlayer,
                      item === player.currentItem, item.status == .readyToPlay else { return }
                self.adoptMediaDuration()
            }
            .store(in: &subscriptions)
        item.publisher(for: \.loadedTimeRanges)
            .compactMap { $0.first?.timeRangeValue.duration.seconds }
            .filter { $0.isFinite }
            .prefix(1)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.note("\(label) buffered \(Int($0))s") }
            .store(in: &subscriptions)
        itemWatchers[label] = subscriptions

        if player === activePlayer {
            adoptMediaDuration()
            if seekRequest == nil { seekActivePlayer() }
            startActivePlayerIfReady()
        }
    }

    private func recoverCachedAudio(_ item: AVPlayerItem) -> Bool {
        let cached = StreamCache.fileURL(for: track.bvid, cid: track.cid, kind: "audio")
        guard (item.asset as? AVURLAsset)?.url == cached else { return false }
        replaceItem(nil, on: audioPlayer, label: "audio")
        removeCachedFile(cached.lastPathComponent)
        refreshCacheStats()
        note("cached audio could not open")
        if activePlayer === audioPlayer, isPlaying {
            requestStreams()
            updateNowPlaying()
        }
        return true
    }

    private func failPlayback(advance: Bool) {
        pausePlayback()
        isResolveFailed = true
        guard advance else { return }
        consecutiveResolveFailures += 1
        let selection = trackSelection
        Task {
            let order = queuePlaybackOrder
            guard trackSelection == selection, isResolveFailed, !isPlaying, streamLoad == nil,
                  let position = order.firstIndex(of: queueIndex),
                  let first = PlaybackState.failureAdvance(index: position, count: order.count,
                                                           consecutiveFailures: consecutiveResolveFailures),
                  let next = nextUnblocked(in: order, from: first, wraps: false) else { return }
            await play(at: next)
        }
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

    func loadDanmakuIfNeeded() async {
        let cid = track.cid
        guard cid != 0, danmaku.isEmpty else { return }
        let comments = await musicService.loadDanmaku(cid: cid, note: note)
        guard !Task.isCancelled, track.cid == cid, danmaku.isEmpty else { return }
        danmaku = comments
    }

    func loadSubtitlesIfNeeded() async {
        let media = track.mediaID
        guard media.bvid != "0", media.cid != 0, subtitleCues.isEmpty else { return }
        if let subtitleRequest {
            await subtitleRequest.task.value
            return
        }
        let id = UUID()
        subtitleLoadState = .loading
        let task = Task {
            defer { if subtitleRequest?.id == id { subtitleRequest = nil } }
            do {
                let cues = try await musicService.loadSubtitles(bvid: media.bvid, cid: media.cid)
                guard !Task.isCancelled, subtitleRequest?.id == id else { return }
                if subtitleCues.isEmpty {
                    subtitleCues = cues
                    if track.lyrics.isEmpty {
                        subtitleLyrics = LyricLine.lines(fromSubtitleCues: cues)
                        playbackState.setLyricTimes(subtitleLyrics.map(\.seconds))
                    }
                }
                subtitleLoadState = .loaded
            } catch {
                guard !Task.isCancelled, subtitleRequest?.id == id else { return }
                subtitleLoadState = .failed
                note("subtitles failed \(PlaybackState.failureText(for: error))")
            }
        }
        subtitleRequest = (id, task)
        await task.value
    }

    private func resetTimeline(for track: DemoTrack) {
        playbackState = PlaybackState(duration: track.duration, lyricTimes: lyricsFace.map(\.seconds))
        playbackState.setLyricOffset(LocalLyricOffsetStore.offset(bvid: track.bvid))
    }

    private func prepareTrack(_ target: DemoTrack) {
        trackSelection = UUID()
        playbackLookup = nil
        cancelStreamLoad()
        seekRequest = nil
        requestedStartTime = nil
        isHoldSpeedActive = false
        abLoopStart = nil
        abLoopEnd = nil
        stopSyncTimer()
        audioPlayer.pause()
        videoPlayer.pause()
        replaceItem(nil, on: audioPlayer, label: "audio")
        replaceItem(nil, on: videoPlayer, label: "video")
        backups.removeAll()
        if track.cid != target.cid { danmaku = [] }
        if track.mediaID != target.mediaID {
            subtitleRequest?.task.cancel()
            subtitleRequest = nil
            subtitleCues = []
            subtitleLyrics = []
            subtitleLoadState = .idle
        }
        track = target
        resetTimeline(for: target)
        isResolveFailed = false
        isBuffering = false
        qualityLabel = nil
        selectedVideoQuality = nil
        videoTiers = []
        selectedAudioQuality = nil
        audioTiers = []
        isPendingAudioSwap = false
        // feat 59 响度均衡换曲重算: 新曲增益取 LocalLoudnessStore, 未测恒 1;
        // 重写经咽喉 (此曲暂暂停挂载, 写入零副作用, 与旧曲尾态解耦)。
        loudnessAmp = LocalLoudnessStore.linearAmp(bvid: target.bvid, cid: target.cid, enabled: isLoudnessNormalizationOn)
        syncPlayerVolume(factor: 1)
        let cached = StreamCache.fileURL(for: target.bvid, cid: target.cid, kind: "audio")
        if StreamCache.has(cached) {
            replaceItem(AVPlayerItem(url: cached), on: audioPlayer, label: "audio")
            note("audio from cache")
        }
        loadArtworkIfNeeded()
        updateNowPlaying()
        SpotlightIndexer.donate(target)
    }

    var canSelectVideo: Bool {
        !PlaybackState.videoSuppressed(videoOn: isVideoPlaybackOn, dataSaverOn: isDataSaverOn, isExpensive: pathIsExpensive)
    }

    private var needsStream: Bool {
        activePlayer.currentItem == nil || activePlayer.currentItem?.status == .failed
    }

    private func updateBuffering() {
        isBuffering = isPlaying && !isResolveFailed && activePlayer.timeControlStatus != .playing
    }

    private func cancelStreamLoad() {
        streamLoad?.task.cancel()
        streamLoad = nil
    }

    @discardableResult
    private func requestStreams(force: Bool = false) -> Task<Void, Never>? {
        suppressVideoIfNeeded()
        let audioQuality = PlaybackState.dataSaverAudioID(
            dataSaverOn: isDataSaverOn, isExpensive: pathIsExpensive, requested: PlaybackState.resolvedStreamAudioID(requested: preferredAudioQuality, cellular: preferredCellularQuality, isExpensive: pathIsExpensive),
            lowID: BilibiliStreamResolver.dataSaverLowAudioID
        )
        let intent = StreamIntent(selection: trackSelection, mode: mode,
                                  videoQuality: mode == .video ? preferredVideoQuality : nil, audioQuality: audioQuality)
        if let streamLoad, streamLoad.intent == intent { return streamLoad.task }
        guard force || needsStream else { return nil }
        guard track.cid != 0 else {
            if needsStream { failPlayback(advance: false) }
            return nil
        }

        cancelStreamLoad()
        let id = UUID()
        let target = track
        if needsStream { isResolveFailed = false }
        updateBuffering()
        let task = Task {
            defer {
                if streamLoad?.id == id {
                    streamLoad = nil
                    updateBuffering()
                }
            }
            await loadStreams(for: target, intent: intent, id: id)
        }
        streamLoad = (id, intent, task)
        return task
    }

    private func loadStreams(for target: DemoTrack, intent: StreamIntent, id: UUID) async {
        if LocalImportStore.isLocalBvid(target.bvid) {
            await loadLocalFile(for: target, intent: intent, id: id)
            return
        }
        await StreamProxyServer.shared.start()
        guard acceptsStream(id) else { return }
        let report: (String) -> Void = { [weak self] message in
            guard self?.streamLoad?.id == id else { return }
            self?.note(message)
        }
        let stream = await musicService.resolveStream(
            bvid: target.bvid, cid: target.cid, preferredVideoID: intent.videoQuality,
            preferredAudioID: intent.audioQuality, audioOnly: intent.mode == .audio, note: report
        )
        guard acceptsStream(id) else { return }
        guard let stream else {
            if needsStream { failPlayback(advance: false) }
            note("stream resolution failed")
            return
        }

        if let audio = stream.audioURL,
           audioPlayer.currentItem == nil || audioPlayer.currentItem?.status == .failed || isPendingAudioSwap {
            isPendingAudioSwap = false
            selectedAudioQuality = stream.audioQualityID
            audioTiers = stream.audioTiers
            backups["audio"] = stream.audioBackups.filter { $0 != audio }
            // Mount-grade probing for the audio leg, mirroring the video
            // composition path: the CDN edges reject unevenly, and a bare
            // mount only learns of a rejection through the asynchronous
            // item failure — by which point the whole backup list (same
            // CDN family, same rejection) has burned with it. Probe the
            // primary, then each backup, then fall back to the progressive
            // muxed file (video mode's stable leg) before the asynchronous
            // swap ever gets a turn.
            var audioItem = await makeAudioItem(for: audio, muxed: stream.isMuxed)
            var mountedBackups = stream.audioBackups.filter { $0 != audio }
            var mountedQuality = stream.audioQualityID
            var mountedTiers = stream.audioTiers
            if audioItem == nil, !stream.isMuxed {
                // Backups carry the same rendition, only a different CDN,
                // so the quality bookkeeping survives the swap.
                while let next = mountedBackups.first {
                    guard acceptsStream(id) else { return }
                    mountedBackups.removeFirst()
                    if let candidate = await makeAudioItem(for: next, muxed: false) {
                        audioItem = candidate
                        break
                    }
                }
            }
            if audioItem == nil, !stream.isMuxed {
                guard acceptsStream(id),
                      let fallback = await musicService.resolveProgressive(bvid: target.bvid, cid: target.cid, note: report) else { return }
                audioItem = mediaItem(for: fallback.audioURL ?? audio)
                mountedBackups = fallback.audioBackups
                // Muxed payloads spell no separate audio rendition.
                mountedQuality = nil
                mountedTiers = []
            }
            guard acceptsStream(id) else { return }
            if let audioItem {
                selectedAudioQuality = mountedQuality
                audioTiers = mountedTiers
                backups["audio"] = mountedBackups
                replaceItem(audioItem, on: audioPlayer, label: "audio")
            }
        }
        if intent.mode == .video {
            var videoStream = stream
            var item = await makeVideoItem(from: videoStream)
            guard acceptsStream(id), canSelectVideo else { return }
            if item == nil, !stream.isMuxed,
               let fallback = await musicService.resolveProgressive(bvid: target.bvid, cid: target.cid, note: report) {
                guard acceptsStream(id), canSelectVideo else { return }
                videoStream = fallback
                item = await makeVideoItem(from: fallback)
            }
            guard acceptsStream(id), canSelectVideo else { return }
            if let item {
                videoTiers = stream.videoTiers
                qualityLabel = BilibiliStreamResolver.qualityLabel(for: videoStream.qualityID)
                selectedVideoQuality = videoStream.qualityID
                backups["video"] = videoStream.isMuxed ? videoStream.videoBackups : []
                replaceItem(item, on: videoPlayer, label: "video")
            }
        }
        if needsStream {
            failPlayback(advance: false)
        } else {
            isResolveFailed = false
            updateNowPlaying()
        }
    }

    private func acceptsStream(_ id: UUID) -> Bool { !Task.isCancelled && streamLoad?.id == id }

    /// feat 150: locally imported audio files mount straight from the
    /// LocalImports directory — no proxy, no injected headers, no resolve.
    /// A video request still gets the audio item; imported files are
    /// audio-only, so the video player is emptied and the playback mode
    /// flag stays untouched for the next bilibili row.
    private func loadLocalFile(for target: DemoTrack, intent: StreamIntent, id: UUID) async {
        guard acceptsStream(id) else { return }
        let fileName = String(target.bvid.dropFirst(LocalImportStore.bvidPrefix.count))
        let url = LocalImportStore.importDirectory().appendingPathComponent(fileName)
        guard FileManager.default.fileExists(atPath: url.path) else {
            note("本地文件缺失: \(fileName)")
            if needsStream { failPlayback(advance: true) }
            return
        }
        isPendingAudioSwap = false
        selectedAudioQuality = 0
        audioTiers = []
        backups["audio"] = []
        replaceItem(AVPlayerItem(url: url), on: audioPlayer, label: "audio")
        if intent.mode == .video, videoPlayer.currentItem != nil {
            replaceItem(nil, on: videoPlayer, label: "video")
            qualityLabel = nil
            note("本地曲目仅音频")
        }
        isResolveFailed = false
        updateNowPlaying()
    }

    @discardableResult
    private func suppressVideoIfNeeded() -> Bool {
        guard !canSelectVideo else { return false }
        let wasVideo = mode == .video
        if wasVideo {
            cancelStreamLoad()
            switchMode(to: .audio)
        }
        if videoPlayer.currentItem != nil {
            replaceItem(nil, on: videoPlayer, label: "video")
        }
        backups["video"] = nil
        qualityLabel = nil
        selectedVideoQuality = nil
        videoTiers = []
        return wasVideo
    }

    private func mediaItem(for remote: URL) -> AVPlayerItem {
        AVPlayerItem(asset: mediaAsset(for: remote))
    }

    private func mediaAsset(for remote: URL) -> AVURLAsset {
        if let local = StreamProxyServer.shared.proxyURL(for: remote) { return AVURLAsset(url: local) }
        let options: [String: Any] = ["AVURLAssetHTTPHeaderFieldsKey": StreamProxyServer.injectedHeaders]
        return AVURLAsset(url: remote, options: options)
    }

    /// Mounts the audio rendition only after the asset proves itself with a
    /// track load — the same synchronous probe the video composition path
    /// applies to both of its assets. Muxed (progressive) files skip the
    /// probe: they are the stable leg both modes fall back to. Probe
    /// failure returns nil so the caller can walk the backups and the
    /// muxed fallback instead of waiting for an asynchronous item failure
    /// to burn them one by one.
    private func makeAudioItem(for remote: URL, muxed: Bool) async -> AVPlayerItem? {
        if muxed { return mediaItem(for: remote) }
        let asset = mediaAsset(for: remote)
        do {
            let tracks = try await asset.loadTracks(withMediaType: .audio)
            guard !tracks.isEmpty else { return nil }
            return AVPlayerItem(asset: asset)
        } catch {
            return nil
        }
    }

    private func makeVideoItem(from stream: BilibiliStream) async -> AVPlayerItem? {
        guard let video = stream.videoURL else { return nil }
        if stream.isMuxed { return mediaItem(for: video) }
        guard let audio = stream.audioURL else { return nil }
        let videoAsset = mediaAsset(for: video)
        let audioAsset = mediaAsset(for: audio)
        do {
            async let videoTracks = videoAsset.loadTracks(withMediaType: .video)
            async let audioTracks = audioAsset.loadTracks(withMediaType: .audio)
            guard let picture = try await videoTracks.first, let sound = try await audioTracks.first else { return nil }
            let composition = AVMutableComposition()
            guard let pictureTrack = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid),
                  let soundTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else { return nil }
            let pictureRange = try await picture.load(.timeRange)
            let soundRange = try await sound.load(.timeRange)
            try pictureTrack.insertTimeRange(pictureRange, of: picture, at: .zero)
            try soundTrack.insertTimeRange(soundRange, of: sound, at: .zero)
            pictureTrack.preferredTransform = try await picture.load(.preferredTransform)
            return AVPlayerItem(asset: composition)
        } catch {
            return nil
        }
    }

    func togglePlayback() {
        playbackLookup = nil
        interruptedSelection = nil
        if isPlaying {
            pausePlayback()
        } else {
            if progress >= 1 { seek(to: 0) }
            let retry = isResolveFailed
            if retry {
                isResolveFailed = false
                consecutiveResolveFailures = 0
            }
            startPlayback()
            if needsStream || retry { requestStreams(force: retry) }
            updateNowPlaying()
        }
    }

    private func pausePlayback() {
        playbackState.pause()
        audioPlayer.pause()
        videoPlayer.pause()
        stopSyncTimer()
        isBuffering = false
        isCrossfadeFadingOut = false
        isCrossfadeFadingIn = false
        restoreCrossfadeLoudness()
        updateNowPlaying()
    }

    private var activePlaybackRate: Float { Float(isHoldSpeedActive ? 2 : playbackSpeed) }

    private func startPlayback() {
        try? AVAudioSession.sharedInstance().setActive(true)
        playbackState.play()
        startActivePlayerIfReady()
        updateBuffering()
        stopSyncTimer()
        syncTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.syncFromPlayer() }
        }
    }

    private func startActivePlayerIfReady() {
        guard isPlaying, seekRequest == nil, !needsStream else { return }
        if activePlayer.rate != activePlaybackRate { activePlayer.rate = activePlaybackRate }
    }

    private func stopSyncTimer() {
        syncTimer?.invalidate()
        syncTimer = nil
    }

    // MARK: Queue navigation (shuffle / repeat / previous / next)

    private var playbackOrderPosition: Int { shuffledOrder?.firstIndex(of: queueIndex) ?? queueIndex }

    /// feat 162: 不再按队列长度先拦——单曲队列在 repeat .one/.all 下按下
    /// next 即就地重放（纯函数 count==1 返回同一 index），repeat-off 仍
    /// 止步、空队列恒 nil（YTM 同语义：重复开着 next 永远可按）。
    private var nextSkipIndex: Int? {
        guard let next = PlaybackState.manualSkipAdvance(mode: repeatMode,
                                                         index: playbackOrderPosition, count: queue.count) else { return nil }
        return shuffledOrder?[next] ?? next
    }

    var canSkipForward: Bool { nextSkipIndex != nil }

    func skipForward() async {
        guard let next = nextSkipIndex else { return }
        await play(at: next)
    }

    func skipBackward() async {
        let position = playbackOrderPosition
        if elapsedSeconds > 3 || (position == 0 && (repeatMode == .off || queue.count < 2)) {
            restartTrack()
            return
        }
        let previous = position == 0 ? queue.count - 1 : position - 1
        await play(at: shuffledOrder?[previous] ?? previous)
    }

    /// feat 93: 播放控制 Widget 的命令落地 (YTM widget transport tap)。
    /// widgetURL 送达 App 后由 onOpenURL 调用; smoke probe 走同一方法,
    /// 让解析→执行的裁决只活在这一个函数里。
    func applyWidgetCommand(_ command: WidgetCommand) {
        switch command {
        case .openQueue:
            presentedSheet = .queue
        case .openSearch:
            isSearchPresented = true
        case .openLiked:
            // feat 116 大尺寸小组件: the large tile's catalog rows land on
            // the same sheets the library UI presents.
            presentedSheet = .liked
        case .openPlaylist(let name):
            // feat 131 分享面浏览深链: 落点同 feat 119 Spotlight 曲库
            // 路由的 playlist 分支——歌单详情 sheet 由 store 域按名解析,
            // 匹配不到是既有呈现语义, URL 层不加防。
            presentedSheet = .playlist(name)
        case .openAlbum(let name):
            // feat 157 专辑深链: 落点同播放页标题行的 .album sheet——
            // 匹配不到的专辑是既有呈现语义, URL 层不加防。
            presentedSheet = .album(name)
        case .openArtist(let name):
            // feat 158 艺人深链: 落点同艺人行的 .artist sheet——匹配不到
            // 的艺人是既有呈现语义, URL 层不加防。
            presentedSheet = .artist(name)
        case .openSeason(let bvid):
            // feat 159 合集深链: 落点同货架行点开的 .season sheet——但
            // 合集没有本地目录, bvid 落 view 抓取(138 点开通路同一入口,
            // harness 侧门种子优先)。抓取失败/空合集不呈现, 与货架点开
            // 的单次回报同姿态。
            Task { await openSeasonDeepLink(bvid) }
        case .openSource(let source):
            // feat 131 电台深链: 直接落 ShortcutRoute 分派后的终点
            // playShortcutSource, 与快捷指令同一批播放入口。
            Task { await playShortcutSource(source) }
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

    /// feat 159 合集深链的落点腿: bvid → view 抓取 → ugc_season →
    /// .season sheet。138 货架点开的同一条通路（harnessSpaceSeason 侧门
    /// 种子优先，smoke 免网络腿）；侧门为空才走网络。空合集/抓取失败
    /// 不呈现不回报——深链接收方没有货架上下文，静默归 front-only。
    private func openSeasonDeepLink(_ bvid: String) async {
        let season: BiliSeason?
        if let seeded = TestHarness.harnessSpaceSeason {
            season = seeded
        } else {
            season = (try? await BiliDirectClient.shared.view(bvid: bvid))?.season
        }
        guard let season, !season.items.isEmpty else { return }
        presentedSheet = .season(season)
    }

    func copyTrackLink(_ url: URL, at seconds: Double? = nil) {
        let link = TrackLink.timeStamped(url, at: seconds)
        UIPasteboard.general.string = link.absoluteString
        note("track link copied: \(link)")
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

    var queuePlaybackOrder: [Int] { shuffledOrder ?? Array(queue.indices) }

    func queuePositions(_ indices: [Int]) -> [(index: Int, id: UUID)] {
        let ids = queueRowIDs
        return indices.map { ($0, ids[$0]) }
    }

    func queueIndex(for id: UUID) -> Int? { queueRowIDs.firstIndex(of: id) }

    func playQueueRow(_ id: UUID) async {
        guard let index = queueIndex(for: id) else { return }
        if index == queueIndex {
            togglePlayback()
        } else {
            await play(at: index)
        }
    }

    var playedQueueIndices: [Int] {
        let order = queuePlaybackOrder
        guard let current = order.firstIndex(of: queueIndex) else { return [] }
        return Array(order.prefix(upTo: current))
    }

    var upNextQueueIndices: [Int] {
        let order = queuePlaybackOrder
        guard let current = order.firstIndex(of: queueIndex) else { return [] }
        return Array(order.suffix(from: current + 1))
    }

    private func makeShuffleOrder(startingAt index: Int) -> [Int] {
        guard queue.indices.contains(index) else { return Array(queue.indices).shuffled() }
        return [index] + queue.indices.filter { $0 != index }.shuffled()
    }

    func moveQueue(from source: IndexSet, to destination: Int) {
        let order = queuePlaybackOrder
        let reordered = PlaybackState.moved(order, from: source, to: destination)
        applyQueueOrder(reordered)
        if order != reordered { note("queue reordered ->\(destination)") }
    }

    /// feat 108 队列自动排序: 队列菜单三键 "Sort by" — 在播放顺序空间
    /// 生成稳定排列后走共享的 applyQueueOrder: 游标随行迁移, shuffle
    /// 模式下重排的是 shuffledOrder, 撤销/版本号簿记同一处。少于两行
    /// 时按菜单按钮的禁用语义空转。
    func sortQueue(by key: QueueSortKey) {
        guard queue.count > 1 else { return }
        applyQueueOrder(PlaybackState.queueSortOrder(rows: queue, order: queuePlaybackOrder, by: key))
    }


    private func applyQueueOrder(_ order: [Int]) {
        guard order != queuePlaybackOrder else { return }
        if isShuffle {
            shuffledOrder = order
            queueRevision += 1
            queueUndoSnapshot = nil
            persistShuffleOrder()
        } else {
            keepQueueRows(order)
        }
    }

    private func keepQueueRows(_ indices: [Int]) {
        guard let current = indices.firstIndex(of: queueIndex) else { return }
        let survivingOrder = shuffledOrder.map { order in
            let newPositions = Dictionary(uniqueKeysWithValues: indices.enumerated().map { ($1, $0) })
            return order.compactMap { newPositions[$0] }
        }
        replaceQueue(with: indices.map { queue[$0] }, at: current, shuffled: survivingOrder,
                     ids: indices.map { queueRowIDs[$0] })
    }

    private func replaceQueue(with rows: [DemoTrack], at index: Int, shuffled: [Int]? = nil, ids: [UUID]? = nil) {
        guard !rows.isEmpty else { return }
        queueRows = (rows, ids ?? rows.map { _ in UUID() })
        queueIndex = rows.indices.contains(index) ? index : 0
        shuffledOrder = isShuffle ? (shuffled ?? makeShuffleOrder(startingAt: queueIndex)) : nil
        queueRevision += 1
        queueUndoSnapshot = nil
        persistQueue()
        syncNextTrackCommand()
    }

    private func persistQueue() {
        persistedQueueID = LocalQueueStore.save(tracks: queue, index: queueIndex, shuffledOrder: shuffledOrder)
    }

    private func persistShuffleOrder() {
        if let persistedQueueID {
            LocalQueueStore.saveOrder(shuffledOrder, id: persistedQueueID)
        } else {
            persistQueue()
        }
        syncNextTrackCommand()
    }

    private func selectQueueIndex(_ index: Int) {
        guard queueIndex != index || persistedQueueID == nil else { return }
        queueIndex = index
        if let persistedQueueID {
            LocalQueueStore.saveIndex(index, id: persistedQueueID)
        } else {
            persistQueue()
        }
        syncNextTrackCommand()
    }

    func clearUpNext() {
        let upcoming = Set(upNextQueueIndices)
        guard !upcoming.isEmpty else { return }
        trimQueue(keeping: queue.indices.filter { !upcoming.contains($0) },
                  message: "已清除 \(upcoming.count) 首待播曲目")
    }

    @discardableResult
    func clearPlayed() -> String? {
        let played = Set(playedQueueIndices)
        guard !played.isEmpty else { return nil }
        let message = "已移出 \(played.count) 首已播曲目"
        trimQueue(keeping: queue.indices.filter { !played.contains($0) }, message: message)
        return message
    }

    func cycleRepeatMode() {
        repeatMode = switch repeatMode {
        case .off: .all
        case .all: .one
        case .one: .off
        }
        LocalPlaybackModeStore.save(repeat: repeatMode)
        syncNextTrackCommand()
        note("repeat \(repeatMode)")
    }

    func toggleShuffle() {
        isShuffle.toggle()
        shuffledOrder = isShuffle ? makeShuffleOrder(startingAt: queueIndex) : nil
        queueRevision += 1
        LocalPlaybackModeStore.save(shuffle: isShuffle)
        persistShuffleOrder()
        note("shuffle \(isShuffle ? "on" : "off")")
    }

    // feat 115 键盘快捷键: the model half of the third-frontend contract —
    // one KeyboardAction routes to the same entries the lock-screen remote
    // commands and the on-screen buttons drive. The queue flip reuses
    // setSheet directly (the DEBUG-only isQueuePresented accessor is
    // invisible in Release); presentedSheet == .queue decides open/close.
    func handleKeyboard(_ action: KeyboardAction) {
        switch action {
        case .playPause: togglePlayback()
        case .seekBack: seekRelative(-10)
        case .seekForward: seekRelative(10)
        case .skipPrevious: Task { await skipBackward() }
        case .skipNext: Task { await skipForward() }
        case .toggleRepeat: cycleRepeatMode()
        case .toggleShuffle: toggleShuffle()
        case .toggleQueue: setSheet(.queue, isPresented: presentedSheet?.id != PlayerSheet.queue.id)
        }
    }

    func visibleLibraryIndices(query: String = "", likedOnly: Bool = false, followedOnly: Bool = false,
                               sort: PlaybackState.LibrarySort = .title) -> [Int] {
        PlaybackState.libraryVisibleIndices(
            rows: libraryTracks.enumerated().map { index, track in
                (index: index, title: track.title, artist: track.artist, duration: track.duration)
            },
            bvids: libraryTracks.map(\.bvid),
            counts: sort == .plays ? playCounts : [:],
            recentBvids: sort == .recent ? recentBvids : [],
            likedBvids: likedOnly ? likedBvids : [],
            followedArtists: followedOnly ? followedArtists : [],
            query: query,
            likedOnly: likedOnly,
            followedOnly: followedOnly,
            sort: sort
        )
    }

    func playLibrary(indices: [Int], startingAt index: Int? = nil) async {
        let valid = indices.filter { libraryTracks.indices.contains($0) }
        guard !valid.isEmpty else { return }
        let start = index.flatMap { valid.firstIndex(of: $0) } ?? 0
        await playTracks(valid.map { libraryTracks[$0] }, startingAt: start)
    }

    func playLibraryTrack(_ track: DemoTrack) async {
        if let index = queue.firstIndex(where: { $0.mediaID == track.mediaID }) {
            if index == queueIndex && self.track.mediaID == track.mediaID {
                togglePlayback()
            } else {
                await play(at: index)
            }
        } else {
            insertQueueRows([track], selectInserted: true)
            await play(at: queue.count - 1)
        }
    }

    func playTracks(_ rows: [DemoTrack], startingAt index: Int = 0,
                    shuffle: Bool? = nil, keepCurrentItem: Bool = false) async {
        guard rows.indices.contains(index) else { return }
        let keepPlaying = keepCurrentItem && !queue.isEmpty && track.mediaID == rows[index].mediaID
        playbackLookup = nil
        if let shuffle, shuffle != isShuffle {
            isShuffle = shuffle
            LocalPlaybackModeStore.save(shuffle: shuffle)
        }
        replaceQueue(with: rows, at: index)
        if keepPlaying {
            if !isPlaying { togglePlayback() }
        } else {
            await play(at: index)
        }
    }

    func play(at index: Int, startAt seconds: Double? = nil) async {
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
        selectQueueIndex(index)
        prepareTrack(queue[index])
        if !isIncognitoOn { rememberTracks([track]) }
        note("switch \(track.bvid)")
        if let seconds { seek(to: seconds) }
        startPlayback()
        updateNowPlaying()
        await requestStreams()?.value
    }

    /// Display read for the play tally; @Observable tracks the playCounts
    /// mutation so rows and the player chip update live.
    func playCount(for bvid: String) -> Int { playCounts[bvid] ?? 0 }

    var upcomingIndex: Int? {
        guard !isStopAfterTrackArmed else { return nil }
        return automaticNext(mode: repeatMode)
    }

    private func automaticNext(mode: RepeatMode) -> Int? {
        let order = queuePlaybackOrder
        guard let position = order.firstIndex(of: queueIndex),
              let start = PlaybackState.repeatAdvance(mode: mode, index: position, count: order.count) else {
            return nil
        }
        if mode == .one { return queueIndex }
        return nextUnblocked(in: order, from: start, wraps: mode == .all)
    }

    private func nextUnblocked(in order: [Int], from start: Int, wraps: Bool) -> Int? {
        let available: (Int) -> Bool = { !self.blockedArtists.contains(self.queue[$0].artist) }
        return order[start...].first(where: available)
            ?? (wraps ? order[..<start].first(where: available) : nil)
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

    var orderedLikedBvids: [String] {
        let liked = likedBvids
        return LocalLikeStore.ordered().filter { liked.contains($0) }
    }

    // Release 也编（playShortcutSource 的 .liked 路径在快捷指令面板
    // 上是 Release 面；曾裹 #if DEBUG 被 CI Release 整块编译掉）。
    func playLikedSongs() async {
        await playLibrary(indices: libraryIndices(for: orderedLikedBvids))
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
            let match = libraryTrack(bvid: entry.bvid)
            return (entry.bvid, entry.count,
                    match?.title ?? String(entry.bvid.prefix(12)),
                    match?.artist ?? "",
                    durations[entry.bvid].map(Int.init))
        }
    }
    /// The library stats page's top-artists ranking: the library supplies
    /// the bvid→artist resolution (a bvid that left the library drops out
    /// rather than forming an unknown-artist bucket), the tally supplies
    /// the weights.
    var listenStatsArtists: [(name: String, count: Int)] {
        let map = Dictionary(libraryTracks.map { ($0.bvid, $0.artist) }, uniquingKeysWith: { first, _ in first })
        return ListenStats.topArtists(playCounts, artists: map)
    }
    /// Full top-tracks ranking for the stats page (recap shows only three):
    /// same resolution contract as listenStatsTopRows, no cap.
    var listenStatsAllRows: [(bvid: String, count: Int, title: String, artist: String, duration: Int?)] {
        let durations = listenStatsDurations
        return ListenStats.topTracks(playCounts, limit: playCounts.count).map { entry in
            let match = libraryTrack(bvid: entry.bvid)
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

    /// feat 130 歌单推荐补全（YTM 的 "Suggest songs for this playlist"）：
    /// 详情页「猜你想加入」shelf 的行。target 记当前已加载的歌单名——
    /// 换歌单即换面（suggestions(for:) 对不上名返回空），重入同歌单由
    /// loadPlaylistSuggestions 短路，网络腿只跑一次。
    private(set) var playlistSuggestions: [BiliRelatedRow] = []
    private var playlistSuggestionTarget = ""

    private func refreshPlaylists() {
        playlists = LocalPlaylistStore.playlists()
    }

    func isInPlaylist(_ name: String) -> Bool {
        isInPlaylist(name, trackID: track.mediaID)
    }

    func isInPlaylist(_ name: String, trackID: DemoTrack.MediaID) -> Bool {
        playlistKeys(name).contains { playlistMediaID($0) == trackID }
    }

    func togglePlaylist(_ name: String) {
        togglePlaylist(name, item: track)
    }

    func togglePlaylist(_ name: String, item: DemoTrack) {
        if isInPlaylist(name, trackID: item.mediaID) {
            removePlaylistTracks(name: name, ids: [item.mediaID])
        } else {
            addTracksToPlaylist(name, tracks: [item])
        }
    }

    func createPlaylist(named name: String, item: DemoTrack) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        LocalPlaylistStore.create(trimmed)
        refreshPlaylists()
        addTracksToPlaylist(trimmed, tracks: [item])
    }

    /// feat 136 合集存为歌单：合集/分 P 整条曲目一次性落成新歌单。重名
    /// 走 uniqueName 挪到 "标题 (n)"，绝不并进既有表——save-as-new 的
    /// 语义是建新表，不是往同名旧表尾部追加。空名/空曲目不动。
    @discardableResult
    func createPlaylist(named name: String, tracks: [DemoTrack]) -> Int {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !tracks.isEmpty else { return 0 }
        let unique = LocalPlaylistStore.uniqueName(for: trimmed, existing: Set(playlists.map(\.name)))
        LocalPlaylistStore.create(unique)
        refreshPlaylists()
        return addTracksToPlaylist(unique, tracks: tracks)
    }

    @discardableResult
    func saveQueueAsPlaylist(named name: String) -> Int {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !queue.isEmpty else { return 0 }
        LocalPlaylistStore.create(trimmed)
        refreshPlaylists()
        return addTracksToPlaylist(trimmed, tracks: queuePlaybackOrder.map { queue[$0] })
    }

    @discardableResult
    func addIndicesToPlaylist(_ name: String, indices: Set<Int>) -> Int {
        let tracks = queuePlaybackOrder.filter { indices.contains($0) }.map { queue[$0] }
        return addTracksToPlaylist(name, tracks: tracks)
    }

    @discardableResult
    func addTracksToPlaylist(_ name: String, tracks: [DemoTrack]) -> Int {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !tracks.isEmpty, playlists.contains(where: { $0.name == trimmed }) else { return 0 }
        rememberTracks(tracks)
        let keys = tracks.map { PlaylistTrackReference(bvid: $0.bvid, cid: $0.cid).key }
        let added = LocalPlaylistStore.append(bvids: keys, name: trimmed, identity: playlistIdentity)
        if added > 0 {
            refreshPlaylists()
            note("added \(added) to \(trimmed)")
        }
        return added
    }

    /// feat 130：详情页当前歌单的推荐 shelf 面。target 对不上名（用户已
    /// 切到别的歌单）返回空，shelf 随歌单切换自然重置。
    func suggestions(for name: String) -> [BiliRelatedRow] {
        playlistSuggestionTarget == name ? playlistSuggestions : []
    }

    /// feat 130：以歌单第一首的 bvid 拉 relatedVideos 当推荐源，经
    /// playlistSuggestionAdmissions（core 钉测的三面剔除+去重截断）进
    /// shelf。target 命中即短路——同歌单重复呈现/重入不重拉；种子为空
    /// （空歌单/行缺 bvid）静默不出面。加载中换目标的结果按 target 复核
    /// 丢弃，旧歌单的迟到推荐不串台。
    func loadPlaylistSuggestions(for name: String) async {
        guard playlistSuggestionTarget != name else { return }
        guard let seed = playlistTracks(name: name).first?.bvid, !seed.isEmpty else { return }
        playlistSuggestionTarget = name
        playlistSuggestions = []
        guard let rows = try? await BiliDirectClient.shared.relatedVideos(bvid: seed) else {
            note("playlist suggestions unavailable")
            return
        }
        guard playlistSuggestionTarget == name else { return }
        let admitted = Set(PlaybackState.playlistSuggestionAdmissions(
            bvids: rows.map(\.item.bvid),
            existing: Set(playlistTracks(name: name).map(\.bvid)),
            queued: Set(queue.map(\.bvid)),
            disliked: dislikedBvids))
        var seen: Set<String> = []
        playlistSuggestions = rows.filter { admitted.contains($0.item.bvid) && seen.insert($0.item.bvid).inserted }
    }

    /// feat 130：shelf 单行入单。走 addTracksToPlaylist 同一条入单链
    /// （rememberTracks/复合 key/镜像刷新全在其中），入成功才从 shelf
    /// 消失——失败行留在原位可重试。
    func addSuggestionToPlaylist(_ name: String, row: BiliRelatedRow) {
        let added = addTracksToPlaylist(name, tracks: [Self.searchTrack(row.item, cid: row.cid, album: "推荐")])
        if added > 0 {
            playlistSuggestions.removeAll { $0.item.bvid == row.item.bvid }
        }
    }

    /// feat 130：「全部加入」整批入单后清 shelf。复滤一遍当前歌单——
    /// 用户可能在 shelf 挂着时手动加过同一行，二次入单不该重现。
    func addAllSuggestionsToPlaylist(_ name: String) {
        let existing = Set(playlistTracks(name: name).map(\.bvid))
        let tracks = playlistSuggestions.filter { !existing.contains($0.item.bvid) }
            .map { Self.searchTrack($0.item, cid: $0.cid, album: "推荐") }
        guard !tracks.isEmpty else {
            playlistSuggestions = []
            return
        }
        addTracksToPlaylist(name, tracks: tracks)
        playlistSuggestions = []
    }

    #if DEBUG
    /// 130-playlist-suggest 的注入面：probe 先置 rows+target 再呈现详情
    /// ——loadPlaylistSuggestions 撞 target 命中即短路，取证零网络腿
    /// （漏斗本身由 core 钉测把守）。
    func harnessSetPlaylistSuggestions(_ rows: [BiliRelatedRow], for name: String) {
        playlistSuggestionTarget = name
        playlistSuggestions = rows
    }
    #endif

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
        let visible = Set(playlistKeys(name).filter { playlistMediaID($0) != nil })
        LocalPlaylistStore.reorder(name: name, visibleBvids: visible, from: offsets, to: displayedDestination,
                                   identity: playlistIdentity)
        refreshPlaylists()
    }

    @discardableResult
    func removePlaylistTracks(name: String, ids: Set<DemoTrack.MediaID>) -> Int {
        let keys = Set(playlistKeys(name).filter { key in
            playlistMediaID(key).map { ids.contains($0) } ?? false
        })
        let removed = LocalPlaylistStore.remove(bvids: keys, name: name)
        if removed > 0 { refreshPlaylists() }
        return removed
    }

    /// Playlist edit's 合并: moves every source track into the target in
    /// source order (duplicates and blanks skipped by the store) and
    /// optionally drops the source in the same store write. Returns the
    /// join count for the toast.
    @discardableResult
    func mergePlaylist(from source: String, into target: String, deleteSource: Bool) -> Int {
        let added = LocalPlaylistStore.merge(from: source, into: target, deleteSource: deleteSource, identity: playlistIdentity)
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
        let removed = LocalPlaylistStore.deduplicate(name, identity: playlistIdentity)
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

    private func insertQueueRows(_ rows: [DemoTrack], next: Bool = false, selectInserted: Bool = false) {
        guard !rows.isEmpty else { return }
        let index = next ? (PlaybackState.insertNextPosition(count: queue.count, playing: queueIndex) ?? queue.count)
                         : queue.count
        let updatedOrder = shuffledOrder.map { order in
            var shifted = order.map { $0 < index ? $0 : $0 + rows.count }
            let position = next ? (order.firstIndex(of: queueIndex).map { $0 + 1 } ?? order.count) : order.count
            shifted.insert(contentsOf: index..<(index + rows.count), at: position)
            return shifted
        }
        var updatedRows = queue
        updatedRows.insert(contentsOf: rows, at: index)
        var ids = queueRowIDs
        ids.insert(contentsOf: rows.map { _ in UUID() }, at: index)
        replaceQueue(with: updatedRows, at: selectInserted ? index : queueIndex, shuffled: updatedOrder, ids: ids)
    }

    func appendToQueue(_ rows: [DemoTrack]) async {
        guard !rows.isEmpty else { return }
        insertQueueRows(rows)
        if let toast = PlaybackState.appendedToast(count: rows.count) {
            await showAppendToast(toast)
        }
    }

    func enqueueNext(_ item: DemoTrack) {
        if let index = queue.firstIndex(where: { $0.mediaID == item.mediaID }) {
            playNext(at: index)
        } else {
            insertQueueRows([item], next: true)
        }
    }

    private func playlistKeys(_ name: String) -> [String] {
        playlists.first(where: { $0.name == name })?.bvids ?? []
    }

    private func playlistMediaID(_ key: String) -> DemoTrack.MediaID? {
        guard let reference = PlaylistTrackReference(key) else { return nil }
        if let cid = reference.cid { return DemoTrack.MediaID(bvid: reference.bvid, cid: cid) }
        return libraryTrack(bvid: reference.bvid)?.mediaID
    }

    private func playlistIdentity(_ key: String) -> String {
        guard let id = playlistMediaID(key) else { return key }
        return PlaylistTrackReference(bvid: id.bvid, cid: id.cid).key
    }

    private func playlistTrack(_ key: String) -> DemoTrack? {
        guard let id = playlistMediaID(key) else { return nil }
        if let track = libraryTrack(bvid: id.bvid, cid: id.cid) { return track }
        guard id.cid != 0 else { return nil }
        let item = BiliSearchItem(bvid: id.bvid, title: "\(id.bvid) · \(id.cid)", author: "",
                                  durationSeconds: 0, pic: nil, play: 0)
        return Self.searchTrack(item, cid: id.cid, album: "歌单")
    }

    private func playlistEntries(_ keys: [String]) -> [(key: String, track: DemoTrack)] {
        var seen = Set<DemoTrack.MediaID>()
        return keys.compactMap { key in
            guard let track = playlistTrack(key), seen.insert(track.mediaID).inserted else { return nil }
            return (key: key, track: track)
        }
    }

    func playlistTracks(name: String) -> [DemoTrack] {
        playlistEntries(playlistKeys(name)).map(\.track)
    }

    /// The playlist's plain-text export for the detail page's ShareLink:
    /// catalog rows in playlist order.
    func playlistShareText(_ name: String) -> String {
        let rows = playlistTracks(name: name).map { (title: $0.title, artist: $0.artist) }
        return PlaybackState.playlistShareText(name: name, rows: rows)
    }

    /// The album's plain-text export for the detail page's ShareLink
    /// (feat 157): the album's catalog rows in catalog order under the
    /// playlist share's layout — only the header's kind word differs.
    func albumShareText(_ name: String) -> String {
        let rows = albumIndices(name).map { (title: libraryTracks[$0].title, artist: libraryTracks[$0].artist) }
        return PlaybackState.albumShareText(name: name, rows: rows)
    }

    /// The album page's 复制链接 (feat 157): the outbound deep link
    /// straight to the pasteboard with the copy toast — the track row's
    /// 复制链接 by another door, minus the timestamp gate a track has to
    /// re-derive.
    func copyAlbumLink(_ name: String) {
        let link = AppDeepLink.album(name)
        UIPasteboard.general.string = link.absoluteString
        note("album link copied: \(link)")
        Task { await showAppendToast("链接已复制") }
    }

    /// The artist page's plain-text export (feat 158): the artist's own
    /// rows in catalog order under the playlist share's layout — the
    /// album share's sibling, only the header's kind word differs.
    func artistShareText(_ name: String) -> String {
        let rows = artistIndices(name).map { (title: libraryTracks[$0].title, artist: libraryTracks[$0].artist) }
        return PlaybackState.artistShareText(name: name, rows: rows)
    }

    /// The artist page's 复制链接 (feat 158): the outbound deep link
    /// straight to the pasteboard with the copy toast — the album
    /// copy's sibling one host over.
    func copyArtistLink(_ name: String) {
        let link = AppDeepLink.artist(name)
        UIPasteboard.general.string = link.absoluteString
        note("artist link copied: \(link)")
        Task { await showAppendToast("链接已复制") }
    }

    /// The season's plain-text export (feat 159): the season's own rows
    /// in season order under the playlist share's layout — the artist
    /// share's sibling, only the header's kind word differs.
    func seasonShareText(_ season: BiliSeason) -> String {
        let rows = season.items.map { (title: $0.title, artist: $0.author) }
        return PlaybackState.seasonShareText(name: season.title, rows: rows)
    }

    /// The season page's 复制链接 (feat 159): the outbound deep link
    /// straight to the pasteboard with the copy toast — the artist
    /// copy's sibling one host over. The anchor is one episode's bvid:
    /// any member's view response folds back to the same ugc_season.
    func copySeasonLink(_ bvid: String) {
        let link = AppDeepLink.season(bvid)
        UIPasteboard.general.string = link.absoluteString
        note("season link copied: \(link)")
        Task { await showAppendToast("链接已复制") }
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
            let rows = playlistEntries(entry.bvids).map { entry -> (title: String, artist: String, duration: Double, url: String) in
                let track = entry.track
                let url = PlaylistTrackReference(entry.key)?.exportURL(track.bilibiliURL) ?? track.bilibiliURL.absoluteString
                return (track.title, track.artist, track.duration, url)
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
    /// the picked text back into ordered playlist keys (PlaybackState.m3uTrackKeys)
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
        let wanted = PlaybackState.m3uTrackKeys(text: text)
        let matched = wanted.filter { playlistTrack($0) != nil }
        guard !matched.isEmpty else {
            note("m3u import \(name): 0 of \(wanted.count) in catalog")
            return nil
        }
        let skipped = wanted.count - matched.count
        if !playlists.contains(where: { $0.name == name }) { LocalPlaylistStore.create(name) }
        let joined = LocalPlaylistStore.append(bvids: matched, name: name, identity: playlistIdentity)
        refreshPlaylists()
        note("m3u import \(name): +\(joined) of \(matched.count), \(skipped) skipped")
        return (matched.count, skipped, joined)
    }

    /// Flatten each playlist in the group, keeping the first occurrence of each track.
    func playPlaylistGroup(_ group: String) async {
        let wanted = PlaybackState.playlistGroupBvids(
            playlists: playlists, groups: playlistGroups, group: group)
        await playTracks(playlistEntries(wanted).map(\.track))
    }

    /// The group header's 加入队列: the same flatten lines up at the
    /// queue's tail without touching playback.
    func appendPlaylistGroup(_ group: String) async {
        let wanted = PlaybackState.playlistGroupBvids(
            playlists: playlists, groups: playlistGroups, group: group)
        let rows = playlistEntries(wanted).map(\.track)
        guard !rows.isEmpty else {
            note("group \(group) empty in catalog")
            return
        }
        await appendToQueue(rows)
    }

    // MARK: 收藏夹导入 (feat 65)

    /// The import sheet's live status line ("第 2 页…"), nil when idle. The
    /// sheet reads it instead of a toast so a multi-page pull reports as it
    /// goes.
    private(set) var favImportStatus: String?

    /// The playlists page's B 站收藏夹绑定(原导入,feat 65): a shared
    /// folder link or bare fid pulls page by page, and every valid row
    /// joins the catalog and the same-name playlist. The successful pull
    /// also records the fid↔playlist binding (一一对应) so the folder
    /// syncs its newcomers through the feat 76 chain — 摘掉了导入与订阅
    /// 的两步漏斗, unbinding stays the playlist menu's 取消订阅 row.
    /// Unrecognized input and a pull that returns nothing both note and
    /// return nil (the sheet's failure line); the fetch half stops at 5
    /// pages (100 rows) so a huge folder can't run the network leg forever.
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
            favImportStatus = "绑定中 第 \(page) 页…"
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
        // 一一对应: 绑定即导入的落款 — 同名歌单从这一刻起跟收藏夹走,
        // 新增曲目由 feat 76 的同步链补齐(零新增首轮只是盖 synced 戳)。
        recordFavSubscription(fid: fid, title: title)
        note("fav import \(added) into \(title) (folder total \(total))")
        return "已绑定《\(title)》,本次新增 \(added) 首"
    }

    /// Imports tracks into the library and the chosen playlist without altering playback order.
    @discardableResult
    func applyFavImport(items: [BiliSearchItem], folderTitle: String) async -> Int {
        var resolved: [DemoTrack] = []
        var seen: Set<String> = []
        for item in items where seen.insert(item.bvid).inserted {
            if let existing = libraryTrack(bvid: item.bvid), existing.cid != 0 {
                resolved.append(existing)
            } else if let cid = await resolveCID(item, knownCID: nil), !Task.isCancelled {
                resolved.append(Self.searchTrack(item, cid: cid, album: "收藏夹"))
            }
        }
        guard !Task.isCancelled else { return 0 }
        rememberTracks(resolved)
        let bvids = resolved.map(\.bvid)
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

    /// The import sheet's automatic bind-on-import (via importBiliFavorites)
    /// and the playlist menu's 取消订阅 row both land here — the store is
    /// the only state, so the wrappers stay one line each.
    func recordFavSubscription(fid: String, title: String) {
        LocalFavSubStore.record(fid: fid, playlistName: title)
        note("fav subscribe \(fid) → \(title)")
    }

    func removeFavSubscription(fid: String) {
        LocalFavSubStore.remove(fid)
        note("fav unsubscribe \(fid)")
    }

    // MARK: 账号收藏夹 picker (feat 111)

    /// The import sheet's nested picker presentation flag — a model-side
    /// flag (not a view-local @State) so the smoke probe can present it
    /// the same way it drives every other sheet.
    var isFavPickerPresented = false

    /// The picker sheet's rendered state: idle until it opens, then one
    /// of four states. CI runs without SESSDATA, so needLogin's hint is
    /// the smoke-visible surface (zero network legs).
    enum FavFolderPickerState: Equatable {
        case idle, loading, loaded
        case needLogin // 未填 SESSDATA
        case failed // 网络/挑战/凭据过期
    }

    private(set) var favFolderPickerState: FavFolderPickerState = .idle
    private(set) var favFolders: [BiliFavFolderSummary] = []
    private var favFoldersTask: Task<Void, Never>?

    /// Loads the signed-in account's created folders for the picker.
    /// Single-flight: a pull in flight serves any reopen; the sheet
    /// re-pulls on every open so a just-refilled SESSDATA takes effect.
    func loadFavFolders() {
        guard favFoldersTask == nil else { return }
        favFolderPickerState = .loading
        favFoldersTask = Task {
            defer { favFoldersTask = nil }
            do {
                let folders = try await BiliDirectClient.shared.fetchFavFolders()
                favFolders = folders
                favFolderPickerState = .loaded
                note("fav folders \(folders.count)")
            } catch BiliDirectError.needLogin {
                favFolderPickerState = .needLogin
                note("fav folders need login")
            } catch {
                favFolderPickerState = .failed
                note("fav folders failed")
            }
        }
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
        let plan = PlaybackState.favSyncPlan(existing: existing.compactMap { PlaylistTrackReference($0)?.bvid }, fetched: items)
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
    /// `onlyFids` 限定本轮同步面(feat 182 后台腿只喂陈账 fid); nil =
    /// 全量, 前台手动腿与曲库页 appear 腿原样。过滤不掉的绑定(比如
    /// 只传了已删除的 fid)自然空跑, 与既有空收藏夹行为同形。
    func syncFavSubscriptions(onlyFids: [String]? = nil) async -> String? {
        let allBindings = LocalFavSubStore.all()
        let bindings = onlyFids.map { fids in allBindings.filter { fids.contains($0.fid) } } ?? allBindings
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
        libraryTracks.indices.filter { libraryTracks[$0].artist.localizedCaseInsensitiveCompare(name) == .orderedSame }
    }

    /// The artist page's 播放全部: the same queue takeover as a playlist.
    func playArtist(_ name: String) async {
        let indices = artistIndices(name)
        guard !indices.isEmpty else {
            note("artist \(name) empty in catalog")
            return
        }
        await playLibrary(indices: indices)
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
        guard let seedIndex = PlaybackState.artistRadioSeed(indices: indices, seed: seed), seedIndex < libraryTracks.count else {
            note("artist \(name) empty in catalog")
            return
        }
        await seedRadio(from: libraryTracks[seedIndex])
    }

    /// The playlist page's 开始电台 (YTM's playlist-detail Start radio):
    /// the playlist's catalog rows form the seed pool, one seeded die roll
    /// picks the start track — the same per-tap re-roll contract as the
    /// artist radio — then the shared takeover replaces the queue with that
    /// single track and the radio's related extension rolls on. Rows that
    /// no longer resolve in the catalog drop out of the pool.
    func playPlaylistRadio(_ tracks: [DemoTrack]) async {
        let indices = PlaybackState.playlistRadioIndices(
            tracks: tracks.map(\.bvid),
            libraryBvids: libraryTracks.map(\.bvid)
        )
        playlistRadioRolls += 1
        let seed = UInt64(bitPattern: Int64(Date().timeIntervalSince1970)) &+ UInt64(playlistRadioRolls)
        guard let seedIndex = PlaybackState.artistRadioSeed(indices: indices, seed: seed), seedIndex < libraryTracks.count else {
            note("playlist radio pool empty")
            return
        }
        await seedRadio(from: libraryTracks[seedIndex])
    }

    /// The artist page's 加入队列: the artist's own rows line up at the
    /// queue's tail without touching playback, so the current song keeps
    /// playing while the artist waits its turn. The indices snapshot into
    /// track values first — they name positions in the pre-append queue.
    func appendArtist(_ name: String) async {
        let rows = artistIndices(name).map { libraryTracks[$0] }
        guard !rows.isEmpty else {
            note("artist \(name) empty in catalog")
            return
        }
        await appendToQueue(rows)
    }

    /// The album page's rows: catalog indices whose album matches the
    /// name case-insensitively, in catalog order.
    func albumIndices(_ name: String) -> [Int] {
        libraryTracks.indices.filter { libraryTracks[$0].album.localizedCaseInsensitiveCompare(name) == .orderedSame }
    }

    /// The album page's 播放全部: the same queue takeover as a playlist.
    func playAlbum(_ name: String) async {
        let indices = albumIndices(name)
        guard !indices.isEmpty else {
            note("album \(name) empty in catalog")
            return
        }
        await playLibrary(indices: indices)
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
        let rows = albumIndices(name).map { libraryTracks[$0] }
        guard !rows.isEmpty else {
            note("album \(name) empty in catalog")
            return
        }
        await appendToQueue(rows)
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
                seek(to: Double(seekSeconds))
            }
            return
        }
        await playSearchResult(
            BiliSearchItem(
                bvid: bvid,
                title: title.isEmpty ? bvid : title,
                author: "",
                durationSeconds: 0,
                pic: nil,
                play: 0
            ),
            album: "Spotlight",
            startAt: seekSeconds.map(Double.init)
        )
    }

    /// feat 119 曲库全库索引: builds the whole-library snapshot and hands
    /// it to the indexer — the persisted library as tracks, every playlist
    /// row with its count, the liked list when non-empty, and the same
    /// album/artist aggregates the browse tabs show. The core cap keeps a
    /// flood from stalling the index write.
    func refreshSpotlightCatalog() {
        let tracks = libraryTracks
        let snapshot = SpotlightCatalog.Snapshot(
            tracks: tracks,
            playlists: playlists.map { ($0.name, $0.bvids.count) },
            likedCount: likedBvids.count,
            albums: PlaybackState.albumGroups(albums: tracks.map(\.album)).map(\.name),
            artists: PlaybackState.artistGroups(artists: tracks.map(\.artist)).map(\.name)
        )
        SpotlightIndexer.indexCatalog(SpotlightCatalog.entries(snapshot))
    }

    /// feat 119 曲库全库索引的续播路由: a system-search hit routes by the
    /// kind prefix (SpotlightRoute) — plain bvids keep feat 94's
    /// continuation semantics, while playlist/album/artist rows land on
    /// the same detail pages the library rows open. Unknown prefixes
    /// reject silently: Spotlight is an affordance, not a surface.
    func acceptSpotlightIdentifier(_ identifier: String, fallbackTitle: String) async {
        guard let target = SpotlightRoute.route(identifier) else { return }
        switch target {
        case let .track(bvid):
            await acceptSpotlight(bvid: bvid, title: fallbackTitle)
        case let .playlist(name):
            presentedSheet = .playlist(name)
        case let .album(name):
            presentedSheet = .album(name)
        case let .artist(name):
            presentedSheet = .artist(name)
        }
    }

    /// 快捷指令的消费端：桥里的查询词先折成 core 路由（feat 113 的
    /// 前缀协议：playlist:/source:），普通词再按队内标题命中直跳
    /// （Spotlight 续播同一入口），未命中拉搜索第一行直接开播。消费即
    /// 清，App 重启也不会重放同一个查询。
    func consumeShortcutQuery() async {
        guard let query = UserDefaults.standard.string(forKey: "shortcutPendingQuery"), !query.isEmpty else { return }
        UserDefaults.standard.removeObject(forKey: "shortcutPendingQuery")
        note("shortcut query: \(query)")
        switch ShortcutRoute.route(query) {
        case .plain(let text):
            if let index = queue.firstIndex(where: { $0.title.localizedCaseInsensitiveContains(text) }) {
                await play(at: index)
                return
            }
            let rows = (try? await BiliDirectClient.shared.search(keyword: text)) ?? []
            guard let row = rows.first else {
                note("shortcut search empty: \(text)")
                return
            }
            await playSearchResult(row, album: "快捷指令")
        case .playlist(let name):
            await playShortcutPlaylist(name)
        case .source(let source):
            await playShortcutSource(source)
        case .unknownSource(let raw):
            note("shortcut source unknown: \(raw)")
        }
    }

    /// 歌单路由的执行端：名不在存储里（被删/旧桥残留）note 降级，不
    /// 起播也不脑补空队列。feat 153 的 Speed dial 瓦片也走这一入口——
    /// UI 侧（HomeFeedView）与快捷指令同源，不另起派生队列。
    func playShortcutPlaylist(_ name: String) async {
        guard LocalPlaylistStore.playlists().contains(where: { $0.name == name }) else {
            note("shortcut playlist missing: \(name)")
            return
        }
        await playTracks(playlistTracks(name: name))
        note("shortcut playlist started: \(name)")
    }

    /// 固定源路由的执行端：每源走它自己的既有入口（同 UI 按钮调用，
    /// 不另起派生队列）。
    private func playShortcutSource(_ source: ShortcutSource) async {
        switch source {
        case .supermix:
            await playSupermix()
        case .liked:
            await playLikedSongs()
        case .libraryShuffle:
            await playLibraryShuffled(indices: Array(libraryTracks.indices))
        }
    }

    func appendSearchResult(_ item: BiliSearchItem, knownCID: UInt64? = nil, album: String = "搜索", page: Int? = nil) async {
        guard searchResultIndex(item, cid: knownCID) == nil else {
            note("already queued \(item.bvid)")
            return
        }
        // 合集行的 cid 由 ugc_season 现成给出，直通跳过 pagelist；
        // 搜索行仍要现解。
        guard let cid = await resolveCID(item, knownCID: knownCID), !Task.isCancelled else {
            note("no cid for \(item.bvid)")
            return
        }
        guard searchResultIndex(item, cid: cid) == nil else { return }
        let target = searchTrack(item, cid: cid, album: album, page: page)
        if !isIncognitoOn { rememberTracks([target]) }
        await appendToQueue([target])
    }

    /// The catalog rows' 下一首播放 (YTM's Play next from a result row): a
    /// hit already in the queue jumps to directly after the playing row
    /// (the same Up Next move the queue menu uses), an unqueued one
    /// resolves its missing cid then slots in without disturbing playback.
    /// An empty queue falls back to the plain append — there is no "next"
    /// to speak of yet.
    func playSearchResultNext(_ item: BiliSearchItem, knownCID: UInt64? = nil, album: String = "搜索") async {
        let existing = searchResultIndex(item, cid: knownCID)
        let title: String
        if let existing {
            guard existing != queueIndex else { return }
            title = queue[existing].title
            playNext(at: existing)
        } else {
            guard let cid = await resolveCID(item, knownCID: knownCID), !Task.isCancelled else {
                note("no cid for \(item.bvid)")
                return
            }
            if let resolved = searchResultIndex(item, cid: cid) {
                guard resolved != queueIndex else { return }
                title = queue[resolved].title
                playNext(at: resolved)
            } else {
                let track = Self.searchTrack(item, cid: cid, album: album)
                if !isIncognitoOn { rememberTracks([track]) }
                if queue.isEmpty {
                    await appendToQueue([track])
                    return
                }
                title = track.title
                insertQueueRows([track], next: true)
            }
        }
        await showAppendToast(PlaybackState.nextUpToast(title: title))
    }

    /// The search page's row tap (YouTube Music plays on row tap; the +
    /// only queues): resolve the missing cid, reuse the queue entry when
    /// the hit is already there, then start playback through the same
    /// play(at:) path a queue row tap uses.
    func playSearchResult(_ item: BiliSearchItem, knownCID: UInt64? = nil, album: String = "搜索", startAt: Double? = nil) async {
        let request = UUID()
        playbackLookup = request
        defer { if playbackLookup == request { playbackLookup = nil } }
        if let existing = searchResultIndex(item, cid: knownCID) {
            await play(at: existing, startAt: startAt)
            return
        }
        let cid = await resolveCID(item, knownCID: knownCID)
        guard !Task.isCancelled, playbackLookup == request else { return }
        guard let cid else {
            note("no cid for \(item.bvid)")
            await showAppendToast("无法加载这首歌")
            return
        }
        if let existing = searchResultIndex(item, cid: cid) {
            await play(at: existing, startAt: startAt)
        } else {
            insertQueueRows([Self.searchTrack(item, cid: cid, album: album)], selectInserted: true)
            await play(at: queue.count - 1, startAt: startAt)
        }
    }

    private func resolveCID(_ item: BiliSearchItem, knownCID: UInt64?) async -> UInt64? {
        if let knownCID, knownCID != 0 { return knownCID }
        if let cached = libraryTrack(bvid: item.bvid), cached.cid != 0 { return cached.cid }
        guard let cid = try? await BiliDirectClient.shared.firstCID(bvid: item.bvid), cid != 0 else { return nil }
        return cid
    }

    private func searchResultIndex(_ item: BiliSearchItem, cid: UInt64?) -> Int? {
        queue.firstIndex { $0.bvid == item.bvid && $0.cid != 0 && (cid == nil || cid == 0 || $0.cid == cid) }
    }

    /// The track shape shared by both search-page actions (row tap plays,
    /// plus-button queues). Search hits come from bilibili, not the
    /// classified catalog — no badge until a real one exists.
    static func searchTrack(_ item: BiliSearchItem, cid: UInt64, album: String = "搜索") -> DemoTrack {
        let sample = DemoTrack.bilibiliSample
        return DemoTrack(
            title: item.title,
            artist: item.author,
            album: album,
            artworkURL: item.pic ?? sample.artworkURL,
            lyrics: [],
            bilibiliURL: TrackLink.url(for: item.bvid),
            bvid: item.bvid,
            cid: cid,
            duration: Double(item.durationSeconds),
            version: "",
            lyricsTranslation: []
        )
    }

    func searchTrack(_ item: BiliSearchItem, cid: UInt64, album: String, page: Int?) -> DemoTrack {
        var track = libraryTrack(bvid: item.bvid, cid: cid) ?? Self.searchTrack(item, cid: cid, album: album)
        if let page, page > 0 { track.bilibiliURL = TrackLink.url(for: item.bvid, page: page) }
        return track
    }

    /// The result rows' 开始电台 (YTM's Start radio from the row menu): the
    /// tapped track takes the queue over — the old radio context ends with
    /// the old queue — and its related songs line up behind it, with the
    /// radio toggle turned on so later advances keep extending. An
    /// unqueued hit resolves its missing cid through the same lane the
    /// other row actions use.
    func startSearchResultRadio(_ item: BiliSearchItem, knownCID: UInt64? = nil, album: String = "电台") async {
        if let existing = searchResultIndex(item, cid: knownCID) {
            await seedRadio(from: queue[existing])
            return
        }
        let request = UUID()
        playbackLookup = request
        defer { if playbackLookup == request { playbackLookup = nil } }
        let cid = await resolveCID(item, knownCID: knownCID)
        guard !Task.isCancelled, playbackLookup == request, let cid else { return }
        await seedRadio(from: Self.searchTrack(item, cid: cid, album: album))
    }

    /// The shared radio takeover: one track becomes the whole queue — the
    /// old radio context ends with the old queue — and its related songs
    /// line up behind it. Both the result-row menus (search hit) and the
    /// queue's track menu (queued track, cid already in hand) land here.
    /// Turning the toggle on seeds the tail itself; already-on radio
    /// still extends for this new seed.
    func seedRadio(from seed: DemoTrack) async {
        radioBvids.removeAll()
        replaceQueue(with: [seed], at: 0)
        let revision = queueRevision
        await play(at: 0)
        guard !Task.isCancelled, queueRevision == revision, track.mediaID == seed.mediaID else { return }
        if !isRadioOn {
            setRadio(on: true)
        } else {
            await extendQueueWithRadio()
        }
        note("radio started from \(seed.bvid)")
    }

    /// The player menu's 开始电台 (YTM's Start radio in the overflow menu):
    /// the now-playing track becomes the whole queue — playback keeps its
    /// position, no remount, unlike the row menus' takeover which restarts
    /// the seed — and the radio toggle seeds the related tail, reusing
    /// seedRadio's fold + toggle minus the play() leg.
    func startPlayerRadio() async {
        guard queue.indices.contains(queueIndex) else { return }
        let seed = track
        replaceQueue(with: [seed], at: 0)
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
            albums: artistIndices(artist).map { libraryTracks[$0].album },
            excluding: name
        )
    }

    /// The artist/album pages' hero line (YTM's aggregate runtime): the
    /// group's own "N 首 · X 分钟" spelled by queueSummary, which those
    /// pages share with the queue title.
    func runtimeSummary(_ indices: [Int]) -> String {
        PlaybackState.queueSummary(
            count: indices.count,
            totalSeconds: indices.reduce(0) { $0 + libraryTracks[$1].duration }
        )
    }

    /// 每日混合's candidates: the pure mix over this queue from local
    /// signals, seeded by the calendar day so the order shifts daily.
    /// 换一批 (YTM's Daily Mix refresh): each tap advances the seed the mix
    /// rotates by, so the same scored candidates come back in a fresh order.
    var mixReshuffles = 0

    var dailyMixBvids: [String] {
        PlaybackState.dailyMix(
            counts: playCounts, liked: likedBvids, disliked: dislikedBvids, recent: recentBvids,
            catalogBvids: libraryTracks.map(\.bvid),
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
        let indices = libraryIndices(for: dailyMixBvids)
        guard !indices.isEmpty else {
            note("no mix yet — play or like something first")
            return
        }
        await playLibrary(indices: indices)
    }

    /// 超级混音's roll counter: every tap advances the seed, so the next
    /// observation is a fresh order — YTM's Supermix re-rolls per start,
    /// unlike the daily mix's once-per-day rotation.
    var supermixRolls = 0

    /// 77's artist-radio roll counter: same per-tap re-roll contract as
    /// supermixRolls, so two 开始电台 taps inside the same epoch second
    /// still seed different start tracks.
    var artistRadioRolls = 0

    /// 102's playlist-radio roll counter: same per-tap re-roll contract as
    /// artistRadioRolls, so two 开始电台 taps inside the same epoch second
    /// still seed different start tracks.
    var playlistRadioRolls = 0

    /// 超级混音's pool: the dice roll over liked + counted + recent + the
    /// radio's related material. The seed folds the roll counter into the
    /// epoch second so consecutive taps within the same second still land
    /// different orders.
    var supermixBvids: [String] {
        PlaybackState.supermix(
            counts: playCounts, liked: likedBvids, disliked: dislikedBvids, recent: recentBvids,
            related: Array(radioBvids), catalogBvids: libraryTracks.map(\.bvid),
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
        let indices = libraryIndices(for: supermixBvids)
        guard !indices.isEmpty else {
            note("no supermix yet — like, play or run the radio first")
            return
        }
        await playLibrary(indices: indices)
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
        await playLibrary(indices: order)
        note("library shuffled q=\(queue.count) roll=\(libraryShuffleRolls)")
    }

    /// 148 精选电台's roll counter: same per-tap re-roll contract as the
    /// supermix / artist / playlist radio families, so two taps inside the
    /// same epoch second still land different orders.
    var curatedStationRolls = 0

    /// 148 精选电台's play action: pool by the station's rule, then the
    /// same queue takeover as the other radios. An empty pool (e.g. no
    /// five-minute rows yet) is a no-op note, not a silent restart.
    func playCuratedStation(_ station: PlaybackState.CuratedStation) async {
        curatedStationRolls += 1
        let indices = PlaybackState.curatedStationPool(
            station: station,
            bvids: libraryTracks.map(\.bvid),
            durations: libraryTracks.map(\.duration),
            counts: playCounts,
            seed: UInt64(bitPattern: Int64(Date().timeIntervalSince1970)) &+ UInt64(curatedStationRolls),
            limit: 30
        )
        guard !indices.isEmpty else {
            note("\(station.title) pool empty")
            return
        }
        await playLibrary(indices: indices)
        note("\(station.title) started q=\(queue.count) roll=\(curatedStationRolls)")
    }

    /// 热门 50's rows: the pure chart over this queue's play counts.
    var hotChartBvids: [String] {
        PlaybackState.hotChart(counts: playCounts, catalogBvids: libraryTracks.map(\.bvid), limit: 50)
    }

    /// 热门 50's play action: the same queue takeover as the daily mix —
    /// the chart becomes Up Next in ranked order.
    func playHotChart() async {
        let indices = libraryIndices(for: hotChartBvids)
        guard !indices.isEmpty else {
            note("chart is empty — play something first")
            return
        }
        await playLibrary(indices: indices)
    }

    /// Mirrors LocalPlayHistory so the queue sheet observes changes; the
    /// store stays the source of truth across launches. The inline default
    /// keeps init's early self-calls legal before the load line.
    private(set) var recentBvids: [String] = []

    // MARK: Catalog refresh (Up Next pull to refresh)

    private func setLibrary(_ rows: [DemoTrack], persist: Bool = true) {
        libraryTracks = rows
        libraryOffsets = Dictionary(rows.enumerated().map { ($0.element.mediaID, $0.offset) },
                                    uniquingKeysWith: { first, _ in first })
        libraryFirstIndex = Dictionary(rows.enumerated().map { ($0.element.bvid, $0.offset) },
                                       uniquingKeysWith: { first, _ in first })
        if persist, libraryBeforeFixture == nil { LocalLibraryStore.save(rows) }
    }

    /// feat 150: re-join persisted imports to the library. Runs once at
    /// init after the restore; rememberTracks skips rows LocalLibraryStore
    /// already brought back, so this only re-injects when the library was
    /// rebuilt without the local rows.
    func injectLocalImports() {
        let rows = LocalImportStore.rows().map(LocalImportPlan.track(from:))
        guard !rows.isEmpty else { return }
        rememberTracks(rows)
    }

    /// feat 150: the import funnel. Copies picked audio files into
    /// Documents/LocalImports, updates the persisted ledger, and joins
    /// the rows to the library. The fileImporter handler and the smoke
    /// probe both land here (the system picker cannot be driven in CI;
    /// the model funnel is the view evidence, same contract as
    /// importM3U). A re-import of the same file name overwrites the copy
    /// and its ledger row; the library row survives untouched because
    /// rememberTracks skips an existing mediaID.
    @discardableResult
    func importFiles(at urls: [URL]) -> [LocalImportTrack] {
        guard !urls.isEmpty else { return [] }
        var ledger = LocalImportStore.rows()
        var imported: [LocalImportTrack] = []
        var failedFiles = 0
        for url in urls {
            let fileName = url.lastPathComponent
            let destination = LocalImportStore.importDirectory().appendingPathComponent(fileName)
            try? FileManager.default.removeItem(at: destination)
            do {
                try FileManager.default.copyItem(at: url, to: destination)
            } catch {
                note("导入失败: \(fileName)")
                failedFiles += 1
                continue
            }
            let parsed = LocalImportPlan.parseFileName(fileName)
            let bvid = LocalImportStore.syntheticBvid(for: fileName)
            let row = LocalImportTrack(
                bvid: bvid,
                title: parsed.title,
                artist: parsed.artist,
                duration: Self.audioDuration(of: destination),
                fileName: fileName,
                addedAt: Date()
            )
            if let index = ledger.firstIndex(where: { $0.bvid == bvid }) {
                ledger[index] = row
            } else {
                ledger.append(row)
            }
            imported.append(row)
        }
        guard !imported.isEmpty else {
            // feat 162 片4: 全部导入失败也要 UI 回执，不能只有 stdout。
            if failedFiles > 0 {
                note("导入失败 \(failedFiles) 个文件")
                Task { await showAppendToast("导入失败，请检查文件后重试") }
            }
            return []
        }
        LocalImportStore.save(ledger)
        rememberTracks(imported.map(LocalImportPlan.track(from:)))
        note("已导入 \(imported.count) 首本地音乐")
        if failedFiles > 0 {
            Task { await showAppendToast("已导入 \(imported.count) 首，\(failedFiles) 个文件失败") }
        } else {
            Task { await showAppendToast("已导入 \(imported.count) 首本地音乐") }
        }
        return imported
    }

    /// Reads the track length straight from the copied file; a file the
    /// audio stack cannot open imports at duration 0 instead of failing.
    private static func audioDuration(of url: URL) -> Double {
        let seconds = CMTimeGetSeconds(AVURLAsset(url: url).duration)
        return seconds.isFinite && seconds > 0 ? seconds : 0
    }

    private func rememberTracks(_ rows: [DemoTrack]) {
        var tracks = libraryTracks
        var changed = false
        for item in rows {
            if let index = libraryOffsets[item.mediaID] {
                if tracks[index].bilibiliURL != item.bilibiliURL, TrackLink.page(in: item.bilibiliURL) != nil {
                    tracks[index].bilibiliURL = item.bilibiliURL
                    changed = true
                }
                continue
            }
            let index = tracks.count
            libraryOffsets[item.mediaID] = index
            if libraryFirstIndex[item.bvid] == nil { libraryFirstIndex[item.bvid] = index }
            tracks.append(item)
            changed = true
        }
        guard changed else { return }
        libraryTracks = tracks
        if libraryBeforeFixture == nil { LocalLibraryStore.save(tracks) }
    }

    func libraryIndex(bvid: String) -> Int? { libraryFirstIndex[bvid] }

    func libraryTrack(bvid: String, cid: UInt64? = nil) -> DemoTrack? {
        let tracks = libraryTracks
        if let cid {
            return libraryOffsets[DemoTrack.MediaID(bvid: bvid, cid: cid)].map { tracks[$0] }
        }
        return libraryIndex(bvid: bvid).map { tracks[$0] }
    }

    func libraryIndices(for bvids: [String]) -> [Int] {
        var seen: Set<String> = []
        return bvids.compactMap { bvid in
            guard seen.insert(bvid).inserted else { return nil }
            return libraryIndex(bvid: bvid)
        }
    }

    /// YouTube Music's "Play next" from the Up Next context menu: moves the
    /// chosen row to directly after the playing row without disturbing
    /// playback.
    func playNext(at index: Int) {
        let order = queuePlaybackOrder
        guard let current = order.firstIndex(of: queueIndex), let target = order.firstIndex(of: index),
              let positions = PlaybackState.playedNext(count: order.count, playing: current, target: target) else {
            return
        }
        let title = queue[index].title
        applyQueueOrder(positions.map { order[$0] })
        note("play next: \(title)")
    }

    func removeQueue(at index: Int) {
        guard queue.indices.contains(index), index != queueIndex,
              let survivors = PlaybackState.removed(count: queue.count, playing: queueIndex, target: index) else { return }
        trimQueue(keeping: survivors, message: PlaybackState.removalToast(title: queue[index].title), undoable: true)
    }

    func removeLibraryTracksFromQueue(_ tracks: [DemoTrack]) {
        let ids = Set(tracks.map(\.mediaID))
        let matches = queue.indices.filter { ids.contains(queue[$0].mediaID) }
        removeQueueIndices(indices: Set(matches))
    }

    func removeQueueIndices(indices: Set<Int>) {
        let removable = indices.intersection(queue.indices).subtracting([queueIndex])
        guard let survivors = PlaybackState.queueRemovalPlan(
            total: queue.count, playing: queueIndex, removing: removable) else {
            note("在播行不可移出")
            return
        }
        trimQueue(keeping: survivors, message: PlaybackState.batchRemovalToast(count: removable.count))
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
            keys: queue.map(\.mediaID), current: queueIndex)
        guard !plan.isEmpty else {
            note("队列没有重复曲目")
            return nil
        }
        let message = PlaybackState.deduplicationToast(count: plan.count)
        trimQueue(keeping: queue.indices.filter { !plan.contains($0) }, message: message)
        return message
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
        downloadTracks(plan.map { queue[$0] })
    }

    func downloadTracks(_ rows: [DemoTrack]) {
        guard !rows.isEmpty else { return }
        Task { [weak self] in
            var finished = 0
            for row in rows {
                guard let self else { return }
                if await self.downloadAudio(for: row) { finished += 1 }
            }
            await self?.showAppendToast("已下载 \(finished)/\(rows.count) 首")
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

    /// feat 168 发送者屏蔽: flips one sender in the persisted set and
    /// mirrors it — the overlay's next sample and the panel's next render
    /// both obey, same contract as the keyword add/remove above.
    @discardableResult
    func toggleDanmakuSenderBlock(_ sender: String) -> Bool {
        let blocked = LocalDanmakuBlockedSenderStore.toggle(sender)
        danmakuBlockedSenders = LocalDanmakuBlockedSenderStore.blockedSenders()
        note("danmaku sender block \(blocked) \(sender)")
        return blocked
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

    /// feat 180 锁屏歌词开关: the drawer's chip writes through here so
    /// probes and UI share one path; the `lockScreenLyricsOn` didSet owns
    /// persistence and the note, exactly like the other settings flags.
    func setLockScreenLyrics(_ value: Bool) {
        guard value != lockScreenLyricsOn else { return }
        lockScreenLyricsOn = value
    }

    /// feat 182: 抽屉开关的唯一写路径(同 setLockScreenLyrics 形状,
    /// 持久化+note 走属性 didSet)。
    func setFavSyncAuto(_ value: Bool) {
        guard value != favSyncAutoOn else { return }
        favSyncAutoOn = value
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

    /// feat 107 弹幕高能条: the player page's strip toggle writes through
    /// here — the same setter a harness probe drives — so the flag lands
    /// in UserDefaults and the strip re-derives on the next render.
    func setDanmakuHeatOn(_ on: Bool) {
        guard on != danmakuHeatOn else { return }
        danmakuHeatOn = on
        UserDefaults.standard.set(on, forKey: "danmaku_heat")
        note("danmaku heat \(on ? "开" : "关")")
    }

    /// feat 169 弹幕列表合并相同内容: the list panel's collapse toggle,
    /// the same setter a harness probe drives — the flag lands in
    /// UserDefaults and the list re-derives on the next render.
    func setDanmakuListMerge(_ on: Bool) {
        guard on != danmakuListMerge else { return }
        danmakuListMerge = on
        UserDefaults.standard.set(on, forKey: "danmaku_list_merge")
        note("danmaku list merge \(on ? "开" : "关")")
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

    struct QueueUndo {
        let token: UUID
        let message: String
        fileprivate let rows: [DemoTrack]
        fileprivate let ids: [UUID]
        fileprivate let index: Int
        fileprivate let shuffledOrder: [Int]?
        fileprivate let selection: UUID
    }

    private var queueUndoSnapshot: QueueUndo?

    var queueUndoOffer: QueueUndo? {
        guard let undo = queueUndoSnapshot, undo.selection == trackSelection else { return nil }
        return undo
    }

    private func trimQueue(keeping indices: [Int], message: String, undoable: Bool = false) {
        guard indices.contains(queueIndex), indices.count < queue.count else { return }
        let snapshot = undoable ? QueueUndo(token: UUID(), message: message, rows: queue, ids: queueRowIDs, index: queueIndex,
                                            shuffledOrder: shuffledOrder, selection: trackSelection) : nil
        keepQueueRows(indices)
        queueUndoSnapshot = snapshot
        note(message)
    }

    @discardableResult
    func clearQueue() -> String? {
        guard let keep = PlaybackState.clearedSurvivors(count: queue.count, playing: queueIndex),
              keep.count < queue.count else { return nil }
        let message = PlaybackState.clearQueueToast(removed: queue.count - keep.count)
        trimQueue(keeping: keep, message: message, undoable: true)
        return message
    }

    @discardableResult
    func undoQueueChange() -> Bool {
        guard let undo = queueUndoOffer else { return false }
        replaceQueue(with: undo.rows, at: undo.index, shuffled: undo.shuffledOrder, ids: undo.ids)
        note("queue change undone")
        return true
    }

    func dismissQueueUndo(token: UUID) {
        if queueUndoSnapshot?.token == token { queueUndoSnapshot = nil }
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
    /// feat 179 Bilibili-fav echo: bvids this app has pushed into the B站
    /// default favorites folder; the star chip's lit state renders from
    /// this mirror (no read-back endpoint exists, so it can't track the
    /// folder itself — LocalBiliFavStore stays the source of truth).
    private(set) var bilibiliFavBvids: Set<String> = []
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
    /// feat 168 弹幕发送者屏蔽: mirrors LocalDanmakuBlockedSenderStore so
    /// SwiftUI observes the toggle — the overlay and the list panel both
    /// read this snapshot, exactly like the keyword mirror above.
    private(set) var danmakuBlockedSenders: Set<String> = []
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
    /// feat 107 弹幕高能条: the player page's density strip toggle,
    /// persisted like the danmaku knobs. Defaults on — the strip only
    /// renders when the archive is non-empty, so the flag costs nothing on
    /// tracks without danmaku.
    private(set) var danmakuHeatOn = (UserDefaults.standard.object(forKey: "danmaku_heat") as? Bool) ?? true
    /// feat 169 弹幕列表合并相同内容: the list panel's duplicate-collapse
    /// toggle, persisted like the danmaku knobs. Defaults off — the list
    /// opens showing every comment, so the flag costs nothing until the
    /// drawer opts into merging.
    private(set) var danmakuListMerge = (UserDefaults.standard.object(forKey: "danmaku_list_merge") as? Bool) ?? false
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
    var isLiked: Bool { likedBvids.contains(track.bvid) }

    func toggleLike() {
        let liked = LocalLikeStore.toggle(track.bvid, title: track.title)
        // Liking clears the thumbs-down, but only when one is actually
        // there — the old flip call planted a dislike on fresh tracks.
        if liked, LocalDislikeStore.clearing(track.bvid) {
            dislikedBvids = LocalDislikeStore.disliked()
        }
        likedBvids = LocalLikeStore.liked()
        note("like \(liked ? "on" : "off")")
        pushVideoLike(bvid: track.bvid, liked: liked)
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
        // Same guarded clear as the playing-row toggle: a like must never
        // plant a thumbs-down on an undisliked row.
        if liked, LocalDislikeStore.clearing(bvid) {
            dislikedBvids = LocalDislikeStore.disliked()
        }
        likedBvids = LocalLikeStore.liked()
        note("like \(liked ? "on" : "off")")
        pushVideoLike(bvid: bvid, liked: liked)
        if liked { kickPrecache() }
        syncFeedbackActive()
    }

    /// 喜欢歌曲↔B站点赞接线：本地翻转落定后把同语义顺带推给 B 站
    /// （like=1 点亮 / like=2 取消）。单向不回拉——B 站拒单（风控/未登录/
    /// 挑战）不回退本地状态，本地喜欢是 app 自己的域。autoSmoke/autoTest
    /// 豁免：探针里这颗按钮会变真账号写操作（feat 170 教训）。72 的批量
    /// 收藏故意不推——一次几十发请求是风控单，批量留在本地域。
    private func pushVideoLike(bvid: String, liked: Bool) {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-autoSmoke") || arguments.contains("-autoTest") { return }
        #endif
        Task {
            let outcome = (try? await BiliDirectClient.shared.likeVideo(bvid: bvid, like: liked)) ?? .rejected
            note("bilibili like \(outcome)")
        }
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
            // feat 162 片4: 空计划(全部已藏)也回执——多选收藏按下零
            // 反馈比重复收藏更迷惑。
            note("所选曲目已在收藏中")
            Task { await showAppendToast("所选曲目已在收藏中") }
            return
        }
        for bvid in plan {
            LocalLikeStore.toggle(bvid, title: queue.first { $0.bvid == bvid }?.title)
        }
        likedBvids = LocalLikeStore.liked()
        let likeToast = PlaybackState.batchLikeToast(count: plan.count)
        note(likeToast)
        Task { await showAppendToast(likeToast) }
        kickPrecache()
        syncFeedbackActive()
    }

    /// feat 178 收进 B 站收藏夹：x/v3/fav/resource/deal add=1 把这首歌
    /// 写进 B 站账号的默认收藏夹。ok 落地后进本地回显镜像（feat 179），
    /// star chip 的亮态从镜像渲染——与 likedBvids 同构的"写即镜像"。
    /// 拒单不回退不插镜像（pushVideoLike 单向同哲学）。autoSmoke/
    /// autoTest 豁免同点赞：探针里这颗按钮会变真账号写操作（feat 170）。
    func favToBilibili(bvid: String) {
        pushVideoFav(bvid: bvid, add: true)
    }

    /// star chip 亮态 (feat 179)：只反映本 app 亲手收进的那批 bvid，
    /// B 站收藏夹本身没有读回端点可拉（has/fav 404 实证）。
    var isFavToBilibili: Bool { bilibiliFavBvids.contains(track.bvid) }

    /// 收藏写操作的 fire-and-forget 腿。outcome 进 note 链之外还有
    /// 人话 toast 回执——按下 star 零反馈比重复收藏更迷惑（feat 162
    /// 空计划回执同一教训）；toast 是结果面，但 ok 分支同时写镜像让
    /// 亮态面跟上（toast 与镜像不冲突：前者给反馈后者给状态）。
    /// 三 case 全列不加 default：新 outcome 落地时编译器逼着补。
    private func pushVideoFav(bvid: String, add: Bool) {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-autoSmoke") || arguments.contains("-autoTest") { return }
        #endif
        Task {
            let outcome = (try? await BiliDirectClient.shared.favVideo(bvid: bvid, add: add)) ?? .rejected
            note("bilibili fav \(outcome)")
            let toast: String
            switch outcome {
            case .ok:
                toast = "已收进 B 站收藏夹"
                LocalBiliFavStore.insert(bvid)
                bilibiliFavBvids = LocalBiliFavStore.favoured()
            case .notLoggedIn: toast = "未登录 B 站，无法收藏"
            case .rejected: toast = "B 站收藏被拒（风控或网络）"
            }
            await showAppendToast(toast)
        }
    }

    /// feat 179 harness 种子：免挂流窗里预置收藏镜像（探针里的按钮会
    /// 变真账号写操作，种子必须绕开网络腿）。
    func harnessSeedBiliFav(bvids: [String]) {
        var entries = LocalBiliFavStore.favoured()
        for bvid in bvids { entries = LocalBiliFavStore.inserting(bvid, into: entries) }
        LocalBiliFavStore.save(entries)
        bilibiliFavBvids = entries
        print("HARNESS bili fav seeded: \(entries.count)"); fflush(stdout)
    }

    /// feat 179 harness 清空：跨 launch 残留防御（smoke 种子铁律）。
    func harnessClearBiliFav() {
        LocalBiliFavStore.clearAll()
        bilibiliFavBvids = []
        print("HARNESS bili fav cleared"); fflush(stdout)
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
                let rowID = currentQueueRowID
                note("dislike on for current track")
                Task {
                    guard currentQueueRowID == rowID, dislikedBvids.contains(bvid) else { return }
                    if canSkipForward {
                        await skipForward()
                    } else {
                        remotePause()
                    }
                }
            } else {
                note("disliked a row")
            }
        } else {
            note("dislike off")
        }
    }

    func seekToLyric(seconds: Double) {
        seek(to: seconds + playbackState.lyricOffset)
    }

    private func recordAudiblePlay() {
        guard isPlaying, activePlayer.currentItem != nil else { return }
        if consecutiveResolveFailures != 0 { consecutiveResolveFailures = 0 }
        guard countedSelection != trackSelection else { return }
        countedSelection = trackSelection
        guard !isIncognitoOn else {
            note("play-count skipped (incognito) \(track.bvid)")
            return
        }
        let bvid = track.bvid
        playCounts[bvid] = LocalPlayCounter.increment(bvid: bvid)
        LocalPlayHistory.record(bvid: bvid, title: track.title, pic: track.artworkURL.absoluteString)
        recentBvids = LocalPlayHistory.recentBvids()
        schedulePlayCountSync()
    }

    @ObservationIgnored private var delayedPlayCountSync: Task<Void, Never>?
    @ObservationIgnored private var playCountUpload: Task<Bool, Never>?
    @ObservationIgnored private var uploadedPlayCounts: [String: Int] = [:]
    @ObservationIgnored private var playCountToken: String?

    func schedulePlayCountSync() {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-autoSmoke") || arguments.contains("-autoTest") { return }
        #endif
        guard CloudBackupKey.isDevicePlaySyncEnabled, CloudBackupKey.token() != nil,
              delayedPlayCountSync == nil else { return }
        delayedPlayCountSync = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard let self else { return }
            let succeeded = await self.syncDevicePlayCounts()
            self.delayedPlayCountSync = nil
            if succeeded, !self.unsyncedPlayCounts.isEmpty {
                self.schedulePlayCountSync()
            }
        }
    }

    @discardableResult
    func syncDevicePlayCounts() async -> Bool {
        guard CloudBackupKey.isDevicePlaySyncEnabled, let token = CloudBackupKey.token() else { return false }
        if let upload = playCountUpload { return await upload.value }
        if playCountToken != token {
            playCountToken = token
            uploadedPlayCounts = [:]
        }
        let upload = Task { await uploadPlayCounts(token: token) }
        playCountUpload = upload
        let succeeded = await upload.value
        playCountUpload = nil
        return succeeded
    }

    /// Pull leg of the play-count loop: fold the worker's cross-device
    /// max-merged aggregate into the local tally so a reinstall or a second
    /// device inherits counts the UI can see. Pulled values are marked as
    /// already uploaded so the next push does not re-send them; the merge
    /// only ever raises entries, never lowers them.
    func mergeRemotePlayCounts() async -> Bool {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-autoSmoke") || arguments.contains("-autoTest") { return false }
        #endif
        guard CloudBackupKey.isDevicePlaySyncEnabled, let token = CloudBackupKey.token() else { return false }
        guard let remote = await musicService.fetchPlayCounts(token: token) else { return false }
        playCounts = LocalPlayCounter.merge(remote: remote)
        for (bvid, count) in remote {
            uploadedPlayCounts[bvid] = max(uploadedPlayCounts[bvid] ?? 0, count)
        }
        note("play counts merged rows=\(remote.count)")
        return true
    }

    private var unsyncedPlayCounts: [(key: String, value: Int)] {
        playCounts.filter {
            $0.value > (uploadedPlayCounts[$0.key] ?? 0)
                && $0.key.range(of: "^BV[0-9A-Za-z]{10}$", options: .regularExpression) != nil
        }.sorted { $0.key < $1.key }
    }

    private func uploadPlayCounts(token: String) async -> Bool {
        let pending = unsyncedPlayCounts
        for start in stride(from: 0, to: pending.count, by: 200) {
            guard !Task.isCancelled, CloudBackupKey.isDevicePlaySyncEnabled,
                  CloudBackupKey.token() == token else { return false }
            let batch = Array(pending[start..<min(start + 200, pending.count)])
            guard await musicService.syncPlayCounts(batch, token: token) else { return false }
            for (id, count) in batch { uploadedPlayCounts[id] = count }
        }
        return true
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
        // 播完本曲 beats every advance path, including repeat-one replay.
        if isStopAfterTrackArmed {
            isStopAfterTrackArmed = false
            note("stopped after track")
            return
        }
        if repeatMode == .one {
            countedSelection = nil
            seek(to: 0)
            startPlayback()
            updateNowPlaying()
            return
        }
        let selection = trackSelection
        Task {
            guard trackSelection == selection, !isPlaying else { return }
            if let next = automaticNext(mode: repeatMode) {
                await play(at: next)
                return
            }
            if isRadioOn, repeatMode == .off {
                await extendQueueWithRadio()
                guard trackSelection == selection, !isPlaying, isRadioOn, repeatMode == .off else { return }
                if let next = automaticNext(mode: .off) {
                    await play(at: next)
                    return
                }
            }
            isCrossfadeFadingOut = false
            isCrossfadeFadingIn = false
            restoreCrossfadeLoudness()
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
            let revision = queueRevision
            Task {
                guard queueRevision == revision else { return }
                await extendQueueWithRadio()
            }
        } else {
            radioLoad?.task.cancel()
            radioLoad = nil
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

    private func extendQueueWithRadio() async {
        guard isRadioOn, let source = queue.last else { return }
        let revision = queueRevision
        if let radioLoad, radioLoad.revision == revision {
            await radioLoad.task.value
            return
        }

        radioLoad?.task.cancel()
        let id = UUID()
        let task = Task {
            defer { if radioLoad?.id == id { radioLoad = nil } }
            await loadRadioTracks(from: source.bvid, revision: revision)
        }
        radioLoad = (id, revision, task)
        await task.value
    }

    private func loadRadioTracks(from bvid: String, revision: Int) async {
        let client = BiliDirectClient.shared
        guard let archives = try? await client.radioArchives(bvid: bvid) else {
            if !Task.isCancelled, queueRevision == revision { note("radio fetch failed") }
            return
        }
        guard !Task.isCancelled, isRadioOn, queueRevision == revision else { return }

        let admitted = Set(PlaybackState.radioAdmissions(
            bvids: archives.compactMap(\.bvid), queued: Set(queue.map(\.bvid)), disliked: dislikedBvids
        ))
        var seen: Set<String> = []
        let candidates = archives.compactMap { archive -> (BiliRelated.Archive, BiliSearchItem)? in
            guard let item = archive.item, admitted.contains(item.bvid),
                  !blockedArtists.contains(item.author), seen.insert(item.bvid).inserted else { return nil }
            return (archive, item)
        }
        var fresh: [DemoTrack] = []
        for (archive, item) in candidates.prefix(5) {
            guard !Task.isCancelled, queueRevision == revision else { return }
            if let cid = await client.radioCID(for: archive) {
                fresh.append(Self.searchTrack(item, cid: cid, album: "自动连播"))
            }
        }
        guard !Task.isCancelled, isRadioOn, queueRevision == revision else { return }
        fresh.removeAll { dislikedBvids.contains($0.bvid) || blockedArtists.contains($0.artist) }
        guard !fresh.isEmpty else {
            note("radio found nothing new")
            return
        }
        radioBvids.formUnion(fresh.map(\.bvid))
        if !isIncognitoOn { rememberTracks(fresh) }
        insertQueueRows(fresh)
        note("radio added \(fresh.count)")
    }

    func toggleMode() {
        setPlaybackMode(mode == .audio ? .video : .audio)
    }

    func setPlaybackMode(_ target: PlaybackMode) {
        guard target != mode, target == .audio || canSelectVideo else { return }
        cancelStreamLoad()
        switchMode(to: target)
        if needsStream || isPendingAudioSwap { requestStreams(force: isPendingAudioSwap) }
    }

    private func switchMode(to target: PlaybackMode) {
        let outgoing = activePlayer
        if seekRequest == nil, let item = outgoing.currentItem, item.status == .readyToPlay {
            playbackState.sync(seconds: outgoing.currentTime().seconds)
        }
        outgoing.pause()
        outgoing.currentItem?.cancelPendingSeeks()
        seekRequest = nil
        isHoldSpeedActive = false
        mode = target
        adoptMediaDuration()
        if seekRequest == nil { seekActivePlayer() }
        startActivePlayerIfReady()
        isResolveFailed = activePlayer.currentItem?.status == .failed
        updateBuffering()
        updateNowPlaying()
    }

    private func adoptMediaDuration() {
        guard let seconds = activePlayer.currentItem?.duration.seconds, seconds.isFinite, seconds > 0 else { return }
        let durationChanged = playbackState.setDuration(seconds)
        if let start = requestedStartTime, activePlayer.currentItem?.status == .readyToPlay {
            seek(to: start)
        } else if durationChanged {
            updateNowPlaying()
        }
    }

    func seek(to seconds: Double) {
        guard seconds.isFinite else { return }
        let target = max(seconds, 0)
        if duration == 0, target > 0 {
            requestedStartTime = target
            return
        }
        requestedStartTime = nil
        playbackState.sync(seconds: target)
        seekActivePlayer()
        isCrossfadeFadingOut = false
        isCrossfadeFadingIn = false
        restoreCrossfadeLoudness()
        updateNowPlaying()
    }

    private func seekActivePlayer() {
        let player = activePlayer
        guard let item = player.currentItem, elapsedSeconds > 0 || player.currentTime().seconds > 0 || seekRequest != nil else { return }
        let request = UUID()
        seekRequest = request
        item.cancelPendingSeeks()
        player.seek(to: CMTime(seconds: elapsedSeconds, preferredTimescale: 600),
                    toleranceBefore: .zero, toleranceAfter: .zero) { [weak self, weak player, weak item] finished in
            Task { @MainActor in
                guard let self, let player, let item, self.seekRequest == request,
                      player === self.activePlayer, player.currentItem === item else { return }
                self.seekRequest = nil
                if finished {
                    self.playbackState.sync(seconds: player.currentTime().seconds)
                    if self.progress >= 1, self.isPlaying {
                        self.handleTrackEnd()
                        return
                    }
                }
                self.startActivePlayerIfReady()
                self.updateBuffering()
                self.updateNowPlaying()
            }
        }
    }

    func restartTrack() {
        seek(to: 0)
        if !isPlaying { togglePlayback() }
    }

    /// Double-tap artwork seek (YouTube Music's video gesture): taps on the
    /// left half rewind 10 seconds, right half jump 10 seconds forward.
    /// Clamped at both ends; paused playback just moves the playhead.
    func seekRelative(_ seconds: Double) {
        guard duration > 0, seconds.isFinite else { return }
        let next = PlaybackState.scrubTarget(elapsed: elapsedSeconds, offset: seconds, duration: duration)
        guard abs(next - elapsedSeconds) > 0.001 else { return }
        seek(to: next)
        note("seek \(seconds > 0 ? "+" : "")\(Int(seconds))s")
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

    /// 171 蜂窝独立音质档 (YTM's mobile audio quality): nil reads as
    /// "follow the Wi-Fi tier" and rides preferredAudioQuality's tier on
    /// any link. Mirrors LocalCellularQualityStore through a stored
    /// property so the menu Binding re-renders (149 cacheQuota 教训);
    /// didSet is the store's only writer, the resolve sites keep reading
    /// the property directly.
    private(set) var preferredCellularQuality: Int? = LocalCellularQualityStore.quality() {
        didSet {
            guard preferredCellularQuality != oldValue else { return }
            if let preferredCellularQuality { LocalCellularQualityStore.save(preferredCellularQuality) } else { LocalCellularQualityStore.clear() }
        }
    }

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

    /// Quality menu action: remember the tier and re-resolve so the video
    /// player loads it. Nil returns to the default progressive choice.
    func setVideoQuality(_ id: Int?) {
        guard id != preferredVideoQuality else { return }
        preferredVideoQuality = id
        if let id { LocalQualityStore.save(id) } else { LocalQualityStore.clear() }
        note("quality → \(id.map(String.init) ?? "default")")
        requestStreams(force: mode == .video)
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
        requestStreams(force: true)
    }

    /// 蜂窝档 menu action (feat 171): nil returns to "follow the Wi-Fi
    /// tier". No forced re-resolve by default — on Wi-Fi the tier waits
    /// for the next expensive resolve; an active expensive link
    /// re-resolves immediately, mirroring setAudioQuality's same-link
    /// contract.
    func setCellularQuality(_ id: Int?) {
        guard id != preferredCellularQuality else { return }
        preferredCellularQuality = id
        note("cellular quality → \(id.map(String.init) ?? "follow Wi-Fi")")
        if pathIsExpensive { requestStreams(force: true) }
    }

    /// 下载音质固定档 (feat 154): nil 表示跟随流媒体音质。模型存储属性
    /// 镜像 LocalDownloadQualityStore——Picker Binding 的 get 读属性才
    /// 会触发重渲染, 直读 store 不重渲染 (149 cacheQuotaChoice 同款教
    /// 训); didSet 是 store 的唯一写入方, downloadAudio 消费点继续直读
    /// store, 两面天然同步。
    private(set) var downloadQualityTier: Int? = LocalDownloadQualityStore.quality() {
        didSet {
            guard downloadQualityTier != oldValue else { return }
            if let downloadQualityTier { LocalDownloadQualityStore.save(downloadQualityTier) } else { LocalDownloadQualityStore.clear() }
        }
    }

    /// 下载音质 menu action (feat 154): its own key under the streaming
    /// menu — a pinned tier applies to every new audio download, and nil
    /// folds back to "follow the streaming quality". Pure storage with a
    /// note for evidence; the resolver chain (DownloadQualityPlan) does
    /// the rest at download time, so no stream reload is needed here.
    func setDownloadQuality(_ id: Int?) {
        guard id != downloadQualityTier else { return }
        downloadQualityTier = id
        note("download quality → \(id.map(String.init) ?? "default")")
    }

    // MARK: Offline cache stats (Smart Downloads management)

    /// Bytes on disk in Caches/streams; the overflow menu displays it and
    /// refreshed stats lag one play — the warm finishes asynchronously.
    private(set) var cacheBytesUsed = 0
    private(set) var cachedTracks: [StreamCache.TrackSummary] = []

    func refreshCacheStats() {
        let entries = StreamCache.directoryEntries()
        cacheBytesUsed = StreamCache.totalBytes(entries)
        cachedTracks = StreamCache.groupedSummaries(entries)
        cachedAudioCids = StreamCache.cachedAudioCids(from: entries)
    }

    private var cachedAudioCids: [String: Set<UInt64>] = [:]

    func isAudioCached(_ track: DemoTrack) -> Bool {
        cachedAudioCids[track.bvid]?.contains(track.cid) == true
    }

    func removeCachedTrack(_ id: StreamCache.TrackID) {
        guard let summary = cachedTracks.first(where: { $0.id == id }) else { return }
        for entry in summary.entries { removeCachedFile(entry.name) }
        refreshCacheStats()
    }

    private func removeCachedFile(_ name: String) {
        guard StreamCache.remove(name), let entry = StreamCache.parsed(name), entry.kind == "audio" else { return }
        LocalLoudnessStore.remove(bvid: entry.bvid, cid: entry.cid)
        LocalSilenceStore.remove(bvid: entry.bvid, cid: entry.cid)
    }

    func clearStreamCache() {
        StreamCache.clearAll()
        LocalLoudnessStore.removeAll()
        LocalSilenceStore.removeAll()
        refreshCacheStats()
        note("cache cleared")
    }

    // MARK: Cache quota (feat 149)

    /// The user's cache cap; StreamCache.capacityBytes reads the same store
    /// so eviction and the picker see one source of truth. Observable-backed
    /// (not a computed read) so choosing a tier re-renders the picker.
    private(set) var cacheQuotaChoice: CacheQuotaChoice = LocalCacheQuotaStore.choice() {
        didSet {
            guard cacheQuotaChoice != oldValue else { return }
            LocalCacheQuotaStore.save(cacheQuotaChoice)
            StreamCache.enforceQuota()
            refreshCacheStats()
        }
    }

    func setCacheQuota(_ choice: CacheQuotaChoice) {
        guard choice != cacheQuotaChoice else { return }
        cacheQuotaChoice = choice
        note("cache quota \(choice.label)")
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
            if suppressVideoIfNeeded() { requestStreams() }
        }
    }
    private(set) var isVideoPlaybackOn = true {
        didSet {
            guard isVideoPlaybackOn != oldValue else { return }
            LocalVideoPlaybackStore.save(on: isVideoPlaybackOn)
            note("video playback → \(isVideoPlaybackOn ? "on" : "off")")
        }
    }
    /// feat 180 锁屏歌词: pushes the current lyric line into the Live
    /// Activity on every line change (Apple Music's Lock Screen card).
    /// Turning it off only stops the pushes — the next transport push
    /// rewrites the card without a lyric row, so no activity churn.
    var lockScreenLyricsOn = true {
        didSet {
            guard lockScreenLyricsOn != oldValue else { return }
            LocalLockScreenLyricsStore.save(on: lockScreenLyricsOn)
            note("lock screen lyrics → \(lockScreenLyricsOn ? "on" : "off")")
        }
    }
    /// feat 182 收藏夹订阅后台自动同步开关: 默认开, 缺读=on(同 180
    /// 的缺读语义)。didSet 只持久化+note, 后台处理器读这一位过
    /// FavSyncSchedule 的开关门。
    var favSyncAutoOn = true {
        didSet {
            guard favSyncAutoOn != oldValue else { return }
            UserDefaults.standard.set(favSyncAutoOn, forKey: "favsync_auto_on")
            note("fav sync auto → \(favSyncAutoOn ? "on" : "off")")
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

    func setVideoPlayback(_ on: Bool) {
        guard isVideoPlaybackOn != on else { return }
        isVideoPlaybackOn = on
        if suppressVideoIfNeeded() { requestStreams() }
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
                let previouslyAllowedVideo = self.canSelectVideo
                self.pathIsExpensive = path.isExpensive
                self.pathIsConstrained = path.isConstrained
                self.pathIsAvailable = path.status == .satisfied
                if previouslyAllowedVideo && self.suppressVideoIfNeeded() { self.requestStreams() }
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
            guard !Task.isCancelled else { return }
            if isPlaying, bvid == track.bvid { continue }
            guard let target = libraryTrack(bvid: bvid) else { continue }
            _ = await downloadAudio(for: target)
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
    private func downloadAudio(for target: DemoTrack) async -> Bool {
        let destination = StreamCache.fileURL(for: target.bvid, cid: target.cid, kind: "audio")
        if StreamCache.has(destination) { return true }
        guard target.cid != 0 else { return false }
        if let pending = pendingAudioDownloads[destination] { return await pending.value }
        let download = Task {
            // feat 154: an explicit download tier wins; nil (or an invalid
            // store value) follows the streaming side folded exactly like
            // requestStreams (data saver included, since a download is a
            // byte transfer too), and both nil ride the resolver's default.
            let streamTier = PlaybackState.dataSaverAudioID(
                dataSaverOn: isDataSaverOn, isExpensive: pathIsExpensive, requested: PlaybackState.resolvedStreamAudioID(requested: preferredAudioQuality, cellular: preferredCellularQuality, isExpensive: pathIsExpensive),
                lowID: BilibiliStreamResolver.dataSaverLowAudioID)
            let audioID = DownloadQualityPlan.audioID(
                downloadTier: LocalDownloadQualityStore.quality(),
                streamTier: streamTier)
            guard let audio = await musicService.resolveStream(bvid: target.bvid, cid: target.cid, preferredAudioID: audioID, audioOnly: true)?.audioURL else { return false }
            return await StreamCache.download(from: audio, headers: StreamProxyServer.injectedHeaders, to: destination)
        }
        pendingAudioDownloads[destination] = download
        let ok = await download.value
        pendingAudioDownloads[destination] = nil
        if ok {
            refreshCacheStats()
            queueLoudnessAnalysis(for: target, file: destination)
            queueSilenceAnalysis(for: target, file: destination)
        }
        return ok
    }

    /// feat 155 静音测量 hook: 缓存落地后一次性后台分析 (已测曲目跳过,
    /// 含"无静音"的空测量)。解码失败静默——未测恒等降级。
    private func queueSilenceAnalysis(for target: DemoTrack, file: URL) {
        guard !LocalSilenceStore.isMeasured(bvid: target.bvid, cid: target.cid) else { return }
        let bvid = target.bvid
        let cid = target.cid
        let title = target.title
        Task.detached(priority: .utility) {
            // measureAndStore 内部含成功落盘; 失败即无副作用。
            await SilenceMeter.measureAndStore(bvid: bvid, cid: cid, fileURL: file)
            let count = LocalSilenceStore.windows(bvid: bvid, cid: cid).count
            if count > 0 {
                await MainActor.run {
                    self.note("静音区间 \(count) 段「\(title)」")
                }
            }
        }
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

    /// feat 162: 单曲缓存也走 snackbar 回执（YTM download 的"已下载/下载
    /// 时出现问题"）——此前成败只有 note 日志，行菜单点"立即缓存"失败零
    /// 反馈。批量路径传 announce:false 静默逐首，由调用方聚合一条回执。
    @discardableResult
    func cacheTrack(_ target: DemoTrack, announce: Bool = true) async -> Bool {
        if await downloadAudio(for: target) {
            note("已缓存「\(target.title)」")
            if announce { await showAppendToast("已下载「\(target.title)」") }
            return true
        }
        note("缓存失败 \(target.title)")
        if announce { await showAppendToast("下载时出现问题，请稍后重试") }
        return false
    }

    /// Fires one precache pass off the main flow: catalog load and a fresh
    /// like both kick it, the guard inside makes reruns inert.
    func kickPrecache() {
        Task { await precacheAudio() }
    }

    // MARK: 歌单备份导入 (本地文件; 云端备份已下线)

    /// Runs the same merge import as the file path, so a stale copy can
    /// never wipe newer local edits either. Returns a one-line outcome.
    @discardableResult
    func importPlaylistBackup(_ text: String) -> PlaylistBackup.ImportOutcome? {
        guard let outcome = PlaylistBackup.importJSON(text, identity: playlistIdentity) else { return nil }
        refreshPlaylists()
        return outcome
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
        }
        note(on ? "stop after track" : "stop-after off")
    }

    private func sleepTimerFired() {
        sleepTimer?.invalidate()
        sleepTimer = nil
        restoreSleepFade()
        sleepDeadline = nil
        if isPlaying { pausePlayback() }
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
    private var interruptedSelection: UUID?
    private var routeChangeToken: NSObjectProtocol?
    private var cachedArtwork: MPMediaItemArtwork?
    private var artworkSource: URL?
    @ObservationIgnored private var artworkLoad: Task<Void, Never>?

    /// Progress mirrors the active player's real clock; a stalled or failed
    /// stream keeps the UI honest instead of drifting on a timer.
    private func syncFromPlayer() {
        guard isPlaying, seekRequest == nil, activePlayer.timeControlStatus == .playing else { return }
        recordAudiblePlay()
        let seconds = activePlayer.currentTime().seconds
        guard seconds.isFinite else { return }
        playbackState.sync(seconds: seconds)
        // feat 51 A-B 段落循环's tick gate: a crossed armed end rewinds the
        // playhead to the loop start on this very tick. Early return — the
        // crossfade ramp and resume save below belong to the old position's
        // math, and seek already lands the new one. The rewound start sits
        // below the gate, so the next tick reads it as free play again.
        if let rewind = PlaybackState.abLoopEndpoint(current: playbackState.progress, start: abLoopStart, end: abLoopEnd) {
            seek(to: rewind * duration)
            return
        }
        // feat 155 skip-silence's tick gate: a position inside a measured
        // silence window jumps to the window tail (+ epsilon cushion) on this
        // very tick. Placement after outro skip keeps the track-end semantics
        // first (tail silence ends the song rather than extending it); the
        // early return follows the A-B gate's discipline — the crossfade ramp
        // below belongs to the old position's math. The
        // decision body lives in skipSilenceGateTick(at:) so the smoke tail
        // window drives the same verdict (免挂流 CI 无真实播放时钟).
        if skipSilenceGateTick(at: seconds) { return }
        applyCrossfadeRamp(elapsed: seconds)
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
    private func applyCrossfadeRamp(elapsed: Double) {
        guard crossfadeSeconds > 0 else { return }
        if isCrossfadeFadingIn {
            let step = PlaybackState.crossfadeInVolume(secondsElapsed: elapsed, span: crossfadeSeconds)
            if step >= 1 {
                isCrossfadeFadingIn = false
                restoreCrossfadeLoudness()
            } else {
                syncPlayerVolume(factor: Float(step))
            }
            return
        }
        guard duration > 0 else { return }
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

    /// feat 155 跳过静音开关: 仅持久化。区间数据不受开关门控 (download 即
    /// 测), 开启即刻生效; tick 门按开关+数据裁决, 关闭即全部不动。
    func setSkipSilence(_ on: Bool) {
        guard isSkipSilenceOn != on else { return }
        isSkipSilenceOn = on
        LocalSkipSilencePrefStore.save(on)
        note(on ? "跳过静音开" : "跳过静音关")
    }

    /// feat 167 触感反馈开关: 仅持久化。动作位门在 Haptics.isEnabled
    /// (读同一存储), 关闭即刻静默, 无需逐调用点接线。
    func setHaptics(_ on: Bool) {
        guard isHapticsOn != on else { return }
        isHapticsOn = on
        LocalHapticsPrefStore.save(on)
        note(on ? "触感反馈开" : "触感反馈关")
    }

    /// feat 155 tick 门体抽出: syncFromPlayer 的真路径与 smoke 尾窗 probe
    /// 走同一裁决 (免挂流 CI 无真实播放时钟, probe 以种子窗+显式位置直驱
    /// 同一函数)。命中 = seek 到窗尾+0.25 余量并 note, 返回是否跳了。
    /// Target at/past duration skips nothing: the sub-0.25s tail plays out
    /// into the natural end, which also rules out a clamped-seek loop.
    func skipSilenceGateTick(at seconds: Double) -> Bool {
        guard isSkipSilenceOn,
              let target = SilenceDetection.skipTarget(
                  atSeconds: seconds,
                  in: LocalSilenceStore.windows(bvid: track.bvid, cid: track.cid)),
              target < duration else { return false }
        note("skip silence at \(Int(seconds))s")
        seek(to: target)
        return true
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

// MARK: - feat 155 静音区间测量解码壳
//
// 同一 .audio 缓存文件的第二种读法: 逐 0.5s 窗口累计跨通道均方 (不加 K
// 加权——阈值按原始线性幅度定标), 喂进 SilenceDetection.windows 合并成
// 静音区间。成功结果落 LocalSilenceStore (空数组=合法"无静音"测量),
// 失败不落盘按"未测"降级——与 LoudnessMeter 同族: 不碰播放路径, 后台
// utility 执行。尾部不满窗丢弃: 把不足窗按整窗记会报出超过曲长的
// 窗尾, seek 钳到曲长后位置恒 < 窗尾, 构成尾端 seek 回环。
enum SilenceMeter {
    /// 窗口粒度 0.5s: 与 minimumSeconds 2.0s 的最小可检区间成 4 窗。
    static let windowSeconds: Double = 0.5

    static func measureAndStore(bvid: String, cid: UInt64, fileURL: URL) async {
        let windowSeconds = windowSeconds
        let windows = await Task.detached(priority: .utility) {
            analyze(fileURL, windowSeconds: windowSeconds)
        }.value
        if let windows = windows {
            LocalSilenceStore.save(bvid: bvid, cid: cid, windows)
        }
    }

    private static func analyze(_ fileURL: URL, windowSeconds: Double) -> [SilenceDetection.Window]? {
        guard let file = try? AVAudioFile(forReading: fileURL) else { return nil }
        let format = file.processingFormat
        let channels = Int(format.channelCount)
        guard channels >= 1, format.sampleRate > 0, file.length > 0 else { return nil }
        guard let framesPerWindow = AVAudioFramePosition(exactly: windowSeconds * format.sampleRate),
              framesPerWindow > 0 else { return nil }
        let targetPerWindow = Int(framesPerWindow)
        // 约 10 秒一块的读取粒度, 与 LoudnessMeter 相同的 IO 折中。
        let chunkFrames = min(file.length, AVAudioFramePosition(480_000))
        var meanSquares: [Double] = []
        var blockSum = 0.0
        var blockFrames = 0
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
                    let v = Double(buffer.floatChannelData![c][i])
                    framePower += v * v
                }
                blockSum += framePower
                blockFrames += 1
                if blockFrames >= targetPerWindow {
                    meanSquares.append(blockSum / Double(blockFrames))
                    blockSum = 0
                    blockFrames = 0
                }
            }
            position += AVAudioFramePosition(buffer.frameLength)
        }
        return SilenceDetection.windows(meanSquares: meanSquares, windowSeconds: windowSeconds)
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
    // Now Playing advances elapsed time from the last published position and rate.
    private func updateNowPlaying() {
        let rate = activePlayer.timeControlStatus == .playing && isPlaying && seekRequest == nil ? Double(activePlaybackRate) : 0
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPMediaItemPropertyAlbumTitle: track.album,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: playbackState.progress * duration,
            MPNowPlayingInfoPropertyPlaybackRate: rate,
        ]
        if let artwork = cachedArtwork { info[MPMediaItemPropertyArtwork] = artwork }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        // feat 181 快照落盘：快捷指令查询意图的读数源。updateNowPlaying
        // 的全事件覆盖（播/停/seek/切歌/模式翻转）让快照永远跟走播放态。
        LocalNowPlayingInfo.save(title: track.title, artist: track.artist, isPlaying: isPlaying)
        syncLiveActivity(rate: rate)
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
    private func syncLiveActivity(rate: Double) {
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
            rate: rate,
            duration: duration,
            lyricLine: lockScreenLyricText()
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

    /// feat 180 锁屏歌词: the transport pushes already carry the lyric
    /// line; this is the one additional cadence — fired from the playback
    /// tick only when the current line changed, and only when a card is
    /// already up (a transport push always precedes playback, so starting
    /// an activity from here would mean a card nobody asked for). A blank
    /// or out-of-range line short-circuits: no push, no churn, and
    /// toggling off makes this a no-op until the next transport push.
    private func pushLockScreenLyric() {
        guard lockScreenLyricsOn,
              ActivityAuthorizationInfo().areActivitiesEnabled,
              let lyric = lockScreenLyricText(),
              let existing = Activity<PlaybackActivityAttributes>.activities.first else { return }
        let state = PlaybackActivityAttributes.ContentState(
            title: track.title,
            artist: track.artist,
            artworkURL: track.artworkURL,
            isVideo: mode == .video,
            rateStart: Date(),
            elapsed: playbackState.progress * duration,
            rate: activePlayer.timeControlStatus == .playing && isPlaying && seekRequest == nil ? Double(activePlaybackRate) : 0,
            duration: duration,
            lyricLine: lyric
        )
        Task { await existing.update(ActivityContent(state: state, staleDate: nil)) }
        print("[liveActivity] lyric line #\(playbackState.lyricIndex) pushed")
    }

    /// The Lock Screen lyric row's text: nil when the toggle is off or the
    /// line is blank/out-of-range (LyricLine.lockScreenText owns the
    /// contract — the pin tests cover it).
    private func lockScreenLyricText() -> String? {
        guard lockScreenLyricsOn else { return nil }
        return LyricLine.lockScreenText(in: track.lyrics, at: playbackState.lyricIndex)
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
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            let seconds = event.positionTime
            Task { @MainActor in self?.seek(to: seconds) }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in await self?.skipForward() }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in await self?.skipBackward() }
            return .success
        }
        syncNextTrackCommand()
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

    private func syncNextTrackCommand() {
        MPRemoteCommandCenter.shared().nextTrackCommand.isEnabled = canSkipForward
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
        interruptedSelection = nil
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
            guard let raw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
            let options = notification.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            Task { @MainActor in
                guard let self else { return }
                switch type {
                case .began:
                    guard self.isPlaying else { return }
                    self.pausePlayback()
                    self.interruptedSelection = self.trackSelection
                    self.note("audio session interrupted")
                case .ended:
                    let shouldResume = self.interruptedSelection == self.trackSelection
                        && AVAudioSession.InterruptionOptions(rawValue: options).contains(.shouldResume)
                    self.interruptedSelection = nil
                    if shouldResume { self.remotePlay() }
                @unknown default: break
                }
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
        artworkLoad?.cancel()
        artworkSource = track.artworkURL
        cachedArtwork = nil
        ambientArtwork = nil
        themeColor = nil
        updateNowPlaying()
        let source = track.artworkURL
        artworkLoad = Task { [weak self] in
            guard let (data, response) = try? await URLSession.shared.data(from: source),
                  (response as? HTTPURLResponse)?.statusCode == 200,
                  !Task.isCancelled, let self, artworkSource == source,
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

#if DEBUG
extension MusicPlayerModel {
    func runPlaybackRegression() async -> Bool {
        let savedRows = queue
        let savedIndex = queueIndex
        let savedTrack = track
        let savedRepeat = repeatMode
        let savedShuffle = isShuffle
        let savedShuffleOrder = shuffledOrder
        let savedRadio = isRadioOn
        let savedIncognito = isIncognitoOn
        let id = UUID().uuidString
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(id).wav")
        defer {
            isShuffle = savedShuffle
            replaceQueue(with: savedRows, at: savedIndex, shuffled: savedShuffleOrder)
            prepareTrack(savedTrack)
            repeatMode = savedRepeat
            isRadioOn = savedRadio
            setIncognitoPlayback(savedIncognito)
            try? FileManager.default.removeItem(at: url)
        }
        do {
            guard let format = AVAudioFormat(standardFormatWithSampleRate: 8_000, channels: 1),
                  let samples = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 16_000),
                  let channel = samples.floatChannelData?[0] else { return false }
            samples.frameLength = samples.frameCapacity
            channel.initialize(repeating: 0, count: Int(samples.frameLength))
            let file = try AVAudioFile(forWriting: url, settings: format.settings)
            try file.write(from: samples)
        } catch {
            print("AUTOTEST could not write playback fixture: \(error)")
            return false
        }

        let fixture = (1...3).map { part in
            DemoTrack(title: "Fixture \(part)", artist: "", album: "", artworkURL: url,
                      lyrics: [], bilibiliURL: url, bvid: "\(id)-\(part)", cid: 0,
                      duration: 0, version: "", lyricsTranslation: [])
        }
        setIncognitoPlayback(true)
        repeatMode = .off
        isShuffle = false
        isRadioOn = false
        mode = .audio
        replaceQueue(with: fixture, at: 0)
        prepareTrack(fixture[0])
        seek(to: 1)
        replaceItem(AVPlayerItem(url: url), on: audioPlayer, label: "audio")
        let sought = await waitForPlaybackCheck {
            abs(self.duration - 2) < 0.05 && abs(self.audioPlayer.currentTime().seconds - 1) < 0.05 && self.seekRequest == nil
        }
        guard sought, !isPlaying else {
            print("AUTOTEST timestamp seek did not land at 1s while paused")
            return false
        }
        seek(to: 0.4)
        seek(to: PlaybackState.scrubTarget(elapsed: elapsedSeconds, offset: 1, duration: duration))
        guard await waitForPlaybackCheck({
            abs(self.audioPlayer.currentTime().seconds - 1.4) < 0.05 && self.seekRequest == nil
        }) else {
            print("AUTOTEST superseded seek won")
            return false
        }

        moveQueue(from: IndexSet(integer: 2), to: 1)
        startPlayback()
        guard await waitForPlaybackCheck({ self.track.mediaID == fixture[2].mediaID }) else {
            print("AUTOTEST natural end did not follow the edited queue")
            return false
        }

        selectQueueIndex(0)
        prepareTrack(queue[0])
        repeatMode = .one
        replaceItem(AVPlayerItem(url: url), on: audioPlayer, label: "audio")
        setStopAfterTrack(true)
        startPlayback()
        guard await waitForPlaybackCheck({ !self.isPlaying && self.progress == 1 }),
              !isStopAfterTrackArmed, track.mediaID == fixture[0].mediaID else {
            print("AUTOTEST stop-after-track did not take priority over repeat one")
            return false
        }
        print("AUTOTEST playback transport passed")
        return true
    }

    private func waitForPlaybackCheck(_ condition: () -> Bool) async -> Bool {
        for _ in 0..<100 {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(50))
        }
        return false
    }
}
#endif

#if DEBUG
extension MusicPlayerModel {
    var isLyricsPresented: Bool {
        get { presentedSheet?.id == PlayerSheet.lyrics.id }
        set { setSheet(.lyrics, isPresented: newValue) }
    }

    var isQueuePresented: Bool {
        get { presentedSheet?.id == PlayerSheet.queue.id }
        set { setSheet(.queue, isPresented: newValue) }
    }

    var isCacheManagerPresented: Bool {
        get { presentedSheet?.id == PlayerSheet.cache.id }
        set { setSheet(.cache, isPresented: newValue) }
    }

    var isShareCardPresented: Bool {
        get { presentedSheet?.id == PlayerSheet.shareCard.id }
        set { setSheet(.shareCard, isPresented: newValue) }
    }

    var isRecapPresented: Bool {
        get { presentedSheet?.id == PlayerSheet.recap.id }
        set { setSheet(.recap, isPresented: newValue) }
    }

    var isNerdStatsPresented: Bool {
        get { presentedSheet?.id == PlayerSheet.diagnostics.id }
        set { setSheet(.diagnostics, isPresented: newValue) }
    }

    var isHistoryPresented: Bool {
        get { presentedSheet?.id == PlayerSheet.history.id }
        set { setSheet(.history, isPresented: newValue) }
    }

    var isFavImportPresented: Bool {
        get { presentedSheet?.id == PlayerSheet.favoritesImport.id }
        set { setSheet(.favoritesImport, isPresented: newValue) }
    }

    var isLikedPresented: Bool {
        get { presentedSheet?.id == PlayerSheet.liked.id }
        set { setSheet(.liked, isPresented: newValue) }
    }

    var isLibraryArtistsPresented: Bool {
        get { presentedSheet?.id == PlayerSheet.artists.id }
        set { setSheet(.artists, isPresented: newValue) }
    }

    var isLibraryAlbumsPresented: Bool {
        get { presentedSheet?.id == PlayerSheet.albums.id }
        set { setSheet(.albums, isPresented: newValue) }
    }

    var isLibraryStatsPresented: Bool {
        get { presentedSheet?.id == PlayerSheet.stats.id }
        set { setSheet(.stats, isPresented: newValue) }
    }
}
#endif

// MARK: - feat 182 收藏夹订阅后台自动同步 (BGAppRefresh)

/// BGAppRefreshTask 的注册/提交/处理器: App 冷启动注册一次并首次提交,
/// 进后台时补提交下一次唤醒。处理器内再过 FavSyncSchedule 的三门, 只把
/// 陈账 fid 喂给既有的 syncFavSubscriptions(它自己回写戳)——前台手动
/// 腿、曲库 appear 腿不受影响。CI/烟测的 -autoSmoke/-autoTest 豁免同
/// feat 170 门: 处理器会动真网络。模拟器 submit 恒抛(平台不支持),
/// try? 吞掉即可。注册必须赶在 App finish launching 之前(App.init),
/// 否则系统后台拉起时处理器缺席会直接终止进程。
enum FavSyncBackground {
    /// 与 Info.plist 的 BGTaskSchedulerPermittedIdentifiers 逐字对齐;
    /// register 未列入该表的标识符是 ObjC 异常即 crash。
    static let taskIdentifier = "com.example.youtubeMusic.favsync"

    private static var registered = false
    private static weak var playerRef: MusicPlayerModel?

    /// 完成闸: 系统的 expirationHandler 与同步 Task 都可能想调
    /// setTaskCompleted, 双调会 crash, 先到先得。
    private final class CompletionGate {
        private let lock = NSLock()
        private var done = false
        func once(_ body: () -> Void) {
            lock.lock(); defer { lock.unlock() }
            guard !done else { return }
            done = true
            body()
        }
    }

    /// App.init 里调用一次; 幂等。烟测车道直接不注册。
    static func register() {
        guard !registered else { return }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-autoSmoke")
            || ProcessInfo.processInfo.arguments.contains("-autoTest") { return }
        #endif
        registered = true
        BGTaskScheduler.shared.register(forTaskWithIdentifier: taskIdentifier, using: nil) { task in
            guard let refresh = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            handle(refresh)
        }
        submitNext()
    }

    /// 根视图 .task 里认领 player(弱引用); 后台拉起时若 .task 还没跑
    /// 到这里, 处理器按失败完成, 系统会再排——不猜半成品状态。
    static func adopt(player: MusicPlayerModel) {
        playerRef = player
    }

    /// 进后台时提交下一次唤醒请求。失败只吞掉——系统预算用尽是常态。
    static func submitNext() {
        guard registered else { return }
        let request = BGAppRefreshTaskRequest(identifier: taskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: FavSyncSchedule.minInterval)
        try? BGTaskScheduler.shared.submit(request)
    }

    private static func handle(_ task: BGAppRefreshTask) {
        let gate = CompletionGate()
        task.expirationHandler = { gate.once { task.setTaskCompleted(success: false) } }
        guard let player = playerRef else {
            gate.once { task.setTaskCompleted(success: false) }
            return
        }
        // model 是 @MainActor: 读开关+同步腿都挂主 actor(LocalFavSubStore
        // 的一次解码量级工作, 前台腿 76 本就同语境)。
        Task { @MainActor in
            let bindings = LocalFavSubStore.all()
            let now = Date()
            guard FavSyncSchedule.shouldRun(bindings, now: now, autoOn: player.favSyncAutoOn) else {
                gate.once { task.setTaskCompleted(success: true) }
                return
            }
            await player.syncFavSubscriptions(onlyFids: FavSyncSchedule.stale(bindings, now: now).map(\.fid))
            gate.once { task.setTaskCompleted(success: true) }
        }
    }
}
