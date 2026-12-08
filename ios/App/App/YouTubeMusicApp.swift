import SwiftUI
import ObjectiveC
import AVFoundation
import ActivityKit
import MediaPlayer
import UIKit
import Observation
import AVKit
import Combine
import CoreImage.CIFilterBuiltins
import Network
import UniformTypeIdentifiers
import CoreSpotlight

/// Rotation gate for the whole app: only the video mode may turn sideways,
/// matching YouTube Music where the player page rotates freely and every
/// other page stays portrait. supportedInterfaceOrientationsFor is
/// consulted on every rotation attempt, so flipping the static flag in
/// updateNowPlaying is all it takes to lock or free the screen.
final class AppDelegate: NSObject, UIApplicationDelegate {
    static var isLandscapeAllowed = false
    static var delegateIdentified = false
    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        AppDelegate.isLandscapeAllowed ? .allButUpsideDown : .portrait
    }
    // 主屏快捷动作的投递壳: 只换 delegateClass, WindowGroup 的窗口
    // 仍由 SwiftUI 自己管 (见 QuickActions.swift)。冷启动快捷动作
    // 不赌 delegateClass 换壳是否生效——connectionOptions.shortcutItem
    // 就在 AppDelegate 这一层的 options 里, 直接读, 与 delegate 无关。
    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        print("[quickAction] config requested (role: \(connectingSceneSession.role.rawValue))")
        if let item = options.shortcutItem {
            print("[quickAction] cold route via options \(item.type)")
            QuickActionRoute.deliver(item.type)
        }
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = QuickActionSceneDelegate.self
        return configuration
    }
    // 旧式快捷动作入口 (iOS 12 时代, scene 化后官方说不再投递)。零成本
    // 保险: 若 UIKit 对未实现 scene 版 performActionFor 的 app 有 fallback,
    // 这里就是热启动的唯一活路; print 是判据, 没走到就是死刑确认。
    func application(_ application: UIApplication, performActionFor shortcutItem: UIApplicationShortcutItem, completionHandler: @escaping (Bool) -> Void) {
        print("[quickAction] legacy app-delegate route \(shortcutItem.type)")
        QuickActionRoute.deliver(shortcutItem.type)
        completionHandler(true)
    }
}

/// Spotlight donation (YTM's system searchability): every played track
/// becomes a CoreSpotlight item keyed by bvid, so a system-search hit can
/// drop the recipient straight back into the track. Pure side effect —
/// indexing failures stay silent because Spotlight is an affordance, not
/// a surface.
enum SpotlightIndexer {
    static func donate(_ track: DemoTrack) {
        let attributes = CSSearchableItemAttributeSet(contentType: UTType.audio)
        attributes.title = track.title
        attributes.creator = track.artist
        attributes.contentDescription = track.album
        let item = CSSearchableItem(
            uniqueIdentifier: track.bvid,
            domainIdentifier: "youtube-music-ios",
            attributeSet: attributes
        )
        CSSearchableIndex.default().indexSearchableItems([item]) { _ in }
    }
}

/// Replaces the hardcoded `.preferredColorScheme(.dark)` on every surface
/// root with the persisted 外观 choice, read through the @Observable model:
/// the 外观 menu flips `player.appearance`, and every root whose body read
/// that property re-renders and re-declares its scheme live, just like
/// YouTube Music's appearance switch. The first @AppStorage-in-ViewModifier
/// version stayed inert on the already-mounted player surface (34's
/// 30-scheme screenshot froze dark with the store already light), so the
/// model read is the invalidation contract. The tag→ColorScheme mapping
/// lives here because CatalogModels stays Foundation-only.
struct AppColorSchemeModifier: ViewModifier {
    @Environment(MusicPlayerModel.self) private var player

    func body(content: Content) -> some View {
        content.preferredColorScheme(player.appearance.colorSchemeValue)
    }
}

extension LocalColorSchemeStore.Option {
    /// The SwiftUI mapping for the modifier above.
    var colorSchemeValue: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

extension View {
    func appColorScheme() -> some View { modifier(AppColorSchemeModifier()) }
}

@main
struct YouTubeMusicApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var player = MusicPlayerModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            MusicHomeView()
                // 链序铁律: appColorScheme 的 @Environment 模型读只看它所在
                // 位置的环境——放在 .environment 内侧才能拿到 player, 放外
                // 侧首帧即 fatal (CI 47634739617)。
                .appColorScheme()
                .environment(player)
                .task { await player.loadCatalog() }
                .task(id: player.track.cid) {
                    await player.loadDanmakuIfNeeded()
                    await player.loadSubtitlesIfNeeded()
                }
                // Spotlight 续播 (YTM's search-entry continuity): tapping an
                // indexed track in system search re-enters it here.
                .onContinueUserActivity(CSSearchableItemActionType) { activity in
                    guard let bvid = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String else { return }
                    Task { await player.acceptSpotlight(bvid: bvid, title: activity.title ?? "") }
                }
                // 快捷指令消费 (AppIntents 桥): 冷启动出现即吃一次; 已在
                // 运行的 App 被 openAppWhenRun 前台化时 .task 不重跑, 由
                // scenePhase .active 补一刀——两个入口都即清即消费。
                .task { await player.consumeShortcutQuery() }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        Task { await player.consumeShortcutQuery() }
                        // 冷启动快捷动作的补刀: delegate 先醒, pending
                        // 在这里被 SwiftUI 侧消费。
                        QuickActionRoute.consumePending(into: player)
                        // 一次性 delegate 身份直捕: configurationForConnecting
                        // 被调 (有 print) 但 willConnectTo 不执行 (无 print),
                        // 这里直接读 scene.delegate 的运行时类名分辨
                        // "换壳没装上" 还是 "print 丢失"。object_getClassName
                        // 绕开 Optional/存在类型的静态包装 (上一版 type(of:)
                        // 打出了 Optional<UISceneDelegate>, 无信息量)。
                        if !AppDelegate.delegateIdentified {
                            AppDelegate.delegateIdentified = true
                            if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                               let delegate = scene.delegate {
                                print("[quickAction] scene delegate class = \(String(cString: object_getClassName(delegate)))")
                            }
                        }
                    }
                }
                // 主屏快捷动作 (YTM's quick actions): 热启动即时路,
                // 冷启动走上面 scenePhase 的补刀。
                .onReceive(NotificationCenter.default.publisher(for: QuickActionRoute.notification)) { note in
                    QuickActionRoute.route(note.object as? String, into: player)
                }
                // 桌面小组件直达 (YTM's home-screen widget): widgetURL 的
                // host 分流——queue/search 翻对应 sheet, 其余目标只前台化
                // 回主界面 (App 本体就是正在播放页)。
                .onOpenURL { url in
                    guard url.scheme == "youtubemusic" else { return }
                    switch url.host?.lowercased() {
                    case "queue": player.isQueuePresented = true
                    case "search": player.isSearchPresented = true
                    default: break
                    }
                }
                // The append actions' one shared confirmation (YTM's
                // add-to-queue snackbar): the root owns the single
                // presentation site so every page's append lands here.
                .overlay(alignment: .bottom) {
                    if let toast = player.appendToast {
                        Text(toast)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            .background(.black.opacity(0.78), in: Capsule())
                            .padding(.bottom, 90)
                    }
                }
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

    var track = DemoTrack.bilibiliSample
    var mode: PlaybackMode = .audio
    private var playbackState = PlaybackState(duration: DemoTrack.bilibiliSample.duration, lyricTimes: DemoTrack.bilibiliSample.lyrics.map(\.seconds))
    var isPlaying: Bool { playbackState.isPlaying }
    var progress: Double { playbackState.progress }
    var currentLyricIndex: Int { playbackState.lyricIndex }
    var isLyricsPresented = false
    var isQueuePresented = false
    /// The Songs library sheet (YTM's Library → Songs) presenting flag.
    var isLibraryPresented = false
    /// The History page (YTM's History) presenting flag: a sheet over the
    /// library, entered from the library's 播放历史 row.
    var isHistoryPresented = false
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
    var duration: Double { playbackState.duration }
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
        return PlaybackState.bufferedFraction(ranges: ranges, duration: playbackState.duration)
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
        blockedArtists = LocalBlockedArtistStore.blockedArtists()
        followedArtists = LocalFollowedArtistStore.followedArtists()
        danmakuKeywords = LocalDanmakuKeywordStore.keywords()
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

    /// 搜索页 sheet（YTM top bar 的放大镜）。和队列一样挂在 model 上，
    /// harness 才能从注入闭包驱动呈现。
    var isSearchPresented = false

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
    /// 60-library-multiselect's test-only drill: LibraryView's onAppear
    /// consumes the drill into 多选 with the first two visible rows checked
    /// (the probe can't reach the view's local selection state).
    var harnessLibrarySelectDrill = false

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
    func loadSubtitlesIfNeeded() async {
        let bvid = track.bvid
        guard bvid != "0", subtitleCues.isEmpty else { return }
        let cues = await catalog.loadSubtitles(bvid: bvid, note: note)
        guard !Task.isCancelled, track.bvid == bvid, subtitleCues.isEmpty else { return }
        subtitleCues = cues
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
            if track.bvid != target.bvid { subtitleCues = [] }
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
            for extra in audioPlayer.items() where extra !== audioPlayer.currentItem {
                appendWatchers[ObjectIdentifier(extra)] = nil
                audioPlayer.remove(extra)
            }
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

    func cycleRepeatMode() {
        repeatMode = switch repeatMode {
        case .off: .all
        case .all: .one
        case .one: .off
        }
        LocalPlaybackModeStore.save(repeat: repeatMode)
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
    /// never queued. A no-op when the track already plays.
    func acceptSpotlight(bvid: String, title: String) async {
        guard bvid != track.bvid else { return }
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
        let liked = LocalLikeStore.toggle(track.bvid)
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

    /// Like toggle from the queue row's long-press menu: flips any queue
    /// track, not just the playing one (YouTube Music's Up Next row menu).
    /// Same store, same Smart Downloads bump as the playing-row button.
    func toggleLike(bvid: String) {
        let liked = LocalLikeStore.toggle(bvid)
        if liked {
            LocalDislikeStore.toggle(bvid) // liking clears the thumbs-down
            dislikedBvids = LocalDislikeStore.disliked()
        }
        likedBvids = LocalLikeStore.liked()
        note("like \(liked ? "on" : "off")")
        if liked { kickPrecache() }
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

    /// Records one on-device play: the local UserDefaults tally plus a
    /// fire-and-forget report so the server keeps the shared count. Neither
    /// may hold playback back, so both are best-effort — a failed report
    /// parks in the outbox and retries on the next flush.
    private func recordPlay(bvid: String) {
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
            if track.bvid != target.bvid { subtitleCues = [] }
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

    /// Fetches related videos for the queue tail, resolves their cids, and
    /// appends them as playable queue entries. Already-queued bvids and
    /// cid-less rows drop out; a failed fetch is inert (radio off at the
    /// queue end behaves like plain repeat off — playback just stops).
    func extendQueueWithRadio() async {
        guard isRadioOn, let source = queue.last,
              let url = BilibiliRelated.requestURL(bvid: source.bvid) else { return }
        guard let (data, response) = try? await URLSession.shared.data(for: Self.relatedRequest(url: url)),
              (response as? HTTPURLResponse)?.statusCode == 200 else {
            note("radio fetch failed")
            return
        }
        let queued = Set(queue.map(\.bvid))
        // The dislike gate (YTM's feedback on radios): disliked related
        // tracks never queue — the pure filter also pins the exclusion in
        // the core test layer.
        let parsed = BilibiliRelated.parse(data)
        let admitted = Set(PlaybackState.radioAdmissions(
            bvids: parsed.map(\.bvid), queued: queued, disliked: dislikedBvids))
        let candidates = parsed.filter { admitted.contains($0.bvid) }
        var fresh: [DemoTrack] = []
        for candidate in candidates.prefix(5) {
            guard let viewURL = BilibiliRelated.viewRequestURL(bvid: candidate.bvid),
                  let (viewData, viewResponse) = try? await URLSession.shared.data(for: Self.relatedRequest(url: viewURL)),
                  (viewResponse as? HTTPURLResponse)?.statusCode == 200,
                  let cid = BilibiliRelated.parseViewCid(viewData) else { continue }
            let sample = DemoTrack.bilibiliSample
            fresh.append(DemoTrack(
                title: candidate.title,
                artist: candidate.artist,
                album: "自动连播",
                artworkURL: URL(string: candidate.coverURL) ?? sample.artworkURL,
                lyrics: [],
                bilibiliURL: URL(string: "https://www.bilibili.com/video/\(candidate.bvid)")!,
                bvid: candidate.bvid,
                cid: cid,
                duration: Double(candidate.duration),
                playCount: 0,
                // Radio candidates come from bilibili's related list, not
                // the classified catalog — no badge until a real one exists.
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

    /// The related/view APIs reject uncoookied datacenter requests (-503) and
    /// rate-limit odd clients, so every request looks like a browser page and
    /// carries the persisted device cookie.
    private static func relatedRequest(url: URL) -> URLRequest {
        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        request.setValue("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36", forHTTPHeaderField: "User-Agent")
        request.setValue("https://www.bilibili.com", forHTTPHeaderField: "Referer")
        request.setValue("buvid3=\(LocalBuvidStore.ensure())", forHTTPHeaderField: "Cookie")
        return request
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
        let offset = playbackState.lyricOffset
        guard offset != 0 else { return "校准" }
        return String(format: "%+.1fs", offset)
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
            for extra in audioPlayer.items() where extra !== audioPlayer.currentItem {
                appendWatchers[ObjectIdentifier(extra)] = nil
                audioPlayer.remove(extra)
            }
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


@MainActor final class MusicCatalog {
    static let playsEndpoint = URL(string: "https://myfood.tuqingyu.xyz/api/music/plays")!
    private let endpoint = URL(string: "https://myfood.tuqingyu.xyz/api/music/tracks")!
    static let playlistsBackupEndpoint = URL(string: "https://myfood.tuqingyu.xyz/api/music/playlists/backup")!
    func load(note: @escaping (String) -> Void = { _ in }) async -> [DemoTrack] {
        var request = URLRequest(url: endpoint)
        request.timeoutInterval = 8
        guard let (data, response) = try? await URLSession.shared.data(for: request) else {
            note("catalog transport failed")
            return []
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? -1
        guard status == 200 else {
            note("catalog http \(status)")
            return []
        }
        guard let payload = try? JSONDecoder().decode(MusicCatalogResponse.self, from: data) else {
            note("catalog decode failed, bytes=\(data.count)")
            return []
        }
        note("catalog loaded \(payload.items.count)")
        return payload.items.map { $0.demoTrack() }
    }

    /// Calls Bilibili's playurl API directly from the device: the API rejects
    /// datacenter IPs, so the worker cannot resolve media on the app's behalf.
    /// Progressive MP4 (platform=html5) is tried first because AVPlayer plays
    /// it far more reliably than fMP4 DASH segments; DASH stays as fallback.
    /// `note` reports each attempt's outcome so a failing build can be
    /// diagnosed straight from the screen.
    func resolveStream(bvid: String, cid: UInt64, preferredVideoID: Int? = nil, preferredAudioID: Int? = nil, note: @escaping (String) -> Void = { _ in }) async -> BilibiliStream? {
        // A remembered quality choice can only come from the DASH payload's
        // tier list (the progressive request always serves 720P), so a
        // preference flips the order to DASH-first with progressive as the
        // last-resort fallback.
        let progressiveFirst = preferredVideoID == nil
        if progressiveFirst,
           let html5 = BilibiliStreamResolver.html5RequestURL(bvid: bvid, cid: cid),
           let stream = await playurl(html5, note: note), stream.audioURL != nil {
            return stream
        }
        if let dash = BilibiliStreamResolver.requestURL(bvid: bvid, cid: cid),
           let stream = await playurl(dash, preferredVideoID: preferredVideoID, preferredAudioID: preferredAudioID, note: note) {
            return stream
        }
        if !progressiveFirst,
           let html5 = BilibiliStreamResolver.html5RequestURL(bvid: bvid, cid: cid),
           let stream = await playurl(html5, note: note), stream.audioURL != nil {
            return stream
        }
        return nil
    }

    private func playurl(_ url: URL, preferredVideoID: Int? = nil, preferredAudioID: Int? = nil, note: @escaping (String) -> Void) async -> BilibiliStream? {
        var request = URLRequest(url: url)
        request.setValue("youtube-music-ios/1.0", forHTTPHeaderField: "User-Agent")
        request.setValue("https://www.bilibili.com/", forHTTPHeaderField: "Referer")
        guard let (data, response) = try? await URLSession.shared.data(for: request) else {
            note("playurl transport failed: \(url.query?.suffix(60) ?? "")")
            return nil
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 200, let stream = BilibiliStreamResolver.resolve(data, preferredVideoID: preferredVideoID, preferredAudioID: preferredAudioID) {
            note("playurl http=200 code=0 bytes=\(data.count)")
            return stream
        }
        let code = (try? JSONSerialization.jsonObject(with: data))
            .flatMap { ($0 as? [String: Any])?["code"] as? Int }
        note("playurl http=\(status) code=\(code.map(String.init) ?? "?") bytes=\(data.count)")
        return nil
    }

    /// Bilibili's danmaku archive for one cid. The list.so body arrives
    /// deflate-compressed with a declared Content-Encoding, so URLSession
    /// inflates it transparently and the parser only ever sees plain XML.
    /// Same failure doctrine as load: any transport/parse problem returns
    /// [] (an archive with zero comments is a legitimate result too) while
    /// `note` keeps the distinction on screen for diagnosis. A comment
    /// archive is static per video, so one per-session cache avoids
    /// re-fetching on every replay.
    private var danmakuCache: [UInt64: [Danmaku]] = [:]
    func loadDanmaku(cid: UInt64, note: @escaping (String) -> Void = { _ in }) async -> [Danmaku] {
        if let cached = danmakuCache[cid] { return cached }
        var components = URLComponents(string: "https://api.bilibili.com/x/v1/dm/list.so")
        components?.queryItems = [URLQueryItem(name: "oid", value: String(cid))]
        guard let url = components?.url else { return [] }
        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        request.setValue("youtube-music-ios/1.0", forHTTPHeaderField: "User-Agent")
        request.setValue("https://www.bilibili.com/", forHTTPHeaderField: "Referer")
        guard let (data, response) = try? await URLSession.shared.data(for: request) else {
            note("danmaku transport failed")
            return []
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else { return [] }
        let parsed = DanmakuParser.parse(data)
        danmakuCache[cid] = parsed
        note("danmaku http=\(status) count=\(parsed.count)")
        return parsed
    }

    /// feat 57 CC 字幕: delegates to the direct client's signed → unsigned
    /// double leg (YTM parity: captions ride the player report). An archive
    /// with no CC or any failure returns [] — silent emptiness is the
    /// legitimate state — while `note` keeps the distinction for diagnosis.
    func loadSubtitles(bvid: String, note: @escaping (String) -> Void = { _ in }) async -> [SubtitleCue] {
        do {
            let cues = try await BiliDirectClient.shared.subtitles(bvid: bvid, cid: 0)
            if cues.isEmpty {
                note("subtitles archive empty")
            } else {
                note("subtitles count=\(cues.count)")
            }
            return PlaybackState.sanitizedSubtitles(cues)
        } catch {
            note("subtitles failed \(String(describing: error))")
            return []
        }
    }

    /// Uploads one backup text to the worker's playlist backup route (the
    /// token rides the x-backup-token header, the payload as JSON body).
    /// Same failure doctrine as load: nil on any transport/status/decode
    /// problem with `note` carrying the distinction for the screen.
    func uploadBackup(token: String, payload: String, note: @escaping (String) -> Void = { _ in }) async -> PlaylistCloudBackup.UploadResult? {
        guard let body = PlaylistCloudBackup.uploadBody(payload: payload) else {
            note("backup upload body failed")
            return nil
        }
        var request = URLRequest(url: MusicCatalog.playlistsBackupEndpoint)
        request.timeoutInterval = 8
        request.httpMethod = "POST"
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(token, forHTTPHeaderField: "x-backup-token")
        guard let (data, response) = try? await URLSession.shared.data(for: request) else {
            note("backup upload transport failed")
            return nil
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? -1
        guard status == 200, let result = PlaylistCloudBackup.uploadResult(from: data) else {
            note("backup upload http=\(status) bytes=\(data.count)")
            return nil
        }
        note("backup uploaded lists=\(result.lists) tracks=\(result.tracks)")
        return result
    }

    /// Fetches the stored backup text. notFound is the worker's 404 — the
    /// token has no cloud copy yet, a legitimate first-run state the UI
    /// words differently from a transport failure.
    enum BackupRestoreOutcome {
        case stored(PlaylistCloudBackup.StoredBackup)
        case notFound
        case failed
    }

    func restoreBackup(token: String, note: @escaping (String) -> Void = { _ in }) async -> BackupRestoreOutcome {
        var request = URLRequest(url: MusicCatalog.playlistsBackupEndpoint)
        request.timeoutInterval = 8
        request.setValue(token, forHTTPHeaderField: "x-backup-token")
        guard let (data, response) = try? await URLSession.shared.data(for: request) else {
            note("backup restore transport failed")
            return .failed
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? -1
        if status == 404 {
            note("backup restore: 云端还没有备份")
            return .notFound
        }
        guard status == 200, let stored = PlaylistCloudBackup.storedBackup(from: data) else {
            note("backup restore http=\(status)")
            return .failed
        }
        note("backup restore http=200 bytes=\(data.count)")
        return .stored(stored)
    }
}
/// internal (not file-private): ShareCard.swift's card gradient reuses
/// the same brand color source of truth as the player page.
///
/// Two-layer color contract (feat 36): surface/muted/background are the
/// BRAND-DARK layer, valid only on views with an explicit brand root
/// (player page, LyricsView, RecapSheet, video layer). Sheet chrome uses
/// semantic colors instead — .primary/.secondary text, .quaternary
/// fills, Color.primary.opacity fills — so preferredColorScheme can
/// repaint those sheets in light mode.
enum PlayerStyle {
    /// Brand background channels kept separate so thematicBackground can mix
    /// numerically — Color.red is the system named color, not a component.
    private static let brandChannels = (red: 0.16, green: 0.035, blue: 0.04)
    static let background = Color(red: brandChannels.red, green: brandChannels.green, blue: brandChannels.blue)
    static let surface = Color.white.opacity(0.12)
    static let muted = Color.white.opacity(0.68)
    // Matches the margins Apple Music uses on iPhone; oversized paddings made
    // the player spill past one screen on real devices.
    static let sidePadding: CGFloat = 24

    /// The fixed brand red blended toward the artwork's average color: 70%
    /// brand keeps the player dark and legible, the 30% art tint makes each
    /// track carry its own mood without washing out the white text.
    static func thematicBackground(from average: UIColor) -> Color {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        average.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        func blend(_ channel: CGFloat, brand: CGFloat) -> Double {
            0.7 * Double(brand) + 0.3 * Double(channel)
        }
        return Color(
            red: blend(red, brand: brandChannels.red),
            green: blend(green, brand: brandChannels.green),
            blue: blend(blue, brand: brandChannels.blue)
        )
    }

    /// feat 50 封面主色渐变: the sampled hex turns into the gradient's top
    /// stop. A mangled hex falls back to the brand background so the gradient
    /// never renders from a garbage channel.
    static func dominantColor(_ hex: String) -> Color {
        guard hex.count == 7, hex.hasPrefix("#"),
              let value = UInt32(hex.dropFirst(), radix: 16) else {
            return background
        }
        return Color(
            red: Double((value >> 16) & 0xff) / 255,
            green: Double((value >> 8) & 0xff) / 255,
            blue: Double(value & 0xff) / 255
        )
    }
}

struct MusicHomeView: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    // 外观 menu row: the ✓ marker mirrors player.appearance, and taps go
    // through setAppearance (persist + re-tint) like every other setting.
    // (The first @AppStorage mirror version kept the ✓ honest but couldn't
    // re-tint the mounted player surface — see AppColorSchemeModifier.)

    /// Stage size for the video/cover square. Portrait keeps the Apple
    /// Music capped square; landscape video (the rotation round's payoff)
    /// widens to a full-width 16:9 stage bounded by the height left under
    /// the chrome, so the sideways screen becomes the player instead of a
    /// letterboxed square with dead space. iPad stays regular-sized in
    /// both orientations and keeps the cap.
    private func stageSize(_ proxy: GeometryProxy) -> CGSize {
        guard verticalSizeClass == .compact else {
            let side = min(proxy.size.width - 48, 420)
            return CGSize(width: side, height: side)
        }
        let width = min(proxy.size.width - 48, (proxy.size.height - 240) * 16 / 9)
        return CGSize(width: width, height: width * 9 / 16)
    }

    /// 20-radio-start 的 probe 本体：从 body 的 harness 闭包里抽出来，
    /// 否则整条 async 推断链压进 body 会让 type-checker 爆炸
    /// （2823 failed to produce diagnostic, CI 47562661459）。
    private func runRadioStartProbe() async {
        guard let bvid = player.recentBvids.first,
              let track = player.queue.first(where: { $0.bvid == bvid }) else {
            print("HARNESS radioStartProbe probe: no recent queue match, skip"); fflush(stdout)
            return
        }
        let historyAt = LocalPlayHistory.all()[bvid]
        let historyTitle = LocalPlayHistory.title(for: bvid)
        let historyPic = LocalPlayHistory.pic(for: bvid)
        print("HARNESS radioStartProbe probe: before[bvid=\(bvid) seeded=\(LocalRadioSeeds.isSeeded(bvid)) historyAt=\(historyAt.map { String($0) } ?? "nil")]"); fflush(stdout)
        player.toggleRadioSeed(bvid: bvid, title: track.title)
        player.note("radio start probe \(bvid)")
        await player.startSearchResultRadio(
            BiliSearchItem(bvid: bvid, title: track.title, author: "",
                           durationSeconds: 0, pic: nil, play: 0),
            album: "电台")
        print("HARNESS radioStartProbe probe: afterStart[queue=\(player.queue.count) radioOn=\(player.isRadioOn) head=\(player.queue.first?.bvid ?? "nil")]"); fflush(stdout)
        player.note("radio started q=\(player.queue.count) on=\(player.isRadioOn)")
        player.removeRadioSeed(bvid: bvid)
        player.removePlayHistory(bvid: bvid)
        if let historyAt {
            player.restorePlayHistory(bvid: bvid, at: Date(timeIntervalSince1970: historyAt), title: historyTitle, pic: historyPic)
        }
        player.setRadio(on: false)
        print("HARNESS radioStartProbe probe: restored[seeded=\(LocalRadioSeeds.isSeeded(bvid)) historyCount=\(LocalPlayHistory.all().count) radioOn=\(player.isRadioOn)]"); fflush(stdout)
        player.note("radio probe restored seeded=\(LocalRadioSeeds.isSeeded(bvid))")
    }

    /// 21-radio-ui 的 probe 本体：电台接管链与 20 同源，但**开着跨过
    /// 取证窗口**——标题区「电台播放中」badge 与曲库行「播放中」标记
    /// 都要求截图冻结在 radio on 状态，而 19/20 的还原-后截图拍不到。
    /// 时序自驱：取证 → writeMarker(21)（runner 截图 radio on）→
    /// waitForAck → 净零还原（20 同契约：种子移出 + 原时间戳回写 +
    /// radio 关回；playCounts +1 真实计数不还原）。本体抽离 body 同
    /// 20 的悬崖契约。
    private func runRadioUIProbe() async {
        guard let bvid = player.recentBvids.first,
              let track = player.queue.first(where: { $0.bvid == bvid }) else {
            print("HARNESS radioUIProbe probe: no recent queue match, skip"); fflush(stdout)
            return
        }
        let historyAt = LocalPlayHistory.all()[bvid]
        let historyTitle = LocalPlayHistory.title(for: bvid)
        let historyPic = LocalPlayHistory.pic(for: bvid)
        print("HARNESS radioUIProbe probe: before[seeded=\(LocalRadioSeeds.isSeeded(bvid)) historyAt=\(historyAt.map { String($0) } ?? "nil")]"); fflush(stdout)
        player.toggleRadioSeed(bvid: bvid, title: track.title)
        player.note("radio ui on \(bvid)")
        await player.startSearchResultRadio(
            BiliSearchItem(bvid: bvid, title: track.title, author: "",
                           durationSeconds: 0, pic: nil, play: 0),
            album: "电台")
        print("HARNESS radioUIProbe probe: on[queue=\(player.queue.count) radioOn=\(player.isRadioOn) head=\(player.queue.first?.bvid ?? "nil")]"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "21-radio-ui")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("21-radio-ui") { cont.resume() }
        }
        player.removeRadioSeed(bvid: bvid)
        player.removePlayHistory(bvid: bvid)
        if let historyAt {
            player.restorePlayHistory(bvid: bvid, at: Date(timeIntervalSince1970: historyAt), title: historyTitle, pic: historyPic)
        }
        player.setRadio(on: false)
        print("HARNESS radioUIProbe probe: restored[seeded=\(LocalRadioSeeds.isSeeded(bvid)) radioOn=\(player.isRadioOn)]"); fflush(stdout)
        player.note("radio ui restored")
    }

    /// 22-lyrics-immersive 的 probe 本体：种入演练键 → 切回队列头样例曲
    /// （21 的 radio 演练把当前播放留在电台候选上，而电台/搜索 track 都是
    /// lyrics: []——沉浸行视图只在自带 LRC 的样例曲上可见）→ presentLyrics
    /// 呈现 sheet（onAppear 消费键进入沉浸态）→ 自驱 marker（沉浸表面必须
    /// 跨过截图窗口——键还原后 onAppear 已消费、重开退回普通模式，还原-后
    /// 截图拍不到）→ ack → 净零还原（键移出，覆盖呈现失败不消费的跨轮泄
    /// 漏；sheet 留至 finish 进程终止，链尾无后续呈现）。时序沿用 03 的
    /// 2.5s 呈现 settle；切头走 harnessShowSampleHead 的纯同步侧（47609266479
    /// 铁证: play 的流 mount 在 CI 门禁下 item failed → failureAdvance 连跳
    /// 出样例曲），歌词是 track 上的同步属性，呈现即有词。本体抽离 body 同
    /// 20/21 的悬崖契约。
    private func runLyricsImmersiveProbe() async {
        LyricScale.LyricsImmersiveSeed.plant(true)
        print("HARNESS lyricsImmersiveProbe probe: planted"); fflush(stdout)
        // 队列头也不可靠：前面的搜索/电台演练让 index 0 停在 lyrics:[] 的
        // 搜索结果上（47603161461 铁证 TRÍ KHÔN lyrics=0）。直接把自带 LRC
        // 的样例曲塞回队列头再播——队列无需净零还原（23 的 probe 恰恰从
        // 活队列种回顾数据），但歌词 sheet 必须收起：23 会在它之上再呈现
        // 回顾 sheet，叠层呈现会让截图面混入歌词残留。
        print("HARNESS lyricsImmersiveProbe probe: player=\(ObjectIdentifier(player))"); fflush(stdout)
        player.harnessShowSampleHead()
        print("HARNESS lyricsImmersiveProbe probe: reset head track=\(player.track.title) lyrics=\(player.track.lyrics.count)"); fflush(stdout)
        player.harnessPresentLyrics()
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        print("HARNESS lyricsImmersiveProbe probe: sheet settle elapsed, seeding consumed by onAppear"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "22-lyrics-immersive")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("22-lyrics-immersive") { cont.resume() }
        }
        LyricScale.LyricsImmersiveSeed.clear()
        // 收起歌词 sheet，把呈现面还给播放器：23 的回顾 sheet 从这里
        // 之后约 15-18s 才呈现，dismissal 动画早已结束，无呈现竞态。
        player.isLyricsPresented = false
        print("HARNESS lyricsImmersiveProbe probe: restored seed exists=\(UserDefaults.standard.object(forKey: LyricScale.LyricsImmersiveSeed.key) != nil)"); fflush(stdout)
        player.note("lyrics immersive probe restored")
    }

    /// 23-recap: self-driven probe on the recap sheet (YouTube Music's
    /// Recap). Seeds the play tally and history with queue-resolvable
    /// bvids (so the rows render real titles, artists and durations, and
    /// the minutes card counts up), presents the sheet, writes its own
    /// marker so the capture freezes the seeded sheet, polls the ack, then
    /// restores both stores net-zero. Same no-reactivation sheet contract
    /// as 03/14/15: presenting after an in-flight re-activation would tear
    /// the sheet's composited surface (865df98), so the runner never
    /// re-launches for this round and the probe owns its marker window.
    func runRecapProbe() async {
        print("HARNESS recapProbe probe: seeding tally + history from queue"); fflush(stdout)
        let defaults = UserDefaults.standard
        let oldTally = defaults.object(forKey: LocalPlayCounter.storageKey)
        let oldHistory = defaults.object(forKey: LocalPlayHistory.storageKey)
        let oldCounts = player.playCounts
        let oldLocal = player.localPlayCounts
        let oldRecent = player.recentBvids
        // Seed the tally from the live queue: 12/5/2 plays across up to
        // three distinct queued bvids. Queue-resolvable ids keep every
        // card meaningful — titles resolve, durations count into the
        // minutes estimate (12*duration + 5*duration + 2*duration > 0),
        // and nothing here depends on which tracks the runner's network
        // legs left in the queue. Stores and their private(set) mirrors
        // both go through the model's test-only entries — the view cannot
        // assign the mirrors directly, and store writes must land through
        // the same paths recordPlay maintains.
        let seedBvids = Array(Dictionary(player.queue.map { ($0.bvid, true) }, uniquingKeysWith: { first, _ in first }).keys).sorted().prefix(3)
        guard !seedBvids.isEmpty else {
            print("HARNESS recapProbe probe: empty queue, aborting seed"); fflush(stdout)
            return
        }
        let seedCounts: [Int] = [12, 5, 2]
        var tally: [String: Int] = [:]
        for (index, bvid) in seedBvids.enumerated() {
            tally[bvid] = seedCounts[index]
        }
        // History stamps: today, yesterday, three days back — three
        // distinct calendar days inside the 7-day activity window.
        let now = Date()
        var history: [String: Double] = [:]
        for (index, bvid) in seedBvids.enumerated() {
            history[bvid] = now.addingTimeInterval(Double(index) * -86400).timeIntervalSince1970
        }
        player.harnessSeedRecap(tally: tally, history: history)
        print("HARNESS recapProbe probe: seeded \(tally.count) tracks total=\(player.listenStatsTotal) minutes=\(player.listenStatsMinutes)"); fflush(stdout)
        // Present over the foreground player and freeze the seeded sheet.
        player.isRecapPresented = true
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        print("HARNESS recapProbe probe: sheet settle elapsed, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "23-recap")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("23-recap") { cont.resume() }
        }
        player.isRecapPresented = false
        // Net-zero restore of both stores plus the captured mirror
        // snapshot, all through the model's test-only entry, so the probe
        // leaves zero residue on either layer.
        player.harnessRestoreRecap(storedTally: oldTally, storedHistory: oldHistory,
                                   mirrorCounts: oldCounts, mirrorLocal: oldLocal, mirrorRecent: oldRecent)
        print("HARNESS recapProbe probe: restored tally exists=\(defaults.object(forKey: LocalPlayCounter.storageKey) != nil) history exists=\(defaults.object(forKey: LocalPlayHistory.storageKey) != nil)"); fflush(stdout)
        player.note("recap probe restored")
    }

    /// 24-recap-share: probe self-driven — re-seeds the same recap data,
    /// presents the recap sheet, then flips the share-card flag so the
    /// RecapSheet's own share entry presents the rendered card over it,
    /// writes the now- marker itself (the capture freezes the share-card
    /// surface), polls the ack, then dismisses the share sheet, the recap
    /// sheet, and restores both stores net-zero. The seed reuses
    /// runRecapProbe's queue-resolved ids so titles/durations resolve; no
    /// network legs run here (rendering reads local mirrors only), so 20s
    /// is the outer deadline before the result write.
    func runRecapShareProbe() async {
        print("HARNESS recapShareProbe probe: seeding tally + history from queue"); fflush(stdout)
        let defaults = UserDefaults.standard
        let oldTally = defaults.object(forKey: LocalPlayCounter.storageKey)
        let oldHistory = defaults.object(forKey: LocalPlayHistory.storageKey)
        let oldCounts = player.playCounts
        let oldLocal = player.localPlayCounts
        let oldRecent = player.recentBvids
        let seedBvids = Array(Dictionary(player.queue.map { ($0.bvid, true) }, uniquingKeysWith: { first, _ in first }).keys).sorted().prefix(3)
        guard !seedBvids.isEmpty else {
            print("HARNESS recapShareProbe probe: empty queue, aborting seed"); fflush(stdout)
            return
        }
        let seedCounts: [Int] = [12, 5, 2]
        var tally: [String: Int] = [:]
        for (index, bvid) in seedBvids.enumerated() {
            tally[bvid] = seedCounts[index]
        }
        let now = Date()
        var history: [String: Double] = [:]
        for (index, bvid) in seedBvids.enumerated() {
            history[bvid] = now.addingTimeInterval(Double(index) * -86400).timeIntervalSince1970
        }
        player.harnessSeedRecap(tally: tally, history: history)
        print("HARNESS recapShareProbe probe: seeded \(tally.count) tracks total=\(player.listenStatsTotal) minutes=\(player.listenStatsMinutes) top=\(player.listenStatsTopRows.count)"); fflush(stdout)
        // Present the recap sheet first, then its own share entry over it
        // — the user path the toolbar button drives (isRecapSharePresented).
        player.isRecapPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.isRecapSharePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS recapShareProbe probe: share sheet settle elapsed, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "24-recap-share")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("24-recap-share") { cont.resume() }
        }
        // Dismiss in presentation order (share over recap) before the
        // restore, so the seeded sheet is never up while its data reverts.
        player.isRecapSharePresented = false
        player.isRecapPresented = false
        player.harnessRestoreRecap(storedTally: oldTally, storedHistory: oldHistory,
                                   mirrorCounts: oldCounts, mirrorLocal: oldLocal, mirrorRecent: oldRecent)
        print("HARNESS recapShareProbe probe: restored tally exists=\(defaults.object(forKey: LocalPlayCounter.storageKey) != nil) history exists=\(defaults.object(forKey: LocalPlayHistory.storageKey) != nil)"); fflush(stdout)
        player.note("recap share probe restored")
    }

    /// 25-supermix: probe self-driven — seeds a like and a play tally
    /// from the live queue through the same stores the UI reads, opens
    /// the search sheet whose empty-query head shows the SupermixRow,
    /// writes the now- marker itself so the capture freezes the seeded
    /// row, polls the ack, then closes the sheet and restores the like
    /// + tally net-zero inside the probe (a like is its own inverse —
    /// toggle only if the seed added it; the tally reverts from the
    /// saved pre-state). No network legs run here, so 20s is the outer
    /// deadline before the result write.
    func runSupermixProbe() async {
        let defaults = UserDefaults.standard
        let likedBvid = player.queue.first?.bvid ?? ""
        let tallyBvid = player.queue.count > 1 ? player.queue[1].bvid : likedBvid
        guard !likedBvid.isEmpty else {
            print("HARNESS supermixProbe probe: empty queue, aborting seed"); fflush(stdout)
            return
        }
        let wasLiked = player.likedBvids.contains(likedBvid)
        let oldTally = defaults.object(forKey: LocalPlayCounter.storageKey)
        let oldCounts = player.playCounts
        let oldLocal = player.localPlayCounts
        print("HARNESS supermixProbe probe: pre-state wasLiked=\(wasLiked) tally key=\(oldTally != nil) queue=\(player.queue.count)"); fflush(stdout)
        player.harnessSeedSupermix(likedBvid: likedBvid, tallyBvid: tallyBvid, tallyCount: 7)
        print("HARNESS supermixProbe probe: seeded liked=\(likedBvid) tally=\(tallyBvid)x7 pool=\(player.supermixBvids.count) rolls=\(player.supermixRolls)"); fflush(stdout)
        // 换一批 without UI: the roll counter bumps and the pool stays
        // non-empty — the model path SupermixRow's context menu drives.
        player.rerollSupermix()
        print("HARNESS supermixProbe probe: rerolled rolls=\(player.supermixRolls) pool=\(player.supermixBvids.count)"); fflush(stdout)
        player.isSearchPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS supermixProbe probe: search sheet settle elapsed, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "25-supermix")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("25-supermix") { cont.resume() }
        }
        player.isSearchPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        // Net-zero restore: the tally reverts from the saved pre-state in
        // the store first, then the mirrors revert through the model's
        // harness method — the view cannot write the private(set) mirrors
        // directly (CI 47618376981).
        if let oldTally { defaults.set(oldTally, forKey: LocalPlayCounter.storageKey) }
        else { defaults.removeObject(forKey: LocalPlayCounter.storageKey) }
        player.harnessRestoreSupermix(likedBvid: likedBvid, wasLiked: wasLiked,
                                      mirrorCounts: oldCounts, mirrorLocal: oldLocal)
        print("HARNESS supermixProbe probe: restored liked contains=\(player.likedBvids.contains(likedBvid)) tally key=\(defaults.object(forKey: LocalPlayCounter.storageKey) != nil) rolls=\(player.supermixRolls)"); fflush(stdout)
        player.note("supermix probe restored")
    }

    /// 26-history-page: probe self-driven — seeds the play-history store
    /// with forged timestamps across the 今天/昨天/本周 buckets (from the
    /// live queue so titles resolve), opens the library sheet then the
    /// History page over it (the user path the library's 播放历史 row
    /// drives), writes the now- marker itself so the capture freezes the
    /// seeded page, polls the ack, then dismisses in presentation order
    /// and restores the store net-zero through the model's harness method.
    /// No network legs run here, so 20s is the outer deadline before the
    /// result write.
    func runHistoryPageProbe() async {
        print("HARNESS historyPageProbe probe: seeding history from queue"); fflush(stdout)
        let defaults = UserDefaults.standard
        let oldHistory = defaults.object(forKey: LocalPlayHistory.storageKey)
        let oldPics = defaults.object(forKey: LocalPlayHistory.picsKey)
        let oldRecent = player.recentBvids
        let seedBvids = Array(Dictionary(player.queue.map { ($0.bvid, true) }, uniquingKeysWith: { first, _ in first }).keys).sorted().prefix(4)
        guard seedBvids.count >= 2 else {
            print("HARNESS historyPageProbe probe: queue too small, aborting seed"); fflush(stdout)
            return
        }
        let now = Date()
        let offsets: [TimeInterval] = [0, -3600, -86400 - 3600, -3 * 86400]
        var entries: [String: Double] = [:]
        for (index, bvid) in seedBvids.enumerated() {
            entries[bvid] = now.addingTimeInterval(offsets[index]).timeIntervalSince1970
        }
        // One queue-orphan entry with a record-time snapshot title AND
        // cover, so the capture freezes the 快照 branch of historyRow too —
        // the stored title/pic a track keeps after leaving the queue
        // (feature 28/29/30). The bvid must stay OFF the queue: BV1d6Et6WE8E
        // is the sample track's own id, and seeding it here only overwrote
        // that queue row's timestamp — historyRow kept resolving the entry
        // through the queue and the snapshot branch never rendered.
        entries["BV1FT30Orphan0"] = now.addingTimeInterval(-2 * 86400).timeIntervalSince1970
        LocalPlayHistory.saveTitle("历史快照样例", for: "BV1FT30Orphan0")
        LocalPlayHistory.savePic("https://images.unsplash.com/photo-1519608487953-e999c86e7455?w=1200&q=80", for: "BV1FT30Orphan0")
        player.harnessSeedHistoryPage(entries: entries)
        let buckets = LocalPlayHistory.groups(from: player.historyTally())
        print("HARNESS historyPageProbe probe: seeded \(entries.count) entries buckets=\(buckets.map(\.label))"); fflush(stdout)
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.isHistoryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS historyPageProbe probe: history page settle elapsed, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "26-history-page")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("26-history-page") { cont.resume() }
        }
        // Dismiss in presentation order (history over library) before the
        // restore, so the seeded page is never up while its store reverts.
        player.isHistoryPresented = false
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessRestoreHistoryPage(storedHistory: oldHistory, storedPics: oldPics, mirrorRecent: oldRecent)
        print("HARNESS historyPageProbe probe: restored history exists=\(defaults.object(forKey: LocalPlayHistory.storageKey) != nil) recent=\(player.recentBvids.count)"); fflush(stdout)
        player.note("history page probe restored")
    }

    /// 27-search-history: probe self-driven — saves two recent-search terms
    /// into the store the search sheets read at init, presents the search
    /// sheet whose empty-query head freezes the 最近搜索 rows with their
    /// per-row ✕ buttons (feature 31), polls the ack, then closes the
    /// sheet and restores the store net-zero from the saved pre-state
    /// (the earlier search steps leave real terms behind, so the restore
    /// must put them back verbatim). No network legs run in the probe
    /// body, so 20s is the outer deadline before the result write.
    func runSearchHistoryProbe() async {
        let defaults = UserDefaults.standard
        let oldHistory = defaults.object(forKey: LocalSearchHistory.storageKey)
        print("HARNESS searchHistoryProbe probe: pre-state terms=\(LocalSearchHistory.all().count)"); fflush(stdout)
        LocalSearchHistory.save(["周杰伦 晴天", "陈奕迅 十年"])
        player.isSearchPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS searchHistoryProbe probe: search sheet settle elapsed, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "27-search-history")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("27-search-history") { cont.resume() }
        }
        player.isSearchPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        if let oldHistory { defaults.set(oldHistory, forKey: LocalSearchHistory.storageKey) }
        else { defaults.removeObject(forKey: LocalSearchHistory.storageKey) }
        print("HARNESS searchHistoryProbe probe: restored terms=\(LocalSearchHistory.all().count)"); fflush(stdout)
        player.note("search history probe restored")
    }

    /// 28-history-search: probe self-driven — arms the query string the
    /// History page's onAppear reads into its local search field (the
    /// 06-queue-filter pattern — the probe can't type into the presented
    /// sheet), so the capture freezes YTM's flat 结果 list instead of the
    /// bucketed mode: the search field holding the query, the matching
    /// rows, the bucket headers gone. Seeding mirrors 26 (bucketed
    /// history from the queue + the orphan snapshot row, so the filter
    /// must see the stored snapshot title too — the query 快照 matches
    /// only that row), polls the ack, then restores net-zero and clears
    /// the query flag. No network legs, 20s outer window.
    func runHistorySearchProbe() async {
        print("HARNESS historySearchProbe probe: seeding history from queue"); fflush(stdout)
        let defaults = UserDefaults.standard
        let oldHistory = defaults.object(forKey: LocalPlayHistory.storageKey)
        let oldPics = defaults.object(forKey: LocalPlayHistory.picsKey)
        let oldRecent = player.recentBvids
        let seedBvids = Array(Dictionary(player.queue.map { ($0.bvid, true) }, uniquingKeysWith: { first, _ in first }).keys).sorted().prefix(4)
        guard seedBvids.count >= 2 else {
            print("HARNESS historySearchProbe probe: queue too small, aborting seed"); fflush(stdout)
            return
        }
        let now = Date()
        let offsets: [TimeInterval] = [0, -3600, -86400 - 3600, -3 * 86400]
        var entries: [String: Double] = [:]
        for (index, bvid) in seedBvids.enumerated() {
            entries[bvid] = now.addingTimeInterval(offsets[index]).timeIntervalSince1970
        }
        entries["BV1FT30Orphan0"] = now.addingTimeInterval(-2 * 86400).timeIntervalSince1970
        LocalPlayHistory.saveTitle("历史快照样例", for: "BV1FT30Orphan0")
        LocalPlayHistory.savePic("https://images.unsplash.com/photo-1519608487953-e999c86e7455?w=1200&q=80", for: "BV1FT30Orphan0")
        player.harnessSeedHistoryPage(entries: entries)
        player.harnessHistorySearchQuery = "快照"
        print("HARNESS historySearchProbe probe: seeded \(entries.count) entries, query armed"); fflush(stdout)
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.isHistoryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS historySearchProbe probe: history page settle elapsed, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "28-history-search")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("28-history-search") { cont.resume() }
        }
        // Dismiss in presentation order (history over library) before the
        // restore, so the seeded page is never up while its store reverts.
        player.isHistoryPresented = false
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessRestoreHistoryPage(storedHistory: oldHistory, storedPics: oldPics, mirrorRecent: oldRecent)
        player.harnessHistorySearchQuery = nil
        print("HARNESS historySearchProbe probe: restored history exists=\(defaults.object(forKey: LocalPlayHistory.storageKey) != nil) query=\(player.harnessHistorySearchQuery ?? "nil")"); fflush(stdout)
        player.note("history search probe restored")
    }

    /// 29-history-artist: probe self-driven — the artist arm of the
    /// History search (feature 33). Seeds the same bucketed history as 28
    /// (queue rows + the orphan snapshot row), but arms the query with one
    /// seeded queue row's artist, so the capture freezes the flat 结果
    /// list holding exactly that row: the artist matched it, while the
    /// orphan (whose snapshot carries no artist) stays hidden. Polls the
    /// ack, then restores net-zero and clears the query flag. No network
    /// legs, 20s outer window.
    func runHistoryArtistProbe() async {
        print("HARNESS historyArtistProbe probe: seeding history from queue"); fflush(stdout)
        let defaults = UserDefaults.standard
        let oldHistory = defaults.object(forKey: LocalPlayHistory.storageKey)
        let oldPics = defaults.object(forKey: LocalPlayHistory.picsKey)
        let oldRecent = player.recentBvids
        let seedBvids = Array(Dictionary(player.queue.map { ($0.bvid, true) }, uniquingKeysWith: { first, _ in first }).keys).sorted().prefix(4)
        guard seedBvids.count >= 2 else {
            print("HARNESS historyArtistProbe probe: queue too small, aborting seed"); fflush(stdout)
            return
        }
        let seedArtist = player.queue.first { $0.bvid == seedBvids.first }?.artist ?? ""
        guard !seedArtist.isEmpty else {
            print("HARNESS historyArtistProbe probe: seed artist empty, aborting"); fflush(stdout)
            return
        }
        let now = Date()
        let offsets: [TimeInterval] = [0, -3600, -86400 - 3600, -3 * 86400]
        var entries: [String: Double] = [:]
        for (index, bvid) in seedBvids.enumerated() {
            entries[bvid] = now.addingTimeInterval(offsets[index]).timeIntervalSince1970
        }
        entries["BV1FT30Orphan0"] = now.addingTimeInterval(-2 * 86400).timeIntervalSince1970
        LocalPlayHistory.saveTitle("历史快照样例", for: "BV1FT30Orphan0")
        LocalPlayHistory.savePic("https://images.unsplash.com/photo-1519608487953-e999c86e7455?w=1200&q=80", for: "BV1FT30Orphan0")
        player.harnessSeedHistoryPage(entries: entries)
        player.harnessHistorySearchQuery = seedArtist
        print("HARNESS historyArtistProbe probe: seeded \(entries.count) entries, query armed to artist=\(seedArtist)"); fflush(stdout)
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.isHistoryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS historyArtistProbe probe: history page settle elapsed, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "29-history-artist")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("29-history-artist") { cont.resume() }
        }
        // Dismiss in presentation order (history over library) before the
        // restore, so the seeded page is never up while its store reverts.
        player.isHistoryPresented = false
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessRestoreHistoryPage(storedHistory: oldHistory, storedPics: oldPics, mirrorRecent: oldRecent)
        player.harnessHistorySearchQuery = nil
        print("HARNESS historyArtistProbe probe: restored history exists=\(defaults.object(forKey: LocalPlayHistory.storageKey) != nil) query=\(player.harnessHistorySearchQuery ?? "nil")"); fflush(stdout)
        player.note("history artist probe restored")
    }

    // 30-scheme: 外观切换的净零探测——setAppearance 存浅色（模型驱动重着色,
    // 34 的 @AppStorage 版在已挂载面上失活, 30 截图冻在深色）→ probe 内自驱
    // marker, ack 后把 tag 原样写回并把 player.appearance 拨回同款（nil 即
    // 移除, 存储净零, 后续快照保持 dark 基线）; 本体无网络腿无导航, 20s 外窗
    // 足够。浅色是否真的落到像素上由截图目检裁决, 这里先钉模型态。
    func runColorSchemeProbe() async {
        print("HARNESS colorSchemeProbe probe: saving old tag, flipping to light"); fflush(stdout)
        let oldTag = UserDefaults.standard.string(forKey: LocalColorSchemeStore.storageKey)
        player.setAppearance(.light)
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        // feat 36: the tag alone is not the acceptance — the chrome sheet
        // must REPAINT. Present the queue sheet while light is live so the
        // capture freezes its light surface (the same sheet 04 freezes in
        // the default dark).
        print("HARNESS colorSchemeProbe probe: light settled model=\(player.appearance.label) tag=\(UserDefaults.standard.string(forKey: LocalColorSchemeStore.storageKey) ?? "nil"), presenting queue sheet"); fflush(stdout)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        print("HARNESS colorSchemeProbe probe: queue sheet presented, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "30-scheme")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("30-scheme") { cont.resume() }
        }
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        if let oldTag {
            UserDefaults.standard.set(oldTag, forKey: LocalColorSchemeStore.storageKey)
        } else {
            UserDefaults.standard.removeObject(forKey: LocalColorSchemeStore.storageKey)
        }
        player.appearance = LocalColorSchemeStore.option(fromTag: oldTag ?? "")
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS colorSchemeProbe probe: restored tag=\(UserDefaults.standard.string(forKey: LocalColorSchemeStore.storageKey) ?? "nil") model=\(player.appearance.label)"); fflush(stdout)
        player.note("scheme probe restored")
    }

    // 31-playlist-select: 歌单多选的净零探测——saveQueueAsPlaylist 种"多选演练"
    // (队列本尊, 碰不到存储里的既有歌单), drill 键让 PlaylistDetailView 的
    // onAppear 直接进入多选并勾前两行 (31 截图冻结 勾圈+批量 pills+已选 2
    // 工具栏), ack 后按 batchQueueIndices 投影走 removePlaylistTracks (纯
    // 存储写, 队列不动) 并删除演练歌单; 本体无网络腿, 20s 外窗足够。
    func runPlaylistSelectProbe() async {
        let seedName = "多选演练"
        print("HARNESS playlistSelectProbe probe: arming drill, seeding playlist"); fflush(stdout)
        player.harnessPlaylistSelectDrill = true
        player.harnessPlaylistDetailName = seedName
        player.saveQueueAsPlaylist(named: seedName)
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        print("HARNESS playlistSelectProbe probe: playlist \(seedName) rows=\(player.playlistIndices(name: seedName).count), presenting detail"); fflush(stdout)
        player.isPlaylistDetailHarnessPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        print("HARNESS playlistSelectProbe probe: detail presented drill=\(player.harnessPlaylistSelectDrill), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "31-playlist-select")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("31-playlist-select") { cont.resume() }
        }
        let indices = player.playlistIndices(name: seedName)
        let rows = indices.map { index in
            (index: index, title: player.queue[index].title, artist: player.queue[index].artist, duration: player.queue[index].duration)
        }
        let checked = Set(indices.prefix(2))
        let removed = player.removePlaylistTracks(name: seedName, indices: PlaybackState.batchQueueIndices(rows: rows, selected: checked))
        player.isPlaylistDetailHarnessPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.deletePlaylist(seedName)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS playlistSelectProbe probe: removed=\(removed) expected=2, playlist deleted, drill=\(player.harnessPlaylistSelectDrill)"); fflush(stdout)
        player.note("select probe restored")
    }

    // 60-library-multiselect: 曲库多选的净零探测——快照预态后 harnessSeedQueue
    // 种 5 行免挂流队列 (playing=2), 开曲库 sheet, drill 键让 LibraryView 的
    // onAppear 直接进入多选并勾前两行 (60 截图冻结 勾圈+批量 pills), ack 后
    // removeQueueIndices 移出 {0,1} (playing=2 剔除保护, count 5→3, 游标
    // 2→0), harnessRestoreQueue 还原预态, finishSmoke 随单点兜底铁律移到本
    // probe 的自身完成路径 (dfef762, 57 的终写移交); 本体无网络腿。
    func runLibrarySelectProbe() async {
        // Same serialization contract as 61/49: the +3s dispatch fires while
        // 57 still runs, so the probe gates on 57 before touching the
        // queue. 47928957776 proved the wait is load-bearing: without it
        // 60+61 raced ahead of the 49-57 chain, done.txt landed early and
        // exit(0) killed the eight in-flight tail windows (41/49
        // screenshots, missing 49-video-gravity .. 57-captions).
        // Two-gate handoff (CI 47941000118): the capture ack
        // ack-57-captions is the same file 57's own waitForAck polls, so
        // gating on it resumed 60 at the same instant 57's restore leg
        // started — 60's seed raced 57's restore across await points. 57
        // writes the 57-captions-restored marker after its restore, and
        // this probe gates on that instead.
        print("HARNESS librarySelectProbe probe: waiting for 57 restored"); fflush(stdout)
        // Budget: all three tail windows anchor at 56's +3 dispatch, so this
        // wait starts while the whole 37→56 middle chain (~60s and growing
        // with chain length) is still draining — the default 240-retry (60s)
        // budget expired marginally in CI 47933830335 and 60/61 degraded
        // into parallel queue mutation at the same instant (Index out of
        // range, done.txt never landed). 900s (3600×0.25s) outruns the
        // runner's 820s loop, so degradation is unreachable within a run; a
        // true stall fails cleanly via done.txt-never-appeared forensics.
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("57-captions-restored", retries: 3600) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        print("HARNESS librarySelectProbe probe: snapshot rows=\(preRows.count) index=\(preIndex), arming drill"); fflush(stdout)
        player.harnessLibrarySelectDrill = true
        player.harnessSeedQueue()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        print("HARNESS librarySelectProbe probe: queue seeded count=\(player.queue.count) playing=\(player.queueIndex), presenting library"); fflush(stdout)
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        print("HARNESS librarySelectProbe probe: library presented drill=\(player.harnessLibrarySelectDrill), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "60-library-multiselect")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("60-library-multiselect") { cont.resume() }
        }
        player.removeQueueIndices(indices: [0, 1])
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: nil)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessLibrarySelectDrill = false
        let finalCount = player.queue.count
        print("HARNESS librarySelectProbe probe: removed=2 expected=2, restored rows=\(finalCount) expected=\(preRows.count), drill=\(player.harnessLibrarySelectDrill)"); fflush(stdout)
        player.note("library select probe restored")
        // Gate 1 of the two-gate handoff (see runSubtitleProbe): 61 gates on
        // this restored marker, not on ack-60-library-multiselect, which
        // would resume both windows at once (61's gate vs this restore leg).
        TestHarness.writeMarker(mode: "smoke", name: "60-library-multiselect-restored")
        // 61's tail window owns done.txt now (smoke-tail-window rule:
        // single-point finalizer) — this probe just reports its restore.
    }

    // 61-multiselect-download: 批量下载 pill 的净零探测——复用 60 的 drill
    // 种子 (harnessSeedQueue 种 5 行免挂流队列 playing=2 → 曲库 sheet 直入
    // 多选勾前两行), marker 冻结三 pills 后 probe 调 player.downloadSelected
    // ([0,1]):下载漏斗 downloadAudio 对 cid=0 行 has=false→惰性 false, 在
    // pendingAudioDownloads 之前短路, 断言 pendingDownloadCount 全程 0
    // (net-zero 网络证据) + toast 计尝试数入 note 链; 还原预态后 finishSmoke
    // 从 60 移交 (TestHarness 三签名契约, 单点兜底)。
    func runMultiselectDownloadProbe() async {
        // Serializes with 60's probe: both tail windows fight over the
        // same drill sheet, and rewriting the queue under 60's live drill
        // left the earlier probe's restore leg fighting a shifted queue
        // (CI 47671551568's cross-probe race). Waiting for 60's restored
        // marker makes the tail probes strictly sequential.
        print("HARNESS multiselectDownloadProbe probe: waiting for 60 restored"); fflush(stdout)
        // Same deep-drain budget as 60 (see runLibrarySelectProbe): this
        // wait also anchors at 56's block, and both tail waits expiring
        // together is what ran the two probes in parallel in
        // CI 47933830335 (Index out of range crash). Two-gate handoff
        // (CI 47941000118): the capture ack would resume 61 at the same
        // instant 60's restore leg starts — gate on 60's restored marker
        // instead so the seed below never races it.
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("60-library-multiselect-restored", retries: 3600) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        print("HARNESS multiselectDownloadProbe probe: snapshot rows=\(preRows.count) index=\(preIndex), arming drill"); fflush(stdout)
        player.harnessLibrarySelectDrill = true
        player.harnessSeedQueue()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        let pendingBefore = player.pendingDownloadCount
        print("HARNESS multiselectDownloadProbe probe: library presented drill=\(player.harnessLibrarySelectDrill), pending=\(pendingBefore), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "61-multiselect-download")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("61-multiselect-download") { cont.resume() }
        }
        // The funnel over the drill's checked rows: both are cid=0 seeded
        // rows, so each downloadAudio call returns false lazily before the
        // pending table — the batch must not grow it (zero network legs).
        player.downloadSelected(indices: [0, 1])
        try? await Task.sleep(nanoseconds: 800_000_000)
        let pendingAfter = player.pendingDownloadCount
        print("HARNESS multiselectDownloadProbe probe: downloaded 2, pending \(pendingBefore)->\(pendingAfter) expected 0->0, toast=已加入 2 首下载"); fflush(stdout)
        player.note("download probe pending \(pendingBefore)->\(pendingAfter)")
        player.removeQueueIndices(indices: [0, 1])
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: nil)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessLibrarySelectDrill = false
        let finalCount = player.queue.count
        print("HARNESS multiselectDownloadProbe probe: removed=2 expected=2, restored rows=\(finalCount) expected=\(preRows.count), drill=\(player.harnessLibrarySelectDrill)"); fflush(stdout)
        player.note("download probe restored")
        // Gate 1 of the two-gate handoff (see runLibrarySelectProbe): 62
        // gates on this restored marker, not on ack-61-multiselect-download,
        // which would resume both windows at once (61's gate vs this restore
        // leg).
        TestHarness.writeMarker(mode: "smoke", name: "61-multiselect-download-restored")
        // 62's tail window owns done.txt now (smoke-tail-window rule:
        // single-point finalizer) — this probe just reports its restore.
    }

    // 62-shuffle-all: 曲库「随机播放全部」按钮的真流探测——种 6 行同真实
    // cid 的种子队列 (同 03-lyrics 的挂载路由, 首行挂载必成, 无曲终无失败
    // 连跳), 曲库 sheet 冻结按钮 marker 后 ack, probe 走真路径
    // playLibraryShuffled (队列接管同构 supermix/热门 50): 断言 queueIndex
    // 0 + 行集合守恒 (种子 6 行打乱只换序不增减) + roll 推进全落 note 链;
    // 还原预态 (track 快照回挂) 后 finishSmoke 从 61 移交 (TestHarness 签名
    // 契约, 单点兜底)。
    func runShuffleAllProbe() async {
        // Serializes with 61's probe (two-gate handoff, CI 47941000118):
        // the +3s dispatch fires while 61 still runs, so gate on 61's
        // restored marker — the capture ack would resume this window at the
        // same instant 61's restore leg started. Deep-drain budget 900s
        // (see runLibrarySelectProbe).
        print("HARNESS shuffleAllProbe probe: waiting for 61 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("61-multiselect-download-restored", retries: 3600) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        print("HARNESS shuffleAllProbe probe: snapshot rows=\(preRows.count) index=\(preIndex), seeding real-cid queue"); fflush(stdout)
        player.harnessSeedShuffleQueue()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let seededTitles = Set(player.queue.map(\.title))
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        let seededCount = player.queue.count
        print("HARNESS shuffleAllProbe probe: library presented queue=\(seededCount), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "62-shuffle-all")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("62-shuffle-all") { cont.resume() }
        }
        // Real mount leg: playLibraryShuffled takes over with a real-cid
        // track via the same resolve path as 03-lyrics (trackEnd failure
        // advance has never reproduced in-device; if it did, the network leg
        // budget here is the existing chain timeout, not a new one).
        let preTrack = player.track
        let beforeCount = player.queue.count
        await player.playLibraryShuffled(indices: Array(0..<beforeCount))
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        let afterCount = player.queue.count
        let idx = player.queueIndex
        let rolls = player.libraryShuffleRolls
        let sameSet = Set(player.queue.map(\.title)) == seededTitles
        print("HARNESS shuffleAllProbe probe: index=\(idx) expected 0, rows \(beforeCount)->\(afterCount) expected equal, sameSet=\(sameSet) rolls=\(rolls), track=\(player.track.title)"); fflush(stdout)
        player.note("shuffle all probe idx=\(idx) rows=\(afterCount) sameSet=\(sameSet) rolls=\(rolls)")
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let finalCount = player.queue.count
        print("HARNESS shuffleAllProbe probe: restored rows=\(finalCount) expected=\(preRows.count)"); fflush(stdout)
        player.note("shuffle all probe restored")
        // Two-gate handoff: 63's probe gates on this marker instead of the
        // capture ack, so its seed can't race this restore leg (CI
        // 47941000118). The single finalizer moved to runDedupeProbe
        // (dfef762 contract) — done.txt only after the last window's own
        // restore, never from a concurrent timer (47722516304).
        TestHarness.writeMarker(mode: "smoke", name: "62-shuffle-all-restored")
    }

    // 63-dedupe: 队列去重的净零探测——等 62 的 restored marker 串行化 (双门
    // 契约), 种 6 行免挂流队列 (row2 复用 row0 的 bvid, 唯一一处重复), 开
    // 队列 sheet 冻结「去重」按钮 marker 后 ack, 走 model 漏斗
    // deduplicateQueue (plan→removeQueueIndices, 零网络腿): 断言 count 6→5、
    // 游标不动 (在播行保留槽位)、移除后 bvid 无重复 (移走的是首现之外的那
    // 份) + toast 落 note 链; 还原预态 (track 快照回挂) 后 finishSmoke 从
    // 62 移交 (TestHarness 签名契约, 单点兜底)。
    func runDedupeProbe() async {
        // Serializes with 62's probe (two-gate handoff, CI 47941000118):
        // the +3s dispatch fires while 62 still runs, so gate on 62's
        // restored marker — the capture ack would resume this window at
        // the same instant 62's restore leg started. Deep-drain budget
        // 900s (see runLibrarySelectProbe).
        print("HARNESS dedupeProbe probe: waiting for 62 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("62-shuffle-all-restored", retries: 3600) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        print("HARNESS dedupeProbe probe: snapshot rows=\(preRows.count) index=\(preIndex), seeding duplicate queue"); fflush(stdout)
        player.harnessSeedDedupeQueue()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let seededCount = player.queue.count
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        print("HARNESS dedupeProbe probe: queue presented count=\(seededCount), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "63-dedupe")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("63-dedupe") { cont.resume() }
        }
        let preTrack = player.track
        let toast = player.deduplicateQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let afterCount = player.queue.count
        let idx = player.queueIndex
        let bvids = player.queue.map(\.bvid)
        let unique = Set(bvids).count == bvids.count
        print("HARNESS dedupeProbe probe: rows \(seededCount)->\(afterCount) expected \(seededCount - 1), index=\(idx) expected 0, unique=\(unique), toast=\(toast ?? "nil")"); fflush(stdout)
        player.note("dedupe probe rows=\(afterCount) idx=\(idx) unique=\(unique) toast=\(toast ?? "nil")")
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let finalCount = player.queue.count
        print("HARNESS dedupeProbe probe: restored rows=\(finalCount) expected=\(preRows.count)"); fflush(stdout)
        player.note("dedupe probe restored")
        // Evidence complete: done.txt only after this final probe's own
        // restore — never from a concurrent timer (47722516304).
        TestHarness.finishSmoke()
    }

    // 32-queue-undo: 队列移出撤销的净零探测——harnessSeedIpadPane 种 5 行
    // 免挂流队列 (1 在播+4 接续), 开队列 sheet 稳定后 removeQueue(at: 2)
    // (撤销 pill 就地武装), 移出与 marker 同一 tick 落笔, 让 pill 的 5s
    // 自动退役窗口整段留给截图 (31 截图无导航栏的教训: 判据别赌时序);
    // ack 后 undoLastQueueRemoval 把行插回原位 (playing 游标不动), 队列
    // 回到 5 行, note 链报 count/index/armed 三元判据; 本体无网络腿。
    func runQueueUndoProbe() async {
        // Serializes with 31's probe: the +3s dispatch fires while 31 still
        // holds its ack, and seeding a fresh queue under 31's live drill
        // sheet left 31's restore leg fighting a rewritten queue (CI
        // 47671551568: 31 captured, then silence to the 440s ceiling — 32's
        // marker never surfaced). Waiting for 31's ack before touching any
        // model state makes the tail probes strictly sequential.
        print("HARNESS queueUndoProbe probe: waiting for 31 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("31-playlist-select") { cont.resume() }
        }
        print("HARNESS queueUndoProbe probe: seeding 5-row queue"); fflush(stdout)
        player.harnessSeedIpadPane()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        print("HARNESS queueUndoProbe probe: queue count=\(player.queue.count) index=\(player.queueIndex), presenting sheet"); fflush(stdout)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.removeQueue(at: 2)
        print("HARNESS queueUndoProbe probe: removed index=2 count=\(player.queue.count) armed=\(player.queueRemovalUndo != nil), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "32-queue-undo")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("32-queue-undo") { cont.resume() }
        }
        let restored = player.undoLastQueueRemoval()
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS queueUndoProbe probe: undo=\(restored ?? "nil") count=\(player.queue.count) expected=5 index=\(player.queueIndex) expected=0 armed=\(player.queueRemovalUndo != nil)"); fflush(stdout)
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.note("undo probe restored")
    }

    /// 33-block-artist (feat 42 屏蔽歌手): the harness seeds the same 5-row
    /// free-stream queue, blocks rows 1 and 2's two distinct artists, and
    /// captures the queue sheet with both rows wearing the person.slash
    /// badge. The probe then runs the pure blockedAdvance from row 1 (the
    /// auto-advance's first candidate) and reports the landing row through
    /// the note chain, un-blocks both artists, and reports the restored
    /// empty set. 本体无网络腿 (31/32 的免挂流契约)。
    func runBlockArtistProbe() async {
        // Same serialization contract as 32: the +3s dispatch fires while 32
        // still holds its ack, so the probe waits for 32's ack before any
        // seed or block toggle touches the model.
        print("HARNESS blockArtistProbe probe: waiting for 32 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("32-queue-undo") { cont.resume() }
        }
        print("HARNESS blockArtistProbe probe: seeding 5-row queue"); fflush(stdout)
        player.harnessSeedIpadPane()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let blockedNames = [player.queue[1].artist, player.queue[2].artist]
        for name in blockedNames where !player.blockedArtists.contains(name) {
            player.toggleBlockedArtist(name)
        }
        print("HARNESS blockArtistProbe probe: blocked count=\(player.blockedArtists.count) expected=2, presenting sheet"); fflush(stdout)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let advance = PlaybackState.blockedAdvance(
            startingAt: 1,
            count: player.queue.count,
            artists: player.queue.map(\.artist),
            blocked: player.blockedArtists
        )
        print("HARNESS blockArtistProbe probe: advance from 1 = \(advance ?? -1) expected=3, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "33-block-artist")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("33-block-artist") { cont.resume() }
        }
        for name in blockedNames { player.toggleBlockedArtist(name) }
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS blockArtistProbe probe: restored blocked=\(player.blockedArtists.count) expected=0"); fflush(stdout)
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.note("block artist probe restored")
    }

    /// 34-danmaku-block (feat 43 弹幕关键词屏蔽): the harness blocks the
    /// DM01/DM02 keywords while the seeded danmaku's t=0 row fills all six
    /// lanes, then presents the fullscreen video so the capture freezes the
    /// overlay with the two blocked lanes gone (DM00..DM05 minus DM01/02 —
    /// 4 of 6 lanes). Un-blocks and closes fullscreen net-zero. 本体无网络腿
    /// (31-33 的免挂流契约; harnessSeedDanmaku 整体替换幂等, 重调安全)。
    func runDanmakuBlockProbe() async {
        // Same serialization contract as 33: the +3s dispatch fires while 33
        // still holds its ack, so the probe waits for 33's ack before any
        // keyword or fullscreen state changes.
        print("HARNESS danmakuBlockProbe probe: waiting for 33 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("33-block-artist") { cont.resume() }
        }
        print("HARNESS danmakuBlockProbe probe: blocking DM01/DM02"); fflush(stdout)
        player.addDanmakuKeyword("DM01")
        player.addDanmakuKeyword("DM02")
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        print("HARNESS danmakuBlockProbe probe: keywords=\(player.danmakuKeywords), seeding danmaku, presenting fullscreen"); fflush(stdout)
        player.harnessSeedDanmaku()
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS danmakuBlockProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "34-danmaku-block")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("34-danmaku-block") { cont.resume() }
        }
        isVideoFullscreen = false
        player.removeDanmakuKeyword("DM01")
        player.removeDanmakuKeyword("DM02")
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS danmakuBlockProbe probe: restored keywords=\(player.danmakuKeywords.count) expected=0"); fflush(stdout)
        player.note("danmaku block probe restored")
    }

    /// 35-danmaku-density: the drawer's 密度 cap, probed with the same
    /// net-zero contract as 34. The cap arms through the persisted probe
    /// channel ("danmaku_density_cap") that VideoFullscreenView's state
    /// seeds from, so the freshly presented fullscreen view renders with
    /// cap 3 — the t=0 seed has six comments across the lane grid, and
    /// only the earliest three survive the cap in the capture. Restore
    /// rewrites the channel to 0 so the next open re-reads 不限.
    func runDanmakuDensityProbe() async {
        // Same serialization contract as 34: the +3s dispatch fires while
        // 34 still holds its ack, so the probe waits for 34's ack before
        // touching the density channel or fullscreen state.
        print("HARNESS danmakuDensityProbe probe: waiting for 34 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("34-danmaku-block") { cont.resume() }
        }
        print("HARNESS danmakuDensityProbe probe: arming cap=3, seeding danmaku, presenting fullscreen"); fflush(stdout)
        UserDefaults.standard.set(3, forKey: "danmaku_density_cap")
        player.harnessSeedDanmaku()
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS danmakuDensityProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "35-danmaku-density")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("35-danmaku-density") { cont.resume() }
        }
        isVideoFullscreen = false
        UserDefaults.standard.set(0, forKey: "danmaku_density_cap")
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS danmakuDensityProbe probe: restored cap=\(UserDefaults.standard.integer(forKey: "danmaku_density_cap")) expected=0"); fflush(stdout)
        player.note("danmaku density probe restored")
    }

    /// 36-danmaku-size: the drawer's 字号 scale, probed with the same
    /// net-zero contract as 35. The scale arms through the persisted probe
    /// channel ("danmaku_font_scale") that VideoFullscreenView's state
    /// seeds from, so the freshly presented fullscreen view renders the
    /// comment glyphs at 大 (15pt → 21pt) in the capture. Restore
    /// rewrites the channel to 1.0 so the next open re-reads 标准.
    func runDanmakuSizeProbe() async {
        // Same serialization contract as 35: the +3s dispatch fires while
        // 35 still holds its ack, so the probe waits for 35's ack before
        // touching the scale channel or fullscreen state.
        print("HARNESS danmakuSizeProbe probe: waiting for 35 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("35-danmaku-density") { cont.resume() }
        }
        print("HARNESS danmakuSizeProbe probe: arming scale=1.4, seeding danmaku, presenting fullscreen"); fflush(stdout)
        UserDefaults.standard.set(1.4, forKey: "danmaku_font_scale")
        player.harnessSeedDanmaku()
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS danmakuSizeProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "36-danmaku-size")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("36-danmaku-size") { cont.resume() }
        }
        isVideoFullscreen = false
        UserDefaults.standard.set(1.0, forKey: "danmaku_font_scale")
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS danmakuSizeProbe probe: restored scale=\(UserDefaults.standard.double(forKey: "danmaku_font_scale")) expected=1.0"); fflush(stdout)
        player.note("danmaku size probe restored")
    }

    /// 37-danmaku-persist: the drawer's opacity/speed persistence, probed
    /// with the same net-zero contract as 35/36. Unlike those channel-only
    /// probes, the arm here walks the model's own persisted setters (the
    /// feature under test): opacity 0.5 (淡) and speed 0.75 (慢速) land in
    /// UserDefaults, then the "danmaku_drawer_open" drill key makes the
    /// fullscreen onAppear present the drawer, so the capture freezes the
    /// highlighted 淡/慢速 chips. Restore walks the same setters back to
    /// 1.0/1.0, proving the round-trip ends net-zero.
    func runDanmakuPersistProbe() async {
        // Same serialization contract as 36: the +3s dispatch fires while
        // 36 still holds its ack, so the probe waits for 36's ack before
        // touching the model's values or fullscreen state.
        print("HARNESS danmakuPersistProbe probe: waiting for 36 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("36-danmaku-size") { cont.resume() }
        }
        print("HARNESS danmakuPersistProbe probe: arming opacity=0.5 speed=0.75, opening drawer via drill"); fflush(stdout)
        player.setDanmakuOpacity(0.5)
        player.setDanmakuSpeed(0.75)
        UserDefaults.standard.set(true, forKey: "danmaku_drawer_open")
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS danmakuPersistProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "37-danmaku-persist")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("37-danmaku-persist") { cont.resume() }
        }
        isVideoFullscreen = false
        player.setDanmakuOpacity(1.0)
        player.setDanmakuSpeed(1.0)
        // Belt-and-suspenders: onAppear already consumes the drill key,
        // but clearing it here keeps a failed arm from leaking into the
        // next smoke run's first fullscreen presentation.
        UserDefaults.standard.removeObject(forKey: "danmaku_drawer_open")
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS danmakuPersistProbe probe: restored opacity=\(UserDefaults.standard.double(forKey: "danmaku_opacity")) speed=\(UserDefaults.standard.double(forKey: "danmaku_speed")) expected=1.0/1.0"); fflush(stdout)
        player.note("danmaku persist probe restored")
    }

    /// 38-lyric-card: the lyric share card, probed with the same net-zero
    /// contract as 22/24. The sample head re-syncs (its built-in LRC keeps
    /// the lyrics sheet meaningful — 47603161461 proved search/radio tracks
    /// carry lyrics: []), the lyrics sheet presents, then the card sheet
    /// renders the ImageRenderer share card over it — the capture freezes
    /// the rendered card. Restore closes both sheets; no stores are
    /// touched, so nothing else can leak.
    func runLyricCardProbe() async {
        // Same serialization contract as 37: the +3s dispatch fires while
        // 37 still holds its ack, so the probe waits before presenting.
        print("HARNESS lyricCardProbe probe: waiting for 37 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("37-danmaku-persist") { cont.resume() }
        }
        print("HARNESS lyricCardProbe probe: sample head + lyrics sheet"); fflush(stdout)
        player.harnessShowSampleHead()
        player.harnessPresentLyrics()
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        print("HARNESS lyricCardProbe probe: presenting card sheet, track=\(player.track.title) lyrics=\(player.track.lyrics.count)"); fflush(stdout)
        player.isLyricCardPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS lyricCardProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "38-lyric-card")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("38-lyric-card") { cont.resume() }
        }
        player.isLyricCardPresented = false
        player.isLyricsPresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS lyricCardProbe probe: card=\(player.isLyricCardPresented) lyrics=\(player.isLyricsPresented) restored"); fflush(stdout)
        player.note("lyric card probe restored")
    }

    /// 48-danmaku-offset: the drawer's 校时 timeline offset, probed with
    /// the same net-zero contract as 37. The arm walks the model's own
    /// persisted setter (the feature under test): +3s lands in
    /// UserDefaults, the "danmaku_drawer_open" drill key presents the
    /// drawer so the capture freezes the 校时 +3s chip, and the t=0 seeds'
    /// lanes sit empty behind it — at the buffered clock 0:00 a +3s delay
    /// holds every comment three seconds into the future, so the shifted
    /// sample point re-derives nothing to draw (runs 34-37 froze the same
    /// seeds filling the lanes, the pixel contrast). Restore walks the same
    /// setter back to 0s. 本体无网络腿 (31-33 的免挂流契约)。
    func runDanmakuOffsetProbe() async {
        // Same serialization contract as 38: the +3s dispatch fires while
        // 38 still holds its ack, so the probe waits for 38's ack before
        // touching the model's offset or fullscreen state.
        print("HARNESS danmakuOffsetProbe probe: waiting for 38 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("38-lyric-card") { cont.resume() }
        }
        print("HARNESS danmakuOffsetProbe probe: arming offset=+3s, seeding danmaku, opening drawer via drill"); fflush(stdout)
        player.setDanmakuTimelineOffset(3.0)
        player.harnessSeedDanmaku()
        UserDefaults.standard.set(true, forKey: "danmaku_drawer_open")
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS danmakuOffsetProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "48-danmaku-offset")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("48-danmaku-offset") { cont.resume() }
        }
        isVideoFullscreen = false
        player.setDanmakuTimelineOffset(0)
        // Belt-and-suspenders: onAppear already consumes the drill key,
        // but clearing it here keeps a failed arm from leaking into the
        // next smoke run's first fullscreen presentation.
        UserDefaults.standard.removeObject(forKey: "danmaku_drawer_open")
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS danmakuOffsetProbe probe: restored offset=\(UserDefaults.standard.double(forKey: "danmaku_offset")) expected=0"); fflush(stdout)
        player.note("danmaku offset probe restored")
    }

    func runVideoGravityProbe() async {
        // Same serialization contract as 48: the +3s dispatch fires while
        // 48 still holds its ack, so the probe waits for 48's ack before
        // touching the model's gravity or fullscreen state.
        print("HARNESS videoGravityProbe probe: waiting for 48 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("48-danmaku-offset") { cont.resume() }
        }
        print("HARNESS videoGravityProbe probe: arming gravity=fill, opening fullscreen"); fflush(stdout)
        player.setVideoGravity("fill")
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS videoGravityProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "49-video-gravity")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("49-video-gravity") { cont.resume() }
        }
        isVideoFullscreen = false
        player.setVideoGravity("fit")
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS videoGravityProbe probe: restored gravity=\(UserDefaults.standard.string(forKey: "video_gravity") ?? "") expected=fit"); fflush(stdout)
        player.note("video gravity probe restored")
    }

    func runBackdropProbe() async {
        // Same serialization contract as 49: the +3s dispatch fires while
        // 49 still holds its ack, so the probe waits before touching the
        // model's persisted backdrop. No fullscreen presentation here — the
        // feature's body is the player column's own backdrop, so the
        // capture freezes it in place (the plain-foreground contract the
        // 16-18 family already rides). A saturated orange (#ff6633) sits
        // far from the brand maroon, so the gradient's pixel verdict is
        // unambiguous, and the restore writes the neutral seed back.
        print("HARNESS backdropProbe probe: waiting for 49 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("49-video-gravity") { cont.resume() }
        }
        print("HARNESS backdropProbe probe: arming backdrop=#ff6633"); fflush(stdout)
        player.setDominantBackdrop("#ff6633")
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        print("HARNESS backdropProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "50-backdrop")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("50-backdrop") { cont.resume() }
        }
        player.setDominantBackdrop("")
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS backdropProbe probe: restored backdrop=\(UserDefaults.standard.string(forKey: "dominant_backdrop") ?? "") expected=empty"); fflush(stdout)
        player.note("dominant backdrop probe restored")
    }

    func runABLoopProbe() async {
        // Same serialization contract as 50: the +3s dispatch fires while
        // 50 still holds its ack, so the probe waits before touching the
        // model's loop window. The arming walks the chip's real two-step
        // path (A first, then B) through the same setter the chip drives,
        // then the fullscreen cover freezes the armed chip — filled white
        // reading A-B 25-75% next to the 画面 chip — while the tick gate
        // underneath is core-pinned. The restore clears the window and
        // closes the cover: session state only, nothing persisted.
        print("HARNESS abLoopProbe probe: waiting for 50 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("50-backdrop") { cont.resume() }
        }
        print("HARNESS abLoopProbe probe: arming A=0.25"); fflush(stdout)
        player.setABLoop(start: 0.25, end: nil)
        print("HARNESS abLoopProbe probe: arming B=0.75"); fflush(stdout)
        player.setABLoop(start: 0.25, end: 0.75)
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS abLoopProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "51-abloop")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("51-abloop") { cont.resume() }
        }
        isVideoFullscreen = false
        player.clearABLoop()
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS abLoopProbe probe: restored a=\(String(describing: player.abLoopStart)) b=\(String(describing: player.abLoopEnd)) expected=nil nil"); fflush(stdout)
        player.note("a-b loop probe restored")
    }

    func runClearPlayedProbe() async {
        // Same serialization contract as 51: the +3s dispatch fires while 51
        // still holds its ack, so the probe waits before touching the queue.
        // The trim walks the feature's own path: snapshot the pre-state
        // queue, seed five rows with the cursor parked on row 2, run the
        // model's clearPlayed() (removing the two played rows), and the
        // queue sheet freezes the POST-trim list — three rows with the
        // cursor on the former row 2, its toolbar reading the new 清除已播
        // button (disabled at index 0) beside its tail-clear sibling. The
        // restore writes the captured Any? pre-state back untouched; the
        // trim math itself is core-pinned.
        print("HARNESS clearPlayedProbe probe: waiting for 51 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("51-abloop") { cont.resume() }
        }
        let snap = player.harnessSnapshotQueue()
        print("HARNESS clearPlayedProbe probe: pre-state index=\(snap.index) rowsCaptured=\(snap.rows != nil)"); fflush(stdout)
        player.harnessSeedQueue()
        print("HARNESS clearPlayedProbe probe: seeded, trimming played prefix"); fflush(stdout)
        let toast = player.clearPlayed()
        print("HARNESS clearPlayedProbe probe: toast=\(toast ?? "nil") count=\(player.queue.count) index=\(player.queueIndex) expected=3/0"); fflush(stdout)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS clearPlayedProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "52-clear-played")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("52-clear-played") { cont.resume() }
        }
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessRestoreQueue(storedRows: snap.rows, storedIndex: snap.index, storedTrack: snap.track)
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS clearPlayedProbe probe: restored index=\(player.queueIndex) count=\(player.queue.count) expected=\(snap.index)/\(snap.rows.map { (($0 as? [DemoTrack])?.count ?? -1) } ?? -1)"); fflush(stdout)
        player.note("clear played probe restored")
    }

    func runBufferedBarProbe() async {
        // The buffered-bar probe used to be the lane's one production mount:
        // it planted the sample bvid as a search hit and rode the
        // playSearchResult chain, polling loadedTimeRanges for a nonzero
        // bufferedProgress. Under the CI CDN gauntlet that resolve is a
        // WAF dice roll — run 47819551512 landed a dead stream, and the
        // failure surface (retry banner over a dark player) survived the
        // data-only restore and contaminated 55/56/57. The lane now rides
        // the no-stream contract (harnessShowSampleHead): the queue and the
        // sounding track stay exactly as 52's restore left them, the
        // harness pins the bar's rendered width at 0.62, and the capture
        // freezes the ScrubSlider's trailing buffered capsule. The fraction
        // arithmetic behind the width is core-pinned (bufferedFraction),
        // so the screenshot only has to prove the render, not re-derive the
        // number from a live stream.
        print("HARNESS bufferedBarProbe probe: waiting for 52 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("52-clear-played") { cont.resume() }
        }
        print("HARNESS bufferedBarProbe probe: pre-state index=\(player.queueIndex) count=\(player.queue.count)"); fflush(stdout)
        player.harnessBufferedOverride = 0.62
        // The bar refreshes on the 0.5s sync tick's progress write, so hold
        // slightly past one tick before presenting.
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS bufferedBarProbe probe: buffered=\(Int(player.bufferedProgress * 100))% pinned, presenting cover"); fflush(stdout)
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS bufferedBarProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "53-buffered-bar")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("53-buffered-bar") { cont.resume() }
        }
        isVideoFullscreen = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessBufferedOverride = nil
        print("HARNESS bufferedBarProbe probe: restored override=nil buffered=\(Int(player.bufferedProgress * 100))%"); fflush(stdout)
        player.note("buffered bar probe restored")
        // done.txt rides the final probe's own completion
        // (runDrivingProbe), never a concurrent timer (47722516304).
    }

    /// 55-driving smoke lane: waits for 53's ack (serial ack chain), lifts
    /// the always-dark simplified player (the menu item's own cover — no
    /// network leg), freezes the driving surface at the marker and restores
    /// the base player after the ack. Zero-state: presentation toggle only.
    func runDrivingProbe() async {
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("53-buffered-bar") { cont.resume() }
        }
        isDrivingPresented = true
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        print("HARNESS drivingProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "55-driving")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("55-driving") { cont.resume() }
        }
        isDrivingPresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS drivingProbe probe: restored"); fflush(stdout)
        player.note("driving mode probe restored")
        // done.txt no longer lands here — the single finalizer moved to the
        // next lane's own completion (runNerdStatsProbe, dfef762 contract).
    }

    /// 56-nerdstats smoke lane: waits for 55's ack (serial ack chain),
    /// lifts the stats-for-nerds sheet (the menu item's own sheet — no
    /// network leg), freezes the diagnostic rows at the marker and closes
    /// the sheet after the ack. Zero-state: presentation toggle only.
    func runNerdStatsProbe() async {
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("55-driving") { cont.resume() }
        }
        // Both this probe and runDrivingProbe resume on the same ack-55, so
        // the sheet request must wait out the cover's dismissal (run 47801218688:
        // presenting into a live dismissal swallowed the sheet and the capture
        // froze the bare player) before it can attach.
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.isNerdStatsPresented = true
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        print("HARNESS nerdStatsProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "56-nerdstats")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("56-nerdstats") { cont.resume() }
        }
        player.isNerdStatsPresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS nerdStatsProbe probe: restored"); fflush(stdout)
        player.note("stats for nerds probe restored")
    }

    /// 57-captions smoke lane: waits for 56's ack (serial ack chain),
    /// staggers out the stats sheet's restore window, arms the persisted
    /// subtitle switch through the model setter and seeds ASCII cues every
    /// 2.5s (the sample archive's real CC list is empty — no network leg),
    /// presents the fullscreen cover (the overlay mounts there only —
    /// 11360: the inline artwork square is too cramped — and the restored
    /// surface here is the standard player, so run 47828336936's capture
    /// showed artwork with no caption despite a live seed), freezes the
    /// bottom scrim caption at the marker and clears the seed after the
    /// ack. Zero-state: switch flip + in-memory seed only; the cover is
    /// closed before the seed clears so the final window ends drained.
    func runSubtitleProbe() async {
        // Deep-drain budget (see runLibrarySelectProbe): this wait also
        // anchors at 56's +3 dispatch and spans the whole 37→56 chain
        // (~60s — razor-thin against the default 60s timeout in
        // CI 47933830335, one added middle window from expiring too).
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("56-nerdstats", retries: 3600) { cont.resume() }
        }
        // runNerdStatsProbe closes its sheet ~0.8s after this same ack
        // (47801218688: presenting into a live dismissal window swallows
        // the next presentation), so stagger before arming.
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        if !player.isSubtitlesOn { player.setSubtitlesOn(true) }
        player.harnessSeedSubtitles()
        // Same affordance presentFullscreen uses: the caption overlay only
        // mounts inside the fullscreen cover, so present it or the capture
        // lands on the artwork surface with nothing to show.
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS subtitleProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "57-captions")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("57-captions") { cont.resume() }
        }
        // Drain the cover before the seed clears (smoke-final-window
        // contract: the last window must end with an empty stack).
        isVideoFullscreen = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessClearSubtitles()
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS subtitleProbe probe: restored"); fflush(stdout)
        player.note("captions probe restored")
        // Gate 1 of the two-gate handoff (see TestHarness.waitForMarker):
        // 60 gates on this restored marker instead of ack-57-captions,
        // which would resume 60 at the same instant this restore leg runs.
        TestHarness.writeMarker(mode: "smoke", name: "57-captions-restored")
    }

    var body: some View {
        @Bindable var player = player
        GeometryReader { proxy in
            if horizontalSizeClass == .regular {
                // feat 38 iPad split layout: in the regular size class the
                // player column and the up-next pane stand side by side,
                // matching YTM's wide layout; compact keeps the single
                // column (and its strip) untouched.
                HStack(spacing: 0) {
                    playerColumn(proxy: proxy)
                        .frame(maxWidth: .infinity)
                    PlayerQueuePane()
                        .frame(width: 340)
                }
            } else {
                playerColumn(proxy: proxy)
            }
        }
        .sheet(isPresented: $player.isLyricsPresented) {
            let _ = print("HARNESS lyrics sheet content built")
            let _ = fflush(stdout)
            LyricsView().environment(player)
        }
        .sheet(isPresented: $player.isQueuePresented) { QueueView().environment(player) }
        .sheet(isPresented: $player.isLibraryPresented) { LibraryView().environment(player) }
        .sheet(isPresented: $player.isSearchPresented) { MusicSearchView().environment(player) }
        .sheet(isPresented: $player.isCacheManagerPresented) { CacheView().environment(player) }
        .sheet(isPresented: $player.isShareCardPresented) { ShareCardSheet(player: player) }
        .sheet(isPresented: $player.isRecapPresented) { RecapSheet().environment(player) }
        .sheet(isPresented: $player.isNerdStatsPresented) { NerdStatsSheet().environment(player) }
        .sheet(isPresented: $player.isPlaylistDetailHarnessPresented) {
            // 31-playlist-select's harness-only detail sheet (the probe
            // names the seeded list before presenting).
            PlaylistDetailView(name: player.harnessPlaylistDetailName)
        }
        .sheet(isPresented: $isArtistPresented) {
            ArtistDetailView(name: artistDetailName)
        }
        .sheet(isPresented: $isAlbumPresented) {
            AlbumDetailView(name: albumDetailName)
        }
        .sheet(isPresented: $isSeasonPresented) {
            if let seasonSheetData {
                SeasonDetailView(season: seasonSheetData)
            }
        }
        .sheet(isPresented: $isPagesPresented) {
            if let pagesSheetData {
                PagesDetailView(sheet: pagesSheetData)
            }
        }
        .sheet(isPresented: $isCommentsPresented) {
            CommentsView(bvid: player.track.bvid)
        }
        .sheet(isPresented: $isRelatedPresented) {
            RelatedVideosView(bvid: relatedBvid)
        }
        .onChange(of: player.isLyricsPresented) { _, up in
            // Fires only if @Observable observation reaches this view; if this
            // prints but the sheet never appears, the fault is presentation-
            // side, not state-side.
            print("HARNESS onChange lyrics: \(up)"); fflush(stdout)
        }
        .task {
            // Bind the model object itself, not the @Bindable/@Environment
            // wrappers: the harness fires 9s later from a DispatchQueue
            // closure, and whichever wrapper resolved wrong last run never
            // reached the method. Object identity in the console log proves
            // the home view captured the same instance the app injected.
            let model = player
            print("HARNESS home task: player=\(ObjectIdentifier(model))"); fflush(stdout)
            TestHarness.startIfRequested(presentLyrics: {
                print("HARNESS presentLyrics fired"); fflush(stdout)
                model.harnessPresentLyrics()
            }, openQueue: {
                print("HARNESS openQueue fired"); fflush(stdout)
                model.harnessOpenQueue()
            }, scrollHistory: {
                print("HARNESS scrollHistory fired"); fflush(stdout)
                model.harnessScrollToHistory()
            }, presentFullscreen: {
                print("HARNESS presentFullscreen fired"); fflush(stdout)
                // The real archive finished loading long ago, so the seed
                // sticks; the overlay only renders in fullscreen, so this is
                // exactly the moment it needs to exist.
                model.harnessSeedDanmaku()
                isVideoFullscreen = true
            }, closeFullscreen: {
                print("HARNESS closeFullscreen fired"); fflush(stdout)
                isVideoFullscreen = false
            }, openFilteredQueue: {
                print("HARNESS openFilteredQueue fired"); fflush(stdout)
                model.harnessOpenFilteredQueue()
            }, openSearch: {
                print("HARNESS openSearch fired"); fflush(stdout)
                model.harnessOpenSearch()
            }, enqueueSearchHit: {
                print("HARNESS enqueueSearchHit fired"); fflush(stdout)
                model.harnessEnqueueSearchHit()
            }, playSearchHit: {
                print("HARNESS playSearchHit fired"); fflush(stdout)
                model.harnessPlaySearchHit()
            }, reopenSearch: {
                print("HARNESS reopenSearch fired"); fflush(stdout)
                model.harnessOpenSearch()
            }, presentShare: {
                print("HARNESS presentShare fired"); fflush(stdout)
                model.harnessPresentShare()
            }, presentComments: {
                print("HARNESS presentComments fired"); fflush(stdout)
                isCommentsPresented = true
            }, quickActionProbe: {
                // 13-quickaction: 进程内模拟一次主屏快捷动作投递, 与真机
                // 长按图标同链 (deliver→notification→route→sheet)。
                print("HARNESS quickActionProbe fired"); fflush(stdout)
                QuickActionRoute.deliver("youtubemusic.search")
            }, dismissTop: { done in
                print("HARNESS dismissTop fired"); fflush(stdout)
                model.harnessDismissTop { done() }
            }, presentShareCard: {
                // 14-sharecard: 与菜单入口同链 (isShareCardPresented →
                // sheet → ImageRenderer 渲染 → 预览)。
                print("HARNESS presentShareCard fired"); fflush(stdout)
                model.isShareCardPresented = true
            }, presentLibrary: {
                // 15-library: 与曲库按钮同链 (isLibraryPresented →
                // LibraryView sheet)。
                print("HARNESS presentLibrary fired"); fflush(stdout)
                model.isLibraryPresented = true
            }, restartTrack: {
                // 16-restart: 先关掉 15 留下的曲库 sheet (不然进度条被盖
                // 住), 播放头拨到 60% 再从头播放 (与行菜单同链是
                // restartTrack(), 这里进程内直调), 截图上进度条归零。
                print("HARNESS restartTrack fired"); fflush(stdout)
                model.isLibraryPresented = false
                model.seek(0.6)
                model.restartTrack()
            }, suppressVideo: {
                // 17-videotoggle: 先确保视频挂载 (开→reapply), 再关开关
                // (挂载门裁决视频流卸载), probe 打印前后硬数据——终态必须
                // 是 videoOn=false + mode=.audio + qualityLabel=nil, 截图
                // 显示音频态。
                print("HARNESS suppressVideo fired"); fflush(stdout)
                Task {
                    // 直接赋值 + 显式 reapply (setVideoPlayback 会另起
                    // Task, 与这里的 await 并发成两次 resolve): 状态变更
                    // 与挂载裁决严格串行。
                    model.isVideoPlaybackOn = true
                    await model.reapplyMountGate()
                    let before = "videoOn=\(model.isVideoPlaybackOn) mode=\(model.mode) qualityLabel=\(model.qualityLabel ?? "nil")"
                    model.isVideoPlaybackOn = false
                    await model.reapplyMountGate()
                    print("HARNESS videotoggle probe: before[\(before)] after[videoOn=\(model.isVideoPlaybackOn) mode=\(model.mode) qualityLabel=\(model.qualityLabel ?? "nil")]"); fflush(stdout)
                    // 还原持久化 (只写 UserDefaults, 不触发 resolve, 截图
                    // 仍是音频态): 否则下轮 smoke init 读到 false, 02-video
                    // 的视频画面被挂载门压成音频——smoke 必须跨轮幂等。
                    model.isVideoPlaybackOn = true
                }
            }, removeHistory: {
                // 18-history-remove: 取时间戳最新一条历史 → removePlay
                // History 删单条 → probe 打印删后计数与是否还在 → 原时间戳
                // 回写还原 (recordPlay 会顺手 +1 播放计数, 走专用 restore),
                // 跨轮幂等。
                print("HARNESS removeHistory fired"); fflush(stdout)
                Task {
                    let all = LocalPlayHistory.all()
                    guard let newest = all.max(by: { $0.value < $1.value }) else {
                        print("HARNESS removeHistory probe: empty history, skip"); fflush(stdout)
                        return
                    }
                    let newestTitle = LocalPlayHistory.title(for: newest.key)
                    let newestPic = LocalPlayHistory.pic(for: newest.key)
                    print("HARNESS removeHistory probe: before[bvid=\(newest.key) ts=\(newest.value) count=\(all.count)]"); fflush(stdout)
                    model.removePlayHistory(bvid: newest.key)
                    let mid = LocalPlayHistory.all()
                    print("HARNESS removeHistory probe: afterRemove[count=\(mid.count) hasBvid=\(mid.keys.contains(newest.key))]"); fflush(stdout)
                    model.restorePlayHistory(bvid: newest.key, at: Date(timeIntervalSince1970: newest.value), title: newestTitle, pic: newestPic)
                    print("HARNESS removeHistory probe: restored[count=\(LocalPlayHistory.all().count)]"); fflush(stdout)
                }
            }, radioSeedProbe: {
                // 19-radio-seeds: 曲库行菜单同链——toggle 上一个探测种子
                // (电台 section 多一行, note "radio seed on"), 再移出
                // (note "radio seed removed")。净变化为 0, 天然跨轮幂等,
                // 无需 restore。种子 bvid 取最近播放最新一条的 queue 行
                // (真实 title 让 section 行可辨)。
                print("HARNESS radioSeedProbe fired"); fflush(stdout)
                Task {
                    guard let bvid = model.recentBvids.first,
                          let track = model.queue.first(where: { $0.bvid == bvid }) else {
                        print("HARNESS radioSeedProbe probe: no recent queue match, skip"); fflush(stdout)
                        return
                    }
                    print("HARNESS radioSeedProbe probe: before[seeded=\(LocalRadioSeeds.isSeeded(bvid)) bvid=\(bvid)]"); fflush(stdout)
                    model.toggleRadioSeed(bvid: bvid, title: track.title)
                    let mid = LocalRadioSeeds.all()
                    print("HARNESS radioSeedProbe probe: afterToggle[seeded=\(mid.keys.contains(bvid)) count=\(mid.count)]"); fflush(stdout)
                    model.removeRadioSeed(bvid: bvid)
                    let after = LocalRadioSeeds.all()
                    print("HARNESS radioSeedProbe probe: afterRemove[seeded=\(after.keys.contains(bvid)) count=\(after.count)]"); fflush(stdout)
                }
            }, radioStartProbe: {
                // 20-radio-start: 曲库电台行的「开始电台」同链——种子上池
                // (note "radio seed on"), startSearchResultRadio 接管队列
                // (seed 在首 + related 入队 + radio on, note "radio started
                // from"), 取证后净零还原: 种子移出、该条历史按原时间戳回写
                // (play(at:) 刷新时间戳), radio 开关关回 (惰性, 队列不还原,
                // 队列非持久化)。playCounts +1 是真实计数不还原。
                print("HARNESS radioStartProbe fired"); fflush(stdout)
                // probe 本体在 runRadioStartProbe()：巨型 async 闭包留在
                // body 会把 type-checker 推过悬崖（CI 47562399975/47562661459）。
                Task<Void, Never> { await self.runRadioStartProbe() }
            }, radioUIProbe: {
                // 21-radio-ui: 电台运行态 UI 的净零探测——接管链同 20，
                // 但 probe 内自驱 marker（radio on 状态自打 now-21 截图
                // 窗口），ack 后再还原；本体在 runRadioUIProbe()（同悬崖
                // 契约）。
                print("HARNESS radioUIProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runRadioUIProbe() }
            }, lyricsImmersiveProbe: {
                // 22-lyrics-immersive: 沉浸歌词的净零探测——演练键种入 →
                // 歌词 sheet 呈现（onAppear 消费进沉浸态）→ probe 内自驱
                // marker（沉浸表面跨过截图窗口），ack 后键移出还原；本体
                // 在 runLyricsImmersiveProbe()（同悬崖契约）。
                print("HARNESS lyricsImmersiveProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runLyricsImmersiveProbe() }
            }, recapProbe: {
                // 23-recap: 回顾 sheet 的净零探测——播放计数/历史种入
                // （bvid 从活队列解析，标题/时长随行渲染）→ 回顾 sheet
                // 呈现 → probe 内自驱 marker，ack 后两存储还原；本体在
                // runRecapProbe()（同悬崖契约）。
                print("HARNESS recapProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runRecapProbe() }
            }, recapShareProbe: {
                print("HARNESS recapShareProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runRecapShareProbe() }
            }, supermixProbe: {
                // 25-supermix: 超级混音的净零探测——like + 播放计数种入
                // (bvid 从活队列解析) → search sheet 呈现 (空 query 头部
                // 即 SupermixRow) → probe 内自驱 marker，ack 后 sheet 关
                // + like/计数还原；本体在 runSupermixProbe()（同悬崖
                // 契约）。
                print("HARNESS supermixProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runSupermixProbe() }
            }, historyPageProbe: {
                // 26-history-page: 播放历史页的净零探测——按 今天/昨天/
                // 本周 分桶伪造播放时间戳（bvid 从活队列解析出标题）→
                // 曲库 sheet 呈现 → 其上的 History 页呈现（库内「播放
                // 历史」行驱动的用户路径）→ probe 内自驱 marker（种子
                // 页面跨过截图窗口），ack 后按呈现顺序关两层 + 存储净
                // 零还原；本体在 runHistoryPageProbe()（同悬崖契约，
                // 无网络腿，20s 外窗足够）。
                print("HARNESS historyPageProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runHistoryPageProbe() }
            }, searchHistoryProbe: {
                // 27-search-history: 搜索历史单条删除的净零探测——两个
                // 历史词条存入 sheet init 就读的存储 → 搜索 sheet 呈现
                // （空 query 头部即 最近搜索 行 + 行尾 ✕）→ probe 内自驱
                // marker，ack 后 sheet 关 + 词条表从保存的预态逐字还原
                // （前面的搜索步已留下真实词条）；本体在
                // runSearchHistoryProbe()（同悬崖契约，无网络腿，20s
                // 外窗足够）。
                print("HARNESS searchHistoryProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runSearchHistoryProbe() }
            }, historySearchProbe: {
                // 28-history-search: 播放历史页内搜索过滤的净零探测——先
                // 按 26 同款种子铺历史（队列分桶 + 队列外孤儿快照行），
                // 再把 onAppear 就读的 query 预置上（06-queue-filter 模
                // 式，探针无法对已呈现 sheet 打字）→ 库 sheet 上叠历史页
                // （搜索框含查询词 + 扁平 结果 列表 + 分桶头消失，快照
                // 词只命中孤儿行）→ probe 内自驱 marker，ack 后按呈现顺
                // 序关两层 + 存储净零还原 + query 清位；本体在
                // runHistorySearchProbe()（同悬崖契约，无网络腿，20s
                // 外窗足够）。
                print("HARNESS historySearchProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runHistorySearchProbe() }
            }, historyArtistProbe: {
                // 29-history-artist: 历史搜索按歌手匹配的净零探测——种子
                // 同 28（队列行 + 孤儿快照行），但 onAppear 预置的 query
                // 是队列内一行的歌手名（feature 33 的 artist 臂）：扁平
                // 结果 只剩那行（孤儿行的快照没有歌手，保持只匹配标题）
                // → probe 内自驱 marker，ack 后按呈现顺序关两层 + 存储
                // 净零还原 + query 清位；本体在 runHistoryArtistProbe()
                // （同悬崖契约，无网络腿，20s 外窗足够）。
                print("HARNESS historyArtistProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runHistoryArtistProbe() }
            }, colorSchemeProbe: {
                // 30-scheme: 外观切换的净零探测——存浅色前先留旧 tag，
                // @AppStorage 让已挂载根实时重着色（30 截图冻结浅色播放
                // 器面），ack 后原样写回（nil 即移除，存储净零）；本体在
                // runColorSchemeProbe()（无网络腿无导航，20s 外窗足够）。
                print("HARNESS colorSchemeProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runColorSchemeProbe() }
            }, ipadPaneSeed: {
                print("HARNESS ipad pane seed fired"); fflush(stdout)
                model.harnessSeedIpadPane()
            }, playlistSelectProbe: {
                // 31-playlist-select: 歌单多选的净零探测——drill 键 +
                // harness sheet + 存储净零还原（本体在
                // runPlaylistSelectProbe()，同悬崖契约，无网络腿，20s
                // 外窗足够）。
                print("HARNESS playlistSelectProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runPlaylistSelectProbe() }
            }, queueUndoProbe: {
                // 32-queue-undo: 队列移出撤销的净零探测——ipadPaneSeed 种
                // 5 行免挂流队列 + 队列 sheet + removeQueue 武装撤销 pill，
                // ack 后 undoLastQueueRemoval 插回原位还原（本体在
                // runQueueUndoProbe()，同悬崖契约，无网络腿，20s 外窗
                // 覆盖 marker→截图→ack→撤销整段）。
                print("HARNESS queueUndoProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runQueueUndoProbe() }
            }, blockedProbe: {
                // 33-block-artist: 屏蔽歌手的净零探测——ipadPaneSeed 种
                // 5 行免挂流队列（1/2 行是两个独立歌手）+ toggleBlockedArtist
                // ×2 + 队列 sheet 带 person.slash 徽标 + blockedAdvance 纯函数
                // 报点，ack 后双取消还原空集（本体在 runBlockArtistProbe()，
                // 同悬崖契约，无网络腿，20s 外窗覆盖整段）。
                print("HARNESS blockedProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runBlockArtistProbe() }
            }, danmakuBlockProbe: {
                // 34-danmaku-block: 弹幕关键词屏蔽的净零探测——addDanmakuKeyword
                // 屏 DM01/DM02（种子 t=0 六条 DM00-05 各占一 lane）+ 全屏视频
                // overlay 少两 lane，ack 后双解屏蔽关全屏还原（本体在
                // runDanmakuBlockProbe()，同悬崖契约，无网络腿）。
                print("HARNESS danmakuBlockProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runDanmakuBlockProbe() }
            }, densityProbe: {
                // 35-danmaku-density: 弹幕密度帽的净零探测——先等 34 的 ack
                // 串行化，密度通道写 3（种子六条 t=0，帽后只剩最早三条）+
                // 全屏视频，ack 后通道写 0 关全屏还原（本体在
                // runDanmakuDensityProbe()，同悬崖契约，无网络腿）。
                print("HARNESS danmakuDensityProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runDanmakuDensityProbe() }
            }, sizeProbe: {
                // 36-danmaku-size: 弹幕字号的净零探测——先等 35 的 ack 串行化，
                // 字号通道写 1.4（种子六条 t=0，commentLabel 渲染 21pt 大字）+
                // 全屏视频，ack 后通道写 1.0 关全屏还原（本体在
                // runDanmakuSizeProbe()，同悬崖契约，无网络腿）。
                print("HARNESS danmakuSizeProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runDanmakuSizeProbe() }
            }, persistProbe: {
                // 37-danmaku-persist: 弹幕透明度/速度持久化的净零探测——先等
                // 36 的 ack 串行化，走 model 的持久化 setter（本特性本体）把
                // opacity 0.5 (淡) + speed 0.75 (慢速) 写进 UserDefaults，再
                // 用 danmaku_drawer_open 钻键让全屏 onAppear 直接拉起设置抽
                // 屉（截图冻结高亮 chip），ack 后走同一对 setter 回 1.0/1.0
                // 关全屏还原（本体在 runDanmakuPersistProbe()，同悬崖契约，
                // 无网络腿）。
                print("HARNESS danmakuPersistProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runDanmakuPersistProbe() }
            }, lyricCardProbe: {
                // 38-lyric-card: 歌词分享卡片的净零探测——先等 37 的 ack
                // 串行化，样例曲头同步 + 歌词 sheet 呈现，卡片 sheet 在其
                // 上离屏渲染分享卡（截图冻结渲好的卡面），ack 后双层收起
                // 还原（本体在 runLyricCardProbe()，同悬崖契约，无网络腿）。
                print("HARNESS lyricCardProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runLyricCardProbe() }
            }, offsetProbe: {
                // 48-danmaku-offset: 弹幕校时的净零探测——先等 38 的 ack
                // 串行化，走 model 的持久化 setter（本特性本体）把 +3s 写
                // 进 UserDefaults + 种子 t=0 弹幕 + danmaku_drawer_open
                // 钻键让全屏 onAppear 拉起设置抽屉（截图冻结 校时 +3s
                // chip，chip 后方的 lane 在缓冲时钟 0:00 因 +3s 延迟全空，
                // 与 34-37 冻结的满 lane 成像素对照），ack 后同 setter 回
                // 0s 关全屏还原（本体在 runDanmakuOffsetProbe()，同悬崖
                // 契约，无网络腿）。
                print("HARNESS danmakuOffsetProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runDanmakuOffsetProbe() }
            }, gravityProbe: {
                // 49-video-gravity: 画面比例的净零探测——先等 48 的 ack
                // 串行化，走 model 的持久化 setter（本特性本体）把 fill
                // 裁切填充写进 UserDefaults + 拉起全屏 cover（截图冻结
                // 画面 裁切填充 chip + 满铺画面，与默认 fit 的黑边成像素
                // 对照），ack 后同 setter 回 fit 关全屏还原（本体在
                // runVideoGravityProbe()，同悬崖契约，无网络腿）。
                print("HARNESS videoGravityProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runVideoGravityProbe() }
            }, backdropProbe: {
                // 50-backdrop: 封面主色渐变的净零探测——先等 49 的 ack
                // 串行化，走 model 的持久化 setter（本特性本体）把饱和橙
                // #ff6633 写进 UserDefaults 驱动 player column 的背景
                // 渐变层（截图冻结整列铺满主色，与品牌栗色的默认形态成
                // 像素对照；无演示栈改动，落在 16-18 同族的裸前景契约
                // 上），ack 后同 setter 回空串还原种子（本体在
                // runBackdropProbe()，同悬崖契约，无网络腿）。
                print("HARNESS backdropProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runBackdropProbe() }
            }, abLoopProbe: {
                // 51-abloop: A-B 段落循环的净零探测——先等 50 的 ack 串行
                // 化，走 model 的 setter（本特性本体）按 chip 的真实两步
                // 路径武装 A=0.25 → B=0.75，拉起全屏 cover（截图冻结武装
                // 态的 A-B chip：白底黑字读 A-B 25-75%，与 画面 chip 并排
                // 成像素对照；tick 门本体由 core 纯函数钉住；会话态不落
                // 盘），ack 后 clearABLoop 关全屏还原（本体在
                // runABLoopProbe()，同悬崖契约，无网络腿）。
                print("HARNESS abLoopProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runABLoopProbe() }
            }, clearPlayedProbe: {
                // 52-clear-played: 清除已播的净零探测——先等 51 的 ack 串行
                // 化，快照队列预态（Any? 不重定型），种 5 行游标停 2，走
                // model 的 clearPlayed()（本特性本体）裁掉已播前缀，拉起
                // 队列 sheet（截图冻结裁后 3 行 + toolbar 新 清除已播
                // 按钮，与 04-queue 的单行队列成像素对照；裁剪数学由 core
                // 纯函数钉住），ack 后关 sheet 回写预态还原（本体在
                // runClearPlayedProbe()，同悬崖契约，无网络腿）。
                print("HARNESS clearPlayedProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runClearPlayedProbe() }
            }, bufferedBarProbe: {
                // 53-buffered-bar: 进度条缓冲段的净零探测——先等 52 的 ack
                // 串行化，armed 0.62 缓冲宽度通道后拉起全屏 cover 截图冻
                // 结进度条新缓冲段，ack 后关全屏回写还原（本体在
                // runBufferedBarProbe()，同悬崖契约，无网络腿——47819551512
                // 轮真挂流生产链在 CI CDN 掷骰失败，失败面污染了 55/56/57
                // 三个后续窗口，改走 harnessShowSampleHead 的免挂流契约：
                // 展示态镜像，算术归 core 钉测）。
                print("HARNESS bufferedBarProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runBufferedBarProbe() }
            }, drivingProbe: {
                // 55-driving: 驾驶模式的净零探测——先等 53 的 ack 串行化，拉起
                // 常暗简化播放层（菜单项本体的 fullScreenCover，无网络腿），
                // 截图冻结驾驶面（黑底 + 大封面 + 巨型传输键），ack 后关层还
                // 原（本体在 runDrivingProbe()，同悬崖契约）；finishSmoke 随
                // 单点兜底铁律移到本 probe 的自身完成路径（dfef762）。
                print("HARNESS drivingProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runDrivingProbe() }
            }, nerdStatsProbe: {
                // 56-nerdstats: 诊断 sheet 的净零探测——先等 55 的 ack 串行
                // 化, 拉起播放诊断 sheet（菜单项本体的 sheet, 无网络腿）,
                // 截图冻结等宽诊断行, ack 后关 sheet 还原（本体在
                // runNerdStatsProbe(), 同悬崖契约）。
                print("HARNESS nerdStatsProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runNerdStatsProbe() }
            }, subtitleProbe: {
                // 57-captions: CC 字幕的净零探测——先等 56 的 ack 串行化,
                // 错峰 1.5s 等 56 的 sheet 还原窗收净, 置位字幕开关（模型
                // setter 持久化通道）+ 种 ASCII 字幕行（样例存档真实 CC
                // 清单为空, 无网络腿）, 拉起全屏 cover 截图冻结底部黑衬
                // 字幕行, ack 后清种子还原（本体在 runSubtitleProbe(), 同
                // 悬崖契约）; finishSmoke 单点兜底移到本 probe 的自身完成
                // 路径（dfef762）。
                print("HARNESS subtitleProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runSubtitleProbe() }
            }, librarySelectProbe: {
                // 60-library-multiselect: 曲库多选的净零探测——先等 57 的
                // ack 串行化, 快照队列预态后种 5 行免挂流队列 (playing=2),
                // 拉起曲库 sheet, drill 旗让 onAppear 直接进多选并勾前两行
                // （截图冻结勾圈+批量 pills, 无网络腿）, ack 后
                // removeQueueIndices 移出 {0,1} 并还原预态（本体在
                // runLibrarySelectProbe(), 同悬崖契约）; finishSmoke 单点
                // 兜底从 57 移交到本 probe 的自身完成路径（dfef762）。
                print("HARNESS librarySelectProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runLibrarySelectProbe() }
            }, multiselectDownloadProbe: {
                // 61-multiselect-download: 批量下载的净零探测——先等 60 的
                // ack 串行化, 复用 60 的 drill 种子 (5 行免挂流队列 playing=2,
                // 曲库 sheet 直入多选勾前两行), marker 冻结三 pills 后
                // downloadSelected 走漏斗: cid=0 行在 pending 表之前短路,
                // 断言 pendingDownloadCount 0->0 (零网络腿) + toast 入 note
                // 链; finishSmoke 单点兜底从 60 移交到本 probe 的自身完成
                // 路径（dfef762 契约）。本体在 runMultiselectDownloadProbe()。
                print("HARNESS multiselectDownloadProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runMultiselectDownloadProbe() }
            }, shuffleAllProbe: {
                // 62-shuffle-all: 曲库全部随机播放的净零...真流探测——先等
                // 61 的 restored marker 串行化 (双门契约), 种 6 行真实 cid
                // 队列, 曲库 sheet 冻结「随机播放全部」按钮, ack 后
                // playLibraryShuffled 走真挂载 (真实 cid = 03-lyrics 同一
                // 挂载路由, 失败连跳不复现), 断言 queueIndex 0 + 行集合守恒
                // + roll 推进落 note 链; finishSmoke 单点兜底从 61 移交
                // 到本 probe 的自身完成路径（dfef762 契约）。本体在
                // runShuffleAllProbe()。
                print("HARNESS shuffleAllProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runShuffleAllProbe() }
            }, dedupeProbe: {
                // 63-dedupe: 队列去重的净零探测——等 62 的 restored marker
                // 串行化 (双门契约), 种 6 行免挂流队列 (row2 复用 row0 的
                // bvid, 唯一一处重复), 开队列 sheet 冻结「去重」按钮, ack
                // 后走 model 漏斗 deduplicateQueue (plan→removeQueueIndices,
                // 零网络腿), 断言 count-1 + 游标不动 + bvid 无重复落 note
                // 链; finishSmoke 单点兜底从 62 移交到本 probe 的自身完成
                // 路径（dfef762 契约）。本体在 runDedupeProbe()。
                print("HARNESS dedupeProbe fired"); fflush(stdout)
                Task<Void, Never> { await self.runDedupeProbe() }
            })
        }
    }

    private var topBar: some View {
        HStack {
            Button {} label: { Image(systemName: "chevron.down").font(.title3.weight(.medium)) }
                .accessibilityLabel("关闭播放器")
            // The mode pill takes the bar's center, YouTube Music's
            // audio/video segmented control: the flexible middle centers it
            // between the fixed clusters on both edges.
            modePicker
                .frame(maxWidth: .infinity)
            // Cast route entry, YouTube Music's top-right cast icon; the
            // volume row sheds its own picker for this.
            RoutePicker()
                .frame(width: 28, height: 28)
                .accessibilityLabel("隔空播放")
            Menu {
                // Search/queue/library fold into the overflow menu, YouTube
                // Music's bar carries only cast + overflow; every entry
                // stays reachable from the player.
                Section {
                    Button { player.isSearchPresented = true } label: { Label("搜索", systemImage: "magnifyingglass") }
                    Button { player.isQueuePresented = true } label: { Label("播放队列", systemImage: "music.note.list") }
                    Button { player.isLibraryPresented = true } label: { Label("曲库", systemImage: "books.vertical") }
                    Button { isDrivingPresented = true } label: { Label("驾驶模式", systemImage: "car.fill") }
                    Button { player.isNerdStatsPresented = true } label: { Label("播放诊断", systemImage: "stethoscope") }
                }
                Section("分享") {
                    Button("分享歌曲卡片") { player.isShareCardPresented = true }
                }
                Section("离线缓存") {
                    Text("已缓存 \(StreamCache.formattedSize(player.cacheBytesUsed))")
                    Button("管理缓存") { player.isCacheManagerPresented = true }
                    Button {
                        player.isPrecacheWifiOnly.toggle()
                    } label: {
                        Label(player.isPrecacheWifiOnly ? "仅 Wi-Fi 预缓存 ✓" : "仅 Wi-Fi 预缓存",
                              systemImage: "wifi")
                    }
                    Button("清除缓存", role: .destructive) { player.clearStreamCache() }
                }
                Section("播放历史") {
                    Button(player.isWatchHistoryPaused ? "暂停记录最近播放 ✓" : "暂停记录最近播放") {
                        player.setWatchHistoryPaused(!player.isWatchHistoryPaused)
                    }
                    Button("清除最近播放", role: .destructive) { player.clearPlayHistory() }
                }
                Section("听歌统计") {
                    Button("查看我的回顾") { player.isRecapPresented = true }
                    Text("累计 \(player.listenStatsTotal) 次播放")
                    Text("最近 7 天 \(player.listenStatsActiveDays(window: 7)) 天在听")
                    ForEach(player.listenStatsTop, id: \.bvid) { entry in
                        Text("\(entry.bvid) · \(entry.count) 次")
                    }
                }
                Section("曲间过渡") {
                    ForEach(PlaybackState.crossfadeSpans, id: \.self) { span in
                        if player.crossfadeSeconds == span {
                            Button("\(PlaybackState.crossfadeLabel(span)) ✓") { player.crossfadeSeconds = span }
                        } else {
                            Button(PlaybackState.crossfadeLabel(span)) { player.crossfadeSeconds = span }
                        }
                    }
                }
                Section("睡眠定时器") {
                    ForEach(SleepTimer.choices, id: \.self) { minutes in
                        Button("\(Int(minutes)) 分钟") { player.setSleepTimer(minutes: minutes) }
                    }
                    if player.isStopAfterTrackArmed {
                        Button("播完本曲停止 ✓") { player.setStopAfterTrack(false) }
                    } else {
                        Button("播完本曲停止") { player.setStopAfterTrack(true) }
                    }
                }
                Section("自动连播") {
                    Toggle("相关视频接续播放", isOn: Binding(
                        get: { player.isRadioOn },
                        set: { player.setRadio(on: $0) }
                    ))
                }
                Section("数据节省") {
                    Toggle("蜂窝网络仅播音频", isOn: Binding(
                        get: { player.isDataSaverOn },
                        set: { player.isDataSaverOn = $0 }
                    ))
                }
                Section("视频") {
                    Toggle("视频", isOn: Binding(
                        get: { player.isVideoPlaybackOn },
                        set: { player.setVideoPlayback($0) }
                    ))
                }
                // feat 57 CC 字幕 (YTM's captions switch): persisted through
                // the model setter so the choice survives relaunch, and the
                // fullscreen overlay's visibility reads it live.
                Section("字幕") {
                    Toggle("字幕", isOn: Binding(
                        get: { player.isSubtitlesOn },
                        set: { player.setSubtitlesOn($0) }
                    ))
                }
                // feat 59 响度均衡 (YTM's volume normalization): 对已缓存并
                // 测量的曲目把响度拉到 -14 LUFS, 未测/播放中的未缓存曲恒等。
                Section("响度均衡") {
                    Toggle("响度均衡", isOn: Binding(
                        get: { player.isLoudnessNormalizationOn },
                        set: { player.setLoudnessNormalization($0) }
                    ))
                    // 切片C 档位: 档位即时重算当前曲 amp, 已测曲目免重分析。
                    Picker("目标响度", selection: Binding(
                        get: { LocalLoudnessTargetStore.target() },
                        set: { player.setLoudnessTarget($0) }
                    )) {
                        ForEach(LocalLoudnessTargetStore.choices, id: \.self) { choice in
                            Text("\(Int(choice)) LUFS").tag(choice)
                        }
                    }
                    .disabled(!player.isLoudnessNormalizationOn)
                }
                Section("歌词字号") {
                    ForEach(LyricScale.steps, id: \.self) { scale in
                        if player.lyricScale == scale {
                            Button("\(LyricScale.label(for: scale)) ✓") { player.setLyricScale(scale) }
                        } else {
                            Button(LyricScale.label(for: scale)) { player.setLyricScale(scale) }
                        }
                    }
                }
                // 外观 (YTM's appearance settings row): the selected option
                // carries ✓, tapping goes through the model (setAppearance
                // persists) and every mounted root re-tints the moment the
                // @Observable read invalidates.
                Section("外观") {
                    ForEach(LocalColorSchemeStore.Option.allCases, id: \.self) { option in
                        if player.appearance == option {
                            Button("\(option.label) ✓") { player.setAppearance(option) }
                        } else {
                            Button(option.label) { player.setAppearance(option) }
                        }
                    }
                }
                if player.isSleepTimerArmed {
                    Button("关闭定时器", role: .destructive) {
                        player.setSleepTimer(minutes: nil)
                        player.setStopAfterTrack(false)
                    }
                }
            } label: {
                Image(systemName: "ellipsis").font(.body.weight(.bold))
            }
            .accessibilityLabel("更多操作")
        }
        .foregroundStyle(.white)
        .padding(.horizontal, PlayerStyle.sidePadding)
        .padding(.top, 10)
    }

    private var volumeRow: some View {
        // The body-level @Bindable doesn't reach computed subviews; this one
        // owns its own (run 46999354882, "cannot find '$player' in scope").
        @Bindable var player = player
        return HStack(spacing: 12) {
            Image(systemName: "speaker.fill")
                .font(.footnote)
                .foregroundStyle(PlayerStyle.muted)
            Slider(value: $player.volume, in: 0...1)
                .tint(.white)
                .accessibilityLabel("音量")
            Image(systemName: "speaker.wave.3.fill")
                .font(.footnote)
                .foregroundStyle(PlayerStyle.muted)
        }
        .padding(.horizontal, PlayerStyle.sidePadding)
    }

    /// The tier chip above the album line. With several DASH tiers offered
    /// it opens the quality menu (YouTube Music's quality selector) with a
    /// checkmark on the loaded tier and a default escape hatch; otherwise it
    /// is display-only.
    private func qualityChip(label: String) -> some View {
        let chip = Text(label)
            .font(.caption.weight(.bold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color.white.opacity(0.12), in: Capsule())
            .foregroundStyle(.white.opacity(0.82))
        guard player.videoTiers.count > 1 else { return AnyView(chip) }
        return AnyView(Menu {
            ForEach(player.videoTiers, id: \.id) { tier in
                Button {
                    player.setVideoQuality(tier.id)
                } label: {
                    let name = BilibiliStreamResolver.qualityLabel(for: tier.id) ?? "\(tier.id)"
                    if tier.id == player.selectedVideoQuality {
                        Label(name, systemImage: "checkmark")
                    } else {
                        Text(name)
                    }
                }
            }
            if player.preferredVideoQuality != nil {
                Button("默认画质") { player.setVideoQuality(nil) }
            }
        } label: { chip })
    }

    private var modePicker: some View {
        HStack(spacing: 2) {
            ForEach(MusicPlayerModel.PlaybackMode.allCases) { mode in
                Button { if player.mode != mode { player.toggleMode() } } label: {
                    Image(systemName: mode == .audio ? "headphones" : "video")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(player.mode == mode ? .white : .white.opacity(0.42))
                        .frame(width: 48, height: 32)
                        .background(player.mode == mode ? Color.white.opacity(0.12) : .clear, in: Capsule())
                }
                .accessibilityLabel("切换到\(mode.rawValue)")
            }
        }
        .padding(2)
        .background(Color.black.opacity(0.12), in: Capsule())
    }

    private func artwork(proxy: GeometryProxy) -> some View {
        Group {
            if player.mode == .video {
                RemoteVideoView(player: player.videoPlayer)
            } else {
                // Audio mode shows the video's own cover (the payload's
                // cover_url is the Bilibili archive thumbnail; hdslb serves it
                // without a Referer). A placeholder covers the load window.
                AsyncImage(url: player.track.artworkURL) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    ZStack {
                        PlayerStyle.background
                        Image(systemName: "music.note")
                            .font(.system(size: 44).weight(.light))
                            .foregroundStyle(PlayerStyle.muted)
                    }
                }
            }
        }
        // Apple Music keeps a ~24pt margin on each side and caps the square
        // on iPad instead of letting it swallow the whole screen.
        .frame(width: stageSize(proxy).width, height: stageSize(proxy).height)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        // Double-tap seek, YouTube Music's video gesture: the left half
        // rewinds 10 seconds, the right half jumps 10 seconds forward. The
        // tap location is artwork-relative, so the split uses the stage
        // width, not the reader's.
        .gesture(
            SpatialTapGesture(count: 2).onEnded { value in
                let halfWidth = stageSize(proxy).width / 2
                player.seekRelative(value.location.x < halfWidth ? -10 : 10)
            }
        )
        // Horizontal swipe to skip, YouTube Music's track gesture: left
        // advances, right goes back. Horizontal must win over vertical or a
        // lazy vertical drag half-triggers a skip on release.
        .gesture(
            DragGesture(minimumDistance: 42)
                .onEnded { value in
                    let dx = value.translation.width
                    let dy = value.translation.height
                    guard abs(dx) > abs(dy), abs(dx) > 42 else { return }
                    Task { dx < 0 ? await player.skipForward() : await player.skipBackward() }
                }
        )
        // Press-and-hold 2x, YouTube Music's hold gesture: pressing the
        // artwork doubles the rate and releasing restores the persisted
        // pick. The pressing callback fires on touch-down, so the speed-up
        // starts without waiting for a duration threshold; a large
        // minimumDuration keeps the perform closure (which fires only
        // after it) out of the way, and a 44pt maximumDistance lets the
        // swipe-to-skip drag cancel the hold on its way out.
        .onLongPressGesture(minimumDuration: 10, maximumDistance: 44) {
        } onPressingChanged: { pressing in
            player.setHoldSpeed(on: pressing)
        }
        .overlay(alignment: .bottomTrailing) {
            if player.mode == .audio {
                Image(systemName: "music.note")
                    .font(.body.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(.black.opacity(0.42), in: Circle())
                    .padding(12)
            } else {
                // Video mode's expand button (YTM's fullscreen affordance);
                // the square doubles as the video, so the corner button is
                // the only way in.
                Button { isVideoFullscreen = true } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.body.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(.black.opacity(0.42), in: Circle())
                }
                .accessibilityLabel("全屏播放")
                .padding(12)
            }
        }
        .fullScreenCover(isPresented: $isVideoFullscreen) {
            VideoFullscreenView(model: player, onClose: { isVideoFullscreen = false })
        }
        .fullScreenCover(isPresented: $isDrivingPresented) {
            DrivingModeView(model: player, onClose: { isDrivingPresented = false })
        }
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            // Title row carries YouTube Music's navigable chevron: the
            // arrow marks the song's album page one tap away.
            HStack(spacing: 6) {
                Text(player.track.title).font(.title2.bold())
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(PlayerStyle.muted)
            }
            // The artist name is a tappable link (YTM's artist page): one
            // tap opens the artist's own page.
            Button {
                artistDetailName = player.track.artist
                isArtistPresented = true
            } label: {
                Text(player.track.artist)
                    .font(.subheadline)
                    .foregroundStyle(PlayerStyle.muted)
            }
            // The album line is a second link (YTM's album page): the small
            // chevron marks it navigable; an empty album name stays inert.
            if !player.track.album.isEmpty {
                Button {
                    albumDetailName = player.track.album
                    isAlbumPresented = true
                } label: {
                    HStack(spacing: 4) {
                        Text(player.track.album)
                            .font(.caption)
                            .foregroundStyle(PlayerStyle.muted)
                            .lineLimit(1)
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                            .foregroundStyle(PlayerStyle.muted)
                    }
                }
            }
            // 合集入口（YTM 专辑页的对应物）：视频归属 ugc_season 时
            // 才出现，一行打开整季列表。
            if let current = archiveDetail?.season {
                Button {
                    seasonSheetData = current
                    isSeasonPresented = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "square.stack.3d.up")
                            .font(.caption2)
                            .foregroundStyle(PlayerStyle.muted)
                        Text("合集《\(current.title)》 · \(current.items.count) 集")
                            .font(.caption)
                            .foregroundStyle(PlayerStyle.muted)
                            .lineLimit(1)
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                            .foregroundStyle(PlayerStyle.muted)
                    }
                }
            }
            // 分P入口（YTM 碟片多音轨的对应物）：视频带多 P 时才出现。
            // bvid 取当前正播 track——详情卡本身就是随歌拉取的，tap 时
            // 把快照拷进 sheet，切歌换详情不惊扰已打开的列表。
            if let current = archiveDetail, current.pages.count > 1 {
                Button {
                    pagesSheetData = PagesSheetData(
                        bvid: player.track.bvid,
                        title: current.title.isEmpty ? player.track.title : current.title,
                        author: current.ownerName,
                        pic: current.pic,
                        pages: current.pages
                    )
                    isPagesPresented = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "square.split.2x1")
                            .font(.caption2)
                            .foregroundStyle(PlayerStyle.muted)
                        Text("分P · \(current.pages.count) P")
                            .font(.caption)
                            .foregroundStyle(PlayerStyle.muted)
                            .lineLimit(1)
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                            .foregroundStyle(PlayerStyle.muted)
                    }
                }
            }
            // 相关推荐入口（YTM Radio 的对应物）：archive/related 游客
            // 可达，行自带 cid 入队零请求。不依赖 archiveDetail——所有
            // 歌都出。tap 时从正播 track 拷 bvid 快照，切歌不惊扰已打开
            // 的列表（同分P快照语义）。
            Button {
                relatedBvid = player.track.bvid
                isRelatedPresented = true
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "dot.radiowaves.left.and.right")
                        .font(.caption2)
                        .foregroundStyle(PlayerStyle.muted)
                    Text("相关推荐 · Radio")
                        .font(.caption)
                        .foregroundStyle(PlayerStyle.muted)
                        .lineLimit(1)
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundStyle(PlayerStyle.muted)
                }
            }
            // 电台运行态（YTM "Playing from" 的对应物）：radio on 时多
            // 一行来源指示，右侧 xmark 一键关电台——setRadio(on: false)
            // 状态层早就在（1810 行），此前 UI 零显示、开关无处可按。
            if player.isRadioOn {
                HStack(spacing: 4) {
                    Image(systemName: "dot.radiowaves.left.and.right")
                        .font(.caption2)
                        .foregroundStyle(PlayerStyle.muted)
                    Text("电台播放中")
                        .font(.caption)
                        .foregroundStyle(PlayerStyle.muted)
                        .lineLimit(1)
                    Spacer(minLength: 12)
                    Button {
                        player.setRadio(on: false)
                    } label: {
                        HStack(spacing: 2) {
                            Image(systemName: "xmark")
                                .font(.caption2)
                            Text("关电台")
                                .font(.caption)
                        }
                        .foregroundStyle(PlayerStyle.muted)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, PlayerStyle.sidePadding)
    }

    /// YTM 播放页底部的 up-next 条：展示自动接续会播的那首（repeat 感知
    /// 的 upcomingIndex），tap 打开队列。YTM 在进度条下也放了这条 NEXT
    /// 提示；队列末尾且不循环时不出，与队列页的 接下来 徽记同源。
    /// feat 38: the single-column player scroll, extracted verbatim from
    /// body so the iPad split branch can lay it beside the queue pane.
    /// The moved block keeps its original indentation (swiftc does not
    /// care) so the diff is a pure move with zero re-indent churn.
    private func playerColumn(proxy: GeometryProxy) -> some View {
            ScrollView {
                VStack(spacing: 0) {
                    topBar
                    // Collapsed-player skeleton, YouTube Music's order: the
                    // artwork card leads, then title, then the chips row,
                    // the thin progress bar and the transport with the queue
                    // peek right after; the info rows (detail card, volume,
                    // quality) trail below the fold.
                    artwork(proxy: proxy)
                        .padding(.top, 10)
                    titleBlock
                        .padding(.top, 16)
                    if player.isResolveFailed {
                        // Resolve failure surfaces as an actionable chip:
                        // the playurl gate 403s intermittently and one tap
                        // usually brings the stream back.
                        Button {
                            Task { await player.retryStreams() }
                        } label: {
                            Label("重试连接", systemImage: "arrow.clockwise")
                                .font(.footnote.weight(.semibold))
                                .padding(.horizontal, 14)
                                .frame(height: 36)
                                .background(Color.red.opacity(0.25), in: Capsule())
                        }
                        .padding(.top, 10)
                    }
                    actionRow
                        .padding(.top, 16)
                    playbackControls
                        .padding(.top, 14)
                    upNextStrip
                        .padding(.top, 10)
                    videoDetailCard
                    volumeRow
                        .padding(.top, 18)
                    HStack(spacing: 8) {
                        if let quality = player.qualityLabel {
                            qualityChip(label: quality)
                        }
                        // 播放倍速 chip (YTM's playback speed): the label
                        // shows the running rate, the menu picks another.
                        Menu {
                            ForEach(PlaybackState.playbackSpeeds, id: \.self) { speed in
                                Button {
                                    player.setPlaybackSpeed(speed)
                                } label: {
                                    if speed == player.playbackSpeed {
                                        Label(PlaybackState.playbackSpeedLabel(speed), systemImage: "checkmark")
                                    } else {
                                        Text(PlaybackState.playbackSpeedLabel(speed))
                                    }
                                }
                            }
                        } label: {
                            Text(PlaybackState.playbackSpeedLabel(player.playbackSpeed))
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.white.opacity(0.12), in: Capsule())
                                .foregroundStyle(.white.opacity(0.82))
                        }
                        .accessibilityLabel("播放倍速")
                    }
                    .padding(.top, 14)
                    // The 音质 chip (YTM's audio quality setting): with
                    // several DASH audio tiers it opens the kbps menu with a
                    // checkmark on the loaded tier and the default escape
                    // hatch; a single-tier payload stays display-only.
                    if player.audioTiers.count > 1 {
                        Menu {
                            ForEach(player.audioTiers, id: \.id) { tier in
                                Button {
                                    player.setAudioQuality(tier.id)
                                } label: {
                                    let name = BilibiliStreamResolver.audioLabel(for: tier.id) ?? "\(tier.id)"
                                    if tier.id == player.selectedAudioQuality {
                                        Label(name, systemImage: "checkmark")
                                    } else {
                                        Text(name)
                                    }
                                }
                            }
                            if player.preferredAudioQuality != nil {
                                Button("默认音质") { player.setAudioQuality(nil) }
                            }
                        } label: {
                            Text(BilibiliStreamResolver.audioLabel(for: player.selectedAudioQuality) ?? "音质")
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.white.opacity(0.12), in: Capsule())
                                .foregroundStyle(.white.opacity(0.82))
                        }
                        .accessibilityLabel("音质")
                        .padding(.top, 8)
                    }
                    if player.sleepDeadline != nil {
                        // Live countdown: a TimelineView tick, because the
                        // deadline is a plain Date the UI can't observe.
                        TimelineView(.periodic(from: .now, by: 1)) { context in
                            if let text = SleepTimer.remainingText(deadline: player.sleepDeadline, now: context.date) {
                                Text("定时停止 \(text)")
                                    .font(.footnote.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(.white.opacity(0.82))
                            }
                        }
                    } else if player.isStopAfterTrackArmed {
                        Text("播完本曲后停止")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.82))
                    }
                    Text(player.diagnostics)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.45))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, PlayerStyle.sidePadding)
                        .padding(.top, 12)
                }
                .frame(maxWidth: 520)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .task(id: player.track.bvid) {
                await fetchArchiveDetail(for: player.track.bvid)
            }
            .background {
                // Ambient mode: the artwork blown up, heavily blurred and
                // pushed behind the thematic tint — the player backdrop
                // paints from the album art the way YTM's does. The tint
                // relaxes to a veil once the art decodes; until then (and
                // on failure) it stays the solid brand background.
                // feat 50 封面主色渐变: once the sampler lands a dominant
                // hex the backdrop becomes the cover's own gradient (the
                // dominant tint darkening toward the bottom) and replaces
                // the blur-and-veil pair entirely — one backdrop authority
                // at a time, so the blur never muddies the dominant hue.
                ZStack {
                    if player.dominantBackdrop.isEmpty {
                        if let ambient = player.ambientArtwork {
                            Image(uiImage: ambient)
                                .resizable()
                                .scaledToFill()
                                .clipped()
                                .blur(radius: 56)
                                .scaleEffect(1.35)
                                .ignoresSafeArea()
                                .transition(.opacity)
                        }
                        (player.themeColor ?? PlayerStyle.background)
                            .opacity(player.ambientArtwork == nil ? 1 : 0.62)
                            .ignoresSafeArea()
                    } else {
                        PlayerStyle.dominantColor(player.dominantBackdrop)
                            .ignoresSafeArea()
                        LinearGradient(
                            colors: [.black.opacity(0), .black.opacity(0.45)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .ignoresSafeArea()
                    }
                }
                .animation(.easeInOut(duration: 0.5), value: player.themeColor)
            }
    }

    @ViewBuilder private var upNextStrip: some View {
        if horizontalSizeClass != .regular {
            upNextStripContent
        }
    }

    private var upNextStripContent: some View {
        Group {
            if let next = player.upcomingIndex, next != player.queueIndex {
                Button {
                    player.isQueuePresented = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "list.bullet")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(PlayerStyle.muted)
                        Text("下一首")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(PlayerStyle.muted)
                        Text(player.queue[next].title)
                            .font(.footnote)
                            .foregroundStyle(.white.opacity(0.9))
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                            .foregroundStyle(PlayerStyle.muted)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .background(PlayerStyle.surface, in: Capsule())
                }
                .accessibilityLabel("打开队列")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, PlayerStyle.sidePadding)
    }

    /// 视频详情卡：view(bvid) 的 UP 主与播放/点赞/评论。布局对齐 YTM 后
    /// 从标题下挪进传输行下的 info 区，主骨架只留到队列 peek。拉取失败
    /// 或风控拒绝时整卡隐藏——详情是增强不是依赖（这条接口的 WAF 放行
    /// 本地 curl 探不到，CI 是唯一裁决）。
    private var videoDetailCard: some View {
        Group {
            if let detail = archiveDetail {
                HStack(spacing: 10) {
                    if let pic = detail.pic {
                        AsyncImage(url: pic) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            Rectangle().fill(Color.white.opacity(0.12))
                        }
                        .frame(width: 48, height: 48)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(detail.ownerName)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text("\(BiliVideoDetail.countText(detail.view)) 播放 · \(BiliVideoDetail.countText(detail.like)) 点赞 · \(BiliVideoDetail.countText(detail.reply)) 评论")
                            .font(.caption2)
                            .foregroundStyle(PlayerStyle.muted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
            }
        }
        .padding(.horizontal, PlayerStyle.sidePadding)
        .padding(.top, 14)
    }

    /// 随歌切换取详情，两腿梯子：view（带 UP 主）→ archive/stat（裸
    /// 统计，作者名用搜索行的 artist 兜底）→ 整卡隐藏。run 47337938049
    /// 证实 view 的 WAF 挑战按请求掷骰（同会话四拍全拦），所以第二条腿
    /// 换端点画像而不是同端点重试。await 期间可能已切歌，旧 bvid 不回填；
    /// 成败都打 stdout，控制台行是裁决证据（02 截图可能抢在超时前）。
    private func fetchArchiveDetail(for bvid: String) async {
        if let detail = try? await BiliDirectClient.shared.view(bvid: bvid) {
            guard player.track.bvid == bvid else { return }
            archiveDetail = detail
            print("VIEW detail ok \(bvid) owner=\(detail.ownerName) view=\(detail.view)"); fflush(stdout)
            return
        }
        if let stats = try? await BiliDirectClient.shared.archiveStat(bvid: bvid),
           player.track.bvid == bvid {
            archiveDetail = BiliVideoDetail(
                title: player.track.title,
                pic: player.track.artworkURL,
                ownerName: player.track.artist,
                view: stats.view,
                like: stats.like,
                reply: stats.reply
            )
            print("VIEW stat fallback ok \(bvid) artist=\(player.track.artist) view=\(stats.view)"); fflush(stdout)
            return
        }
        print("VIEW detail unavailable for \(bvid)"); fflush(stdout)
        archiveDetail = nil
    }

    @State private var archiveDetail: BiliVideoDetail?
    @State private var isPlaylistPromptPresented = false
    @State private var newPlaylistName = ""
    /// The artist page (YTM's artist page), opened from the title block.
    @State private var isArtistPresented = false
    @State private var artistDetailName = ""
    /// The album page (YTM's album page), opened from the title block's
    /// album line.
    @State private var isAlbumPresented = false
    @State private var albumDetailName = ""
    /// 合集页（YTM 专辑页的对应物）：view 响应里的 ugc_season。tap 时
    /// 把当下快照拷进 sheet，切歌换详情不惊扰已打开的列表。
    @State private var isSeasonPresented = false
    @State private var seasonSheetData: BiliSeason?
    /// 分P页（YTM 碟片多音轨的对应物）：view 响应里的 data.pages。
    /// 快照语义同合集；bvid 在 tap 时从正播 track 取。
    @State private var isPagesPresented = false
    @State private var pagesSheetData: PagesSheetData?
    /// Fullscreen video (YTM's video expand), opened from the square's
    /// corner button and closed from the fullscreen overlay.
    @State private var isVideoFullscreen = false
    /// Driving mode (YTM's simplified in-car playback): an always-dark,
    /// oversize-control layer over the regular player, opened from the
    /// overflow menu and closed from its own exit button.
    @State private var isDrivingPresented = false
    /// Comment sheet (YTM's comment page), opened from the action row's
    /// comment chip; the view fetches its own pages.
    @State private var isCommentsPresented = false
    /// 相关推荐页（YTM Radio 的对应物）：archive/related 游客可达，行
    /// 自带 cid。bvid 在 tap 时从正播 track 快照。
    @State private var isRelatedPresented = false
    @State private var relatedBvid = ""

    private var actionRow: some View {
        // Horizontally scrollable, YouTube Music's action chips row: the
        // row grew past five chips (the share chip went icon-only for
        // exactly this overflow), so scrolling replaces compression.
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                // Like chip, YouTube Music's thumb pair: the up thumb toggles
            // and persists locally; the down thumb records 不感兴趣 — it
            // unlikes, drops the track from the daily mix and skips it.
            HStack(spacing: 0) {
                Button { player.toggleLike() } label: {
                    HStack(spacing: 8) {
                        Image(systemName: player.isLiked ? "hand.thumbsup.fill" : "hand.thumbsup")
                            .foregroundStyle(player.isLiked ? Color.yellow : Color.white)
                        Text("615")
                    }
                    .padding(.leading, 12)
                    .frame(height: 40)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(player.isLiked ? "取消点赞" : "点赞")
                Divider().frame(height: 20)
                Button { player.toggleDislike() } label: {
                    Image(systemName: player.isDisliked ? "hand.thumbsdown.fill" : "hand.thumbsdown")
                        .foregroundStyle(player.isDisliked ? Color.yellow : Color.white)
                        .padding(.horizontal, 12)
                        .frame(height: 40)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(player.isDisliked ? "取消踩" : "踩")
            }
            .background(PlayerStyle.surface, in: Capsule())
            // Lyrics chip, YouTube Music's quote-icon chip: opens the same
            // lyrics sheet the column's old bottom button did.
            Button {
                player.isLyricsPresented = true
            } label: {
                HStack(spacing: 6) { Image(systemName: "text.quote"); Text("歌词") }
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .background(PlayerStyle.surface, in: Capsule())
                    .lineLimit(1)
            }
            .accessibilityLabel("歌词")
            // Comments chip, YouTube Music's comment entry: opens the
            // comment sheet fetched from reply/main. The count is the real
            // archive reply total (raw digits — countText's 万/亿 are CJK
            // and CJK glyphs vanish under minimumScaleFactor chips, CI
            // 46895213889); without a detail card the chip is icon-only.
            Button {
                isCommentsPresented = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "bubble.left.fill")
                    if let reply = archiveDetail?.reply {
                        Text(String(reply))
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: 40)
                .background(PlayerStyle.surface, in: Capsule())
                .lineLimit(1)
            }
            .accessibilityLabel("评论")
            // Bare number: this chip shares the row with four others and
            // gets compressed, and CJK text under minimumScaleFactor +
            // lineLimit(1) lost its glyph entirely (CI 46895213889). The
            // play icon carries the meaning; the queue row shows the unit.
            actionButton("play.fill", value: "\(player.playCount(for: player.track.bvid))")
            // Save chip, YouTube Music's save-to-playlist menu: every local
            // list toggles the playing track's membership; 新建歌单 creates
            // a list with the track already in it.
            Menu {
                ForEach(player.playlists, id: \.name) { playlist in
                    Button(player.isInPlaylist(playlist.name) ? "\(playlist.name) ✓" : playlist.name) {
                        player.togglePlaylist(playlist.name)
                    }
                }
                Button("新建歌单…") { isPlaylistPromptPresented = true }
            } label: {
                HStack(spacing: 6) { Image(systemName: "plus"); Text("Save") }
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .background(PlayerStyle.surface, in: Capsule())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .accessibilityLabel("保存到歌单")
            // Share chip, YouTube Music's share menu: plain link, or one
            // stamped with ?t=<seconds> so Bilibili's web player opens the
            // recipient straight at this moment.
            Menu {
                ShareLink(item: player.track.bilibiliURL) {
                    Label("分享", systemImage: "arrowshape.turn.up.right.fill")
                }
                ShareLink(item: BilibiliLink.timeStamped(player.track.bilibiliURL, at: player.progress * player.duration)) {
                    Label("从当前进度分享 (\(timeString))", systemImage: "clock")
                }
            } label: {
                // Icon only, YouTube Music's share chip: the share count is
                // not public there, and the row's five chips overflowed the
                // screen edge with the padded count (CI 02 captures showed
                // the chip's right edge clipped since it landed).
                Image(systemName: "arrowshape.turn.up.right.fill")
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .background(PlayerStyle.surface, in: Capsule())
            }
            .accessibilityLabel("分享")
            }
            .padding(.horizontal, PlayerStyle.sidePadding)
        }
        .font(.callout.weight(.semibold))
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .alert("新建歌单", isPresented: $isPlaylistPromptPresented) {
            TextField("歌单名称", text: $newPlaylistName)
            Button("创建") {
                player.createPlaylist(named: newPlaylistName.trimmingCharacters(in: .whitespaces))
                newPlaylistName = ""
            }
            Button("取消", role: .cancel) { newPlaylistName = "" }
        } message: {
            Text("将当前曲目加入新歌单")
        }
    }

    private func actionButton(_ symbol: String, value: String) -> some View {
        HStack(spacing: 6) { Image(systemName: symbol); Text(value) }
            .padding(.horizontal, 14)
            .frame(height: 40)
            .background(PlayerStyle.surface, in: Capsule())
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }

    private var playbackControls: some View {
        VStack(spacing: 12) {
            ScrubSlider(model: player).padding(.horizontal, PlayerStyle.sidePadding)
            // No standalone time labels, YouTube Music's collapsed player:
            // the scrubber alone carries progress, the transport row starts
            // right under the thin bar.
            HStack(spacing: 12) {
                controlButton("shuffle", label: "随机播放", active: player.isShuffle) { player.toggleShuffle() }
                controlButton("backward.fill", label: "上一首") { Task { await player.skipBackward() } }
                Button { player.togglePlayback() } label: {
                    ZStack {
                        // Buffering spinner replaces the glyph while AVPlayer
                        // waits on the CDN, Apple-Music style.
                        if player.isBuffering {
                            ProgressView()
                                .tint(PlayerStyle.background)
                        } else {
                            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 32, weight: .bold))
                                .foregroundStyle(PlayerStyle.background)
                        }
                    }
                    .frame(width: 76, height: 76)
                    .background(.white, in: Circle())
                }
                .accessibilityLabel(player.isBuffering ? "缓冲中" : (player.isPlaying ? "暂停" : "播放"))
                controlButton("forward.fill", label: "下一首") { Task { await player.skipForward() } }
                controlButton(player.repeatMode == .one ? "repeat.1" : "repeat", label: "循环播放", active: player.repeatMode != .off) { player.cycleRepeatMode() }
            }
        }
    }

    private var timeString: String { PlaybackState.clockText(player.elapsedSeconds) }
    private var durationString: String { PlaybackState.clockText(player.duration) }

    /// 44pt touch target per HIG; inactive modes dim like the mode picker.
    private func controlButton(_ symbol: String, label: String, active: Bool = true, action: (() -> Void)? = nil) -> some View {
        Button(action: action ?? {}) {
            Image(systemName: symbol)
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(active ? Color.white : Color.white.opacity(0.42))
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel(label)
    }
}

/// One lyric line's full render for both modes: the plain sheet keeps the
/// timestamp column at the sheet's base sizes; the immersive mode (YTM's
/// immersive lyrics) drops the timestamp, lifts the active line past the
/// largest font step, and fades lines by their distance from the playhead.
/// Extracted as its own struct so neither the sheet body nor the ForEach
/// closure carries inline conditional view logic (the type-check cliff
/// contract).
private struct LyricLineRow: View {
    @Environment(MusicPlayerModel.self) private var player
    let line: LyricLine
    let isActive: Bool
    let distance: Int
    let immersive: Bool
    let scale: Double
    let translated: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: immersive ? 0 : 16) {
            if !immersive {
                Text(line.time)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(PlayerStyle.muted)
                    .frame(width: 38, alignment: .leading)
            }
            VStack(alignment: .leading, spacing: 3) {
                let size = immersive
                    ? (isActive ? LyricScale.immersiveActiveSize(for: scale) : LyricScale.immersiveRestSize(for: scale))
                    : (isActive ? LyricScale.activeSize(for: scale) : LyricScale.restSize(for: scale))
                Text(line.text)
                    .font(.system(size: CGFloat(size), weight: isActive ? .bold : .medium))
                    .foregroundStyle(immersive ? .white : (isActive ? .white : PlayerStyle.muted))
                    .opacity(immersive ? LyricScale.immersiveOpacity(distance: distance) : 1)
                if let translated {
                    Text(translated)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white.opacity(0.55))
                }
            }
        }
        // Tap a line to jump there (YTM lyrics); the currentLyricIndex
        // change drives the auto-scroll. Long-press opens YTM's line share
        // card: the quoted line plus where in the song it lands.
        .contentShape(Rectangle())
        .onTapGesture { player.seekToLyric(seconds: line.seconds) }
        .contextMenu {
            ShareLink(item: PlaybackState.lyricShareText(line: line.text, track: player.track.title, artist: player.track.artist, at: line.seconds)) {
                Label("分享歌词", systemImage: "square.and.arrow.up")
            }
            Button { UIPasteboard.general.string = line.text } label: {
                Label("复制歌词", systemImage: "doc.on.doc")
            }
        }
    }
}

struct LyricsView: View {
    @Environment(MusicPlayerModel.self) private var player
    /// YTMD's pause-on-manual-scroll (docs/player-architecture.md): a drag
    /// within the resume window suppresses the auto-center so reading isn't
    /// yanked back to the active line.
    @State private var lastUserScroll = Date.distantPast

    /// 翻译显隐,初值读持久开关;切换时先写 UserDefaults 再同步内存,
    /// 重启后偏好不丢。
    @State private var translationOn = LyricsTranslationPreference.isOn()

    /// 沉浸歌词 (YouTube Music's immersive lyrics): 会话态开关,不持久化——
    /// 和 YTM 一样进入下一曲/重开会退回普通模式。chrome 隐去、活动行放大、
    /// 远行渐隐 (LyricScale.immersive* 的纯函数消费方)。
    @State private var immersive = false

    /// 沉浸开关,样式沿用校准/翻译行的 bordered 胶囊;沉浸中实白以保证在
    /// 纯歌词画面上仍可见可按。
    private var immersiveToggle: some View {
        Button {
            withAnimation { immersive.toggle() }
        } label: {
            Label(immersive ? "退出沉浸" : "沉浸",
                  systemImage: immersive ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                .font(.caption.weight(.semibold))
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .tint(immersive ? .white : Color.white.opacity(0.42))
        .accessibilityLabel(immersive ? "退出沉浸歌词" : "沉浸歌词")
    }

    /// Lyrics calibration (the 提前/延后 nudges): steps the persisted
    /// per-track offset in half-second increments. ASCII step labels keep
    /// the row readable at small sizes; a zeroed offset reads as 校准 and
    /// stores nothing.
    private var lyricCalibrationRow: some View {
        HStack(spacing: 10) {
            Button { player.adjustLyricOffset(-0.5) } label: {
                Text("-0.5s").font(.caption.monospacedDigit().weight(.semibold))
            }
            Text(player.lyricOffsetLabel).font(.caption.monospacedDigit()).foregroundStyle(PlayerStyle.muted)
            Button { player.adjustLyricOffset(0.5) } label: {
                Text("+0.5s").font(.caption.monospacedDigit().weight(.semibold))
            }
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .tint(.white)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("歌词校准")
    }

    /// 翻译开关 (YTM 的 lyrics translation toggle): 本曲无翻译数据时整颗
    /// 不渲染。样式沿用校准行的 bordered 胶囊,active 态同 controlButton
    /// (实白 vs 42% 白)。
    private var translationToggle: some View {
        Button {
            let next = !translationOn
            LyricsTranslationPreference.set(next)
            translationOn = next
        } label: {
            Label("翻译", systemImage: translationOn ? "character.book.closed.fill" : "character.book.closed")
                .font(.caption.weight(.semibold))
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .tint(translationOn ? .white : Color.white.opacity(0.42))
        .accessibilityLabel(translationOn ? "关闭歌词翻译" : "开启歌词翻译")
    }

    /// 歌词卡片分享入口 (YTM 的 share-lyrics): 本曲无歌词时整颗不渲染。
    /// 点开 LyricShareCardSheet, 以当前行窗口离屏渲染分享图。样式沿用
    /// 校准/翻译行的 bordered 胶囊。
    private var lyricCardButton: some View {
        Button {
            player.isLyricCardPresented = true
        } label: {
            Label("歌词卡片", systemImage: "text.quote")
                .font(.caption.weight(.semibold))
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .tint(.white)
        .accessibilityLabel("分享歌词卡片")
    }

    /// 译文按原文行的时间戳索引:渲染时逐行查表,某行没有对应译文
    /// (远端曲目/部分行缺译)就只渲染原文。
    private var translationBySeconds: [Double: String] {
        Dictionary(player.track.lyricsTranslation.map { ($0.seconds, $0.text) },
                   uniquingKeysWith: { first, _ in first })
    }

    var body: some View {
        @Bindable var player = player
        ZStack {
            (player.themeColor ?? PlayerStyle.background).ignoresSafeArea()
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        if immersive {
                            // 沉浸态的顶行只留退出钮 (右上角);标题与校准/
                            // 翻译行全部隐去 (YTM 的 immersive lyrics)。
                            HStack { Spacer(); immersiveToggle }
                        } else {
                            Text("歌词").font(.title2.bold())
                            HStack {
                                lyricCalibrationRow
                                Spacer()
                                if !player.track.lyrics.isEmpty { lyricCardButton }
                                if !player.track.lyricsTranslation.isEmpty { translationToggle }
                                immersiveToggle
                            }
                        }
                        if player.track.lyrics.isEmpty {
                            Text("暂无歌词").foregroundStyle(PlayerStyle.muted)
                        }
                        ForEach(Array(player.track.lyrics.enumerated()), id: \.element.id) { index, line in
                            LyricLineRow(
                                line: line,
                                isActive: index == player.currentLyricIndex,
                                distance: abs(index - player.currentLyricIndex),
                                immersive: immersive,
                                scale: player.lyricScale,
                                translated: translationOn ? translationBySeconds[line.seconds] : nil)
                                .id(line.id)
                        }
                    }
                    .padding(28)
                }
                .simultaneousGesture(
                    DragGesture(minimumDistance: 8).onChanged { _ in lastUserScroll = Date() }
                )
                .onChange(of: player.currentLyricIndex) { _, index in
                    guard player.track.lyrics.indices.contains(index) else { return }
                    guard Date().timeIntervalSince(lastUserScroll) > 3 else { return }
                    withAnimation { proxy.scrollTo(player.track.lyrics[index].id, anchor: .center) }
                }.onAppear {
                // 22 的演练键在此消费即清：smoke probe 呈现前种入，正常
                // 打开键不存在读到 false——产品语义仍是会话态（重开退回
                // 普通模式），smoke 层唯一的受控入口。
                immersive = LyricScale.LyricsImmersiveSeed.consume()
                player.note("lyrics view appeared")
            } }
        }
        // 歌词卡片锚在本 LyricsView 的 ZStack 上 (sheet 叠 sheet 必须挂
        // 在被呈现层自身, 跨上下文唤起会静默失效——22/24 的同一铁律)。
        .sheet(isPresented: $player.isLyricCardPresented) {
            LyricShareCardSheet(player: player)
        }
    }
}

/// The recap sheet (YouTube Music's Recap): the three stat cards (total
/// plays, estimated listening minutes, active days inside the trailing
/// week) over the top-played tracks resolved to titles. Extracted as its
/// own struct so the settings List and this body stay outside each
/// other's type-check cliff; all the numbers come from the pure
/// `ListenStats` layer the core tests pin.
/// 56-nerdstats 播放诊断 (YTM ⋮ → Stats for nerds): 等宽行列表渲染
/// model 组装好的引擎状态行 (源挂载/音质/缓冲健康/时钟/开关), 数值随
/// 呈现时刻实时读——组装态留 model, 本视图零本地状态。
struct NerdStatsSheet: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    ForEach(Array(player.nerdDiagnosticLines.enumerated()), id: \.offset) { _, line in
                        Text(line)
                            .font(.system(.footnote, design: .monospaced))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .foregroundStyle(PlayerStyle.muted)
                            .padding(.vertical, 9)
                            .padding(.horizontal, 14)
                            .background(PlayerStyle.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }
                .padding(18)
            }
            .background(PlayerStyle.background.ignoresSafeArea())
            .navigationTitle("播放诊断")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .appColorScheme()
    }
}

struct RecapSheet: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var player = player
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    HStack(spacing: 14) {
                        recapCard(value: player.listenStatsTotal, label: "累计播放")
                        recapCard(value: player.listenStatsMinutes, label: "收听分钟")
                        recapCard(value: player.listenStatsActiveDays(window: 7), label: "7 天活跃")
                    }
                    let top = player.listenStatsTopRows
                    if top.isEmpty {
                        Text("还没有收听记录")
                            .foregroundStyle(PlayerStyle.muted)
                            .padding(.top, 32)
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(top.enumerated()), id: \.element.bvid) { rank, row in
                                RecapRow(rank: rank + 1, row: row)
                                if rank < top.count - 1 {
                                    Divider().padding(.leading, 44)
                                }
                            }
                        }
                        .background(PlayerStyle.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                }
                .padding(18)
            }
            .background(PlayerStyle.background.ignoresSafeArea())
            .navigationTitle("我的回顾")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        player.isRecapSharePresented = true
                    } label: {
                        Label("分享回顾卡片", systemImage: "square.and.arrow.up")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
            // 回顾分享卡片锚在本 sheet 内部: 项目呈现契约里 sheet 叠
            // sheet 必须挂在被呈现层上 (跨上下文唤起会静默失效), 挂载
            // 在播放器节点的话还要赌与 recap sheet 的呈现次序。
            .sheet(isPresented: $player.isRecapSharePresented) {
                RecapShareCardSheet(player: player)
            }
        }
        .appColorScheme()
    }

    /// One stat card: the number speaks, the caption labels it. `.gauge`
    /// keeps the three cards visually distinct from rows.
    private func recapCard(value: Int, label: String) -> some View {
        VStack(spacing: 6) {
            Text("\(value)")
                .font(.system(size: 30, weight: .bold).monospacedDigit())
                .foregroundStyle(.white)
            Text(label)
                .font(.caption)
                .foregroundStyle(PlayerStyle.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(PlayerStyle.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

/// One recap rank row: the rank chip, the resolved title/artist (a bvid
/// that never queued renders as its raw id), and the play-count badge.
private struct RecapRow: View {
    let rank: Int
    let row: (bvid: String, count: Int, title: String, artist: String, duration: Int?)

    var body: some View {
        HStack(spacing: 12) {
            Text("\(rank)")
                .font(.headline.monospacedDigit())
                .foregroundStyle(rank <= 3 ? .white : PlayerStyle.muted)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(row.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                if !row.artist.isEmpty {
                    Text(row.artist)
                        .font(.caption)
                        .foregroundStyle(PlayerStyle.muted)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            if let duration = row.duration {
                Text("\(duration / 60):\(String(format: "%02d", duration % 60))")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(PlayerStyle.muted)
            }
            Text("\(row.count) 次")
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(PlayerStyle.surface)
                .clipShape(Capsule())
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }
}

/// One rendered History bucket in the queue sheet: the section label and
/// its queue indices, Identifiable so the List's ForEach keys sections by
/// label without tuple keypath edge cases.
private struct HistorySection: Identifiable {
    let label: String
    let indices: [Int]
    var id: String { label }
    /// Group-qualified row identity: a bare enumerated offset would collide
    /// across the sibling sections sharing this List's identity space (the
    /// queue rows above key on the Int queue index, liked and chart rows on
    /// their own offsets).
    var identifiableIndices: [(id: String, index: Int)] {
        indices.enumerated().map { ("\(id)#\($0.offset)", $0.element) }
    }
}

/// Stable scroll anchor at the top of the 最近播放 block, for the smoke
/// tour's history capture. Kept off the row identity space above.
private enum HistoryScrollAnchor {
    static let id = "history-block-top"
}

/// 搜索页（YTM 的 search 页）：App 直连 B 站搜索（BiliDirectClient），
/// 结果行点加号入队。入队要过 pagelist 补 cid，所以行按钮是异步的，
/// 进行中的 bvid 挂在 pendingBvids 上避免连点重复请求。
/// YTM's now-playing mark on a search row: three white bars bouncing on a
/// timeline (the app's accent in this theme is white). TimelineView keeps
/// the motion frame-independent; a frozen screenshot still shows the bars,
/// so CI evidence survives.
struct PlayingBarsIndicator: View {
    var body: some View {
        TimelineView(.animation) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            HStack(spacing: 2) {
                ForEach(0..<3, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Color.primary)
                        .frame(width: 3, height: 6 + 6 * abs(sin(t * 3 + Double(i) * 0.9)))
                }
            }
            .frame(height: 14, alignment: .bottom)
        }
        .accessibilityLabel("正在播放")
    }
}

/// 评论页（YTM 的 comment sheet）：从 actionRow 的评论 chip 打开，
/// x/v2/reply/main cursor 翻页热门序拉取。加载失败显示可重试的错误
/// 行——评论是增强不是依赖，网络在 CI 上偶发 WAF 挑战（详情卡先例），
/// 失败不得把 sheet 变成白屏。
struct CommentsView: View {
    let bvid: String
    @Environment(\.dismiss) private var dismiss
    @State private var comments: [BiliComment] = []
    @State private var nextCursor: Int?
    @State private var isEnd = false
    @State private var allCount = 0
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var sortMode = CommentSort.hot

    private enum FetchStage { case first, more }

    /// mode=3 热门序（端点缺省）、mode=2 时间序（2026-12-05 探针：
    /// mode=2 首页 ctime 严格降序，两模式免签可达）。
    private enum CommentSort: Int, CaseIterable {
        case hot = 3
        case newest = 2

        var label: String {
            switch self {
            case .hot: return "热门优先"
            case .newest: return "最新优先"
            }
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if comments.isEmpty {
                    emptyState
                } else {
                    listState
                }
            }
            .navigationTitle("评论")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .appColorScheme()
        .task { await load(.first) }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            if isLoading && comments.isEmpty {
                ProgressView().tint(Color.primary)
            } else if let message = errorMessage {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(Color.secondary)
                    .multilineTextAlignment(.center)
                Button("重试") { Task { await load(.first) } }
                    .buttonStyle(.borderedProminent)
            } else {
                Image(systemName: "bubble.left")
                    .font(.title2)
                    .foregroundStyle(Color.secondary)
                Text("还没有评论")
                    .font(.footnote)
                    .foregroundStyle(Color.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var listState: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                sortChips
                ForEach(comments) { comment in
                    CommentRow(bvid: bvid, comment: comment)
                        .padding(.horizontal, PlayerStyle.sidePadding)
                    if comment.id != comments.last?.id { Divider().opacity(0.4) }
                }
                footer
                    .padding(.horizontal, PlayerStyle.sidePadding)
                    .padding(.vertical, 12)
            }
            .padding(.vertical, 8)
        }
    }

    @ViewBuilder private var footer: some View {
        if isEnd {
            Text("没有更多评论了 · 共 \(allCount) 条")
                .font(.caption)
                .foregroundStyle(Color.secondary)
                .frame(maxWidth: .infinity, alignment: .center)
        } else if isLoading {
            HStack(spacing: 8) {
                ProgressView().tint(Color.primary)
                Text("加载中…")
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .center)
        } else if let message = errorMessage {
            VStack(spacing: 8) {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
                Button("重试") { Task { await load(.more) } }
                    .font(.caption)
                    .buttonStyle(.bordered)
            }
            .frame(maxWidth: .infinity, alignment: .center)
        } else {
            // 滚动到底自动翻页（YouTube Music 的评论区没有手动按钮）：
            // footer 进入视口即触发下一页，保留可点的按钮兜底以防
            // onAppear 在 LazyVStack 里被跳过。
            Button("加载更多") { Task { await load(.more) } }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity, alignment: .center)
                .onAppear { Task { await load(.more) } }
        }
    }

    /// 排序 chips（同 UP 投稿页 orderChips 的惯用法）：点选即重拉首页。
    /// 换序失败回退旧列表——排序切换不该把已有内容变成失败态。
    private var sortChips: some View {
        HStack(spacing: 8) {
            ForEach(CommentSort.allCases, id: \.self) { candidate in
                Button {
                    switchSort(candidate)
                } label: {
                    Text(candidate.label)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(sortMode == candidate ? Color.primary : Color.secondary)
                        .padding(.horizontal, 14)
                        .frame(height: 32)
                        .background(sortMode == candidate ? Color.primary.opacity(0.15) : Color(uiColor: .quaternarySystemFill), in: Capsule())
                        // Fixed size: squeezed CJK glyphs vanish.
                        .fixedSize()
                }
            }
            Spacer()
        }
        .padding(.horizontal, PlayerStyle.sidePadding)
    }

    private func switchSort(_ candidate: CommentSort) {
        guard candidate != sortMode else { return }
        sortMode = candidate
        let previous = comments
        comments = []
        nextCursor = nil
        isEnd = false
        allCount = 0
        Task {
            isLoading = true
            errorMessage = nil
            defer { isLoading = false }
            do {
                let page = try await BiliDirectClient.shared.comments(bvid: bvid, cursor: 0, mode: candidate.rawValue)
                comments = page.comments
                nextCursor = page.nextCursor
                isEnd = page.isEnd
                allCount = page.allCount
                if comments.isEmpty && !isEnd { isEnd = true }
                print("COMMENTS sort=\(candidate.rawValue) rows=\(page.comments.count) all=\(page.allCount) end=\(isEnd)"); fflush(stdout)
            } catch {
                comments = previous
                print("COMMENTS sort switch fail mode=\(candidate.rawValue): \(error)"); fflush(stdout)
            }
        }
    }

    /// 翻页加载。first 复位全部状态；more 追加。失败时保留已加载内容
    /// （more 在列表底部换错误行，first 在空态换重试按钮），错误文案
    /// 打 stdout 留证据，与 SEARCH/VIEW/COMMENTS 客户端行同一裁决链。
    private func load(_ stage: FetchStage) async {
        guard !isLoading else { return }
        let cursor: Int
        if stage == .first {
            cursor = 0
        } else {
            guard let next = nextCursor, !isEnd else { return }
            cursor = next
        }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let page = try await BiliDirectClient.shared.comments(bvid: bvid, cursor: cursor, mode: sortMode.rawValue)
            if stage == .first {
                comments = page.comments
            } else {
                comments += page.comments
            }
            nextCursor = page.nextCursor
            isEnd = page.isEnd
            allCount = page.allCount
            // 自动翻页死循环护栏：空页但游标未收尾时按到底处理，
            // 否则 footer 复现即再触发，无评论的视频会狂打接口。
            if comments.isEmpty && !isEnd { isEnd = true }
            print("COMMENTS loaded \(page.comments.count) rows cursor=\(cursor) all=\(page.allCount) end=\(isEnd)"); fflush(stdout)
        } catch {
            errorMessage = "评论加载失败，检查网络后重试"
            print("COMMENTS load fail stage=\(stage) cursor=\(cursor): \(error)"); fflush(stdout)
        }
    }
}

/// 评论列表的一行：主楼 + 可展开的楼中楼。展开状态收在行 struct 的
/// 本地 @State（队列 sheet 的教训：行级状态别往父视图搬）。首次展开时
/// 若 rcount 超过 reply/main 内联的预览数（B 站固定最多 2 条），补拉
/// x/v2/reply/reply 的全量线程，失败则保留预览并给重试按钮。
struct CommentRow: View {
    let bvid: String
    let comment: BiliComment
    @State private var isExpanded = false
    @State private var thread: [BiliComment]?
    @State private var threadFailed = false
    @State private var isLoadingThread = false

    /// 展开后展示的行：全量线程优先，否则用内联预览。
    private var visibleReplies: [BiliComment] {
        if let thread = thread { return thread }
        return comment.nested
    }

    /// rcount 超过内联预览数才需要补拉全量线程。
    private var needsThreadFetch: Bool {
        comment.nested.count < comment.nestedCount
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                AsyncImage(url: comment.avatarURL) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Circle().fill(Color.primary.opacity(0.12))
                }
                .frame(width: 32, height: 32)
                .clipShape(Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(comment.uname)
                        .font(.caption2)
                        .foregroundStyle(Color.secondary)
                        .lineLimit(1)
                    Text(comment.timeText)
                        .font(.caption2)
                        .foregroundStyle(Color(uiColor: .tertiaryLabel))
                }
                Spacer(minLength: 0)
                HStack(spacing: 4) {
                    Image(systemName: "hand.thumbsup")
                    Text(String(comment.like))
                }
                .font(.caption2)
                .foregroundStyle(Color.secondary)
            }
            Text(comment.message)
                .font(.subheadline)
                .foregroundStyle(Color.primary)
            if comment.nestedCount > 0 {
                if isExpanded {
                    ForEach(visibleReplies) { reply in
                        replyBody(reply)
                    }
                    threadFooter
                } else {
                    Button {
                        toggle()
                    } label: {
                        Label("\(comment.nestedCount) 条回复", systemImage: "arrowshape.turn.up.left")
                    }
                    .buttonStyle(.plain)
                    .font(.caption2)
                    .foregroundStyle(Color.secondary)
                }
            }
        }
    }

    /// 内联楼中楼行：缩进、小头像、名字与正文同行（B 站网页风格）。
    private func replyBody(_ reply: BiliComment) -> some View {
        HStack(alignment: .top, spacing: 8) {
            AsyncImage(url: reply.avatarURL) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Circle().fill(Color.primary.opacity(0.12))
            }
            .frame(width: 20, height: 20)
            .clipShape(Circle())
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(reply.uname)
                        .font(.caption2)
                        .foregroundStyle(Color.secondary)
                        .lineLimit(1)
                    Text(reply.timeText)
                        .font(.caption2)
                        .foregroundStyle(Color(uiColor: .tertiaryLabel))
                    Spacer(minLength: 0)
                    HStack(spacing: 3) {
                        Image(systemName: "hand.thumbsup")
                        Text(String(reply.like))
                    }
                    .font(.caption2)
                    .foregroundStyle(Color(uiColor: .tertiaryLabel))
                }
                Text(reply.message)
                    .font(.caption)
                    .foregroundStyle(Color.primary)
            }
        }
        .padding(.leading, 32)
    }

    @ViewBuilder private var threadFooter: some View {
        if isLoadingThread {
            HStack(spacing: 6) {
                ProgressView().tint(Color.primary)
                Text("加载回复…")
            }
            .font(.caption2)
            .foregroundStyle(Color.secondary)
            .padding(.leading, 32)
        } else if threadFailed && needsThreadFetch {
            HStack(spacing: 8) {
                Text("回复加载失败")
                    .font(.caption2)
                    .foregroundStyle(Color.secondary)
                Button("重试") { Task { await ensureThread() } }
                    .font(.caption2)
                    .buttonStyle(.bordered)
            }
            .padding(.leading, 32)
        } else {
            Button {
                isExpanded = false
            } label: {
                Label("收起", systemImage: "arrowshape.turn.up.left.fill")
            }
            .buttonStyle(.plain)
            .font(.caption2)
            .foregroundStyle(Color.secondary)
            .padding(.leading, 32)
        }
    }

    /// 折叠/展开的同步状态翻转；需要全量线程时把补拉丢进 Task，
    /// Button action 里不能直接 await。
    private func toggle() {
        isExpanded.toggle()
        if isExpanded {
            Task { await ensureThread() }
        }
    }

    private func ensureThread() async {
        guard thread == nil, needsThreadFetch, !isLoadingThread else { return }
        isLoadingThread = true
        threadFailed = false
        defer { isLoadingThread = false }
        do {
            let page = try await BiliDirectClient.shared.thread(bvid: bvid, rpid: comment.id)
            thread = page.comments
            print("THREAD loaded \(page.comments.count) rows root=\(comment.id) count=\(page.count)"); fflush(stdout)
        } catch {
            threadFailed = true
            print("THREAD load fail root=\(comment.id): \(error)"); fflush(stdout)
        }
    }
}

/// 搜索范围 chips 的两个档位：视频结果走 search_type=video，
/// UP主 结果走 search_type=bili_user（响应形状不同构，解码分开）。
private enum MusicSearchKind: Hashable, CaseIterable {
    case videos
    case users

    var label: String { self == .videos ? "视频" : "UP主" }
}

struct MusicSearchView: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var results: [BiliSearchItem] = []
    /// UP主 hits: the user-shaped sibling of `results` (mid-keyed rows).
    @State private var users: [BiliSearchUser] = []
    /// Scope chips (YTM's 视频/UP主 row): which result kind the keyword
    /// fetches. Chip tap re-runs the search — one request per explicit
    /// action keeps the risk-control exposure flat.
    @State private var kind: MusicSearchKind = .videos
    /// 排序筛选（YTM 的 filter row）：仅视频域有此参数；换排序即重跑
    /// 搜索（页码随 runSearch 归零），风控暴露维持一次显式动作一请求。
    @State private var sort: MusicSearchSort = .comprehensive
    /// UP主 space sheet: tapping a user row pulls their upload list
    /// (space/wbi/arc/search) into a nested sheet that reuses the same
    /// search row and enqueue path.
    @State private var isSpacePresented = false
    @State private var spaceUser: BiliSearchUser?
    @State private var spaceItems: [BiliSearchItem] = []
    @State private var isSpaceLoading = false
    @State private var spaceFailure = false
    /// 投稿列表的无限滚动游标，语义同搜索侧（spaceVideos ps=30）。
    @State private var spacePage = 1
    @State private var hasMoreSpace = false
    @State private var isLoadingMoreSpace = false
    @State private var isSearching = false
    @State private var failure = false
    @State private var failureDetail: String?
    /// 无限滚动（YTM 的结果列表滚到底自动续页）：页码与"还有没有下一页"
    /// 的游标。满页才续——"最后一页返回行数"为 0 或去重后为空就收尾；
    /// 续页失败同样收尾，不打断已有结果。
    @State private var searchPage = 1
    @State private var hasMoreResults = false
    @State private var isLoadingMore = false
    @State private var pendingBvids: Set<String> = []
    /// Recent terms: the same persisted store the queue search feeds.
    @State private var searchHistory = LocalSearchHistory.all()
    /// 打字中的实时联想（YTM 的 suggestions row）：防抖 250ms 拉一次
    /// suggest 端点；提交后清空，让位给结果列表。
    @State private var suggestions: [String] = []
    @State private var suggestTask: Task<Void, Never>?
    /// 热门榜行（YTM browse 位）：搜索页空态的音乐区榜单，cid 内联
    /// 零请求入队。失败静默——榜单缺席不值得打扰搜索主流程。
    @State private var chartRows: [BiliRelatedRow] = []
    @State private var chartLoaded = false
    /// 榜单区排序切换（热门榜 ranking/v2 ↔ 音乐区最新投稿）。「最新」
    /// 行不带内联 cid，走搜索行同款 firstCID 补齐路径。
    @State private var chartShowsLatest = false
    @State private var latestRows: [BiliSearchItem] = []
    @State private var latestLoaded = false
    /// 最新投稿的子分区（YTM New releases 的风格分档）：tids 全部来自
    /// 探针实测——235/198 老分区表已漂到运动区，硬编码旧表会混进篮球。
    @State private var latestTids: UInt64 = 28
    @State private var isSwitchingLatestZone = false
    @FocusState private var fieldFocused: Bool

    /// 最新投稿子分区（YTM New releases 的风格分档）。tids 探针实测
    /// （kw=音乐+pubdate，typename 与标签吻合才收录）：28 全部/31 翻
    /// 唱/59 演奏/29 音乐现场/30 VOCALOID；235/198/199 在 2026 分区
    /// 改版后返回篮球/街舞/明星舞蹈，不照旧分区表硬编码。
    private enum LatestZone: CaseIterable {
        case all, cover, perform, live, vocaloid

        var tids: UInt64 {
            switch self {
            case .all: return 28
            case .cover: return 31
            case .perform: return 59
            case .live: return 29
            case .vocaloid: return 30
            }
        }

        var label: String {
            switch self {
            case .all: return "全部"
            case .cover: return "翻唱"
            case .perform: return "演奏"
            case .live: return "现场"
            case .vocaloid: return "VOCALOID"
            }
        }
    }

    private var queuedBvids: Set<String> { Set(player.queue.map(\.bvid)) }

    private func recordSearch() {
        let updated = LocalSearchHistory.updated(searchHistory, with: query)
        guard updated != searchHistory else { return }
        searchHistory = updated
        LocalSearchHistory.save(updated)
    }

    private func runSearch(_ term: String) {
        let keyword = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !keyword.isEmpty else { return }
        query = keyword
        recordSearch()
        fieldFocused = false
        isSearching = true
        failure = false
        failureDetail = nil
        results = []
        users = []
        searchPage = 1
        hasMoreResults = false
        isLoadingMore = false
        suggestTask?.cancel()
        suggestions = []
        Task {
            defer { isSearching = false }
            switch kind {
            case .videos:
                do {
                    results = try await BiliDirectClient.shared.search(keyword: keyword, order: sort.rawValue)
                    hasMoreResults = !results.isEmpty
                    // Row count on stdout: the console can then tell a healthy
                    // signed leg from a silent empty-success without a body.
                    print("SEARCH ok rows=\(results.count)"); fflush(stdout)
                    // Test-only: park the hits so the eighth capture can drive
                    // the production enqueue path from the model.
                    player.harnessSearchResults = results
                } catch {
                    // The failure state alone can't tell a dead route from a
                    // risk-control code or a decode miss — surface the concrete
                    // error on stdout (the smoke console captures it) and in the
                    // UI so a CI screenshot is self-describing.
                    failure = true
                    failureDetail = String(describing: error)
                    print("SEARCH error: \(failureDetail)"); fflush(stdout)
                }
            case .users:
                do {
                    users = try await BiliDirectClient.shared.searchUsers(keyword: keyword)
                    hasMoreResults = !users.isEmpty
                    print("SEARCHU ok rows=\(users.count)"); fflush(stdout)
                } catch {
                    failure = true
                    failureDetail = String(describing: error)
                    print("SEARCHU error: \(failureDetail)"); fflush(stdout)
                }
            }
        }
    }

    /// 滚到底时拉下一页结果：按 bvid/mid 去重后合并，去重后为空说明
    /// 到头了（空页、风控重复页或 gaia 空成功形状），把 footer 收起来。
    /// 失败同样收尾——续页不该把已经拿到的一页结果变成失败态。
    private func loadMoreResults() {
        guard hasMoreResults, !isLoadingMore, !isSearching, !failure else { return }
        let keyword = query
        let nextPage = searchPage + 1
        isLoadingMore = true
        Task {
            defer { isLoadingMore = false }
            switch kind {
            case .videos:
                do {
                    let rows = try await BiliDirectClient.shared.search(keyword: keyword, page: nextPage, order: sort.rawValue)
                    let known = Set(results.map(\.bvid))
                    let fresh = rows.filter { !known.contains($0.bvid) }
                    print("SEARCH more p\(nextPage) rows=\(rows.count) fresh=\(fresh.count)"); fflush(stdout)
                    if fresh.isEmpty {
                        hasMoreResults = false
                    } else {
                        searchPage = nextPage
                        results += fresh
                    }
                } catch {
                    hasMoreResults = false
                    print("SEARCH more error: \(error)"); fflush(stdout)
                }
            case .users:
                do {
                    let rows = try await BiliDirectClient.shared.searchUsers(keyword: keyword, page: nextPage)
                    let known = Set(users.map(\.mid))
                    let fresh = rows.filter { !known.contains($0.mid) }
                    print("SEARCHU more p\(nextPage) rows=\(rows.count) fresh=\(fresh.count)"); fflush(stdout)
                    if fresh.isEmpty {
                        hasMoreResults = false
                    } else {
                        searchPage = nextPage
                        users += fresh
                    }
                } catch {
                    hasMoreResults = false
                    print("SEARCHU more error: \(error)"); fflush(stdout)
                }
            }
        }
    }

    private func enqueue(_ item: BiliSearchItem) {
        guard pendingBvids.insert(item.bvid).inserted else { return }
        Task {
            await player.appendSearchResult(item)
            pendingBvids.remove(item.bvid)
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                searchField
                // Scope chips appear with the query, mirroring the QueueView
                // filter row: they re-run the current keyword under the new
                // kind rather than refetching both kinds up front.
                if !query.isEmpty {
                    kindChips
                    // 排序 chips 只属于视频域：用户搜索无 order 参数。
                    if kind == .videos && suggestions.isEmpty {
                        sortChips
                    }
                }
                resultsList
            }
            .navigationTitle("搜索")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .appColorScheme()
        .sheet(isPresented: $isSpacePresented) {
            spaceSheet
        }
        .onChange(of: query) { _, newValue in
            refreshSuggestions(newValue)
        }
        .onAppear {
            // Harness seed (the QueueView's harnessQueueFilter contract:
            // state exists before presentation, consumed exactly once at
            // onAppear), so the seventh smoke capture shows the real
            // wbi-signed result list instead of the empty state.
            if let seed = player.harnessSearchQuery {
                player.harnessSearchQuery = nil
                runSearch(seed)
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Color.secondary)
            TextField("搜索歌曲或 UP 主", text: $query)
                .focused($fieldFocused)
                .submitLabel(.search)
                .onSubmit { runSearch(query) }
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button {
                    query = ""
                    results = []
                    users = []
                    suggestions = []
                    failure = false
                    fieldFocused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color.secondary)
                }
                .accessibilityLabel("清空搜索")
            }
        }
        .font(.body)
        .frame(height: 40)
        .background(.quaternary, in: Capsule())
        .padding(.horizontal, PlayerStyle.sidePadding)
        .padding(.top, 8)
    }

    @ViewBuilder private var resultsList: some View {
        if isSearching {
            Spacer()
            ProgressView()
            Spacer()
        } else if failure {
            Spacer()
            Label("搜索失败，稍后再试", systemImage: "wifi.exclamationmark")
                .foregroundStyle(Color.secondary)
            if let detail = failureDetail {
                Text(detail)
                    .font(.caption2)
                    .foregroundStyle(Color.secondary)
                    .padding(.horizontal, 24)
                    .multilineTextAlignment(.center)
            }
            Spacer()
        } else if !suggestions.isEmpty {
            // YTM's typing suggestions: live rows replace stale results
            // while the field holds an unsubmitted query. Submit clears
            // the list so the result set takes over again.
            suggestionList
        } else if query.isEmpty {
            historyList
        } else if kind == .users {
            List {
                ForEach(users, id: \.mid) { user in
                    userRow(user)
                }
                moreFooter
            }
            .listStyle(.plain)
        } else if results.isEmpty {
            Spacer()
            Label("无结果", systemImage: "magnifyingglass")
                .foregroundStyle(Color.secondary)
            Spacer()
        } else {
            List {
                ForEach(results, id: \.bvid) { item in
                    searchRow(item)
                }
                moreFooter
            }
            .listStyle(.plain)
        }
    }

    /// 无限滚动的列表尾部：滚入视口即触发续页，加载中转圈。
    /// 收起时机由 loadMoreResults 决定（空页/去重空/失败都收）。
    @ViewBuilder private var moreFooter: some View {
        if hasMoreResults {
            HStack {
                Spacer()
                if isLoadingMore {
                    ProgressView()
                } else {
                    Text("上拉加载更多")
                        .font(.caption)
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
            }
            .frame(maxWidth: .infinity)
            .listRowBackground(Color.clear)
            .onAppear { loadMoreResults() }
        }
    }

    private var historyList: some View {
        List {
            if !searchHistory.isEmpty {
                Section("最近搜索") {
                    ForEach(searchHistory, id: \.self) { term in
                        Button {
                            runSearch(term)
                        } label: {
                            HStack {
                                Label(term, systemImage: "clock.arrow.circlepath")
                                Spacer()
                                // YouTube Music's per-row ✕: drops just this
                                // term (feature 31). borderless keeps the
                                // inner tap from falling through to the row.
                                Button {
                                    let updated = LocalSearchHistory.removing(term, from: searchHistory)
                                    guard updated != searchHistory else { return }
                                    searchHistory = updated
                                    LocalSearchHistory.save(updated)
                                } label: {
                                    Image(systemName: "xmark.circle")
                                        .foregroundStyle(Color.secondary)
                                }
                                .buttonStyle(.borderless)
                                .accessibilityLabel("删除搜索记录\(term)")
                            }
                        }
                    }
                    Button("清除搜索记录", role: .destructive) {
                        searchHistory = []
                        LocalSearchHistory.clearAll()
                    }
                }
            } else {
                Text("搜一首歌试试")
                    .foregroundStyle(Color.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .listRowBackground(Color.clear)
            }
            Section {
                // 排序 chip：与 UP 投稿页 orderChips 同款 Capsule 样式
                // （fixedSize 防 CJK 字形在压缩 chip 里消失）。
                HStack(spacing: 8) {
                    chartChip("热门榜", selected: !chartShowsLatest) {
                        guard chartShowsLatest else { return }
                        chartShowsLatest = false
                    }
                    chartChip("最新投稿", selected: chartShowsLatest) {
                        guard !chartShowsLatest else { return }
                        chartShowsLatest = true
                        guard !latestLoaded else { return }
                        Task { await loadLatest(tids: latestTids) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .listRowBackground(Color.clear)

                if chartShowsLatest {
                    // 子分区横滚排：全部(28)/翻唱/演奏/现场/VOCALOID，
                    // 切换即重拉（失败回退 previous 行，同 switchOrder）。
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(LatestZone.allCases, id: \.tids) { zone in
                                chartChip(zone.label, selected: latestTids == zone.tids) {
                                    switchLatestZone(zone)
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .listRowBackground(Color.clear)

                    if latestRows.isEmpty {
                        if latestLoaded {
                            Text(isSwitchingLatestZone ? "换分区重拉中…" : "暂时拉不到最新投稿")
                                .font(.subheadline)
                                .foregroundStyle(Color.secondary)
                                .frame(maxWidth: .infinity)
                                .listRowBackground(Color.clear)
                        } else {
                            HStack { Spacer(); ProgressView() }
                                .frame(maxWidth: .infinity)
                                .listRowBackground(Color.clear)
                        }
                    } else {
                        ForEach(Array(latestRows.prefix(20)), id: \.bvid) { item in
                            chartRow(item, cid: nil)
                        }
                    }
                } else {
                    if chartRows.isEmpty {
                        HStack { Spacer(); ProgressView() }
                            .frame(maxWidth: .infinity)
                            .listRowBackground(Color.clear)
                    } else {
                        ForEach(Array(chartRows.prefix(20)), id: \.item.bvid) { row in
                            chartRow(row.item, cid: row.cid)
                        }
                    }
                }
            }
        }
        .task { await loadChart() }
    }

    /// 榜单区排序 chip：同 orderChips 的 Capsule 语言（白字白底选中态、
    /// fixedSize 防压缩 chip 里 CJK 字形消失），tap 即切模式；「最新」
    /// 首切触发懒加载。
    private func chartChip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(selected ? Color.primary : Color.secondary)
                .padding(.horizontal, 14)
                .frame(height: 32)
                .background(selected ? Color.primary.opacity(0.15) : Color(uiColor: .quaternarySystemFill), in: Capsule())
                // Fixed size: squeezed CJK glyphs vanish.
                .fixedSize()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(selected ? "\(title)（当前）" : title)
    }

    /// 榜单一次加载：失败也置位——空态不再反复打端点（同 related 的
    /// 降级信号语义，失败证据走 stdout）。
    private func loadChart() async {
        guard !chartLoaded else { return }
        chartLoaded = true
        do {
            chartRows = try await BiliDirectClient.shared.rankingChart()
            print("CHART ok rows=\(chartRows.count)"); fflush(stdout)
        } catch {
            print("CHART fail: \(error)"); fflush(stdout)
        }
    }

    /// 榜单行：样式与相关推荐行同款（封面/标题/作者·时长·播放数），
    /// 行 tap 即播、+ 只入队，pendingBvids 兼作双击去重（同搜索行语
    /// 义）。热门榜行 cid 内联零请求直通；最新投稿行 cid 为 nil，走
    /// 搜索行同款 firstCID 补齐。
    private func chartRow(_ item: BiliSearchItem, cid: UInt64?) -> some View {
        let album = chartShowsLatest ? "最新投稿" : "热门榜"
        return HStack(spacing: 12) {
            AsyncImage(url: item.pic) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Rectangle().fill(.quaternary)
            }
            .frame(width: 56, height: 36)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text("\(item.author) · \(PlaybackState.clockText(Double(item.durationSeconds))) · \(playCountLabel(item.play))")
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
                    .lineLimit(1)
            }
            Spacer()
            Button {
                guard pendingBvids.insert(item.bvid).inserted else { return }
                Task {
                    await player.appendSearchResult(item, knownCID: cid, album: album)
                    pendingBvids.remove(item.bvid)
                }
            } label: {
                if player.queue.contains(where: { $0.bvid == item.bvid }) {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Color.secondary)
                } else if pendingBvids.contains(item.bvid) {
                    ProgressView()
                } else {
                    Image(systemName: "plus")
                }
            }
            .disabled(player.queue.contains(where: { $0.bvid == item.bvid }) || pendingBvids.contains(item.bvid))
            .accessibilityLabel("加入队列")
        }
        .padding(.vertical, 2)
        .onTapGesture {
            guard pendingBvids.insert(item.bvid).inserted else { return }
            Task {
                await player.playSearchResult(item, knownCID: cid, album: album)
                pendingBvids.remove(item.bvid)
            }
        }
        // 榜单行同款菜单（YTM's result-row overflow）：下一首播放骑
        // playNext/插入路径，加入队列走原 append；cid 内联直通零请求。
        .contextMenu {
            Button {
                guard pendingBvids.insert(item.bvid).inserted else { return }
                Task {
                    await player.playSearchResultNext(item, knownCID: cid, album: album)
                    pendingBvids.remove(item.bvid)
                }
            } label: {
                Label("下一首播放", systemImage: "text.line.first.and.arrowtriangle.forward")
            }
            Button {
                guard pendingBvids.insert(item.bvid).inserted else { return }
                Task {
                    await player.appendSearchResult(item, knownCID: cid, album: album)
                    pendingBvids.remove(item.bvid)
                }
            } label: {
                Label("加入队列", systemImage: "plus.circle")
            }
            Button {
                guard pendingBvids.insert(item.bvid).inserted else { return }
                Task {
                    await player.startSearchResultRadio(item, knownCID: cid, album: album)
                    pendingBvids.remove(item.bvid)
                }
            } label: {
                Label("开始电台", systemImage: "dot.radiowaves.left.and.right")
            }
        }
    }

    /// 最新投稿一次加载：失败也置位——空态不再反复打端点（同榜单的
    /// 降级信号语义，失败证据走 stdout）。等待期间若用户又点了别的
    /// 子分区，丢弃旧结果（stale guard），避免慢腿覆盖新分区。
    private func loadLatest(tids: UInt64) async {
        latestLoaded = true
        do {
            let fetched = try await BiliDirectClient.shared.latestZone(tids: tids)
            guard tids == latestTids else {
                print("LATEST stale tids=\(tids) vs \(latestTids), discard \(fetched.count) rows"); fflush(stdout)
                return
            }
            latestRows = fetched
            print("LATEST ok tids=\(tids) rows=\(fetched.count)"); fflush(stdout)
        } catch {
            guard tids == latestTids else {
                print("LATEST fail stale tids=\(tids): \(error)"); fflush(stdout)
                return
            }
            print("LATEST fail tids=\(tids): \(error)"); fflush(stdout)
        }
    }

    /// 切子分区：同 switchOrder 的失败回退——换分区先把行清空进加载
    /// 态，失败恢复 previous 行而不是把旧分区变成空态。
    private func switchLatestZone(_ zone: LatestZone) {
        guard zone.tids != latestTids else { return }
        let previous = latestRows
        latestTids = zone.tids
        latestRows = []
        isSwitchingLatestZone = true
        Task {
            defer { isSwitchingLatestZone = false }
            do {
                let fetched = try await BiliDirectClient.shared.latestZone(tids: zone.tids)
                guard zone.tids == latestTids else {
                    print("LATEST stale switch tids=\(zone.tids) vs \(latestTids), discard \(fetched.count) rows"); fflush(stdout)
                    return
                }
                latestRows = fetched
                print("LATEST switch ok tids=\(zone.tids) rows=\(fetched.count)"); fflush(stdout)
            } catch {
                guard zone.tids == latestTids else {
                    print("LATEST switch fail stale tids=\(zone.tids): \(error)"); fflush(stdout)
                    return
                }
                latestRows = previous
                print("LATEST switch fail tids=\(zone.tids), restore previous: \(error)"); fflush(stdout)
            }
        }
    }

    private var suggestionList: some View {
        List {
            Section("搜索联想") {
                ForEach(suggestions, id: \.self) { term in
                    Button {
                        runSearch(term)
                    } label: {
                        Label(term, systemImage: "magnifyingglass")
                    }
                }
            }
        }
    }

    /// 防抖拉联想：每次键入取消上一次的拉取，静默 250ms 后再打
    /// suggest 端点；传输失败静默吞掉——联想失败不值得打扰搜索主流程。
    private func refreshSuggestions(_ term: String) {
        suggestTask?.cancel()
        let keyword = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !keyword.isEmpty else {
            suggestions = []
            return
        }
        suggestTask = Task {
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled else { return }
            let fetched = (try? await BiliDirectClient.shared.suggestions(term: keyword)) ?? []
            guard !Task.isCancelled else { return }
            suggestions = fetched
        }
    }

    private func searchRow(_ item: BiliSearchItem) -> some View {
        HStack(spacing: 12) {
            AsyncImage(url: item.pic) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Rectangle().fill(.quaternary)
            }
            .frame(width: 56, height: 36)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text("\(item.author) · \(PlaybackState.clockText(Double(item.durationSeconds))) · \(playCountLabel(item.play))")
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
                    .lineLimit(1)
            }
            Spacer()
            // The playing row carries YTM's equalizer mark; it coexists with
            // the + (a playing hit can also be queued — checkmark then).
            if player.track.bvid == item.bvid {
                PlayingBarsIndicator()
            }
            Button {
                enqueue(item)
            } label: {
                if queuedBvids.contains(item.bvid) {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Color.secondary)
                } else if pendingBvids.contains(item.bvid) {
                    ProgressView()
                } else {
                    Image(systemName: "plus")
                }
            }
            .disabled(queuedBvids.contains(item.bvid) || pendingBvids.contains(item.bvid))
            .accessibilityLabel("加入队列")
        }
        .padding(.vertical, 2)
        // Row tap plays now (YouTube Music's core interaction; the +
        // button only queues). The pending set doubles as the double-tap
        // guard, and the plus shows the same spinner while the cid
        // resolves. An already-queued hit replays its existing entry.
        .onTapGesture {
            guard pendingBvids.insert(item.bvid).inserted else { return }
            Task {
                await player.playSearchResult(item)
                pendingBvids.remove(item.bvid)
                dismiss()
            }
        }
        // YTM's result-row overflow: both queue placements live here —
        // next (directly after the sounding row) and append. An
        // already-queued hit rides the move path, so the entry stays live.
        .contextMenu {
            Button {
                guard pendingBvids.insert(item.bvid).inserted else { return }
                Task {
                    await player.playSearchResultNext(item)
                    pendingBvids.remove(item.bvid)
                }
            } label: {
                Label("下一首播放", systemImage: "text.line.first.and.arrowtriangle.forward")
            }
            Button {
                enqueue(item)
            } label: {
                Label("加入队列", systemImage: "plus.circle")
            }
            Button {
                guard pendingBvids.insert(item.bvid).inserted else { return }
                Task {
                    await player.startSearchResultRadio(item)
                    pendingBvids.remove(item.bvid)
                }
            } label: {
                Label("开始电台", systemImage: "dot.radiowaves.left.and.right")
            }
        }
    }

    /// Scope chips (YTM's results-page filter row): same capsule idiom as
    /// the QueueView filter chips, but a tap re-runs the keyword under the
    /// new kind instead of filtering locally.
    private var kindChips: some View {
        HStack(spacing: 8) {
            ForEach(MusicSearchKind.allCases, id: \.self) { candidate in
                Button {
                    guard candidate != kind else { return }
                    kind = candidate
                    runSearch(query)
                } label: {
                    Text(candidate.label)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(kind == candidate ? Color.primary : Color.secondary)
                        .padding(.horizontal, 14)
                        .frame(height: 32)
                        .background(kind == candidate ? Color.primary.opacity(0.15) : Color(uiColor: .quaternarySystemFill), in: Capsule())
                        // Fixed size: squeezed CJK glyphs vanish.
                        .fixedSize()
                }
            }
            Spacer()
        }
        .padding(.horizontal, PlayerStyle.sidePadding)
        .padding(.top, 6)
    }

    /// 排序 chips（YTM filter row 的第二行）：只有视频域挂——B 站的
    /// bili_user 搜索没有 order 参数。点选即重跑搜索，与 kind chips
    /// 同一 capsule 惯用法。
    private var sortChips: some View {
        HStack(spacing: 8) {
            ForEach(MusicSearchSort.allCases, id: \.self) { candidate in
                Button {
                    guard candidate != sort else { return }
                    sort = candidate
                    runSearch(query)
                } label: {
                    Text(candidate.label)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(sort == candidate ? Color.primary : Color.secondary)
                        .padding(.horizontal, 14)
                        .frame(height: 32)
                        .background(sort == candidate ? Color.primary.opacity(0.15) : Color(uiColor: .quaternarySystemFill), in: Capsule())
                        // Fixed size: squeezed CJK glyphs vanish.
                        .fixedSize()
                }
            }
            Spacer()
        }
        .padding(.horizontal, PlayerStyle.sidePadding)
        .padding(.top, 6)
    }

    /// UP主 row: avatar, name, 粉丝/投稿 counts. Tapping opens the
    /// space sheet — user rows carry no playable content, so there is no
    /// play-now gesture here (only videos play on tap).
    private func userRow(_ user: BiliSearchUser) -> some View {
        HStack(spacing: 12) {
            AsyncImage(url: user.pic) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Circle().fill(.quaternary)
            }
            .frame(width: 40, height: 40)
            .clipShape(Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(user.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text("\(BiliVideoDetail.countText(user.fans))粉丝 · \(BiliVideoDetail.countText(user.videos))个视频")
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
                    .lineLimit(1)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(Color.secondary)
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .onTapGesture { openSpace(user) }
        .accessibilityLabel("\(user.name)的投稿")
    }

    /// Pulls the UP主's first upload page and presents the space sheet.
    /// The sheet shows its own loading/error states, so the fetch runs
    /// after presentation starts rather than gating it.
    private func openSpace(_ user: BiliSearchUser) {
        guard !isSpaceLoading else { return }
        spaceUser = user
        spaceItems = []
        spaceFailure = false
        spacePage = 1
        hasMoreSpace = false
        isLoadingMoreSpace = false
        isSpaceLoading = true
        isSpacePresented = true
        Task {
            defer { isSpaceLoading = false }
            do {
                spaceItems = try await BiliDirectClient.shared.spaceVideos(mid: user.mid)
                hasMoreSpace = !spaceItems.isEmpty
                print("SPACE ok rows=\(spaceItems.count) mid=\(user.mid)"); fflush(stdout)
            } catch {
                spaceFailure = true
                print("SPACE error: \(error)"); fflush(stdout)
            }
        }
    }

    /// 投稿续页：与 loadMoreResults 同款终止条件（去重空/失败即收）。
    private func loadMoreSpace() {
        guard hasMoreSpace, !isLoadingMoreSpace, !isSpaceLoading,
              let user = spaceUser else { return }
        let nextPage = spacePage + 1
        isLoadingMoreSpace = true
        Task {
            defer { isLoadingMoreSpace = false }
            do {
                let rows = try await BiliDirectClient.shared.spaceVideos(mid: user.mid, page: nextPage)
                let known = Set(spaceItems.map(\.bvid))
                let fresh = rows.filter { !known.contains($0.bvid) }
                print("SPACE more p\(nextPage) rows=\(rows.count) fresh=\(fresh.count)"); fflush(stdout)
                if fresh.isEmpty {
                    hasMoreSpace = false
                } else {
                    spacePage = nextPage
                    spaceItems += fresh
                }
            } catch {
                hasMoreSpace = false
                print("SPACE more error: \(error)"); fflush(stdout)
            }
        }
    }

    /// UP主投稿列表 sheet: same row view as the video results (plus
    /// button enqueues, row tap plays and closes the whole search), so
    /// everything from here into the queue rides the tested path.
    private var spaceSheet: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if isSpaceLoading {
                    Spacer()
                    ProgressView()
                    Spacer()
                } else if spaceFailure {
                    Spacer()
                    Label("投稿加载失败，稍后再试", systemImage: "wifi.exclamationmark")
                        .foregroundStyle(Color.secondary)
                    Spacer()
                } else if spaceItems.isEmpty {
                    Spacer()
                    Text("没有投稿")
                        .foregroundStyle(Color.secondary)
                    Spacer()
                } else {
                    List {
                        ForEach(spaceItems, id: \.bvid) { item in
                            searchRow(item)
                        }
                        if hasMoreSpace {
                            HStack {
                                Spacer()
                                if isLoadingMoreSpace {
                                    ProgressView()
                                } else {
                                    Text("上拉加载更多")
                                        .font(.caption)
                                        .foregroundStyle(Color.secondary)
                                }
                                Spacer()
                            }
                            .frame(maxWidth: .infinity)
                            .listRowBackground(Color.clear)
                            .onAppear { loadMoreSpace() }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle(spaceUser?.name ?? "投稿")
            .navigationBarTitleDisplayMode(.inline)
        }
        .appColorScheme()
    }

    /// B 站播放数的紧凑中文记法（12345 → 1.2万），超万亿的量级不出现
    /// 在搜索首页，不做更高档位。
    private func playCountLabel(_ count: Int) -> String {
        if count >= 100_000_000 {
            return String(format: "%.1f亿播放", Double(count) / 100_000_000)
        }
        if count >= 10_000 {
            return String(format: "%.1f万播放", Double(count) / 10_000)
        }
        return "\(count)播放"
    }
}

/// 合集页（YTM 专辑页的对应物）：详情卡合集入口的整季列表。剧集行
/// 形状同搜索行（+ 入队、tap 播放并关闭），但 cid 由 ugc_season 现成
/// 给出——入队零请求直通，不落 pagelist。
private struct SeasonDetailView: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    let season: BiliSeason
    /// 入队转圈与双击去重（同搜索行的 pending set 语义）。
    @State private var pendingBvids: Set<String> = []

    var body: some View {
        List {
            Section {
                ForEach(season.items, id: \.bvid) { item in
                    episodeRow(item)
                }
            } header: {
                Text("\(season.items.count) 集")
            }
        }
        .listStyle(.plain)
        .navigationTitle(season.title)
        .navigationBarTitleDisplayMode(.inline)
        .appColorScheme()
    }

    private func episodeRow(_ item: BiliSearchItem) -> some View {
        HStack(spacing: 12) {
            Group {
                if let pic = item.pic {
                    AsyncImage(url: pic) { image in
                        image.resizable().aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Rectangle().fill(.quaternary)
                    }
                } else {
                    Rectangle().fill(.quaternary)
                }
            }
            .frame(width: 56, height: 36)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text("\(item.author) · \(PlaybackState.clockText(Double(item.durationSeconds)))")
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
                    .lineLimit(1)
            }
            Spacer()
            // 正播行带均衡器标记；与 + 并存（正播也能再入队）。
            if player.track.bvid == item.bvid {
                PlayingBarsIndicator()
            }
            Button {
                enqueue(item)
            } label: {
                if player.queue.contains(where: { $0.bvid == item.bvid }) {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Color.secondary)
                } else if pendingBvids.contains(item.bvid) {
                    ProgressView()
                } else {
                    Image(systemName: "plus")
                }
            }
            .disabled(player.queue.contains(where: { $0.bvid == item.bvid }) || pendingBvids.contains(item.bvid))
            .accessibilityLabel("加入队列")
        }
        .padding(.vertical, 2)
        // 行 tap 即播（同搜索行：+ 只入队）。cid 直通，零请求起播。
        .onTapGesture {
            guard pendingBvids.insert(item.bvid).inserted else { return }
            Task {
                await player.playSearchResult(item, knownCID: season.cids[item.bvid], album: season.title)
                pendingBvids.remove(item.bvid)
                dismiss()
            }
        }
    }

    private func enqueue(_ item: BiliSearchItem) {
        guard pendingBvids.insert(item.bvid).inserted else { return }
        Task {
            await player.appendSearchResult(item, knownCID: season.cids[item.bvid], album: season.title)
            pendingBvids.remove(item.bvid)
        }
    }
}

/// 分P sheet 的快照：tap 时从 archiveDetail 与正播 track 拷出，切歌换
/// 详情不惊扰已打开的列表（同 seasonSheetData 语义）。
struct PagesSheetData {
    let bvid: String
    let title: String
    let author: String
    let pic: URL?
    let pages: [BiliPage]
}

/// 分P列表页（YTM 碟片多音轨的对应物）：同一 bvid 下的全部分P，行
/// 形状镜像 SeasonDetailView，但身份按页序号——200 行共用一个 bvid，
/// 按 bvid 做 ForEach id 或正播标记都会整列误亮。正播/已在队列按
/// cid 匹配；cid 直通 knownCID，零请求起播。
private struct PagesDetailView: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    let sheet: PagesSheetData
    /// 入队转圈与双击去重：pending 集合按页序号（行不可按 bvid 区分）。
    @State private var pendingPages: Set<Int> = []

    /// part 缺失/坏形状归空串，显示侧兜底 "P{n}"（同解码侧注释）。
    private func displayTitle(_ page: BiliPage) -> String {
        page.title.isEmpty ? "P\(page.page)" : page.title
    }

    /// 分P行落 BiliSearchItem 形状——入队/播放链路零适配（同一
    /// playSearchResult/appendSearchResult）。pic 全行共用视频封面。
    private func item(_ page: BiliPage) -> BiliSearchItem {
        BiliSearchItem(
            bvid: sheet.bvid,
            title: displayTitle(page),
            author: sheet.author,
            durationSeconds: page.seconds,
            pic: sheet.pic,
            play: 0
        )
    }

    var body: some View {
        List {
            Section {
                ForEach(sheet.pages, id: \.page) { page in
                    pageRow(page)
                }
            } header: {
                Text("\(sheet.pages.count) P")
            }
        }
        .listStyle(.plain)
        .navigationTitle(sheet.title)
        .navigationBarTitleDisplayMode(.inline)
        .appColorScheme()
    }

    private func pageRow(_ page: BiliPage) -> some View {
        let item = item(page)
        return HStack(spacing: 12) {
            Group {
                if let pic = item.pic {
                    AsyncImage(url: pic) { image in
                        image.resizable().aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Rectangle().fill(.quaternary)
                    }
                } else {
                    Rectangle().fill(.quaternary)
                }
            }
            .frame(width: 56, height: 36)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            VStack(alignment: .leading, spacing: 2) {
                Text("P\(page.page)  \(displayTitle(page))")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text("\(sheet.author) · \(PlaybackState.clockText(Double(page.seconds)))")
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
                    .lineLimit(1)
            }
            Spacer()
            // 正播行带均衡器标记；分P共用 bvid，按 cid 匹配才能单行亮。
            if player.track.cid == page.cid {
                PlayingBarsIndicator()
            }
            Button {
                enqueue(page)
            } label: {
                if player.queue.contains(where: { $0.cid == page.cid }) {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Color.secondary)
                } else if pendingPages.contains(page.page) {
                    ProgressView()
                } else {
                    Image(systemName: "plus")
                }
            }
            .disabled(player.queue.contains(where: { $0.cid == page.cid }) || pendingPages.contains(page.page))
            .accessibilityLabel("加入队列")
        }
        .padding(.vertical, 2)
        // 行 tap 即播（同搜索行：+ 只入队）。cid 直通，零请求起播。
        .onTapGesture {
            guard pendingPages.insert(page.page).inserted else { return }
            Task {
                await player.playSearchResult(item, knownCID: page.cid, album: sheet.title)
                pendingPages.remove(page.page)
                dismiss()
            }
        }
    }

    private func enqueue(_ page: BiliPage) {
        guard pendingPages.insert(page.page).inserted else { return }
        Task {
            await player.appendSearchResult(item(page), knownCID: page.cid, album: sheet.title)
            pendingPages.remove(page.page)
        }
    }
}

/// UP主投稿列表（B站空间页的对应物）：sheet 自解析 UP主 mid（搜索
/// 用户接口取名字精确匹配的第一条）再分页拉 x/space/wbi/arc/search，
/// 同 CommentsView 的自取分页模式。mid 解析失败整页降级——详情是
/// 增强不是依赖。投稿项不带 cid，行 tap 走 playSearchResult 的
/// firstCID 兜底起播。
private struct SpaceVideosView: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    let artistName: String

    @State private var mid: UInt64?
    @State private var rows: [BiliSearchItem] = []
    @State private var page = 1
    @State private var hasMoreResults = true
    @State private var isLoadingMore = false
    @State private var isResolving = true
    @State private var failure = false
    @State private var failureDetail = ""
    /// 入队转圈与双击去重（同搜索页的 pendingBvids 语义）。
    @State private var pendingBvids: Set<String> = []
    /// 投稿排序（YTM filter row 的对应物）：space arc/search 只有
    /// pubdate（端点缺省=最新发布）与 click（最多播放）两个 order。
    @State private var order: SpaceVideoSort = .pubdate

    private enum SpaceVideoSort: String, CaseIterable {
        case pubdate
        case click

        var label: String {
            switch self {
            case .pubdate: return "最新发布"
            case .click: return "最多播放"
            }
        }
    }

    var body: some View {
        Group {
            if failure {
                ContentUnavailableView {
                    Label("无法加载UP主投稿", systemImage: "person.crop.square.badge.xmark")
                } description: {
                    Text(failureDetail)
                }
            } else if isResolving {
                ProgressView()
            } else if rows.isEmpty {
                ContentUnavailableView("暂无投稿", systemImage: "person.crop.square",
                                       description: Text("该 UP 主还没有公开投稿"))
            } else {
                VStack(spacing: 0) {
                    orderChips
                    List {
                        Section {
                            ForEach(rows, id: \.bvid) { item in
                                spaceRow(item)
                            }
                            if hasMoreResults {
                                HStack { Spacer(); if isLoadingMore { ProgressView() } }
                                    .frame(height: 44)
                                    .onAppear { loadMore() }
                            }
                        } header: {
                            Text("投稿")
                        }
                    }
                    .listStyle(.plain)
                }
            }
        }
        .navigationTitle(artistName)
        .navigationBarTitleDisplayMode(.inline)
        .task { await resolveAndLoad() }
        .appColorScheme()
    }

    private func resolveAndLoad() async {
        defer { isResolving = false }
        do {
            let users = try await BiliDirectClient.shared.searchUsers(keyword: artistName)
            // 名字完全一致的行优先——搜索会捞同名前缀的无关 UP主。
            guard let resolved = (users.first { $0.name == artistName } ?? users.first)?.mid,
                  resolved != 0 else {
                failure = true
                failureDetail = "没有找到「\(artistName)」的 UP 主空间"
                print("SPACE no mid for \(artistName)"); fflush(stdout)
                return
            }
            mid = resolved
            let fetched = try await BiliDirectClient.shared.spaceVideos(mid: resolved, page: 1)
            rows = fetched
            hasMoreResults = !fetched.isEmpty
            print("SPACE ok mid=\(resolved) rows=\(fetched.count)"); fflush(stdout)
        } catch {
            failure = true
            failureDetail = String(describing: error)
            print("SPACE error: \(failureDetail)"); fflush(stdout)
        }
    }

    /// 排序 chips（同搜索页 sortChips 的惯用法）：点选即重拉首页。
    /// 换序失败回退旧列表——排序切换不该把已有内容变成失败态。
    private var orderChips: some View {
        HStack(spacing: 8) {
            ForEach(SpaceVideoSort.allCases, id: \.self) { candidate in
                Button {
                    switchOrder(candidate)
                } label: {
                    Text(candidate.label)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(order == candidate ? Color.primary : Color.secondary)
                        .padding(.horizontal, 14)
                        .frame(height: 32)
                        .background(order == candidate ? Color.primary.opacity(0.15) : Color(uiColor: .quaternarySystemFill), in: Capsule())
                        // Fixed size: squeezed CJK glyphs vanish.
                        .fixedSize()
                }
            }
            Spacer()
        }
        .padding(.horizontal, PlayerStyle.sidePadding)
        .padding(.top, 6)
    }

    private func switchOrder(_ candidate: SpaceVideoSort) {
        guard candidate != order, let mid else { return }
        order = candidate
        let previous = rows
        rows = []
        hasMoreResults = false
        isResolving = true
        Task {
            defer { isResolving = false }
            do {
                let fetched = try await BiliDirectClient.shared.spaceVideos(mid: mid, page: 1, order: candidate.rawValue)
                rows = fetched
                hasMoreResults = !fetched.isEmpty
                print("SPACE order=\(candidate.rawValue) rows=\(fetched.count)"); fflush(stdout)
            } catch {
                rows = previous
                hasMoreResults = !previous.isEmpty
                print("SPACE order error: \(error)"); fflush(stdout)
            }
        }
    }

    /// 滚到底时拉下一页投稿：按 bvid 去重后合并，去重后为空说明到头
    /// 了；失败同样收尾——续页不该把已拿到的一页变成失败态（同搜索页）。
    private func loadMore() {
        guard hasMoreResults, !isLoadingMore, let mid, !failure else { return }
        let nextPage = page + 1
        isLoadingMore = true
        Task {
            defer { isLoadingMore = false }
            do {
                let fetched = try await BiliDirectClient.shared.spaceVideos(mid: mid, page: nextPage, order: order.rawValue)
                let known = Set(rows.map(\.bvid))
                let fresh = fetched.filter { !known.contains($0.bvid) }
                print("SPACE more p\(nextPage) rows=\(fetched.count) fresh=\(fresh.count)"); fflush(stdout)
                if fresh.isEmpty {
                    hasMoreResults = false
                } else {
                    page = nextPage
                    rows += fresh
                }
            } catch {
                hasMoreResults = false
                print("SPACE more error: \(error)"); fflush(stdout)
            }
        }
    }

    /// B 站播放数的紧凑中文记法（同搜索页的 playCountLabel）。
    private func playCountLabel(_ count: Int) -> String {
        if count >= 100_000_000 {
            return String(format: "%.1f亿播放", Double(count) / 100_000_000)
        }
        if count >= 10_000 {
            return String(format: "%.1f万播放", Double(count) / 10_000)
        }
        return "\(count)播放"
    }

    private func spaceRow(_ item: BiliSearchItem) -> some View {
        HStack(spacing: 12) {
            AsyncImage(url: item.pic) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Rectangle().fill(.quaternary)
            }
            .frame(width: 56, height: 36)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text("\(PlaybackState.clockText(Double(item.durationSeconds))) · \(playCountLabel(item.play))")
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
                    .lineLimit(1)
            }
            Spacer()
            // 正播行带均衡器标记；投稿行 bvid 各自独立，直接按 bvid 匹配。
            if player.track.bvid == item.bvid {
                PlayingBarsIndicator()
            }
            Button {
                guard pendingBvids.insert(item.bvid).inserted else { return }
                Task {
                    await player.appendSearchResult(item, knownCID: nil, album: artistName)
                    pendingBvids.remove(item.bvid)
                }
            } label: {
                if player.queue.contains(where: { $0.bvid == item.bvid }) {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Color.secondary)
                } else if pendingBvids.contains(item.bvid) {
                    ProgressView()
                } else {
                    Image(systemName: "plus")
                }
            }
            .disabled(player.queue.contains(where: { $0.bvid == item.bvid }) || pendingBvids.contains(item.bvid))
            .accessibilityLabel("加入队列")
        }
        .padding(.vertical, 2)
        // 行 tap 即播（同分P行：+ 只入队，播完回艺人页）。cid 现场走
        // firstCID 兜底，pending 集合兼作双击去重。
        .onTapGesture {
            guard pendingBvids.insert(item.bvid).inserted else { return }
            Task {
                await player.playSearchResult(item, knownCID: nil, album: artistName)
                pendingBvids.remove(item.bvid)
                dismiss()
            }
        }
    }
}

/// 相关推荐列表（YTM Radio 的对应物）：archive/related 游客可达，行
/// 自带 cid——tap 即播零请求、+ 直接入队（同分P行的 knownCID 路径）。
/// 端点一次全量无分页；空载荷=风控降级信号，空态文案据此提示。
private struct RelatedVideosView: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    let bvid: String

    @State private var rows: [BiliRelatedRow] = []
    @State private var isResolving = true
    @State private var failure = false
    @State private var failureDetail = ""
    /// 入队转圈与双击去重（同搜索/投稿页的 pendingBvids 语义）。
    @State private var pendingBvids: Set<String> = []

    var body: some View {
        Group {
            if failure {
                ContentUnavailableView {
                    Label("无法加载相关推荐", systemImage: "dot.radiowaves.left.and.right")
                } description: {
                    Text(failureDetail)
                }
            } else if isResolving {
                ProgressView()
            } else if rows.isEmpty {
                // 行数 0 = gaia 空成功形状的降级信号（decode 非空才早退），
                // 不是"真没有相关"——文案按风控提示。
                ContentUnavailableView("暂无相关推荐", systemImage: "dot.radiowaves.left.and.right",
                                       description: Text("风控可能拦下了这次请求，稍后再试"))
            } else {
                List {
                    Section {
                        ForEach(rows, id: \.item.bvid) { row in
                            relatedRow(row)
                        }
                    } header: {
                        Text("\(rows.count) 条")
                    }
                }
                .listStyle(.plain)
            }
        }
        .navigationTitle("相关推荐")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .appColorScheme()
    }

    private func load() async {
        defer { isResolving = false }
        do {
            rows = try await BiliDirectClient.shared.relatedVideos(bvid: bvid)
            print("RELATED ok rows=\(rows.count)"); fflush(stdout)
        } catch {
            failure = true
            failureDetail = String(describing: error)
            print("RELATED error: \(failureDetail)"); fflush(stdout)
        }
    }

    /// B 站播放数的紧凑中文记法（同搜索/投稿页的 playCountLabel）。
    private func playCountLabel(_ count: Int) -> String {
        if count >= 100_000_000 {
            return String(format: "%.1f亿播放", Double(count) / 100_000_000)
        }
        if count >= 10_000 {
            return String(format: "%.1f万播放", Double(count) / 10_000)
        }
        return "\(count)播放"
    }

    private func relatedRow(_ row: BiliRelatedRow) -> some View {
        let item = row.item
        return HStack(spacing: 12) {
            AsyncImage(url: item.pic) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Rectangle().fill(.quaternary)
            }
            .frame(width: 56, height: 36)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text("\(item.author) · \(PlaybackState.clockText(Double(item.durationSeconds))) · \(playCountLabel(item.play))")
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
                    .lineLimit(1)
            }
            Spacer()
            // 正播行带均衡器标记；related 行 bvid 各自独立，按 bvid 匹配。
            if player.track.bvid == item.bvid {
                PlayingBarsIndicator()
            }
            Button {
                guard pendingBvids.insert(item.bvid).inserted else { return }
                Task {
                    await player.appendSearchResult(item, knownCID: row.cid, album: "相关推荐")
                    pendingBvids.remove(item.bvid)
                }
            } label: {
                if player.queue.contains(where: { $0.bvid == item.bvid }) {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Color.secondary)
                } else if pendingBvids.contains(item.bvid) {
                    ProgressView()
                } else {
                    Image(systemName: "plus")
                }
            }
            .disabled(player.queue.contains(where: { $0.bvid == item.bvid }) || pendingBvids.contains(item.bvid))
            .accessibilityLabel("加入队列")
        }
        .padding(.vertical, 2)
        // 行 tap 即播（同分P行：+ 只入队，播完回播放页）。cid 现成直通
        // 零请求，pending 集合兼作双击去重。
        .onTapGesture {
            guard pendingBvids.insert(item.bvid).inserted else { return }
            Task {
                await player.playSearchResult(item, knownCID: row.cid, album: "相关推荐")
                pendingBvids.remove(item.bvid)
                dismiss()
            }
        }
        // 相关行同款菜单（YTM's result-row overflow）：下一首播放骑
        // playNext/插入路径，加入队列走原 append；cid 现成直通零请求。
        .contextMenu {
            Button {
                guard pendingBvids.insert(item.bvid).inserted else { return }
                Task {
                    await player.playSearchResultNext(item, knownCID: row.cid, album: "相关推荐")
                    pendingBvids.remove(item.bvid)
                }
            } label: {
                Label("下一首播放", systemImage: "text.line.first.and.arrowtriangle.forward")
            }
            Button {
                guard pendingBvids.insert(item.bvid).inserted else { return }
                Task {
                    await player.appendSearchResult(item, knownCID: row.cid, album: "相关推荐")
                    pendingBvids.remove(item.bvid)
                }
            } label: {
                Label("加入队列", systemImage: "plus.circle")
            }
            Button {
                guard pendingBvids.insert(item.bvid).inserted else { return }
                Task {
                    await player.startSearchResultRadio(item, knownCID: row.cid, album: "相关推荐")
                    pendingBvids.remove(item.bvid)
                }
            } label: {
                Label("开始电台", systemImage: "dot.radiowaves.left.and.right")
            }
        }
    }
}

/// The Songs library sheet (YTM's Library → Songs): every queue track
/// under search, liked-only, and one of three sort orders. The ordering
/// lives in the pure `PlaybackState.libraryRows` so the core test layer
/// pins it.
struct LibraryView: View {
    @Environment(MusicPlayerModel.self) private var player
    @State private var query = ""
    @State private var likedOnly = false
    /// feat 54 (YTM's subscribed channels): the 我的关注 filter keeps only
    /// the rows whose artist is followed, layered after the query + liked
    /// filters like the liked-only toggle.
    @State private var followedOnly = false
    @State private var sort: PlaybackState.LibrarySort = .title
    /// feat 60 (YTM's multi-select): the 曲库 batch mode, mirroring the
    /// playlist detail's checked rows — the selection holds queue indices,
    /// so actions ride the same pure batch helpers.
    @State private var isSelecting = false
    @State private var selection: Set<Int> = []

    /// Queue indices surviving the query + liked filters, the followed
    /// pass and the chosen sort — through the shared pure composite, so
    /// the row list and the 全部随机播放 button see one ordering (62).
    private var visibleIndices: [Int] {
        PlaybackState.libraryVisibleIndices(
            rows: player.queue.enumerated().map { row in
                (index: row.offset,
                 title: row.element.title,
                 artist: row.element.artist,
                 duration: row.element.duration)
            },
            bvids: player.queue.map(\.bvid),
            counts: player.playCounts,
            recentBvids: player.recentBvids,
            likedBvids: player.likedBvids,
            followedArtists: player.followedArtists,
            query: query,
            likedOnly: likedOnly,
            followedOnly: followedOnly,
            sort: sort)
    }

    var body: some View {
        let visible = visibleIndices
        @Bindable var player = player
        NavigationStack {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(Color.secondary)
                    TextField("搜索曲库", text: $query)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if !query.isEmpty {
                        Button { query = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(Color.secondary)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: 40)
                .background(.quaternary, in: Capsule())
                .padding(.horizontal, PlayerStyle.sidePadding)
                .padding(.top, 8)
                // The batch pills live in their own @ViewBuilder var: the
                // 15-era body sat at the type-check cliff and the
                // multiselect additions pushed the whole-body constraint
                // graph over (CI 47926227294 timed out at `var body` and
                // cascaded bogus scope errors into exitSelection).
                batchPills
                // 62's 全部随机播放 pill (YTM's Library Songs shuffle):
                // a fresh roll over exactly the rows the sheet shows —
                // hidden in batch mode, where selection owns the rows.
                if !isSelecting {
                    LibraryShuffleButton(disabled: visible.isEmpty) {
                        Task { await player.playLibraryShuffled(indices: visibleIndices) }
                    }
                    .padding(.horizontal, PlayerStyle.sidePadding)
                    .padding(.top, 8)
                }
                // Sort chips (YTM's 排序依据 row) plus the liked-only
                // toggle. Fixed size: squeezed CJK glyphs vanish.
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(PlaybackState.LibrarySort.allCases, id: \.self) { candidate in
                            Button {
                                sort = candidate
                            } label: {
                                Text(candidate.label)
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(sort == candidate ? Color.primary : Color.secondary)
                                    .padding(.horizontal, 14)
                                    .frame(height: 32)
                                    .background(sort == candidate ? Color.primary.opacity(0.15) : Color(uiColor: .quaternarySystemFill), in: Capsule())
                                    .fixedSize()
                            }
                        }
                        Button {
                            likedOnly.toggle()
                        } label: {
                            Text(likedOnly ? "仅收藏 ✓" : "仅收藏")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(likedOnly ? Color.primary : Color.secondary)
                                .padding(.horizontal, 14)
                                .frame(height: 32)
                                .background(likedOnly ? Color.primary.opacity(0.15) : Color(uiColor: .quaternarySystemFill), in: Capsule())
                                .fixedSize()
                        }
                        Button {
                            followedOnly.toggle()
                        } label: {
                            Text(followedOnly ? "我的关注 ✓" : "我的关注")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(followedOnly ? Color.primary : Color.secondary)
                                .padding(.horizontal, 14)
                                .frame(height: 32)
                                .background(followedOnly ? Color.primary.opacity(0.15) : Color(uiColor: .quaternarySystemFill), in: Capsule())
                                .fixedSize()
                        }
                        Spacer()
                    }
                    .padding(.horizontal, PlayerStyle.sidePadding)
                }
                .padding(.top, 6)
                List {
                    // 播放历史 entry (YTM's History page lives in the
                    // library): opens the History sheet over this sheet,
                    // every store entry bucketed by day.
                    Section {
                        Button {
                            player.isHistoryPresented = true
                        } label: {
                            Label("播放历史", systemImage: "clock.arrow.circlepath")
                                .foregroundStyle(Color.primary)
                        }
                    }
                    // 电台 (YTM's Library → radio seeds): the tracks 加入
                    // 电台-ed from the row menus, newest first. A seed row
                    // taps through the same playSearchResult lane the search
                    // sheet uses — firstCID resolution covers the bvid-only
                    // shape, and a seed already queued plays in place.
                    if !player.radioSeedBvids.isEmpty {
                        Section("电台 · \(player.radioSeedBvids.count)") {
                            ForEach(player.radioSeedBvids, id: \.self) { bvid in
                                if let seed = player.radioSeeds[bvid] {
                                    Button {
                                        Task {
                                            await player.playSearchResult(
                                                BiliSearchItem(bvid: bvid, title: seed.title, author: "",
                                                               durationSeconds: 0, pic: nil, play: 0),
                                                album: "电台")
                                        }
                                    } label: {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(seed.title)
                                                .font(.body)
                                                .foregroundStyle(Color.primary)
                                                .lineLimit(1)
                                            Text(Date(timeIntervalSince1970: seed.at), style: .relative)
                                                .font(.footnote)
                                                .foregroundStyle(Color.secondary)
                                                .lineLimit(1)
                                            // 播放中标记：radio on 且队列头就是
                                            // 这颗种子时点亮（与 titleBlock 的
                                            // 电台运行态行同源条件）。
                                            if player.isRadioOn && player.queue.first?.bvid == bvid {
                                                HStack(spacing: 4) {
                                                    Image(systemName: "dot.radiowaves.left.and.right")
                                                        .font(.caption2)
                                                        .foregroundStyle(Color.secondary)
                                                    Text("播放中")
                                                        .font(.footnote)
                                                        .foregroundStyle(Color.secondary)
                                                }
                                            }
                                        }
                                    }
                                    .buttonStyle(.plain)
                                    .contextMenu {
                                        // 开始电台 (YTM's Start radio): the
                                        // seed rides startSearchResultRadio —
                                        // the bvid-only shape resolves its cid
                                        // through the same firstCID lane the
                                        // row tap uses, then seedRadio takes
                                        // the queue over with related songs
                                        // behind it and the radio toggle on.
                                        Button {
                                            Task {
                                                await player.startSearchResultRadio(
                                                    BiliSearchItem(bvid: bvid, title: seed.title, author: "",
                                                                   durationSeconds: 0, pic: nil, play: 0),
                                                    album: "电台")
                                            }
                                        } label: {
                                            Label("开始电台", systemImage: "dot.radiowaves.left.and.right")
                                        }
                                        Button {
                                            player.removeRadioSeed(bvid: bvid)
                                        } label: {
                                            Label("从电台移出", systemImage: "dot.radiowaves.left.and.right.slash")
                                        }
                                    }
                                }
                            }
                        }
                    }
                    ForEach(visible, id: \.self) { index in
                        LibraryRowButton(
                            index: index,
                            isSelecting: isSelecting,
                            isChecked: selection.contains(index),
                            onToggle: {
                                if selection.contains(index) {
                                    selection.remove(index)
                                } else {
                                    selection.insert(index)
                                }
                            },
                            onPlay: { Task { await player.play(at: index) } },
                            onEnterSelection: {
                                isSelecting = true
                                selection.insert(index)
                            })
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("曲库")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // feat 60: while selecting the trailing 完成 ends the batch
                // mode instead of the sheet (the playlist detail's exit).
                ToolbarItem(placement: .topBarTrailing) {
                    if isSelecting {
                        Button("完成") { exitSelection() }
                    } else {
                        Button("完成") { player.isLibraryPresented = false }
                    }
                }
            }
            .onAppear {
                // 60-library-multiselect's净零 probe drill: the harness
                // lands directly in the batch mode with the first two
                // visible rows checked (31-playlist-select's pattern).
                if player.harnessLibrarySelectDrill && !isSelecting {
                    isSelecting = true
                    selection = Set(visibleIndices.prefix(2))
                }
            }
        }
        // The History sheet lives over the 曲库 sheet (its 播放历史 entry is
        // the opener), on the view that actually holds a @Bindable player —
        // QueueView's @Environment has no $player projection (CI 47619089459).
        .sheet(isPresented: $player.isHistoryPresented) {
            HistoryPage().environment(player)
        }
    }

    /// 60's batch pills (extracted from the sheet body: the whole-body
    /// constraint graph blew the type-check budget in CI 47926227294).
    /// A @ViewBuilder var keeps the if-branching legal outside `body`.
    @ViewBuilder
    private var batchPills: some View {
        if isSelecting {
            // Multi-select action pills (the playlist detail's
            // checked-row toolbar, over queue indices): the batch
            // runs through the same pure helpers, and the removal
            // pill silently drops the sounding row on the model
            // side.
            HStack(spacing: 10) {
                Button {
                    if selection.count == visibleIndices.count {
                        selection = []
                    } else {
                        selection = Set(visibleIndices)
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: selection.count == visibleIndices.count ? "circle" : "checkmark.circle")
                        Text(selection.count == visibleIndices.count ? "取消全选" : "全选")
                    }
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(Color.primary)
                    .padding(.horizontal, 18)
                    .frame(height: 42)
                    .background(.quaternary, in: Capsule())
                }
                Button {
                    let rows = player.queue.enumerated().map { row in
                        (index: row.offset, title: row.element.title,
                         artist: row.element.artist, duration: row.element.duration)
                    }
                    let indices = PlaybackState.batchQueueIndices(rows: rows, selected: selection)
                    Task { await player.appendIndicesToQueue(indices: indices) }
                    exitSelection()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "text.badge.plus")
                        Text("加队列")
                    }
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(Color.primary)
                    .padding(.horizontal, 18)
                    .frame(height: 42)
                    .background(.quaternary, in: Capsule())
                }
                .disabled(selection.isEmpty)
                // 61's third pill: batch-download the checked rows.
                // Unlike the other two it stays in the batch mode —
                // a multi-stop run must not cancel the next checked
                // row's picking, and the toasts arrive per attempt.
                Button {
                    player.downloadSelected(indices: selection)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.down.circle")
                        Text("下载")
                    }
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(Color.primary)
                    .padding(.horizontal, 18)
                    .frame(height: 42)
                    .background(.quaternary, in: Capsule())
                }
                .disabled(selection.isEmpty)
                Button {
                    player.removeQueueIndices(indices: selection)
                    exitSelection()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "trash")
                        Text("移出")
                    }
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(Color.red)
                    .padding(.horizontal, 18)
                    .frame(height: 42)
                    .background(.quaternary, in: Capsule())
                }
                .disabled(selection.isEmpty)
            }
            .padding(.horizontal, PlayerStyle.sidePadding)
            .padding(.top, 4)
        }
    }

    /// feat 60: one exit path for the batch mode — both pills and the
    /// trailing 完成 drop the selection so a re-entry starts clean.
    private func exitSelection() {
        isSelecting = false
        selection = []
    }
}

/// 62's 全部随机播放 pill (YTM's Library Songs shuffle button): a dumb
/// capsule the sheet arms with the visible row count — the roll and the
/// queue takeover live on the model. A standalone struct keeps the
/// sheet's cliff-edge body light (the 47926227294 lesson).
private struct LibraryShuffleButton: View {
    let disabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "shuffle")
                Text("全部随机播放")
            }
            .font(.callout.weight(.semibold))
            .foregroundStyle(Color.primary)
            .frame(maxWidth: .infinity)
            .frame(height: 42)
            .background(.quaternary, in: Capsule())
        }
        .disabled(disabled)
    }
}

/// 60's library row (extracted from the sheet body: CI 47926227294 timed
/// out on the whole-body constraint graph at `var body` and cascaded
/// bogus scope errors into exitSelection — this row Button + contextMenu
/// was the heaviest sub-expression). The check column exists only while
/// selecting (YTM's selection UI swaps the row's leading space for the
/// mark); outside it a tap starts playback.
private struct LibraryRowButton: View {
    @Environment(MusicPlayerModel.self) private var player
    let index: Int
    let isSelecting: Bool
    let isChecked: Bool
    let onToggle: () -> Void
    let onPlay: () -> Void
    let onEnterSelection: () -> Void

    /// The row's track, resolved with a bounds guard. The queue can shrink
    /// underneath this row while the sheet is up — the 移出 pill itself
    /// removes on a presented sheet — and @Observable invalidation may
    /// re-evaluate a row with its captured index before ForEach's diff
    /// removes it (CI 47947552650 Index out of range after the drill's
    /// removeQueueIndices), so blind queue[index] here is a crash, not
    /// just a stale render.
    private var row: DemoTrack? {
        player.queue.indices.contains(index) ? player.queue[index] : nil
    }

    var body: some View {
        if let row {
            Button {
                // In the batch mode a row tap flips its check instead of
                // starting playback, like the playlist detail's checked rows.
                if isSelecting {
                    onToggle()
                } else {
                    onPlay()
                }
            } label: {
                HStack(spacing: 10) {
                    if isSelecting {
                        Image(systemName: isChecked ? "checkmark.circle.fill" : "circle")
                            .font(.body)
                            .foregroundStyle(isChecked ? Color.primary : Color.secondary)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.title)
                            .font(.body)
                            .foregroundStyle(Color.primary)
                            .lineLimit(1)
                        Text("\(row.artist) · \(PlaybackState.clockText(row.duration)) · \(player.playCount(for: row.bvid)) 次")
                            .font(.footnote)
                            .foregroundStyle(Color.secondary)
                            .lineLimit(1)
                    }
                }
            }
            .buttonStyle(.plain)
            // 加入电台 (YTM's radio membership in the row menu): flips the
            // bvid's seed membership; ✓ marks the ones already in the pool.
            .contextMenu {
                Button {
                    // The batch entry — the playlist detail's multi-select arm,
                    // here over the visible rows' queue indices.
                    onEnterSelection()
                } label: {
                    Label("多选", systemImage: "checkmark.circle")
                }
                Button {
                    player.toggleRadioSeed(bvid: row.bvid, title: row.title)
                } label: {
                    Label(player.isSeededRadio(row.bvid) ? "从电台移出" : "加入电台",
                          systemImage: player.isSeededRadio(row.bvid) ? "dot.radiowaves.left.and.right.slash" : "dot.radiowaves.left.and.right")
                }
            }
        }
    }
}

struct QueueView: View {
    @Environment(MusicPlayerModel.self) private var player
    @State private var query = ""
    /// Search filter chips (YTM's 全部/歌曲/艺人 row): the scope the query
    /// matches under while searching.
    @State private var searchScope: SearchScope = .all
    /// Version filter chips (the release-form row under the scope chips):
    /// narrows the hits to one 发行形态 while searching.
    @State private var versionFilter: VersionFilter = .all
    /// Recent search terms (YouTube Music's search history): suggestions
    /// under the field while it is empty, persisted across launches.
    @State private var searchHistory = LocalSearchHistory.all()
    /// Jump-to-playing token: the toolbar button sits outside the
    /// ScrollViewReader scope, so the tap increments this counter and an
    /// onChange inside the reader performs the scroll.
    @State private var jumpToken = 0
    /// Reorder mode (Up Next's drag handles). Kept explicit — tapping a row
    /// plays it, so drag and tap must never fight for the same gesture.
    @State private var isReordering = false
    /// 歌单 detail sheet (YTM's playlist page): tapping a 歌单 row browses
    /// the list's own tracks, with 播放全部 and per-row removal.
    @State private var isPlaylistDetailPresented = false
    @State private var detailPlaylistName = ""
    /// The artist page, opened from a 艺人 library row.
    @State private var isArtistDetailPresented = false
    @State private var artistDetailName = ""
    /// The album page, opened from a 专辑 library row.
    @State private var isAlbumDetailPresented = false
    @State private var albumDetailName = ""
    /// 保存为歌单 naming alert: the prompt asks for the list name, 保存
    /// commits the whole Up Next into it.
    @State private var isSaveQueuePrompted = false
    @State private var saveQueueName = ""

    /// Commits the current term to the persisted history (dedupe + cap in
    /// the pure helper). Blank queries record nothing.
    private func recordSearch() {
        let updated = LocalSearchHistory.updated(searchHistory, with: query)
        guard updated != searchHistory else { return }
        searchHistory = updated
        LocalSearchHistory.save(updated)
    }

    /// Indices surviving the search filter (scope + version chips), in
    /// queue order; each stays an original-queue index so tapping a row
    /// still plays the right track.
    private var visibleIndices: [Int] {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if query.isEmpty, versionFilter == .all { return Array(player.queue.indices) }
        return player.queue.indices.filter {
            PlaybackState.searchPasses(scope: searchScope,
                                       title: player.queue[$0].title,
                                       artist: player.queue[$0].artist,
                                       query: query)
                && PlaybackState.versionPasses(version: player.queue[$0].version,
                                               filter: versionFilter)
        }
    }

    private var historySections: [HistorySection] {
        var positions: [String: Int] = [:]
        for (index, item) in player.queue.enumerated() { positions[item.bvid] = index }
        return LocalPlayHistory.groups(from: player.historyTally()).compactMap { group in
            let indices = group.bvids.compactMap { positions[$0] }
            return indices.isEmpty ? nil : HistorySection(label: group.label, indices: indices)
        }
    }

    private var likedRows: [(id: String, index: Int)] {
        player.queue.indices.compactMap { index in
            guard player.likedBvids.contains(player.queue[index].bvid) else { return nil }
            return (id: "liked#\(index)", index: index)
        }
    }

    private var chartRows: [(id: String, rank: Int, index: Int)] {
        let indices = PlaybackState.playlistOrder(catalogBvids: player.queue.map(\.bvid), wanted: player.hotChartBvids)
        return indices.enumerated().map { ("chart#\($0.element)", $0.offset + 1, $0.element) }
    }

    /// The 艺人 section's rows (YTM's library artists): distinct artists
    /// with their catalog counts, grouped by the pure helper.
    private var artistGroups: [(name: String, count: Int)] {
        PlaybackState.artistGroups(artists: player.queue.map(\.artist))
    }

    /// The 专辑 section's rows (YTM's library albums): distinct albums
    /// with their catalog counts, grouped by the pure helper.
    private var albumGroups: [(name: String, count: Int)] {
        PlaybackState.albumGroups(albums: player.queue.map(\.album))
    }

    var body: some View {
        let visible = visibleIndices
        let history = query.isEmpty ? historySections : []
        let liked = query.isEmpty ? likedRows : []
        let chart = query.isEmpty ? chartRows : []
        let artists = query.isEmpty ? artistGroups : []
        let albums = query.isEmpty ? albumGroups : []
        let dailyMixCount = query.isEmpty ? player.dailyMixBvids.count : 0
        let supermixCount = query.isEmpty ? player.supermixBvids.count : 0
        NavigationStack {
            ScrollViewReader { proxy in
                VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(Color.secondary)
                    TextField("搜索队列", text: $query)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onSubmit { recordSearch() }
                    if !query.isEmpty {
                        Button { query = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(Color.secondary)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: 40)
                .background(.quaternary, in: Capsule())
                .padding(.horizontal, PlayerStyle.sidePadding)
                .padding(.top, 8)
                if !player.queue.isEmpty {
                    // YouTube Music's playlist duration line under the
                    // queue title: how long the whole queue runs.
                    Text(PlaybackState.queueSummary(
                        count: player.queue.count,
                        totalSeconds: player.queue.reduce(0) { $0 + $1.duration }
                    ))
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(Color.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, PlayerStyle.sidePadding)
                    .padding(.top, 6)
                }
                // Search filter chips (YTM's results-page filter row): the
                // chips appear with the query and scope its matches.
                if !query.isEmpty {
                    HStack(spacing: 8) {
                        ForEach(SearchScope.allCases, id: \.self) { scope in
                            Button {
                                searchScope = scope
                            } label: {
                                Text(PlaybackState.searchScopeLabel(scope))
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(searchScope == scope ? Color.primary : Color.secondary)
                                    .padding(.horizontal, 14)
                                    .frame(height: 32)
                                    .background(searchScope == scope ? Color.primary.opacity(0.15) : Color(uiColor: .quaternarySystemFill), in: Capsule())
                            }
                        }
                        Spacer()
                    }
                    .padding(.horizontal, PlayerStyle.sidePadding)
                    .padding(.top, 6)
                    // Version filter chips (the release-form row): five
                    // pills overflow narrow phones with the scope row, so
                    // this row scrolls horizontally instead of wrapping.
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(VersionFilter.allCases, id: \.self) { filter in
                                Button {
                                    versionFilter = filter
                                } label: {
                                    Text(PlaybackState.versionFilterLabel(filter))
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(versionFilter == filter ? Color.primary : Color.secondary)
                                        .padding(.horizontal, 14)
                                        .frame(height: 32)
                                        .background(versionFilter == filter ? Color.primary.opacity(0.15) : Color(uiColor: .quaternarySystemFill), in: Capsule())
                                        // Fixed size: squeezed CJK glyphs
                                        // vanish (minimumScaleFactor lesson).
                                        .fixedSize()
                                }
                            }
                        }
                        .padding(.horizontal, PlayerStyle.sidePadding)
                    }
                    .padding(.top, 6)
                }
                List {
                    // Search history (YouTube Music's suggestions): tappable
                    // recent terms while the field is empty. Tapping fills
                    // the field and records the term so it moves to the
                    // front next time.
                    if query.isEmpty, !searchHistory.isEmpty {
                        Section("最近搜索") {
                            ForEach(searchHistory, id: \.self) { term in
                                Button {
                                    query = term
                                    recordSearch()
                                } label: {
                                    HStack {
                                        Label(term, systemImage: "clock.arrow.circlepath")
                                        Spacer()
                                        // Same per-row ✕ as the library search
                                        // sheet (feature 31): borderless keeps
                                        // the inner tap from selecting the row.
                                        Button {
                                            let updated = LocalSearchHistory.removing(term, from: searchHistory)
                                            guard updated != searchHistory else { return }
                                            searchHistory = updated
                                            LocalSearchHistory.save(updated)
                                        } label: {
                                            Image(systemName: "xmark.circle")
                                                .foregroundStyle(Color.secondary)
                                        }
                                        .buttonStyle(.borderless)
                                        .accessibilityLabel("删除搜索记录\(term)")
                                    }
                                }
                            }
                            Button("清除搜索记录", role: .destructive) {
                                searchHistory = []
                                LocalSearchHistory.clearAll()
                            }
                        }
                    }
                    // Empty states: a search with no hits, or a queue drained
                    // to nothing, would otherwise render a blank sheet.
                    if !query.isEmpty, visible.isEmpty {
                        Label("无匹配曲目", systemImage: "magnifyingglass")
                            .foregroundStyle(Color.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 24)
                            .listRowBackground(Color.clear)
                    } else if query.isEmpty, player.queue.isEmpty {
                        Label("队列为空", systemImage: "music.note.list")
                            .foregroundStyle(Color.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 24)
                            .listRowBackground(Color.clear)
                    }
                    // onMove lives on ForEach (DynamicViewContent), not on
                    // List — chaining it on the List shorthand was a compile
                    // error that cascaded into the modifiers below (run
                    // 46932753651). Filtered offsets are not queue offsets,
                    // so reordering is nil while searching.
                    ForEach(visible, id: \.self) { index in
                        QueueRow(index: index, icon: "music.note", highlightsPlaying: true)
                            // Row identity for the reader: the playing row
                            // scrolls into view on open and on track advance.
                            .id(index)
                    }
                    .onMove(perform: isReordering && query.isEmpty ? { source, destination in
                        player.moveQueue(from: source, to: destination)
                    } : nil)
                    // 历史暂停 (YTM's "History is paused" notice): the pause
                    // freezes the timeline without wiping it, so the notice
                    // rides above the section whether or not old rows render.
                    if player.isWatchHistoryPaused {
                        Section {
                            Label("历史记录已暂停，新播放不会保存", systemImage: "pause.circle")
                                .font(.footnote)
                                .foregroundStyle(Color.secondary)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .listRowBackground(Color.clear)
                        }
                    }
                    // 最近播放 (YouTube Music History): the tracks this
                    // queue served, bucketed 今天/昨天/本周/更早 like the
                    // site's History page, each bucket most recent first.
                    // Row ids are group-qualified (see HistorySection) so
                    // sibling buckets never share identity in this List.
                    if !history.isEmpty {
                        Color.clear.frame(height: 1).opacity(0)
                            .id(HistoryScrollAnchor.id)
                        ForEach(history) { group in
                            Section("最近播放 · \(group.label)") {
                                ForEach(group.identifiableIndices, id: \.id) { row in
                                    // 删除 (YTM's History-page row removal):
                                    // only this host adds the entry; the row's
                                    // bvid drops from the record, the queue and
                                    // tallies stay.
                                    QueueRow(index: row.index, icon: "clock.arrow.circlepath", highlightsPlaying: false, removeFromHistory: {
                                        player.removePlayHistory(bvid: player.queue[row.index].bvid)
                                    })
                                }
                            }
                        }
                    }
                    // 我喜欢的音乐 (YouTube Music's liked songs): every queued
                    // track currently liked, in queue order. Same row
                    // component, so the menu and swipe apply here too.
                    if !liked.isEmpty {
                        Section("我喜欢的音乐") {
                            ForEach(liked, id: \.id) { row in
                                QueueRow(index: row.index, icon: "hand.thumbsup.fill", highlightsPlaying: false)
                            }
                        }
                    }
                    // 每日混合 (YTM's Daily Mix): one row over the
                    // personal local-signal mix; tap takes the queue over
                    // in scored order, same takeover as a playlist.
                    if dailyMixCount > 0 {
                        Section("每日混合") {
                            DailyMixRow(count: dailyMixCount)
                        }
                    }
                    // 超级混音 (YTM's Supermix): the dice roll over liked +
                    // related — tap plays a fresh shuffled takeover, 换一批
                    // re-rolls without playing.
                    if supermixCount > 0 {
                        Section("超级混音") {
                            SupermixRow(count: supermixCount)
                        }
                    }
                    // 热门 50 (YTM's Explore charts): the catalog's
                    // most-played tracks, ranked by local play count. A
                    // numbered row per place, the takeover pill on top.
                    if !chart.isEmpty {
                        Section("热门 50") {
                            HotChartHeader()
                            ForEach(chart, id: \.id) { row in
                                HotChartRow(rank: row.rank, index: row.index)
                            }
                        }
                    }
                    // 艺人 section (YTM's library artists): one row per
                    // distinct artist with its catalog count; tap opens the
                    // artist page.
                    if !artists.isEmpty {
                        Section("艺人") {
                            ForEach(artists, id: \.name) { group in
                                LibraryGroupRow(icon: "music.person", name: group.name, count: group.count) {
                                    artistDetailName = group.name
                                    isArtistDetailPresented = true
                                }
                            }
                        }
                    }
                    // 专辑 section (YTM's library albums): the same
                    // grouping over album names; tap opens the album page.
                    if !albums.isEmpty {
                        Section("专辑") {
                            ForEach(albums, id: \.name) { group in
                                LibraryGroupRow(icon: "music.note.list", name: group.name, count: group.count) {
                                    albumDetailName = group.name
                                    isAlbumDetailPresented = true
                                }
                            }
                        }
                    }
                    // 歌单 section (YTM's library playlists): one row per
                    // local playlist, its catalog-mapped count as "N 首".
                    // Tap plays the list in its own order; long-press deletes.
                    // The row lives in PlaylistRow — this List's body already
                    // sits near the type-check cliff, and an inline closure
                    // with a method-call interpolation pushed it over
                    // (run 47053630769).
                    if query.isEmpty, !player.playlists.isEmpty {
                        Section("歌单") {
                            ForEach(player.playlists, id: \.name) { playlist in
                                PlaylistRow(name: playlist.name) {
                                    detailPlaylistName = playlist.name
                                    isPlaylistDetailPresented = true
                                }
                            }
                        }
                    }
                }
                // EditMode's inference across the ternary chokes the app
                // target's compiler (runs 8bbd04b/ad9b37e) — spell the cases.
                .environment(\.editMode, .constant(isReordering ? EditMode.active : EditMode.inactive))
                .animation(.default, value: isReordering)
                // Pull to refresh (Up Next's reload): new worker videos join
                // the queue without a relaunch.
                .refreshable { await player.refreshCatalog() }
                // 歌单 detail (YTM's playlist page), presented over this
                // sheet from a 歌单 row tap.
                .sheet(isPresented: $isPlaylistDetailPresented) {
                    PlaylistDetailView(name: detailPlaylistName)
                }
                .sheet(isPresented: $isArtistDetailPresented) {
                    ArtistDetailView(name: artistDetailName)
                }
                .sheet(isPresented: $isAlbumDetailPresented) {
                    AlbumDetailView(name: albumDetailName)
                }
            }
            // YTM's Up Next opens with the current track at the top; the
            // sheet follows the playing row while it stays open. The smoke
            // tour instead opens on the 最近播放 block: the flag is set
            // before the sheet exists, so the scroll happens at appear time
            // with no post-presentation state change.
            .onAppear {
                if player.harnessQueueFilter {
                    // Sixth capture seeds the search state before the first
                    // frame: the query diacritic-insensitively matches rows
                    // of several release forms (Đã/DJ/Đề) and 官方MV is the
                    // selected chip, so the capture shows the chips row and
                    // the narrowed subset the filter leaves behind.
                    query = "Đ"
                    versionFilter = .mv
                } else if player.harnessScrollHistory {
                    // A lazy List never materializes rows outside the
                    // viewport, so an anchor ~64 rows down has no
                    // registered value and proxy.scrollTo is a silent
                    // no-op (run 47188078358: both attempts left the
                    // capture at the queue top). Phase 1 hard-scrolls the
                    // backing UIScrollView to the bottom through UIKit —
                    // that materializes the history region — and the
                    // delayed proxy call then refines onto the anchor.
                    TestHarness.scrollFirstListToBottom(onConverged: {
                        // Only after the crawl converges is the anchor row
                        // materialized and its value registered — this is
                        // the first scrollTo that can actually land.
                        proxy.scrollTo(HistoryScrollAnchor.id, anchor: .top)
                    })
                    // Fallback refinement in case the crawl exits without
                    // converging (no scroll view, or a false stability
                    // read); harmless when the anchor is already registered.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
                        proxy.scrollTo(HistoryScrollAnchor.id, anchor: .top)
                    }
                } else if player.queue.indices.contains(player.queueIndex) {
                    proxy.scrollTo(player.queueIndex, anchor: .top)
                }
            }
            .onChange(of: player.queueIndex) { _, newIndex in
                guard player.queue.indices.contains(newIndex) else { return }
                withAnimation { proxy.scrollTo(newIndex, anchor: .top) }
            }
            .onChange(of: jumpToken) { _, _ in
                guard jumpToken > 0, player.queue.indices.contains(player.queueIndex) else { return }
                withAnimation { proxy.scrollTo(player.queueIndex, anchor: .top) }
                player.note("queue jumped to playing")
            }
            }
            .navigationTitle("播放队列")
            .toolbar {
                // Keyboard bar: the search field needs an escape hatch, and
                // committing on the way out keeps the history honest.
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("完成") {
                        if !query.isEmpty { recordSearch() }
                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    }
                }
                // Sorting stays a deliberate mode (like YTM's Up Next edit):
                // handles appear, tap-to-play yields. Searching drops the
                // handles — filtered offsets are not queue offsets.
                ToolbarItem(placement: .topBarLeading) {
                    Button(isReordering ? "完成排序" : "排序") {
                        isReordering.toggle()
                        if isReordering { player.note("queue reorder mode on") }
                    }
                }
                // YTM's Up Next "jump to current": one tap recenters the
                // sheet on the playing row after scrolling away. Inert with
                // an empty queue.
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        jumpToken += 1
                    } label: {
                        Image(systemName: "waveform")
                    }
                    .accessibilityLabel("回到正在播放")
                    .disabled(player.queue.isEmpty)
                }
                // 保存为歌单 (YTM's save-the-queue): the whole Up Next
                // becomes a named playlist through the naming alert; the
                // confirm toast reports how many tracks actually joined.
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isSaveQueuePrompted = true
                    } label: {
                        Image(systemName: "square.and.arrow.down")
                    }
                    .accessibilityLabel("保存为歌单")
                    .disabled(player.queue.isEmpty)
                }
                // 清除 Up Next (YTM's queue overflow clear): one tap ends
                // the pending session at the playing row; 歌单/喜欢 rows in
                // the tail survive so their pages keep their content.
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .destructive) {
                        player.clearUpNext()
                    } label: {
                        Image(systemName: "arrow.up.to.line")
                    }
                    .accessibilityLabel("清除接下来播放")
                    .disabled(player.queueIndex + 1 >= player.queue.count)
                }
                // 52's 清除已播 (the played-prefix trim, the mirror of the
                // tail clear): one tap drops the played rows before the
                // cursor; 歌单/喜欢 rows in the head survive so their pages
                // keep their content.
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .destructive) {
                        player.clearPlayed()
                    } label: {
                        Image(systemName: "arrow.down.to.line")
                    }
                    .accessibilityLabel("清除已播")
                    .disabled(player.queueIndex <= 0)
                }
                // 63's 去重 (the queue dedupe): one tap collapses every
                // repeated bvid to its surviving copy — the playing row
                // always keeps its slot, and the removal rides the same
                // funnel as the 移出 pill, so 撤销/persistence stay intact.
                // Non-destructive: it only trims redundant rows.
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        let toast = player.deduplicateQueue()
                        if let toast {
                            Task { await player.showAppendToast(toast) }
                        }
                    } label: {
                        Image(systemName: "arrow.triangle.2.circlepath")
                    }
                    .accessibilityLabel("去重")
                    .disabled(player.queue.count <= 1)
                }
                // 48's 清空队列 (YTM's clear queue): only the playing row
                // survives — the sounding track never drops, and the
                // snackbar's 撤销 restores the whole queue in one shot, so
                // the destructive tap stays reversible.
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .destructive) {
                        player.clearQueue()
                    } label: {
                        Image(systemName: "trash")
                    }
                    .accessibilityLabel("清空队列")
                    .disabled(player.queue.count <= 1)
                }
                ToolbarItem(placement: .topBarTrailing) { Button("完成") { player.isQueuePresented = false } }
            }
            .alert("保存为歌单", isPresented: $isSaveQueuePrompted) {
                TextField("歌单名称", text: $saveQueueName)
                Button("保存") {
                    let added = player.saveQueueAsPlaylist(named: saveQueueName)
                    if added > 0 {
                        let listName = saveQueueName.trimmingCharacters(in: .whitespacesAndNewlines)
                        Task { await player.showAppendToast("已保存 \(added) 首到「\(listName)」") }
                    }
                    saveQueueName = ""
                }
                Button("取消", role: .cancel) { saveQueueName = "" }
            } message: {
                Text("当前队列的 \(player.queue.count) 首会进入这个歌单；已有的歌会跳过。")
            }
            .onChange(of: query) { _, newValue in
                if !newValue.isEmpty { isReordering = false }
            }
        }
        .appColorScheme()
        // 41's removal undo snackbar lives INSIDE the queue sheet: the
        // root's .overlay toast sits beneath any presented sheet, and this
        // action only exists on this sheet — YTM anchors its snackbar to
        // the queue panel the same way. The 5s auto-retire rides the
        // pill's own task keyed by the snapshot token, so a newer removal
        // restarts the window and an undone one cancels it outright.
        .overlay(alignment: .bottom) { removalUndoPill }
    }

    /// The 撤销 snackbar (YTM's remove-from-queue): the removed row's
    /// title on the shared dark capsule with a 撤销 action. @ViewBuilder
    /// is mandatory — the body is a bare `if` in a computed var, and
    /// opaque-return inference has no return statement to see otherwise.
    @ViewBuilder
    private var removalUndoPill: some View {
        if let clear = player.clearUndoOffer {
            // 48's clear-queue undo rides the same capsule — the newest
            // action owns the snackbar, and a clear that just landed is
            // newer than any removal beneath it.
            HStack(spacing: 12) {
                Text(PlaybackState.clearQueueToast(removed: clear.preRows.count - clear.postCount))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Button("撤销") {
                    player.undoLastQueueClear()
                }
                .font(.footnote.weight(.bold))
                .foregroundStyle(.white)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(.black.opacity(0.78), in: Capsule())
            .padding(.horizontal, PlayerStyle.sidePadding)
            .padding(.bottom, 16)
            .task(id: clear.token) {
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                player.dismissClearUndo(token: clear.token)
            }
        } else if let undo = player.removalUndoOffer {
            HStack(spacing: 12) {
                Text(PlaybackState.removalToast(title: undo.row.title))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Button("撤销") {
                    player.undoLastQueueRemoval()
                }
                .font(.footnote.weight(.bold))
                .foregroundStyle(.white)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(.black.opacity(0.78), in: Capsule())
            .padding(.horizontal, PlayerStyle.sidePadding)
            .padding(.bottom, 16)
            .task(id: undo.token) {
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                player.dismissRemovalUndo(token: undo.token)
            }
        }
    }
}

/// The full History page (YouTube Music's History): every play-history
/// entry bucketed 今天/昨天/周X/日期 through the same `LocalPlayHistory
/// .groups` the queue sheet's 最近播放 block reads. Unlike those
/// queue-backed sections, entries whose bvid left the queue still render —
/// the page records plays, not queue state — falling back to the raw bvid,
/// and a row still in the queue reuses QueueRow (tap plays it, 删除 swipe
/// shares the queue sheet's LocalPlayHistory.remove path). The paused
/// banner explains a frozen timeline, mirroring YTM's paused-history note.
private struct HistoryPage: View {
    @Environment(MusicPlayerModel.self) private var player
    @State private var query = ""

    var body: some View {
        @Bindable var player = player
        let historyGroups = groups
        let queryIsBlank = query.trimmingCharacters(in: .whitespaces).isEmpty
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(Color.secondary)
                        TextField("搜索播放历史", text: $query)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        if !query.isEmpty {
                            Button { query = "" } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(Color.secondary)
                            }
                        }
                    }
                    .listRowBackground(Color.clear)
                }
                if player.isWatchHistoryPaused {
                    Section {
                        Label("历史记录已暂停，新播放不会保存", systemImage: "pause.circle")
                            .font(.footnote)
                            .foregroundStyle(Color.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .listRowBackground(Color.clear)
                    }
                }
                if historyGroups.isEmpty {
                    Section {
                        Label("还没有播放记录", systemImage: "clock")
                            .foregroundStyle(Color.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .listRowBackground(Color.clear)
                    }
                }
                ForEach(historyGroups, id: \.label) { group in
                    // The dedicated page speaks YTM's own header language
                    // (今天 / 昨天 / 周六 / 10月15日) — no 最近播放 prefix,
                    // that qualifier belongs to the queue sheet's block.
                    // The blank-query bucketed mode only: a typed query
                    // swaps the buckets for YTM's flat 结果 list.
                    if queryIsBlank {
                        Section(group.label) {
                            ForEach(group.bvids, id: \.self) { bvid in
                                historyRow(bvid)
                            }
                        }
                    }
                }
                if !queryIsBlank {
                    if filteredBvids.isEmpty {
                        Section {
                            Label("无匹配的播放记录", systemImage: "questionmark.circle")
                                .foregroundStyle(Color.secondary)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .listRowBackground(Color.clear)
                        }
                    } else {
                        Section("结果") {
                            ForEach(filteredBvids, id: \.self) { bvid in
                                historyRow(bvid)
                            }
                        }
                    }
                }
            }
            .navigationTitle("播放历史")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                // The harness seeds the query before presenting (the
                // 06-queue-filter pattern); production users type into
                // the field above instead.
                if let seeded = player.harnessHistorySearchQuery { query = seeded }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    // YTM's History overflow: pause and clear live right on
                    // the page, same actions as the queue sheet's menu.
                    Menu {
                        Button(player.isWatchHistoryPaused ? "暂停记录最近播放 ✓" : "暂停记录最近播放") {
                            player.setWatchHistoryPaused(!player.isWatchHistoryPaused)
                        }
                        Button("清除最近播放", role: .destructive) { player.clearPlayHistory() }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { player.isHistoryPresented = false }
                }
            }
        }
    }

    /// The section model, derived per body pass — but the body must touch
    /// the observable `recentBvids` mirror for a swipe-delete's write to
    /// invalidate this page: the store itself lives in defaults (not
    /// @Observable), so unlike the queue sheet (re-rendered constantly by
    /// playback ticks) this standalone page would freeze after a deletion
    /// unless the mirror drives it. The mirror's keys stay in sync with
    /// the store (record/remove/seed all refresh it), so intersecting the
    /// store's timestamps with the mirror's key set both buckets the same
    /// entries and gives the re-render a reason.
    private var groups: [PlayHistoryGroup] {
        let mirror = player.recentBvids
        let tally = player.historyTally()
        let synced = Dictionary(uniqueKeysWithValues: mirror.compactMap { bvid in
            tally[bvid].map { (bvid, $0) }
        })
        return LocalPlayHistory.groups(from: synced)
    }

    /// The flat 结果 list for a typed query: rows in recency order (the
    /// buckets' within-day order is per-day, so the flat list re-sorts the
    /// synced store newest-first), matched through the same effective
    /// titles historyRow renders. Pure-local — filtering never touches
    /// the store or the mirror.
    private var filteredBvids: [String] {
        let mirror = player.recentBvids
        let tally = player.historyTally()
        let synced = Dictionary(uniqueKeysWithValues: mirror.compactMap { bvid in
            tally[bvid].map { (bvid, $0) }
        })
        let ordered = synced.sorted { $0.value > $1.value }.map { $0.key }
        let titles = Dictionary(uniqueKeysWithValues: ordered.map { bvid in
            (bvid, effectiveTitle(bvid))
        })
        // The artist arm: queue-resolved rows match on their queue item's
        // artist (搜歌手名翻出听过的歌); orphans have no artist anywhere
        // (the snapshot only stores a title), so they stay title-only.
        let artists = Dictionary(uniqueKeysWithValues: ordered.compactMap { bvid in
            player.queue.first { $0.bvid == bvid }.map { (bvid, $0.artist) }
        })
        return LocalPlayHistory.filtering(bvids: ordered, titles: titles, artists: artists, query: query)
    }

    /// The title a history row renders: queue-resolved bvids show the
    /// queue item's title, orphans fall back to the record-time snapshot
    /// and then the raw id — the filter must see exactly what the row
    /// shows, so a query that matches the visible text matches the row.
    private func effectiveTitle(_ bvid: String) -> String {
        if let index = player.queue.firstIndex(where: { $0.bvid == bvid }) {
            return player.queue[index].title
        }
        return LocalPlayHistory.title(for: bvid) ?? bvid
    }

    /// One history row: a queue-resolved bvid reuses QueueRow verbatim
    /// (tap plays it; the icon marks it as history). An orphaned bvid is
    /// still tappable (YouTube Music's history rows all play): the tap
    /// goes through acceptSpotlight, whose queue-miss path resolves the
    /// bvid over the pagelist chain and plays it — the row then re-renders
    /// queue-resolved. The orphan shows its record-time title snapshot
    /// (record 落的存储, the radio seeds' pattern) with a note icon,
    /// falling back to the raw id plus a question mark only when neither
    /// the queue nor the snapshot knows it. Both keep the 删除 swipe so
    /// either path can clear the entry.
    @ViewBuilder
    private func historyRow(_ bvid: String) -> some View {
        if let index = player.queue.firstIndex(where: { $0.bvid == bvid }) {
            QueueRow(
                index: index,
                icon: "clock.arrow.circlepath",
                highlightsPlaying: false,
                removeFromHistory: { player.removePlayHistory(bvid: bvid) }
            )
        } else if let snapshot = LocalPlayHistory.title(for: bvid) {
            Button {
                Task { await player.acceptSpotlight(bvid: bvid, title: snapshot) }
            } label: {
                HStack(spacing: 10) {
                    if let picURL = LocalPlayHistory.pic(for: bvid).flatMap(URL.init(string:)) {
                        // The record-time cover snapshot makes the orphan
                        // row a real thumbnail row like YTM's history (and
                        // like the search/chart rows): placeholder keeps
                        // the old note icon when the URL is dead or
                        // offline.
                        AsyncImage(url: picURL) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            Image(systemName: "music.note")
                                .foregroundStyle(Color.secondary)
                        }
                        .frame(width: 32, height: 32)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    } else {
                        Image(systemName: "music.note")
                            .foregroundStyle(Color.secondary)
                    }
                    Text(snapshot)
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                        .lineLimit(1)
                }
            }
            .swipeActions(edge: .trailing) {
                Button(role: .destructive) {
                    player.removePlayHistory(bvid: bvid)
                } label: {
                    Label("删除", systemImage: "trash")
                }
            }
        } else {
            Button {
                Task { await player.acceptSpotlight(bvid: bvid, title: "") }
            } label: {
                HStack {
                    Image(systemName: "questionmark.circle")
                        .foregroundStyle(Color.secondary)
                    Text(bvid)
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                        .lineLimit(1)
                }
            }
            .swipeActions(edge: .trailing) {
                Button(role: .destructive) {
                    player.removePlayHistory(bvid: bvid)
                } label: {
                    Label("删除", systemImage: "trash")
                }
            }
        }
    }
}

/// One Up Next row: tap plays, the long-press menu and the swipe match
/// YouTube Music's. The queue, 最近播放 and 我喜欢的 sections all render
/// through this component; `highlightsPlaying` gives the queue's own rows
/// the speaker/bold treatment while the sections stay plain.
/// Downloads management (YouTube Music's downloads page): every cached
/// track with its combined bytes, delete per row, plus the clear-all the
/// overflow menu already offered. Track titles come from this session's
/// queue; a cache row whose track left the queue falls back to the raw
/// bvid, since the client can't resolve titles for anything else.
private struct CacheView: View {
    @Environment(MusicPlayerModel.self) private var player
    @State private var entries: [StreamCache.Entry] = []
    @State private var backupURL: URL?
    @State private var isImporting = false
    @State private var importNote: String?
    @State private var cloudToken = ""
    @State private var cloudNote: String?
    /// feat 59 切片C: bvid → 测得 LUFS, 徽标一次 load, 删除/onAppear 刷新。
    @State private var lufsByBvid: [String: Double] = [:]

    private var summaries: [(bvid: String, bytes: Int)] {
        StreamCache.groupedSummaries(entries)
    }

    var body: some View {
        NavigationStack {
            List {
                // 歌单备份 (换机往返): the export row is a ShareLink over a
                // JSON file rebuilt on appear, the import row feeds the
                // picked file through PlaylistBackup's merge, so a stale
                // backup can never wipe newer local edits.
                Section {
                    if let backupURL {
                        ShareLink(item: backupURL) {
                            Label("导出歌单备份", systemImage: "square.and.arrow.up")
                        }
                    }
                    Button {
                        isImporting = true
                    } label: {
                        Label("导入歌单备份", systemImage: "square.and.arrow.down")
                    }
                    if let importNote {
                        Text(importNote)
                            .font(.footnote)
                            .foregroundStyle(Color.secondary)
                    }
                }
                // 歌单云备份 (myfood-worker 的 backup 路由): one passcode
                // per device gates it — the token rides the x-backup-token
                // header. Upload stores the current export text; restore
                // runs the same merge import as the file path. The field
                // saves on either button press, so editing and acting is
                // one tap.
                Section("云端备份") {
                    TextField("云端口令", text: $cloudToken)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button {
                        guard saveCloudToken() else { return }
                        cloudNote = "上传中…"
                        Task { cloudNote = await player.uploadCloudBackup() ?? "上传失败" }
                    } label: {
                        Label("上传到云端", systemImage: "icloud.and.arrow.up")
                    }
                    Button {
                        guard saveCloudToken() else { return }
                        cloudNote = "恢复中…"
                        Task { cloudNote = await player.restoreCloudBackup() ?? "恢复失败" }
                    } label: {
                        Label("从云端恢复", systemImage: "icloud.and.arrow.down")
                    }
                    if let cloudNote {
                        Text(cloudNote)
                            .font(.footnote)
                            .foregroundStyle(Color.secondary)
                    }
                }
                // Total usage (YTM's downloads page totals): count and byte
                // sum over the same grouped rows.
                if !summaries.isEmpty {
                    HStack {
                        Text("共 \(summaries.count) 首")
                        Spacer()
                        Text(StreamCache.formattedSize(summaries.map(\.bytes).reduce(0, +)))
                            .font(.footnote.monospacedDigit())
                    }
                    .font(.footnote)
                    .foregroundStyle(Color.secondary)
                }
                if summaries.isEmpty {
                    Label("还没有缓存", systemImage: "arrow.down.circle")
                        .foregroundStyle(Color.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 24)
                        .listRowBackground(Color.clear)
                }
                ForEach(summaries, id: \.bvid) { summary in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(title(for: summary.bvid)).lineLimit(1)
                            Text(summary.bvid)
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(Color.secondary)
                            if let value = lufsByBvid[summary.bvid] {
                                // 仅测得才显示 (避免"未测"噪音), 档位换算即时反映。
                                Text(lufsBadge(value))
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(Color.secondary)
                            }
                        }
                        Spacer()
                        Text(StreamCache.formattedSize(summary.bytes))
                            .font(.footnote.monospacedDigit())
                            .foregroundStyle(Color.secondary)
                    }
                    .swipeActions {
                        Button(role: .destructive) {
                            removeTrack(summary.bvid)
                        } label: {
                            Label("删除", systemImage: "trash")
                        }
                    }
                }
            }
            .navigationTitle("离线缓存")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { player.isCacheManagerPresented = false }
                }
            }
            .fileImporter(
                isPresented: $isImporting,
                allowedContentTypes: [.json, .data],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    if let url = urls.first { importBackup(from: url) }
                case .failure(let error):
                    importNote = "选择文件失败：\(error.localizedDescription)"
                }
            }
            .onAppear {
                player.refreshCacheStats()
                entries = StreamCache.directoryEntries()
                lufsByBvid = LocalLoudnessStore.lufsByBvid()
                rebuildBackupFile()
                cloudToken = CloudBackupKey.token() ?? ""
            }
        }
        .appColorScheme()
    }

    private func title(for bvid: String) -> String {
        player.queue.first(where: { $0.bvid == bvid })?.title ?? bvid
    }

    /// feat 59 徽标: `<测得 LUFS> LU → <当前档位增益> dB`, 换算走
    /// LoudnessMath 钳制语义, 与播放时实际乘入的 amp 同源。
    private func lufsBadge(_ value: Double) -> String {
        let gain = LoudnessMath.normalizationGain(measured: value)
        return String(format: "%.1f LU → %+.1f dB", value, gain)
    }

    /// Persists the field's trimmed value before a cloud action; false when
    /// it is blank, which steers the note instead of a silent request.
    private func saveCloudToken() -> Bool {
        let trimmed = cloudToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            cloudNote = "先填云端口令"
            return false
        }
        CloudBackupKey.save(trimmed)
        return true
    }

    /// Writes the export JSON to a share-ready temp file; an empty store
    /// (nil from exportJSON) hides the export row instead of sharing an
    /// empty backup.
    private func rebuildBackupFile() {
        backupURL = nil
        guard let text = PlaylistBackup.exportJSON() else { return }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("bilibili-music-playlists.json")
        guard let data = text.data(using: .utf8) else { return }
        do {
            try data.write(to: url, options: .atomic)
            backupURL = url
        } catch {
            player.note("playlist backup write failed: \(error.localizedDescription)")
        }
    }

    /// Feeds one picked file through the merge import; scoped access is
    /// required because fileImporter hands out security-scoped URLs.
    private func importBackup(from url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let text = try? String(contentsOf: url, encoding: .utf8),
              let outcome = PlaylistBackup.importJSON(text) else {
            importNote = "无法识别的备份文件"
            player.note("playlist import unrecognized")
            return
        }
        importNote = "导入完成：新建 \(outcome.listsCreated) 个歌单，并入 \(outcome.listsMerged) 个，新增 \(outcome.tracksAdded) 首歌"
        player.note("playlist import +\(outcome.tracksAdded) tracks")
        rebuildBackupFile()
    }

    private func removeTrack(_ bvid: String) {
        for entry in entries where StreamCache.parsed(entry.name)?.bvid == bvid {
            // LUFS 属音频流测量: 只删 .audio 文件才清条目, 视频删除不动。
            if let parsed = StreamCache.parsed(entry.name), parsed.kind == "audio" {
                LocalLoudnessStore.remove(bvid: parsed.bvid, cid: parsed.cid)
            }
            StreamCache.remove(entry.name)
        }
        entries = StreamCache.directoryEntries()
        lufsByBvid = LocalLoudnessStore.lufsByBvid()
        player.refreshCacheStats()
        player.note("cache row removed")
    }
}

/// AirPlay route picker (the system cast button): output can hop to
/// speakers, TVs and other devices without leaving playback, matching
/// YouTube Music's cast affordance. SwiftUI has no native equivalent,
/// so the UIKit view is wrapped by hand; the player row tints it white.
private struct RoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let view = AVRoutePickerView()
        view.tintColor = .white
        view.activeTintColor = .white
        return view
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}

/// One playlist row in the queue sheet's 歌单 section: tap opens the list's
/// detail page, long-press renames or deletes it. A standalone view keeps
/// the method-call interpolation out of the queue List's type-check load;
/// the rename prompt is row-local (own @State + alert) so the queue List
/// carries zero extra load — the alert pushed over the cliff when it lived
/// on the sheet (run 47125986540).
private struct PlaylistRow: View {
    @Environment(MusicPlayerModel.self) private var player
    let name: String
    let onOpen: () -> Void
    @State private var isRenaming = false
    @State private var renameDraft = ""

    var body: some View {
        let indices = player.playlistIndices(name: name)
        let count = indices.count
        let covers = indices.prefix(4).map { player.queue[$0].artworkURL }
        Button {
            onOpen()
        } label: {
            HStack(spacing: 14) {
                PlaylistCover(covers: covers)
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    Text("\(count) 首")
                        .font(.caption)
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
            }
            .padding(.vertical, 4)
        }
        .contextMenu {
            Button("重命名歌单") {
                renameDraft = name
                isRenaming = true
            }
            Button("删除歌单", role: .destructive) { player.deletePlaylist(name) }
        }
        .alert("重命名歌单", isPresented: $isRenaming) {
            TextField("歌单名称", text: $renameDraft)
            Button("保存") {
                player.renamePlaylist(name, to: renameDraft)
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("重命名不改歌单里的曲目")
        }
    }
}

/// A playlist row's cover (YTM's collage): the list's first tracks'
/// artwork tiled two-by-two, repeated to fill all four quadrants; a list
/// with no catalog rows falls back to the placeholder glyph. Standalone
/// view, same type-check-cliff rule as PlaylistRow.
private struct PlaylistCover: View {
    let covers: [URL]
    /// Rows wear the compact 34pt tile; the detail header scales the same
    /// collage up (YTM's playlist page hero).
    var size: CGFloat = 34

    var body: some View {
        Group {
            if covers.isEmpty {
                Image(systemName: "music.note.list")
                    .font(size >= 64 ? .largeTitle : .body)
                    .foregroundStyle(Color.primary)
            } else {
                let slots = (0..<4).map { covers[$0 % covers.count] }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 1), GridItem(.flexible(), spacing: 1)], spacing: 1) {
                    ForEach(slots.indices, id: \.self) { index in
                        AsyncImage(url: slots[index]) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            Color(uiColor: .tertiarySystemFill)
                        }
                    }
                }
            }
        }
        .frame(width: size, height: size)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: size * 0.18))
        .clipShape(RoundedRectangle(cornerRadius: size * 0.18))
    }
}

/// 每日混合's single row (YTM's Daily Mix card): the mix's count and a
/// play action that takes the queue over in scored order. Standalone
/// view, same type-check-cliff rule as PlaylistRow.
private struct DailyMixRow: View {
    @Environment(MusicPlayerModel.self) private var player
    let count: Int

    var body: some View {
        Button {
            Task { await player.playDailyMix() }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "sparkles")
                    .foregroundStyle(Color.primary)
                    .frame(width: 44, height: 44)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 2) {
                    Text("每日混合")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    Text("\(count) 首")
                        .font(.caption)
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
            }
            .padding(.vertical, 4)
        }
        // 换一批 (YTM's Daily Mix refresh): a long-press rotates the mix.
        .contextMenu {
            Button {
                player.reshuffleDailyMix()
            } label: {
                Label("换一批", systemImage: "arrow.triangle.2.circlepath")
            }
            .disabled(count == 0)
        }
    }
}

/// 超级混音's single row (YTM's Supermix card): the pool's count and a
/// play action that takes the queue over in shuffled order — every tap
/// is a new roll. Standalone view, same type-check-cliff rule as
/// PlaylistRow.
private struct SupermixRow: View {
    @Environment(MusicPlayerModel.self) private var player
    let count: Int

    var body: some View {
        Button {
            Task { await player.playSupermix() }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "die.face.5")
                    .foregroundStyle(Color.primary)
                    .frame(width: 44, height: 44)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 2) {
                    Text("超级混音")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    Text("\(count) 首 · 每次都不同")
                        .font(.caption)
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
            }
            .padding(.vertical, 4)
        }
        // 换一批 (YTM's Supermix refresh): a long-press re-rolls the mix
        // without playing it.
        .contextMenu {
            Button {
                player.rerollSupermix()
            } label: {
                Label("换一批", systemImage: "arrow.triangle.2.circlepath")
            }
            .disabled(count == 0)
        }
    }
}

/// 热门 50's takeover pill: the header row that plays the whole chart in
/// ranked order (the 播放全部 of the chart). Standalone view, same
/// type-check-cliff rule as PlaylistRow.
private struct HotChartHeader: View {
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        Button {
            Task { await player.playHotChart() }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "flame.fill")
                    .foregroundStyle(Color.primary)
                    .frame(width: 44, height: 44)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 2) {
                    Text("热门 50")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    Text("\(player.hotChartBvids.count) 首")
                        .font(.caption)
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
            }
            .padding(.vertical, 4)
        }
    }
}

/// One ranked row of the 热门 50 chart: the place number in front of the
/// generic queue row. Standalone view, same type-check-cliff rule as
/// PlaylistRow.
private struct HotChartRow: View {
    @Environment(MusicPlayerModel.self) private var player
    let rank: Int
    let index: Int

    var body: some View {
        HStack(spacing: 8) {
            Text("\(rank)")
                .font(.footnote.monospacedDigit().weight(.bold))
                .foregroundStyle(rank <= 3 ? Color.primary : Color.secondary)
                .frame(width: 24)
            QueueRow(index: index, icon: "flame", highlightsPlaying: true)
        }
    }
}

/// One row of the 艺人/专辑 sections (YTM's library artists and albums
/// tabs): the icon hero, the group's name and its catalog count; the tap
/// callback opens the matching page. Standalone view, same
/// type-check-cliff rule as PlaylistRow.
private struct LibraryGroupRow: View {
    let icon: String
    let name: String
    let count: Int
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .foregroundStyle(Color.primary)
                    .frame(width: 44, height: 44)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    Text("\(count) 首")
                        .font(.caption)
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
            }
            .padding(.vertical, 4)
        }
    }
}

/// 歌单 detail (YTM's playlist page): the list's own tracks in playlist
/// order behind a 播放全部 header; 加入队列 lines the rows up without
/// touching playback, and long-press removes a row from the list.
/// Standalone view, same type-check-cliff rule as PlaylistRow.
/// The progress bar (Apple Music's scrubber): dragging previews the target
/// time without firing seeks — the old live binding hammered the CDN with a
/// stream request per pixel — and the seek commits on release, with the
/// preview time in a capsule under the thumb. Shared by the player page and
/// the fullscreen video; the model arrives as a plain property because
/// @Observable environment propagation into presentations has burned this
/// app before (VideoFullscreenView injects the same way).
private struct ScrubSlider: View {
    let model: MusicPlayerModel
    @State private var isScrubbing = false
    @State private var preview: Double = 0
    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let fraction = min(max(isScrubbing ? preview : model.progress, 0), 1)
            let buffered = min(max(model.bufferedProgress, 0), 1)
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.3)).frame(height: 3)
                Capsule().fill(.white.opacity(0.45)).frame(width: buffered * width, height: 3)
                Capsule().fill(.white).frame(width: fraction * width, height: 3)
                Circle().fill(.white).frame(width: 12, height: 12)
                    .offset(x: fraction * width - 6)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        preview = min(max(value.location.x / width, 0), 1)
                        isScrubbing = true
                    }
                    .onEnded { _ in
                        isScrubbing = false
                        model.seek(preview)
                    }
            )
            .overlay(alignment: .bottom) {
                if isScrubbing {
                    Text(PlaybackState.clockText(preview * model.duration))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.9))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(.black.opacity(0.55), in: Capsule())
                        .offset(y: 16)
                        .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.15), value: isScrubbing)
        }
        .frame(height: 16)
    }
}

private struct PlaylistDetailView: View {
    @Environment(MusicPlayerModel.self) private var player
    let name: String
    /// Edit mode (YTM's playlist page 编辑 button): drag handles move rows
    /// through the stored playlist order. Explicit cases — the ternary
    /// inference chokes the app target's compiler.
    @State private var isReordering = false
    /// 缓存全部 runs the row cache loop one track at a time; the pill
    /// disables itself until the sweep ends (cached rows short-circuit).
    @State private var isCachingAll = false
    /// 排序 (YTM's playlist "Sort by" menu): display-only reordering; the
    /// stored order stays intact and drag reordering pins back to custom.
    @State private var sortKey: PlaylistSortKey = .custom
    /// 内搜索 (YTM's 在此播放列表中搜索): filters the displayed rows only;
    /// the stored playlist order stays untouched. Search and drag reordering
    /// are mutually exclusive — a filtered subset can't map moves back to
    /// the stored order.
    @State private var query = ""
    /// 多选 (YTM's playlist long-press multi-select): rows show checkmark
    /// circles and taps toggle membership. Explicit case — the ternary
    /// inference chokes the app target's compiler.
    @State private var isSelecting = false
    /// The checked queue indices — stable identity, so a sort or filter
    /// flip never reshuffles what the user checked. Actions project it
    /// through the stored order (batchQueueIndices).
    @State private var selection: Set<Int> = []

    var body: some View {
        let indices = player.playlistIndices(name: name)
        let rows = indices.map { index in
            (index: index, title: player.queue[index].title, artist: player.queue[index].artist, duration: player.queue[index].duration)
        }
        // Filter the row tuples (title/artist match), then sort — the sort
        // is a permutation, so filtering first lands on the same subset in
        // the same order as filtering the sorted display.
        let visible = PlaybackState.playlistSorted(
            PlaybackState.playlistFiltered(rows, query: query),
            key: isReordering ? .custom : sortKey
        )
        let covers = indices.prefix(4).map { player.queue[$0].artworkURL }
        // NavigationStack host: the sheet presents this view bare, and
        // .toolbar needs a navigation context — without the stack the
        // 已选 N/完成 and 编辑/排序/分享 items never rendered (both call
        // sites present the view directly; CI 47665606429's capture froze
        // no bar at all).
        NavigationStack {
        List {
            // Hero header (YTM's playlist page top): the big collage cover
            // beside the name and track count.
            Section {
                HStack(spacing: 16) {
                    PlaylistCover(covers: covers, size: 92)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(name)
                            .font(.title3.bold())
                            .foregroundStyle(Color.primary)
                            .lineLimit(3)
                        Text(player.runtimeSummary(indices))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(Color.secondary)
                    }
                    Spacer()
                }
                .padding(.vertical, 4)
            }
            if !indices.isEmpty {
                // 内搜索 (YTM's 在此播放列表中搜索): a queue-page-style capsule
                // over the rows. Typing is locked out during 编辑 so the drag
                // handles always see the full stored order.
                Section {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(Color.secondary)
                        TextField("搜索此歌单", text: $query)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .disabled(isReordering || isSelecting)
                        if !query.isEmpty {
                            Button { query = "" } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(Color.secondary)
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .background(.quaternary, in: Capsule())
                }
                .listRowBackground(Color.clear)
            }
            Section {
                if isSelecting {
                    // 多选's action pills (YTM's checked-row toolbar): the
                    // batch runs in the playlist's stored order through
                    // batchQueueIndices, and either action ends the mode.
                    HStack(spacing: 10) {
                        Button {
                            if selection.count == indices.count {
                                selection = []
                            } else {
                                selection = Set(indices)
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: selection.count == indices.count ? "circle" : "checkmark.circle")
                                Text(selection.count == indices.count ? "取消全选" : "全选")
                            }
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(.quaternary, in: Capsule())
                        }
                        Button {
                            Task {
                                await player.appendIndicesToQueue(indices: PlaybackState.batchQueueIndices(rows: rows, selected: selection))
                                exitSelection()
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "text.badge.plus")
                                Text("加队列")
                            }
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(.quaternary, in: Capsule())
                        }
                        .disabled(selection.isEmpty)
                        Button(role: .destructive) {
                            player.removePlaylistTracks(name: name, indices: PlaybackState.batchQueueIndices(rows: rows, selected: selection))
                            exitSelection()
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "trash")
                                Text("移除")
                            }
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Color.red)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(.quaternary, in: Capsule())
                        }
                        .disabled(selection.isEmpty)
                    }
                } else {
                // Three pills overflow narrow phones; the row scrolls
                // sideways instead of clipping.
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                    Button {
                        Task { await player.playPlaylist(name) }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "play.fill")
                            Text("播放全部")
                        }
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .padding(.horizontal, 18)
                        .frame(height: 42)
                        .background(.quaternary, in: Capsule())
                    }
                    .disabled(indices.isEmpty)
                    // 随机播放 (YTM's playlist page second button): same
                    // takeover with shuffle armed.
                    Button {
                        Task { await player.playPlaylistShuffled(name) }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "shuffle")
                            Text("随机播放")
                        }
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .padding(.horizontal, 18)
                        .frame(height: 42)
                        .background(.quaternary, in: Capsule())
                    }
                    .disabled(indices.isEmpty)
                    // 加入队列 (YTM's playlist add-to-queue): the list's rows
                    // line up at the queue's tail without touching playback.
                    Button {
                        Task { await player.appendPlaylist(name) }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "text.badge.plus")
                            Text("加入队列")
                        }
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .padding(.horizontal, 18)
                        .frame(height: 42)
                        .background(.quaternary, in: Capsule())
                    }
                    .disabled(indices.isEmpty)
                    // 缓存全部 (YTM's playlist download): sweeps every row
                    // through cacheTrack; rows already on disk skip out.
                    Button {
                        Task {
                            isCachingAll = true
                            for index in indices { await player.cacheTrack(at: index) }
                            isCachingAll = false
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.down.circle")
                            Text("缓存全部")
                        }
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .padding(.horizontal, 18)
                        .frame(height: 42)
                        .background(.quaternary, in: Capsule())
                    }
                    .disabled(indices.isEmpty || isCachingAll)
                    }
                }
                }
                ForEach(Array(visible.enumerated()), id: \.offset) { _, index in
                    PlaylistDetailRow(index: index, playlist: name,
                                      isSelecting: isSelecting,
                                      isChecked: selection.contains(index),
                                      onEnterSelection: { enterSelection(at: index) },
                                      onToggle: { toggleSelection(at: index) })
                }
                .onMove { source, destination in
                    // A filtered subset can't map moves back to the stored
                    // order; 编辑 and search are kept mutually exclusive.
                    guard query.isEmpty else { return }
                    player.reorderPlaylist(name: name, from: source, to: destination)
                }
                if !query.isEmpty, visible.isEmpty {
                    Text("没有匹配的歌曲")
                        .font(.callout)
                        .foregroundStyle(Color.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        }
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if isSelecting {
                ToolbarItem(placement: .topBarLeading) {
                    Text("已选 \(selection.count)")
                        .font(.callout.monospacedDigit())
                        .foregroundStyle(Color.secondary)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { exitSelection() }
                }
            } else {
                ToolbarItem(placement: .topBarTrailing) {
                    // 编辑 re-enters the stored order first (YTM's custom order):
                    // drag handles only make sense over the real sequence, so it
                    // waits for any search filter to clear first.
                    Button(isReordering ? "完成" : "编辑") {
                        isReordering.toggle()
                        if isReordering {
                            sortKey = .custom
                            query = ""
                        }
                    }
                    .disabled(!isReordering && !query.isEmpty)
                }
                // 排序 (YTM's playlist "Sort by" menu): a display-only reorder;
                // the stored order and edit mode stay untouched.
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Picker("排序方式", selection: $sortKey) {
                            Text("自定义顺序").tag(PlaylistSortKey.custom)
                            Text("标题").tag(PlaylistSortKey.title)
                            Text("艺人").tag(PlaylistSortKey.artist)
                            Text("时长").tag(PlaylistSortKey.duration)
                        }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down")
                    }
                    .disabled(indices.isEmpty || isReordering)
                }
                // 分享 (YTM's playlist share): plain-text export through the
                // system sheet.
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: player.playlistShareText(name)) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .disabled(indices.isEmpty)
                }
            }
        }
        .environment(\.editMode, .constant(isReordering ? EditMode.active : EditMode.inactive))
        .appColorScheme()
        .onAppear {
            // 31-playlist-select's drill: the probe arms the flag before
            // the harness sheet presents, so onAppear lands straight in
            // 多选 with the first two rows checked — the capture freezes
            // the mode surface without UI automation (the same
            // onAppear-consumes-the-key pattern as the History page).
            if player.harnessPlaylistSelectDrill {
                player.harnessPlaylistSelectDrill = false
                isSelecting = true
                selection = Set(player.playlistIndices(name: name).prefix(2))
                player.note("select drill armed")
            }
        }
    }

    /// Enters 多选 from a row's context menu with that row checked. A no-op
    /// when already selecting — the context menu stays reachable under the
    /// checkmarks and re-firing it must not reset the selection.
    private func enterSelection(at index: Int) {
        guard !isSelecting else { return }
        isSelecting = true
        selection = [index]
    }

    private func toggleSelection(at index: Int) {
        if selection.contains(index) {
            selection.remove(index)
        } else {
            selection.insert(index)
        }
    }

    private func exitSelection() {
        isSelecting = false
        selection = []
    }
}

/// The artist page (YTM's artist page): a big icon hero beside the name
/// and track count, the 播放全部/随机播放/加入队列 pills, then every catalog
/// track by that artist in catalog order. QueueRow keeps the generic row menu.
private struct ArtistDetailView: View {
    @Environment(MusicPlayerModel.self) private var player
    let name: String
    /// 专辑 section's tap-through (YTM's artist-page albums): a row opens
    /// the album page as a sheet over this one.
    @State private var isAlbumDetailPresented = false
    @State private var albumDetailName = ""
    /// UP主投稿入口（B站空间页的对应物）：sheet 自解析 UP主 mid 并拉
    /// 投稿（同 CommentsView 自取分页）。四门禁客户端早已备好，失败
    /// 整页降级——详情是增强不是依赖。
    @State private var isSpaceVideosPresented = false

    var body: some View {
        let indices = player.artistIndices(name)
        let albumGroups = PlaybackState.albumGroups(albums: indices.map { player.queue[$0].album })
        let popular = PlaybackState.popularTracks(indices.map { index in
            (index: index, plays: player.playCount(for: player.queue[index].bvid))
        }, limit: 5)
        List {
            Section {
                HStack(spacing: 16) {
                    Image(systemName: "music.person")
                        .font(.system(size: 44))
                        .foregroundStyle(Color.primary)
                        .frame(width: 92, height: 92)
                        .background(.quaternary, in: RoundedRectangle(cornerRadius: 16))
                    VStack(alignment: .leading, spacing: 6) {
                        Text("艺人")
                            .font(.caption)
                            .foregroundStyle(Color.secondary)
                        Text(name)
                            .font(.title3.bold())
                            .foregroundStyle(Color.primary)
                            .lineLimit(3)
                        Text(player.runtimeSummary(indices))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(Color.secondary)
                    }
                    Spacer()
                }
                .padding(.vertical, 4)
            }
            Section {
                // Same sideways pills as the playlist page; the takeover
                // plays this artist's rows only.
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        Button {
                            Task { await player.playArtist(name) }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "play.fill")
                                Text("播放全部")
                            }
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(.quaternary, in: Capsule())
                        }
                        .disabled(indices.isEmpty)
                        Button {
                            Task { await player.playArtistShuffled(name) }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "shuffle")
                                Text("随机播放")
                            }
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(.quaternary, in: Capsule())
                        }
                        .disabled(indices.isEmpty)
                        Button {
                            Task { await player.appendArtist(name) }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "text.badge.plus")
                                Text("加入队列")
                            }
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(.quaternary, in: Capsule())
                        }
                        .disabled(indices.isEmpty)
                        // feat 54 关注 (YTM's artist-page subscribe): the
                        // third pill marks the follow state in place.
                        Button {
                            player.toggleFollowedArtist(name)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: player.followedArtists.contains(name) ? "person.checkmark" : "person.badge.plus")
                                Text(player.followedArtists.contains(name) ? "已关注" : "关注")
                            }
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(.quaternary, in: Capsule())
                        }
                    }
                }
            }
            if popular.count >= 2 {
                // 热门 (YTM's artist-page popular tracks): the artist's most
                // played rows up front, place numbers via the chart row.
                Section("热门") {
                    ForEach(Array(popular.enumerated()), id: \.offset) { place, index in
                        HotChartRow(rank: place + 1, index: index)
                    }
                }
            }
            Section {
                ForEach(Array(indices.enumerated()), id: \.offset) { _, index in
                    QueueRow(index: index, icon: "music.person", highlightsPlaying: true)
                }
            } header: {
                Text("\(indices.count) 首")
            }
            if albumGroups.count > 1 {
                // 专辑 (YTM's artist-page albums): this artist's own
                // releases, same group rows as the library's 专辑 section.
                Section("专辑") {
                    ForEach(albumGroups, id: \.name) { group in
                        LibraryGroupRow(icon: "music.note.list", name: group.name, count: group.count) {
                            albumDetailName = group.name
                            isAlbumDetailPresented = true
                        }
                    }
                }
            }
            // UP主投稿（B站空间页的对应物）：sheet 自解析 UP主 mid 再拉
            // 投稿列表（x/space/wbi/arc/search 四门禁客户端已备好）。
            // 失败整页降级文案——详情是增强不是依赖。
            Section {
                Button {
                    isSpaceVideosPresented = true
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "person.crop.square")
                            .foregroundStyle(Color.primary)
                            .frame(width: 44, height: 44)
                            .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
                        Text("UP主投稿")
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .lineLimit(1)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(Color.secondary)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $isAlbumDetailPresented) {
            AlbumDetailView(name: albumDetailName)
        }
        .sheet(isPresented: $isSpaceVideosPresented) {
            SpaceVideosView(artistName: name)
        }
        .appColorScheme()
    }
}

/// The album page (YTM's album page): the same shape as the artist page —
/// a big icon hero beside the name and track count, the 播放全部/随机播放/
/// 加入队列 pills, then every catalog track from that album in catalog order,
/// and the hero artist's other albums as sibling rows. QueueRow keeps the
/// generic row menu.
private struct AlbumDetailView: View {
    @Environment(MusicPlayerModel.self) private var player
    let name: String
    /// Artist-link tap-through (YTM's album page): the artist line under
    /// the runtime opens the artist page as a sheet over this one.
    @State private var isArtistDetailPresented = false
    @State private var artistDetailName = ""
    /// Sibling tap-through (YTM's "more from the artist"): a row opens
    /// that album's page as a sheet over this one.
    @State private var isSiblingAlbumPresented = false
    @State private var siblingAlbumName = ""

    var body: some View {
        let indices = player.albumIndices(name)
        let albumArtist = indices.first.map { player.queue[$0].artist }
        List {
            Section {
                HStack(spacing: 16) {
                    Image(systemName: "music.note.list")
                        .font(.system(size: 40))
                        .foregroundStyle(Color.primary)
                        .frame(width: 92, height: 92)
                        .background(.quaternary, in: RoundedRectangle(cornerRadius: 16))
                    VStack(alignment: .leading, spacing: 6) {
                        Text("专辑")
                            .font(.caption)
                            .foregroundStyle(Color.secondary)
                        Text(name)
                            .font(.title3.bold())
                            .foregroundStyle(Color.primary)
                            .lineLimit(3)
                        Text(player.runtimeSummary(indices))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(Color.secondary)
                        if let artist = albumArtist {
                            // YTM's album-page artist link: the page's one
                            // way out to the artist side.
                            Button {
                                artistDetailName = artist
                                isArtistDetailPresented = true
                            } label: {
                                Text(artist)
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(Color.secondary)
                            }
                        }
                    }
                    Spacer()
                }
                .padding(.vertical, 4)
            }
            Section {
                // Same sideways pills as the artist page; the takeover
                // plays this album's rows only.
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        Button {
                            Task { await player.playAlbum(name) }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "play.fill")
                                Text("播放全部")
                            }
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(.quaternary, in: Capsule())
                        }
                        .disabled(indices.isEmpty)
                        Button {
                            Task { await player.playAlbumShuffled(name) }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "shuffle")
                                Text("随机播放")
                            }
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(.quaternary, in: Capsule())
                        }
                        .disabled(indices.isEmpty)
                        Button {
                            Task { await player.appendAlbum(name) }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "text.badge.plus")
                                Text("加入队列")
                            }
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(.quaternary, in: Capsule())
                        }
                        .disabled(indices.isEmpty)
                    }
                }
                ForEach(Array(indices.enumerated()), id: \.offset) { _, index in
                    QueueRow(index: index, icon: "music.note.list", highlightsPlaying: true)
                }
            } header: {
                Text("\(indices.count) 首")
            }
            // 更多来自 the artist (YTM's album-page siblings): the hero
            // artist's other releases, each opening its own album page.
            if let artist = albumArtist {
                let siblings = player.albumSiblings(name, artist: artist)
                if !siblings.isEmpty {
                    Section("更多来自 \(artist)") {
                        ForEach(siblings, id: \.name) { group in
                            LibraryGroupRow(icon: "music.note.list", name: group.name, count: group.count) {
                                siblingAlbumName = group.name
                                isSiblingAlbumPresented = true
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $isArtistDetailPresented) {
            ArtistDetailView(name: artistDetailName)
        }
        .sheet(isPresented: $isSiblingAlbumPresented) {
            AlbumDetailView(name: siblingAlbumName)
        }
        .appColorScheme()
    }
}

/// One row of the 歌单 detail: tap plays that track, long-press folds it
/// out of the list (YTM's remove from playlist).
private struct PlaylistDetailRow: View {
    @Environment(MusicPlayerModel.self) private var player
    let index: Int
    let playlist: String
    /// 多选 state from the parent page: checkmark circles replace the
    /// note/speaker icon and a tap toggles membership instead of playing.
    let isSelecting: Bool
    let isChecked: Bool
    let onEnterSelection: () -> Void
    let onToggle: () -> Void

    var body: some View {
        // Stale-input hardening: index is a queue subscript handed down by
        // the parent's render pass. A queue rewrite between parent renders
        // (harness probe 32 seeds a 5-row queue under the still-live drill
        // sheet — CI 47675115703's ContiguousArrayBuffer.swift:690 fatal,
        // reproduced across the 44UI/45/46/47 runs) left this row's next
        // body pass subscripting past the new count. Render nothing; the
        // parent drops the row on its own next pass.
        if index < player.queue.count {
            rowContent
        } else {
            EmptyView()
        }
    }

    private var rowContent: some View {
        // View.body is implicitly @ViewBuilder, so the icon/tint picks must
        // be declarative lets with ternaries — bare if/else assignment
        // statements fail buildExpression (CI 47665339883). rowContent is a
        // plain computed view: single return, no builder needed.
        let item = player.queue[index]
        let isCurrent = index == player.queueIndex
        let leadingIcon = isSelecting
            ? (isChecked ? "checkmark.circle.fill" : "circle")
            : (isCurrent ? "speaker.wave.2.fill" : "music.note")
        let leadingTint: Color = (isSelecting || isCurrent) ? .primary : .secondary
        return Button {
            if isSelecting {
                onToggle()
            } else {
                player.isQueuePresented = false
                Task { await player.play(at: index) }
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: leadingIcon)
                    .foregroundStyle(leadingTint)
                VStack(alignment: .leading, spacing: 2) {
                    // Version badge (the queue row's release-form pill):
                    // playlist pages carry it too, so 翻唱/DJ版 stay visible
                    // wherever the row lives. Fixed size — squeezed CJK
                    // glyphs vanish (minimumScaleFactor lesson).
                    HStack(spacing: 6) {
                        Text(item.title)
                            .font(index == player.queueIndex ? .body.bold() : .body)
                            .foregroundStyle(Color.primary)
                            .lineLimit(1)
                        if let badge = TrackVersion(raw: item.version) {
                            Text(badge.label)
                                .font(.caption2)
                                .foregroundStyle(Color.secondary)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(Color.primary.opacity(0.15)))
                                .fixedSize()
                        }
                    }
                    Text(item.artist)
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                }
                if player.isAudioCached(item) {
                    // Smart Downloads badge, same one the queue rows show:
                    // this row plays from disk even with no network.
                    Image(systemName: "arrow.down.circle.fill")
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
            }
        }
        .contextMenu {
            // 多选 entry (YTM's long-press multi-select): the context menu
            // is already the row's learned long-press gesture, so the mode
            // hangs off it instead of fighting it with a second gesture.
            Button {
                onEnterSelection()
            } label: {
                Label("多选", systemImage: "checkmark.circle")
            }
            Button(role: .destructive) {
                player.togglePlaylist(playlist, bvid: item.bvid)
            } label: {
                Label("从歌单移除", systemImage: "minus.circle")
            }
        }
    }
}

/// feat 38 iPad split layout: the right-hand pane replacing the compact
/// up-next strip. Always-on queue beside the player column in the
/// regular size class. Painted in the brand player face — this pane is
/// part of the player page (not sheet chrome), so it keeps the dark
/// palette under the feat 36 contract, and the rows use the player-face
/// white/gray ladder instead of QueueRow's scheme-adaptive absolute
/// colors (which would render black-on-dark in light mode).
private struct PlayerQueuePane: View {
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "list.bullet")
                    .font(.footnote.weight(.semibold))
                Text("接下来播放")
                    .font(.footnote.weight(.bold))
                let remaining = max(0, player.queue.count - player.queueIndex - 1)
                Text("\(remaining)")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(PlayerStyle.muted)
                Spacer()
            }
            .foregroundStyle(Color.white)
            .padding(.horizontal, 16)
            .frame(height: 44)
            if player.queueIndex < player.queue.count {
                List(Array(player.queue.enumerated().dropFirst(player.queueIndex + 1)), id: \.element.cid) { pair in
                    paneRow(index: pair.offset, track: pair.element)
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "music.note.list")
                        .font(.title2)
                    Text("队列为空")
                        .font(.footnote.weight(.semibold))
                    Text("播放一首歌，接续列表会出现在这里")
                        .font(.caption)
                }
                .foregroundStyle(PlayerStyle.muted)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(PlayerStyle.background)
    }

    private func paneRow(index: Int, track: DemoTrack) -> some View {
        Button {
            // The pane is persistent chrome on iPad: tapping a row just
            // switches the song, no presentation to tear down.
            Task { await player.play(at: index) }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: index == player.queueIndex ? "speaker.wave.2.fill" : "music.note")
                    .font(.footnote)
                    .foregroundStyle(index == player.queueIndex ? Color.white : PlayerStyle.muted.opacity(0.7))
                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title)
                        .font(index == player.queueIndex ? .body.bold() : .body)
                        .lineLimit(1)
                        .foregroundStyle(Color.white)
                    Text(track.artist)
                        .font(.footnote)
                        .lineLimit(1)
                        .foregroundStyle(PlayerStyle.muted)
                }
                Spacer()
                Text("\(player.playCount(for: track.bvid))\u{00A0}次")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(PlayerStyle.muted.opacity(0.7))
            }
        }
        .buttonStyle(.plain)
    }
}

private struct QueueRow: View {
    @Environment(MusicPlayerModel.self) private var player
    let index: Int
    let icon: String
    let highlightsPlaying: Bool
    // The 最近播放 host's per-row 删除 (YouTube Music's History page row
    // menu): nil for every other host, so the menu stays identical there.
    var removeFromHistory: (() -> Void)? = nil
    // The row's own save-to-playlist prompt (YTM's track menu): creating a
    // new list from a queue row drops that row's track in, not the playing
    // one.
    @State private var isRowPlaylistPromptPresented = false
    @State private var rowPlaylistName = ""
    // The track menu's navigation (YTM's 查看艺人/查看专辑): the sheets
    // present from the row itself, so every host (queue, library,
    // playlist, artist and album pages) gets the entries for free.
    @State private var isRowArtistPresented = false
    @State private var isRowAlbumPresented = false

    var body: some View {
        // Same stale-input hardening as PlaylistDetailRow: a parent-supplied
        // queue subscript goes stale when the queue is rewritten between
        // parent renders (queue sheet up during a probe seed or a removal
        // race). Render nothing for one pass; the parent drops the row next.
        if index < player.queue.count {
            rowContent
        } else {
            EmptyView()
        }
    }

    private var rowContent: some View {
        let item = player.queue[index]
        let isPlaying = highlightsPlaying && index == player.queueIndex
        return Button {
            player.isQueuePresented = false
            Task { await player.play(at: index) }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isPlaying ? "speaker.wave.2.fill" : icon)
                    .foregroundStyle(isPlaying ? Color.primary : Color.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    // Version badge (YTM's release-form pill) rides the
                    // title line; fixed font and no scale-to-fit — squeezed
                    // CJK glyphs vanish (minimumScaleFactor lesson).
                    HStack(spacing: 6) {
                        Text(item.title)
                            .font(isPlaying ? .body.bold() : .body)
                            .foregroundStyle(Color.primary)
                        if let badge = TrackVersion(raw: item.version) {
                            Text(badge.label)
                                .font(.caption2)
                                .foregroundStyle(Color.secondary)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(Color.primary.opacity(0.15)))
                                .fixedSize()
                        }
                    }
                    Text(item.artist)
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                }
                if index == player.upcomingIndex, index != player.queueIndex {
                    Text("接下来")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
                if player.blockedArtists.contains(item.artist) {
                    // Blocked artist badge (YTM's 屏蔽歌手): the auto-advance
                    // skips this row; the icon states the queue-wide mute.
                    Image(systemName: "person.slash")
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                }
                if player.isAudioCached(item) {
                    // Smart Downloads badge: this row plays
                    // from disk even with no network.
                    Image(systemName: "arrow.down.circle.fill")
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                }
                Text("\(player.playCount(for: item.bvid))\u{00A0}次")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(Color.secondary)
            }
        }
        // YouTube Music's Up Next long-press menu; the playing
        // row and the already-next row are no-ops.
        .contextMenu {
            // 从头播放 (YTM's Restart song): only the row that is actually
            // playing has a playhead worth resetting.
            if player.track.bvid == item.bvid {
                Button {
                    player.restartTrack()
                } label: {
                    Label("从头播放", systemImage: "arrow.counterclockwise")
                }
            }
            Button {
                player.playNext(at: index)
            } label: {
                Label("下一首播放", systemImage: "text.line.first.and.arrowtriangle.forward")
            }
            Button {
                player.toggleLike(bvid: item.bvid)
            } label: {
                Label(player.likedBvids.contains(item.bvid) ? "取消收藏" : "收藏",
                      systemImage: player.likedBvids.contains(item.bvid) ? "hand.thumbsup.fill" : "hand.thumbsup")
            }
            // 踩 (YTM's thumbs-down in the track menu): the daily mix
            // drops this row's track; disliking the playing one skips it.
            Button {
                player.toggleDislike(bvid: item.bvid)
            } label: {
                Label(player.dislikedBvids.contains(item.bvid) ? "取消踩" : "踩",
                      systemImage: player.dislikedBvids.contains(item.bvid) ? "hand.thumbsdown.fill" : "hand.thumbsdown")
            }
            // 开始电台 (YTM's Start radio in the track menu): the queued
            // track takes the queue over with its related songs queued
            // behind; the row's cid rides along, so zero resolution.
            Button {
                Task { await player.seedRadio(from: item) }
            } label: {
                Label("开始电台", systemImage: "dot.radiowaves.left.and.right")
            }
            // 加入歌单 (YTM's Save to playlist in the track menu): every
            // local list toggles this row's membership; ✓ marks current ones.
            Menu {
                ForEach(player.playlists, id: \.name) { playlist in
                    Button(player.isInPlaylist(playlist.name, bvid: item.bvid) ? "\(playlist.name) ✓" : playlist.name) {
                        player.togglePlaylist(playlist.name, bvid: item.bvid)
                    }
                }
                Button("新建歌单…") { isRowPlaylistPromptPresented = true }
            } label: {
                Label("加入歌单", systemImage: "music.note.list")
            }
            // 查看艺人/查看专辑 (YTM's track menu navigation): the row's
            // own metadata opens the matching page. An empty album name
            // (some catalog rows carry none) hides the entry.
            Button {
                isRowArtistPresented = true
            } label: {
                Label("查看艺人", systemImage: "music.person")
            }
            // 屏蔽歌手 (YTM's track menu block): the auto-advance skips
            // every row of this artist; a manual skip is never intercepted.
            Button {
                player.toggleBlockedArtist(item.artist)
            } label: {
                Label(player.blockedArtists.contains(item.artist) ? "取消屏蔽歌手" : "屏蔽歌手",
                      systemImage: player.blockedArtists.contains(item.artist) ? "person.slash.fill" : "person.slash")
            }
            // feat 54 关注歌手 (YTM's subscribed channels): the row menu's
            // follow toggle, the block toggle's sibling — following keeps
            // the artist's rows in the library's 我的关注 filter instead.
            Button {
                player.toggleFollowedArtist(item.artist)
            } label: {
                Label(player.followedArtists.contains(item.artist) ? "取消关注歌手" : "关注歌手",
                      systemImage: player.followedArtists.contains(item.artist) ? "person.checkmark" : "person.badge.plus")
            }
            if !item.album.isEmpty {
                Button {
                    isRowAlbumPresented = true
                } label: {
                    Label("查看专辑", systemImage: "music.note.list")
                }
            }
            Button {
                Task { await player.cacheTrack(at: index) }
            } label: {
                Label("立即缓存", systemImage: "arrow.down.circle")
            }
            ShareLink(item: item.bilibiliURL) {
                Label("分享", systemImage: "square.and.arrow.up")
            }
            // 删除 (YouTube Music's History-page row removal): only the
            // 最近播放 host passes this in — the row drops out of the
            // history record while the queue and its own play tally stay.
            if let removeFromHistory {
                Button(role: .destructive) {
                    removeFromHistory()
                } label: {
                    Label("从历史移除", systemImage: "clock.badge.xmark")
                }
            }
        }
        // YouTube Music's Up Next swipe: flick a row away to drop it from
        // the queue. removeQueue protects the playing row, so the action
        // shows on every row but only bites upcoming ones.
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                player.removeQueue(at: index)
            } label: {
                Label("移出队列", systemImage: "minus.circle")
            }
        }
        .alert("新建歌单", isPresented: $isRowPlaylistPromptPresented) {
            TextField("歌单名称", text: $rowPlaylistName)
            Button("创建") {
                player.createPlaylist(named: rowPlaylistName.trimmingCharacters(in: .whitespaces), bvid: item.bvid)
                rowPlaylistName = ""
            }
            Button("取消", role: .cancel) { rowPlaylistName = "" }
        } message: {
            Text("将该曲目加入新歌单")
        }
        .sheet(isPresented: $isRowArtistPresented) {
            ArtistDetailView(name: item.artist)
        }
        .sheet(isPresented: $isRowAlbumPresented) {
            AlbumDetailView(name: item.album)
        }
    }
}

struct RemoteVideoView: UIViewRepresentable {
    let player: AVPlayer
    /// "fill" crops (the inline square), "fit" letterboxes (the fullscreen
    /// cover seeds this from the model's persisted 画面比例, feat 49).
    var gravity = "fill"
    func makeUIView(context: Context) -> VideoPlayerView {
        let view = VideoPlayerView()
        view.player = player
        view.gravityMode = PlaybackState.sanitizedVideoGravity(gravity)
        return view
    }
    func updateUIView(_ view: VideoPlayerView, context: Context) {
        view.player = player
        view.gravityMode = PlaybackState.sanitizedVideoGravity(gravity)
    }
}

final class VideoPlayerView: UIView {
    var player: AVPlayer? { didSet { playerLayer.player = player } }
    private let playerLayer = AVPlayerLayer()
    /// Picture-in-picture (YouTube Music Premium's floating window): the
    /// controller wraps this view's own layer, and leaving the app in video
    /// mode floats the picture automatically — the system owns the
    /// background transition when the auto flag is on, so no scene-phase
    /// plumbing is needed. Inert where PiP is unavailable (simulator).
    /// var: optional lets of classes have no implicit nil, and this one is
    /// only decided after super.init (CI 47006790938).
    private var pipController: AVPictureInPictureController?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        layer.addSublayer(playerLayer)
        if AVPictureInPictureController.isPictureInPictureSupported() {
            let controller = AVPictureInPictureController(playerLayer: playerLayer)
            controller?.canStartPictureInPictureAutomaticallyFromInline = true
            pipController = controller
        } else {
            pipController = nil
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    /// The picture's ratio mode ("fit" letterboxes, "fill" crops); the
    /// fullscreen cover's 画面比例 chip writes the model, which flows
    /// back here on the next updateUIView pass.
    var gravityMode = "fill" {
        didSet { applyGravity() }
    }
    override func layoutSubviews() { super.layoutSubviews(); playerLayer.frame = bounds; applyGravity() }
    private func applyGravity() {
        playerLayer.videoGravity = gravityMode == "fill" ? .resizeAspectFill : .resizeAspect
    }
}

/// Bilibili's signature scrolling overlay for the fullscreen video: a
/// TimelineView samples the player's real clock ~30 times a second and
/// re-derives the whole comment set from the pure DanmakuLayout contract —
/// no per-comment timers, no observed per-comment state, so pausing
/// (frozen clock freezes every comment) and seeking (elapsed re-derives
/// from the new position) fall out of the clock for free. Mounts on the
/// fullscreen cover only: the inline artwork square is too cramped for
/// drifting text. The overlay never intercepts touches, so the tap
/// toggling the controls keeps working underneath.
/// feat 57 CC 字幕: YTM captions ride the bottom of the fullscreen
/// picture — one scrim-backed line, above the controls, only when the
/// switch is on and the archive carries cues. 15 fps sampling is plenty
/// for text that changes at word pace and half the cost of danmaku's 30.
private struct SubtitleOverlayView: View {
    let player: AVPlayer
    let cues: [SubtitleCue]
    /// The probe restores the queue without remounting a stream, so the
    /// AVPlayer can carry no item and its clock reads non-finite — the
    /// core query returns nil for a non-finite head. Fall back to the
    /// model's timeline clock (0 when paused at the top), which a live
    /// item never diverges from enough to matter for a caption.
    let fallbackNow: Double

    var body: some View {
        if cues.isEmpty {
            Color.clear
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 15.0)) { _ in
                let t = player.currentTime().seconds
                let text = PlaybackState.subtitleCueAt(cues, now: t.isFinite ? t : fallbackNow)
                if let text {
                    Text(text)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 10))
                        .padding(.horizontal, 24)
                        .padding(.bottom, 86)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                        .transition(.opacity)
                        .animation(.easeInOut(duration: 0.2), value: text)
                } else {
                    Color.clear
                }
            }
            .ignoresSafeArea(edges: .bottom)
        }
    }
}

private struct DanmakuOverlayView: View {
    let player: AVPlayer
    let danmaku: [Danmaku]
    /// The settings drawer's live values, passed down so the overlay stays
    /// a pure renderer: the drawer owns the state, this view only obeys.
    var opacity: Double = 1.0
    var window: Double = DanmakuLayout.window
    var allowScrolling = true
    var allowTop = true
    var allowBottom = true
    /// The drawer's 屏蔽词 list, passed down like the other settings so the
    /// overlay stays a pure renderer: entries whose text contains any of
    /// these keywords never reach the lane grid.
    var blockedKeywords: [String] = []
    /// The drawer's 密度 cap, passed down like the other settings: after
    /// the mode and keyword filters, only the earliest-arriving entries up
    /// to this count render. 0 = 不限.
    var densityCap: Int = 0
    /// The drawer's 字号 scale, passed down like the other settings: the
    /// comment glyph renders at fontScaledSize(base 15pt, scale).
    var fontScale: Double = 1.0
    /// feat 48 弹幕校时: the whole comment timeline shifts by this offset
    /// at the sample point (positive delays), passed down like the other
    /// settings so the overlay stays a pure renderer.
    var timelineOffset: Double = 0.0
    /// The lane grid: 15pt text plus breathing room. The view itself sits
    /// inside the safe area, so lane 0 clears the notch and the bottom
    /// fixed lane clears the home indicator without extra math; edgeInset
    /// only adds breathing room inside that frame.
    private let laneHeight: CGFloat = 26
    private let edgeInset: CGFloat = 12

    var body: some View {
        if danmaku.isEmpty {
            Color.clear
        } else {
            // 30 fps is plenty for drifting text and a third of the cost of
            // animation-rate sampling.
            TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { _ in
                // feat 48 弹幕校时: the offset applies as one clock shift
                // here — every filter downstream (modes, keywords, density,
                // lanes) keeps operating on the shifted instant.
                let seconds = DanmakuSettings.shiftedClock(
                    player.currentTime().seconds, offset: timelineOffset)
                GeometryReader { proxy in
                    let entries = DanmakuLayout.entries(on: danmaku, at: seconds, window: window)
                        .filter { DanmakuSettings.allows(mode: $0.comment.mode, scrolling: allowScrolling, top: allowTop, bottom: allowBottom) }
                        .filter { DanmakuSettings.survivesKeywords($0.comment.text, blocked: blockedKeywords) }
                    let visible = DanmakuSettings.densityCapped(entries, cap: densityCap)
                    ZStack {
                        ForEach(visible, id: \.id) { entry in
                            commentLabel(for: entry.comment)
                                .position(position(for: entry, size: proxy.size))
                        }
                    }
                }
                .allowsHitTesting(false)
            }
        }
    }

    private func commentLabel(for comment: Danmaku) -> some View {
        let channels = DanmakuLayout.colorChannels(for: comment.color)
        return Text(comment.text)
            .font(.system(size: DanmakuSettings.fontScaledSize(base: 15, scale: fontScale), weight: .medium))
            .foregroundStyle(Color(red: channels.red, green: channels.green, blue: channels.blue))
            .opacity(DanmakuSettings.renderedOpacity(base: 1.0, setting: opacity))
            .lineLimit(1)
            .shadow(color: .black.opacity(0.6), radius: 1.5)
    }

    /// Center coordinates for one entry: scroll modes (1-3) drift right to
    /// left across exactly the window's span; bottom/top-fixed comments sit
    /// static in their lane's row, mirrored from the matching edge.
    private func position(for entry: DanmakuEntry, size: CGSize) -> CGPoint {
        let laneY = edgeInset + laneHeight * (CGFloat(entry.lane) + 0.5)
        switch entry.comment.mode {
        case 4:
            return CGPoint(x: size.width / 2, y: size.height - laneY)
        case 5:
            return CGPoint(x: size.width / 2, y: laneY)
        default:
            let progress = DanmakuLayout.progress(elapsed: entry.elapsed, window: window)
            return CGPoint(x: size.width * (1 - CGFloat(progress)), y: laneY)
        }
    }
}

/// Bilibili's danmaku settings drawer, re-hosted as a bottom card over the
/// fullscreen picture: the master toggle plus the stepped opacity/speed
/// cycles and the three display-mode switches. A standalone struct keeps
/// the fullscreen view's type-check load flat. Chip rows cycle through
/// DanmakuSettings' steps — tapping 透明度/速度 steps to the next value and
/// the chip's label announces where in the cycle it sits.
private struct DanmakuSettingsDrawer: View {
    @Binding var showsDanmaku: Bool
    @Binding var opacity: Double
    @Binding var speed: Double
    @Binding var allowScrolling: Bool
    @Binding var allowTop: Bool
    @Binding var allowBottom: Bool
    /// The 密度 cap, same session-local family as opacity/speed: tapping
    /// the chip steps 不限 → ¼屏 → ½屏 → ¾屏 and back.
    @Binding var densityCap: Int
    /// The 字号 scale, same session-local family as density: tapping the
    /// chip cycles 标准 → 大 → 小 → 标准, and the overlay renders at the
    /// scaled size.
    @Binding var fontScale: Double
    /// feat 48 校时 offset: persisted on the model like opacity/speed —
    /// a corrected sync survives relaunch, so the chip writes through the
    /// model's setter instead of a session-local channel.
    @Binding var offset: Double
    /// The 屏蔽词 list lives on the model (persisted), so the drawer reads a
    /// snapshot and hands add/remove back through closures — same shape as
    /// the queue sheet's model handoffs.
    let keywords: [String]
    let onAddKeyword: (String) -> Void
    let onRemoveKeyword: (String) -> Void
    @State private var keywordDraft = ""

    var body: some View {
        VStack(spacing: 18) {
            HStack {
                Text("弹幕设置")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) { showsDanmaku = false }
                } label: {
                    Text(showsDanmaku ? "弹幕开" : "弹幕关")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(showsDanmaku ? .black : .white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(showsDanmaku ? Color.white : Color.white.opacity(0.2), in: Capsule())
                }
                .accessibilityLabel(showsDanmaku ? "关闭弹幕" : "打开弹幕")
            }
            chipRow(title: "不透明度", label: DanmakuSettings.opacityLabel(for: opacity)) {
                opacity = DanmakuSettings.nextOpacity(after: opacity)
            }
            chipRow(title: "滚动速度", label: DanmakuSettings.speedLabel(for: speed)) {
                speed = DanmakuSettings.nextSpeed(after: speed)
            }
            chipRow(title: "弹幕密度", label: DanmakuSettings.densityLabel(for: densityCap)) {
                densityCap = DanmakuSettings.nextDensityCap(after: densityCap)
            }
            chipRow(title: "弹幕字号", label: DanmakuSettings.fontScaleLabel(for: fontScale)) {
                fontScale = DanmakuSettings.nextFontScale(after: fontScale)
            }
            chipRow(title: "弹幕校时", label: DanmakuSettings.offsetLabel(for: offset)) {
                offset = DanmakuSettings.nextOffset(after: offset)
            }
            HStack(spacing: 10) {
                modeChip("滚动", isOn: allowScrolling) { allowScrolling.toggle() }
                modeChip("顶部", isOn: allowTop) { allowTop.toggle() }
                modeChip("底部", isOn: allowBottom) { allowBottom.toggle() }
                Spacer()
            }
            keywordSection
        }
        .padding(20)
        .background(Color.black.opacity(0.85), in: RoundedRectangle(cornerRadius: 18))
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
    }

    /// B站's 屏蔽词 block: an input row committing on return or the plus
    /// button, then the newest-first chips with per-chip ✕. Chips carry
    /// lineLimit(1) without minimumScaleFactor — that combo evaporates CJK
    /// glyphs (run 4714…), and a keyword shorter than its capsule never
    /// needs scaling.
    private var keywordSection: some View {
        VStack(spacing: 10) {
            HStack {
                Text("屏蔽词")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.7))
                Spacer()
                if !keywords.isEmpty {
                    Text("\(keywords.count)/\(LocalDanmakuKeywordStore.limit)")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.5))
                }
            }
            HStack(spacing: 8) {
                TextField("添加屏蔽词", text: $keywordDraft)
                    .font(.subheadline)
                    .foregroundStyle(.white)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit(commitKeyword)
                Button(action: commitKeyword) {
                    Image(systemName: "plus.circle.fill")
                        .font(.subheadline)
                        .foregroundStyle(.white)
                }
                .accessibilityLabel("添加屏蔽词")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
            if !keywords.isEmpty {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 8)], alignment: .leading, spacing: 8) {
                    ForEach(keywords, id: \.self) { word in
                        HStack(spacing: 4) {
                            Text(word)
                                .font(.caption)
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Button {
                                onRemoveKeyword(word)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.caption2)
                                    .foregroundStyle(.white.opacity(0.6))
                            }
                            .accessibilityLabel("移除屏蔽词 \(word)")
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.15), in: Capsule())
                    }
                }
            }
        }
    }

    private func commitKeyword() {
        let word = keywordDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !word.isEmpty else { return }
        onAddKeyword(word)
        keywordDraft = ""
    }

    /// One stepped row: the title, then the chip carrying the current
    /// step's label (stepping cycles, so the chip doubles as the readout).
    private func chipRow(title: String, label: String, step: @escaping () -> Void) -> some View {
        HStack {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.7))
            Spacer()
            Button(action: step) {
                Text(label)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Color.white, in: Capsule())
            }
        }
    }

    private func modeChip(_ title: String, isOn: Bool, toggle: @escaping () -> Void) -> some View {
        Button(action: toggle) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(isOn ? .black : .white.opacity(0.7))
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(isOn ? Color.white : Color.white.opacity(0.15), in: Capsule())
        }
    }
}

/// Fullscreen video (YTM's expanded player): the playing AVPlayer
/// re-presented edge-to-edge over black, letterboxed; a tap toggles the
/// compact control overlay, which auto-hides like the system player's.
/// A standalone view keeps the home surface's type-check load flat, and
/// the model arrives as a plain property because @Observable environment
/// propagation into presentations has burned this app before (the queue
/// sheet re-injects for the same reason).
/// 55-driving 驾驶模式（YTM 的简化车载播放层）：常暗全屏 cover，黑底 +
/// 当前曲目大封面 + 标题 + 巨型传输键与 ±10s chips（drivingSeek 走 core
/// 纯函数再交 seek() 单写路径）。独立视图把类型检查载荷挡在 home surface
/// 之外（同 VideoFullscreenView 的悬崖教训）；模型 @Observable 直引。
private struct DrivingModeView: View {
    @Bindable var model: MusicPlayerModel
    let onClose: () -> Void
    @State private var isDragging = false
    @State private var dragSeconds: Double = 0

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 28) {
                // Exit affordance, the layer's only chrome.
                HStack {
                    Button(action: onClose) {
                        Image(systemName: "chevron.down")
                            .font(.title2.weight(.medium))
                            .foregroundStyle(.white)
                    }
                    .accessibilityLabel("退出驾驶模式")
                    Spacer()
                    Text("驾驶模式")
                        .font(.headline)
                        .foregroundStyle(.white)
                    Spacer()
                    Color.clear.frame(width: 44, height: 44)
                }
                Spacer()
                AsyncImage(url: model.track.artworkURL) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        Rectangle().fill(Color.white.opacity(0.12))
                    }
                }
                .frame(width: 260, height: 260)
                .clipShape(RoundedRectangle(cornerRadius: 24))
                VStack(spacing: 6) {
                    Text(model.track.title)
                        .font(.title2.bold())
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(model.track.artist)
                        .font(.title3)
                        .foregroundStyle(.white.opacity(0.7))
                        .lineLimit(1)
                }
                .padding(.horizontal, 24)
                // Oversized slider: driving's primary gesture. Dragging is
                // local-only; the single seek commit lands on release, so a
                // long scrub never chases the players' seek latency.
                VStack(spacing: 8) {
                    Slider(value: Binding(
                        get: { isDragging ? dragSeconds : model.elapsedSeconds },
                        set: {
                            if !isDragging { isDragging = true }
                            dragSeconds = $0
                        }
                    ), in: 0...(max(model.duration, 1))) { editing in
                        if !editing {
                            isDragging = false
                            let span = max(model.duration, 1)
                            model.seek(min(max(dragSeconds, 0), span) / span)
                        }
                    }
                    .tint(.white)
                    .frame(height: 44)
                    HStack {
                        Text(PlaybackState.clockText(isDragging ? dragSeconds : model.elapsedSeconds))
                        Spacer()
                        Text(PlaybackState.clockText(model.duration))
                    }
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.white.opacity(0.6))
                }
                HStack(spacing: 44) {
                    Button(action: { model.drivingSeek(-10) }) {
                        Image(systemName: "gobackward.10")
                            .font(.system(size: 44, weight: .medium))
                            .foregroundStyle(.white)
                    }
                    .accessibilityLabel("后退 10 秒")
                    Button(action: { model.togglePlayback() }) {
                        Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 56, weight: .bold))
                            .foregroundStyle(.white)
                    }
                    .accessibilityLabel(model.isPlaying ? "暂停" : "播放")
                    Button(action: { model.drivingSeek(10) }) {
                        Image(systemName: "goforward.10")
                            .font(.system(size: 44, weight: .medium))
                            .foregroundStyle(.white)
                    }
                    .accessibilityLabel("前进 10 秒")
                    Button(action: { Task { await model.skipForward() } }) {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 44, weight: .medium))
                            .foregroundStyle(.white)
                    }
                    .accessibilityLabel("下一首")
                }
                Spacer()
            }
            .padding(.horizontal, 24)
        }
        .onDisappear {
            // Drop the drag session when the layer closes so the next open
            // starts from the player's own clock, not a stale dragSeconds.
            isDragging = false
        }
    }
}

private struct VideoFullscreenView: View {
    let model: MusicPlayerModel
    let onClose: () -> Void
    @State private var showsControls = true
    /// Bilibili's danmaku toggle: session-local, defaulting on, so a user
    /// who wants a clean picture can silence the overlay without touching
    /// the archive fetch.
    @State private var showsDanmaku = true
    /// The settings drawer's live values: opacity/speed live on the model
    /// (feat 46 — persisted, probe-reachable), the mode switches stay
    /// session-local, and the overlay reads everything through the mount
    /// below.
    @State private var allowScrolling = true
    @State private var allowTop = true
    @State private var allowBottom = true
    @State private var showsDanmakuSettings = false
    /// The 密度 cap seeds from the persisted probe channel so a probe can
    /// arm it before this view is first presented (the drawer's own taps
    /// stay session-local, same family as opacity/speed). Re-presenting
    /// recreates this state, so the next open re-reads the key.
    @State private var danmakuDensityCap = UserDefaults.standard.integer(forKey: "danmaku_density_cap")
    /// The 字号 scale seeds from the persisted probe channel like the
    /// density cap: a probe can arm it before the first presentation, and a
    /// missing or foreign value falls back to 标准 so the label and the
    /// rendered glyph never disagree.
    @State private var danmakuFontScale = {
        let stored = UserDefaults.standard.double(forKey: "danmaku_font_scale")
        return DanmakuSettings.fontScales.contains(stored) ? stored : 1.0
    }()

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            RemoteVideoView(player: model.videoPlayer, gravity: model.videoGravity)
                .ignoresSafeArea()
            // The comments ride above the picture, below the controls, and
            // only when this track's archive actually has some. Safe-area
            // respecting on purpose: run 47144469724's 05 capture showed
            // lane 0 colliding with the status bar when the overlay went
            // edge-to-edge, so the lanes now start below the notch.
            if !model.danmaku.isEmpty, showsDanmaku {
                DanmakuOverlayView(player: model.videoPlayer, danmaku: model.danmaku,
                                   opacity: model.danmakuOpacity,
                                   window: DanmakuSettings.travelWindow(speedScale: model.danmakuSpeed),
                                   allowScrolling: allowScrolling,
                                   allowTop: allowTop,
                                   allowBottom: allowBottom,
                                   blockedKeywords: model.danmakuKeywords,
                                   densityCap: danmakuDensityCap,
                                   fontScale: danmakuFontScale,
                                   timelineOffset: model.danmakuTimelineOffset)
            }
            if model.isSubtitlesOn {
                SubtitleOverlayView(player: model.videoPlayer, cues: model.subtitleCues,
                                    fallbackNow: model.progress * model.duration)
            }
            if showsControls {
                controls
                    .transition(.opacity)
            }
            if showsDanmakuSettings {
                DanmakuSettingsDrawer(showsDanmaku: $showsDanmaku,
                                      // feat 46: opacity/speed round-trip
                                      // through the model's persisted setters,
                                      // so every chip tap lands in
                                      // UserDefaults and survives relaunch.
                                      opacity: Binding(get: { model.danmakuOpacity },
                                                       set: { model.setDanmakuOpacity($0) }),
                                      speed: Binding(get: { model.danmakuSpeed },
                                                     set: { model.setDanmakuSpeed($0) }),
                                      allowScrolling: $allowScrolling,
                                      allowTop: $allowTop,
                                      allowBottom: $allowBottom,
                                      densityCap: $danmakuDensityCap,
                                      fontScale: $danmakuFontScale,
                                      // feat 48: 校时 rides the same
                                      // persisted setters as opacity/speed,
                                      // so the drawer's chip tap lands in
                                      // UserDefaults and shifts the overlay
                                      // on the next sample frame.
                                      offset: Binding(get: { model.danmakuTimelineOffset },
                                                      set: { model.setDanmakuTimelineOffset($0) }),
                                      keywords: model.danmakuKeywords,
                                      onAddKeyword: { model.addDanmakuKeyword($0) },
                                      onRemoveKeyword: { model.removeDanmakuKeyword($0) })
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .onTapGesture {
            // The drawer takes the tap first: while it is up, a tap
            // dismisses it instead of toggling the controls, matching how
            // the site's drawer swallows background taps.
            if showsDanmakuSettings {
                withAnimation(.easeInOut(duration: 0.2)) { showsDanmakuSettings = false }
            } else {
                withAnimation(.easeInOut(duration: 0.2)) { showsControls.toggle() }
            }
        }
        .task(id: showsControls) {
            // The system player's auto-hide: any re-show cancels this and
            // restarts the countdown.
            guard showsControls else { return }
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            withAnimation(.easeInOut(duration: 0.2)) { showsControls = false }
        }
        .onAppear {
            // feat 46's drill: 37-danmaku-persist arms the persisted
            // opacity/speed through the model's setters, then sets this
            // channel before the fullscreen view presents, so onAppear
            // lands with the drawer already up — the capture freezes the
            // highlighted 半/慢速 chips without UI automation (the same
            // onAppear-consumes-the-key pattern as the playlist drill).
            // The key is cleared here so a user-driven re-presentation
            // never opens the drawer on its own.
            if UserDefaults.standard.bool(forKey: "danmaku_drawer_open") {
                UserDefaults.standard.removeObject(forKey: "danmaku_drawer_open")
                withAnimation(.easeInOut(duration: 0.2)) { showsDanmakuSettings = true }
                model.note("drawer drill armed")
            }
        }
    }

    private var controls: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button { onClose() } label: {
                    Image(systemName: "arrow.down.right.and.arrow.up.left")
                        .font(.body.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("退出全屏")
                Text(model.track.title)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) { showsDanmaku.toggle() }
                } label: {
                    Image(systemName: showsDanmaku ? "bubble.left.fill" : "bubble.left")
                        .font(.body.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel(showsDanmaku ? "关闭弹幕" : "打开弹幕")
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { showsDanmakuSettings = true }
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.body.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("弹幕设置")
            }
            .padding(.horizontal, 16)
            Spacer()
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    // feat 49 画面比例: the cycle chip — fit letterboxes,
                    // fill crops. The tap writes through the model's
                    // persisted setter so it survives relaunch, and the
                    // video layer re-derives its AVPlayerLayer.gravity on
                    // the next updateUIView pass.
                    Button {
                        model.setVideoGravity(PlaybackState.nextVideoGravity(after: model.videoGravity))
                    } label: {
                        Text(PlaybackState.videoGravityLabel(for: model.videoGravity))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().strokeBorder(Color.white.opacity(0.5), lineWidth: 1))
                    }
                    .accessibilityLabel("画面比例")
                    // feat 51 A-B 段落循环: the three-state cycle chip —
                    // unarmed taps arm A at the playhead, armed-A taps arm
                    // B there (a B at-or-before A re-arms A instead, so a
                    // mistap never wipes the window), a full loop's tap
                    // disarms. Armed renders filled so the live window is
                    // legible against the letterboxed video. The tick gate
                    // in syncFromPlayer does the actual rewinding.
                    Button {
                        if model.abLoopStart == nil, model.abLoopEnd == nil {
                            model.setABLoop(start: model.progress, end: nil)
                        } else if model.abLoopStart != nil, model.abLoopEnd == nil {
                            if let start = model.abLoopStart, model.progress > start {
                                model.setABLoop(start: start, end: model.progress)
                            } else {
                                model.setABLoop(start: model.progress, end: nil)
                            }
                        } else {
                            model.clearABLoop()
                        }
                    } label: {
                        Text(PlaybackState.abLoopLabel(start: model.abLoopStart, end: model.abLoopEnd))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(model.abLoopStart == nil && model.abLoopEnd == nil ? .white : Color.black)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background {
                                if model.abLoopStart != nil || model.abLoopEnd != nil {
                                    Capsule().fill(Color.white)
                                } else {
                                    Capsule().strokeBorder(Color.white.opacity(0.5), lineWidth: 1)
                                }
                            }
                    }
                    .accessibilityLabel("A-B 循环")
                    Spacer()
                }
                ScrubSlider(model: model)
                HStack(spacing: 12) {
                    Text(elapsed).font(.caption.monospacedDigit()).foregroundStyle(.white.opacity(0.7))
                    Spacer()
                    Button { model.togglePlayback() } label: {
                        Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel(model.isPlaying ? "暂停" : "播放")
                    Spacer()
                    Text(total).font(.caption.monospacedDigit()).foregroundStyle(.white.opacity(0.7))
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
    }

    private var elapsed: String { PlaybackState.clockText(model.elapsedSeconds) }
    private var total: String { PlaybackState.clockText(model.duration) }
}
