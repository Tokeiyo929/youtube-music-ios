import SwiftUI
import AVFoundation
import MediaPlayer
import UIKit
import Observation
import AVKit
import Combine
import CoreImage.CIFilterBuiltins
import Network

@main
struct YouTubeMusicApp: App {
    @State private var player = MusicPlayerModel()

    var body: some Scene {
        WindowGroup {
            MusicHomeView()
                .environment(player)
                .preferredColorScheme(.dark)
                .task { await player.loadCatalog() }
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
    /// The append actions' transient confirmation (YTM's add-to-queue
    /// snackbar): the root view renders it, and the player retires it
    /// itself so no page owns a dismissal timer.
    var appendToast: String?

    /// The active track's danmaku archive (bilibili's scrolling comments):
    /// fetched once per cid in adoptTrack and rendered by the fullscreen
    /// overlay. Empty while loading, offline, or genuinely comment-less.
    var danmaku: [Danmaku] = []
    private var loadedDanmakuCid: UInt64?

    /// Shows the confirmation and retires it two seconds later. The
    /// identity check keeps a slow clear from eating a newer toast.
    func showAppendToast(_ text: String) async {
        appendToast = text
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        if appendToast == text { appendToast = nil }
    }

    /// The playback speed (YTM's 播放倍速 menu): one rate for both players.
    /// AVPlayer resets its rate to 1.0 whenever an item replaces or
    /// playback starts, so every such path calls applyPlaybackSpeed.
    var playbackSpeed: Double = 1.0

    /// The 倍速 menu's pick: stores the rate and reasserts it on whatever
    /// is sounding right now, so a mid-song change takes immediately. A
    /// paused player only stores — applying would unpause it. The choice
    /// is persisted so the next launch opens at the same rate.
    func setPlaybackSpeed(_ speed: Double) {
        playbackSpeed = speed
        LocalPlaybackModeStore.save(speed: speed)
        applyPlaybackSpeed()
        note("speed \(PlaybackState.playbackSpeedLabel(speed))")
    }

    /// Restates the chosen rate on both players while sound is running.
    private func applyPlaybackSpeed() {
        guard playbackState.isPlaying else { return }
        let rate = Float(playbackSpeed)
        audioPlayer.rate = rate
        videoPlayer.rate = rate
    }
    /// Downloads management (YouTube Music's downloads page): one sheet
    /// listing every cached track with per-row removal.
    var isCacheManagerPresented = false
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
    /// App-level loudness (0...1) applied to both players, styled like the
    /// volume slider YouTube Music sits under the transport controls. The
    /// choice persists across launches (YouTube Music remembers it too).
    var volume: Float = 1.0 {
        didSet {
            let clamped = min(max(volume, 0), 1)
            if clamped != volume { volume = clamped }
            LocalVolumeStore.save(Double(clamped))
            audioPlayer.volume = volume
            videoPlayer.volume = volume
        }
    }
    private(set) var queue: [DemoTrack] = [] {
        didSet {
            // The Up Next queue persists on every mutation, so an offline
            // relaunch reopens the last session's queue. The catalog refresh
            // overwrites it on healthy online starts.
            guard !queue.isEmpty else { return }
            LocalQueueStore.save(tracks: queue, index: queueIndex)
        }
    }
    private(set) var queueIndex = 0 {
        didSet { LocalQueueStore.saveIndex(queueIndex) }
    }
    /// Per-track play tally driving the UI. Seeded from the local UserDefaults
    /// counter, refreshed on every play, and filled in from the catalog's
    /// server-side play_count so a fresh device still shows history.
    private(set) var playCounts: [String: Int] = [:]
    var duration: Double { playbackState.duration }
    let audioPlayer: AVPlayer
    let videoPlayer: AVPlayer
    /// Newest-first diagnostics lines shown on the player screen; keeps a
    /// failing build debuggable without Xcode attached.
    var diagnostics = "boot"
    private let catalog = MusicCatalog()
    private var watchers: Set<AnyCancellable> = []
    /// Untried CDN candidates per player label (primary first); a failed item
    /// consumes one, mirroring how mature clients treat Bilibili's edges as
    /// interchangeable.
    private var backups: [String: [URL]] = [:]

    init() {
        audioPlayer = AVPlayer(url: DemoTrack.bilibiliSample.audioURL)
        videoPlayer = AVPlayer(url: DemoTrack.bilibiliSample.videoURL)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        installLockScreenControls()
        observeAudioSessionInterruptions()
        playCounts = LocalPlayCounter.counts()
        localPlayCounts = LocalPlayCounter.counts()
        likedBvids = LocalLikeStore.liked()
        dislikedBvids = LocalDislikeStore.disliked()
        recentBvids = LocalPlayHistory.recentBvids()
        preferredVideoQuality = LocalQualityStore.quality()
        isRadioOn = LocalRadioStore.isOn()
        repeatMode = LocalPlaybackModeStore.repeatMode()
        isShuffle = LocalPlaybackModeStore.isShuffleOn()
        playbackSpeed = LocalPlaybackModeStore.playbackSpeed()
        if let savedVolume = LocalVolumeStore.volume() { volume = Float(savedVolume) }
        lyricScale = LocalLyricScaleStore.scale() ?? 1.0
        playlists = LocalPlaylistStore.playlists()
        isPrecacheWifiOnly = LocalPrecacheStore.wifiOnly()
        startNetworkMonitor()
        // Session queue restore: an offline relaunch opens with the previous
        // Up Next instead of the lone sample; a healthy catalog refresh
        // replaces this queue moments later (it stays authoritative online).
        if let restored = LocalQueueStore.queue(), !restored.isEmpty {
            queue = restored
            let savedIndex = LocalQueueStore.index() ?? 0
            queueIndex = restored.indices.contains(savedIndex) ? savedIndex : 0
        }
        refreshCacheStats()
        loadArtworkIfNeeded()
        for (label, player) in [("audio", audioPlayer), ("video", videoPlayer)] {
            player.publisher(for: \.timeControlStatus).sink { [weak self] status in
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
                    guard let self, item === self.activePlayer.currentItem else { return }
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
            case 2: offset = -3 * day - Double(index % 6) * 60 // 本周
            default: offset = -(20 + Double(index % 8)) * day  // 更早
            }
            LocalPlayHistory.record(bvid: track.bvid, at: now.addingTimeInterval(offset))
            seeded += 1
        }
        recentBvids = LocalPlayHistory.recentBvids()
        note("history seeded n=\(seeded)")
        print("HARNESS history seeded n=\(seeded)"); fflush(stdout)
    }

    private func watch(_ item: AVPlayerItem, label: String) {
        var didNoteLoad = false
        item.publisher(for: \.status).sink { [weak self] _ in
            self?.note("\(label) status=\(Self.itemStatusName(item.status)) err=\(item.error?.localizedDescription ?? "none")")
            if item.status == .failed { self?.tryNextBackup(label: label) }
        }.store(in: &watchers)
        // The first buffered range is the proof the proxy actually fetched
        // bytes from the CDN; later progress events add nothing new.
        item.publisher(for: \.loadedTimeRanges).sink { [weak self] ranges in
            guard let self, !didNoteLoad, let first = ranges.first?.timeRangeValue else { return }
            didNoteLoad = true
            self.note("\(label) buffered \(Int(first.duration.seconds))s")
        }.store(in: &watchers)
    }

    /// Swaps in the next CDN URL after a failed item, restoring position and
    /// playback only for the active player so the inactive one stays silent.
    private func tryNextBackup(label: String) {
        guard var remaining = backups[label], let next = remaining.first else { return }
        remaining.removeFirst()
        backups[label] = remaining
        note("\(label) switching to backup CDN")
        let player = label == "audio" ? audioPlayer : videoPlayer
        let position = CMTime(seconds: playbackState.progress * duration, preferredTimescale: 600)
        if let item = watchedItem(for: next, label: label) {
            player.replaceCurrentItem(with: item)
            player.seek(to: position)
            if player === activePlayer && playbackState.isPlaying {
                player.play()
            }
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

    func loadCatalog() async {
        // Resolve playable streams before anything else: the playurl call is the
        // only path playback depends on, while the catalog endpoint can hang for
        // the session's full timeout when its domain is unreachable — users who
        // press play during that window would get nothing but a stalled sample.
        await refreshBilibiliStreams()
        var remote = await catalog.load(note: note)
        if remote.isEmpty {
            // CI runners occasionally blip on the first TLS handshake (run
            // b0f9543 logged "transport failed" at 95s after a healthy run
            // minutes earlier); one delayed retry keeps a transient blip from
            // leaving the queue stuck on the lone sample for the whole session.
            try? await Task.sleep(for: .seconds(3))
            remote = await catalog.load(note: note)
        }
        guard !remote.isEmpty else { return }
        // 自动连播 rows outlive the refresh: they aren't catalog rows, so the
        // whole-queue replacement would evaporate them — re-attach the still-
        // queued related tracks after the fresh queue in their original order.
        let extraBvids = Set(PlaybackState.radioExtras(currentBvids: queue.map(\.bvid), catalogBvids: remote.map(\.bvid), radioBvids: radioBvids))
        let radioExtraTracks = queue.filter { extraBvids.contains($0.bvid) }
        queue = remote + radioExtraTracks
        // Catalog adoption also carries each track's server play_count; only
        // tracks with no local entry take it, since the local tally (kept
        // live by recordPlay) stays authoritative once this device has data.
        for item in remote where playCounts[item.bvid] == nil {
            playCounts[item.bvid] = item.playCount
        }
        // Session restore (YouTube Music's resume behavior): the first
        // queue that actually arrives after launch parks on the most
        // recently played track instead of the feed's first row — playback
        // itself still waits for the user, per iOS launch rules. Later
        // loads (pull-to-refresh) keep the current row.
        let wanted: String
        if !hasRestoredSession {
            hasRestoredSession = true
            wanted = LocalPlayHistory.recentBvids().first ?? track.bvid
        } else {
            wanted = track.bvid
        }
        let index = queue.firstIndex(where: { $0.bvid == wanted }) ?? 0
        queueIndex = index
        // Always adopt the remote entry, even when its bvid matches the
        // sample — the sample mirrors the same video with placeholder
        // artwork, so keeping it silently drops the payload's real cover.
        // Re-resolve streams only if the adopted video actually differs.
        let adopted = queue[index]
        let needsRefresh = adopted.bvid != track.bvid || adopted.cid != track.cid
        track = adopted
        playbackState = PlaybackState(duration: track.duration, lyricTimes: track.lyrics.map(\.seconds))
        playbackState.setLyricOffset(LocalLyricOffsetStore.offset(bvid: track.bvid))
        // Fold the catalog outcome into this note: the on-screen overlay
        // only keeps the last lines, so the decisive fact must live on the
        // final line to survive into evidence screenshots.
        note("catalog \(catalog.lastOutcome), cover=\(adopted.artworkURL.absoluteString.prefix(90))")
        if needsRefresh {
            await refreshBilibiliStreams()
        }
        updateNowPlaying()
        loadArtworkIfNeeded()
        await loadDanmakuIfNeeded()
        // Smart Downloads: with the queue in place, warm liked tracks first.
        kickPrecache()
        // Deliver any play reports that failed on a previous launch.
        kickPendingPlays()
    }

    /// Danmaku follows the track's cid only — unlike streams it needs no
    /// re-resolution when quality changes, and the catalog's per-session
    /// cache makes replays free. The cid is claimed before fetching so a
    /// fast double-adopt cannot stack two loads for the same archive.
    private func loadDanmakuIfNeeded() async {
        guard loadedDanmakuCid != track.cid else { return }
        loadedDanmakuCid = track.cid
        danmaku = await catalog.loadDanmaku(cid: track.cid, note: note)
    }

    private func refreshBilibiliStreams() async {
        await StreamProxyServer.shared.start()
        if let base = StreamProxyServer.shared.baseURL {
            note("proxy :\(base.port ?? 0)")
        } else {
            note("proxy failed to start")
        }
        guard let stream = await catalog.resolveStream(bvid: track.bvid, cid: track.cid, preferredVideoID: preferredVideoQuality, note: note) else {
            isResolveFailed = true
            note("resolve failed, keeping sample")
            return
        }
        isResolveFailed = false
        qualityLabel = BilibiliStreamResolver.qualityLabel(for: stream.qualityID)
        selectedVideoQuality = stream.qualityID
        videoTiers = stream.videoTiers
        // Mature AVPlayer-based clients never rely on AVURLAssetHTTPHeader-
        // FieldsKey: AVPlayer silently drops custom request headers on real
        // devices and Bilibili's CDN 403s without a Referer. Route the CDN
        // URLs through the loopback proxy, which adds the headers server-side;
        // the undocumented asset option stays only as a last-resort fallback.
        backups = [
            "audio": [stream.audioURL].compactMap { $0 } + stream.audioBackups,
            "video": [stream.videoURL].compactMap { $0 } + stream.videoBackups,
        ]
        if let audio = stream.audioURL {
            let cached = StreamCache.fileURL(for: track.bvid, cid: track.cid, kind: "audio")
            if StreamCache.has(cached) {
                // Local file needs no proxy and no CDN headers.
                audioPlayer.replaceCurrentItem(with: AVPlayerItem(asset: AVURLAsset(url: cached)))
                note("audio from cache")
            } else {
                audioPlayer.replaceCurrentItem(with: watchedItem(for: audio, label: "audio"))
                // The CDN URL is signed and short-lived: warm the disk copy
                // now with the same headers the proxy injects. A failed warm
                // leaves no file and the next play streams as before.
                let headers = StreamProxyServer.injectedHeaders
                Task.detached { [weak self] in
                    if await StreamCache.download(from: audio, headers: headers, to: cached) {
                        await MainActor.run { self?.refreshCacheStats() }
                    }
                }
                note("audio streamed, warming cache")
            }
        }
        if let video = stream.videoURL { videoPlayer.replaceCurrentItem(with: watchedItem(for: video, label: "video")) }
        applyPlaybackSpeed()
        note("items replaced")
        Task { [weak self] in await self?.warmNextTrack() }
    }

    /// Warms the next queue row's audio so the transition plays instantly
    /// (YouTube Music's seamless next): resolve its stream now, while this
    /// track still plays, and download the audio into the cache the player
    /// already serves from. Shuffle hides the real next row, so it warms
    /// nothing; a failed resolve or download just leaves the next play to
    /// stream as before.
    private func warmNextTrack() async {
        guard !isShuffle else { return }
        let cached = StreamCache.cachedBvids(from: StreamCache.directoryEntries())
        guard let target = PlaybackState.warmupTarget(
            bvids: queue.map(\.bvid),
            cids: queue.map(\.cid),
            playing: queueIndex,
            mode: repeatMode,
            cached: cached
        ) else { return }
        guard let stream = await catalog.resolveStream(bvid: target.bvid, cid: target.cid, preferredVideoID: preferredVideoQuality, note: note),
              let audio = stream.audioURL else { return }
        let destination = StreamCache.fileURL(for: target.bvid, cid: target.cid, kind: "audio")
        guard !StreamCache.has(destination) else { return }
        if await StreamCache.download(from: audio, headers: StreamProxyServer.injectedHeaders, to: destination) {
            refreshCacheStats()
            note("next warmed \(target.bvid)")
        }
    }

    private func watchedItem(for remote: URL, label: String) -> AVPlayerItem? {
        let item = mediaItem(for: remote)
        if let item { watch(item, label: label) }
        return item
    }

    private func mediaItem(for remote: URL) -> AVPlayerItem? {
        if let local = StreamProxyServer.shared.proxyURL(for: remote) {
            return AVPlayerItem(asset: AVURLAsset(url: local))
        }
        let options: [String: Any] = ["AVURLAssetHTTPHeaderFieldsKey": StreamProxyServer.injectedHeaders]
        return AVPlayerItem(asset: AVURLAsset(url: remote, options: options))
    }

    func togglePlayback() {
        if playbackState.progress >= 1 { seek(0) }
        if playbackState.isPlaying {
            saveResumePosition()
            playbackState.pause()
            audioPlayer.pause()
            videoPlayer.pause()
            stopSyncTimer()
        } else {
            applyStoredResumeIfNeeded()
            startPlayback()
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
        activePlayer.play()
        applyPlaybackSpeed()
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
        let playing = queueIndex
        queue = PlaybackState.moved(queue, from: source, to: destination)
        queueIndex = PlaybackState.movedPlayingIndex(count: queue.count, playing: playing, from: source, to: destination)
        note("queue reordered ->\(destination)")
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
        // Reset first: even a rejected index must not leave the end-of-track
        // guard latched, or repeat would silently die after that point.
        isHandlingEnd = false
        guard queue.indices.contains(index) else { return }
        // Park the outgoing track's position before leaving it; resume stores
        // survive relaunches so reopening a long track continues where it left.
        saveResumePosition()
        queueIndex = index
        track = queue[index]
        playbackState = PlaybackState(duration: track.duration, lyricTimes: track.lyrics.map(\.seconds))
        playbackState.setLyricOffset(LocalLyricOffsetStore.offset(bvid: track.bvid))
        recordPlay(bvid: track.bvid)
        note("switch \(track.bvid)")
        await refreshBilibiliStreams()
        // Continue-where-you-left-off (YouTube Music's resume): a stored
        // offset past the intro and clear of the tail picks up there.
        let resume = LocalResumePosition.resumeOffset(
            saved: LocalResumePosition.position(for: track.bvid), duration: track.duration
        )
        if let resume { note("resume at \(Int(resume))s") }
        seek((resume ?? 0) / max(track.duration, 1))
        startPlayback()
        updateNowPlaying()
        loadArtworkIfNeeded()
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

    /// Playlist detail drag-to-reorder: the detail page shows the catalog
    /// mapping in playlist order, so its row offsets map onto the stored
    /// bvid slots through playlistIndices. Rows the catalog dropped stay in
    /// place around the moved block; a destination past the last mapped row
    /// parks the block at the stored list's end.
    func reorderPlaylist(name: String, from offsets: IndexSet, to displayedDestination: Int) {
        let display = playlistIndices(name: name)
        let slots = IndexSet(offsets.compactMap { display.indices.contains($0) ? display[$0] : nil })
        guard !slots.isEmpty else { return }
        let bvids = LocalPlaylistStore.playlists().first(where: { $0.name == name })?.bvids ?? []
        let destination = display.indices.contains(displayedDestination) ? display[displayedDestination] : bvids.count
        LocalPlaylistStore.reorder(name: name, from: slots, to: destination)
        refreshPlaylists()
        note("playlist \(name) reordered")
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

    /// The playlist's collage sources: catalog-mapped rows' artwork, in
    /// playlist order, capped at four tiles.
    func playlistCovers(_ name: String) -> [URL] {
        playlistIndices(name: name).prefix(4).map { queue[$0].artworkURL }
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
        LocalResumePosition.saveBucketed(bvid: track.bvid, seconds: playbackState.progress * duration)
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
        guard !fresh.isEmpty else { return false }
        let playing = track.bvid
        queue = fresh
        for item in fresh where playCounts[item.bvid] == nil {
            playCounts[item.bvid] = item.playCount
        }
        queueIndex = PlaybackState.refreshedIndex(
            playingBvid: playing, freshBvids: fresh.map(\.bvid), fallback: queueIndex
        )
        note("catalog refreshed \(fresh.count)")
        return true
    }

    /// YouTube Music's "Play next" from the Up Next context menu: moves the
    /// chosen row to directly after the playing row without disturbing
    /// playback.
    func playNext(at index: Int) {
        guard let order = PlaybackState.playedNext(count: queue.count, playing: queueIndex, target: index) else { return }
        queue = order.map { queue[$0] }
        queueIndex = order.firstIndex(of: queueIndex) ?? queueIndex
        note("play next: \(queue[min(queueIndex + 1, queue.count - 1)].title)")
    }

    /// YouTube Music's remove-from-queue (the Up Next swipe): drops one
    /// upcoming row without disturbing playback. The playing row is not
    /// removable — the queue always keeps the track that's sounding.
    func removeQueue(at index: Int) {
        guard queue.indices.contains(index), index != queueIndex,
              let survivors = PlaybackState.removed(count: queue.count, playing: queueIndex, target: index) else { return }
        let title = queue[index].title
        queue = survivors.map { queue[$0] }
        queueIndex = survivors.firstIndex(of: queueIndex) ?? queueIndex
        note("removed \(title)")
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
        guard duration > 0 else { return }
        seek(min(max(seconds / duration, 0), 1))
    }

    /// Records one on-device play: the local UserDefaults tally plus a
    /// fire-and-forget report so the server keeps the shared count. Neither
    /// may hold playback back, so both are best-effort — a failed report
    /// parks in the outbox and retries on the next flush.
    private func recordPlay(bvid: String) {
        let local = LocalPlayCounter.increment(bvid: bvid)
        playCounts[bvid] = local
        localPlayCounts[bvid] = local
        LocalPlayHistory.record(bvid: bvid)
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
    func flushPendingPlays() async {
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

    /// Repeat-one must restart from the head: play() on an item parked at its
    /// own end is a no-op, so the explicit seek is what makes it actually loop.
    /// Other modes follow the pure repeatAdvance decision, nil meaning stop.
    private func handleTrackEnd() {
        guard !isHandlingEnd else { return }
        isHandlingEnd = true
        stopSyncTimer()
        audioPlayer.pause()
        videoPlayer.pause()
        // A finished track restarts from the top on the next open.
        LocalResumePosition.remove(bvid: track.bvid)
        // 播完本曲 beats every advance path, including repeat-one replay.
        if isStopAfterTrackArmed {
            isStopAfterTrackArmed = false
            playbackState.pause()
            updateNowPlaying()
            note("stopped after track")
            return
        }
        if repeatMode == .one {
            seek(0)
            startPlayback()
            isHandlingEnd = false
            return
        }
        // Shuffle keeps jumping to a random neighbor on auto-advance; the pure
        // decision covers the deterministic orders (all sequential, off).
        let next = (repeatMode == .all && isShuffle)
            ? nextIndex(wrapping: true)
            : PlaybackState.repeatAdvance(mode: repeatMode, index: queueIndex, count: queue.count)
        guard let next else {
            isHandlingEnd = false
            // 自动连播: the queue end with repeat off is exactly where
            // YouTube Music's radio keeps the session going — extend first,
            // then re-ask the now-longer queue for the next index.
            if isRadioOn {
                Task {
                    await extendQueueWithRadio()
                    if let next = PlaybackState.repeatAdvance(mode: .off, index: queueIndex, count: queue.count) {
                        await play(at: next)
                    }
                }
            }
            return
        }
        Task { await play(at: next) }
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

    /// Fetches related videos for the queue tail, resolves their cids, and
    /// appends them as playable queue entries. Already-queued bvids and
    /// cid-less rows drop out; a failed fetch is inert (radio off at the
    /// queue end behaves like plain repeat off — playback just stops).
    func extendQueueWithRadio() async {
        guard let source = queue.last,
              let url = BilibiliRelated.requestURL(bvid: source.bvid) else { return }
        guard let (data, response) = try? await URLSession.shared.data(for: Self.relatedRequest(url: url)),
              (response as? HTTPURLResponse)?.statusCode == 200 else {
            note("radio fetch failed")
            return
        }
        let queued = Set(queue.map(\.bvid))
        let candidates = BilibiliRelated.parse(data).filter { !queued.contains($0.bvid) }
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
                audioURL: sample.audioURL,
                videoURL: sample.videoURL,
                lyrics: [],
                bilibiliURL: URL(string: "https://www.bilibili.com/video/\(candidate.bvid)")!,
                bvid: candidate.bvid,
                cid: cid,
                duration: Double(candidate.duration),
                playCount: 0,
                // Radio candidates come from bilibili's related list, not
                // the classified catalog — no badge until a real one exists.
                version: ""
            ))
        }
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
        seek(progress)
        if wasPlaying { activePlayer.play() }
        updateNowPlaying()
    }

    func seek(_ value: Double) {
        playbackState.seek(progress: value)
        let time = CMTime(seconds: playbackState.progress * duration, preferredTimescale: 600)
        audioPlayer.seek(to: time)
        videoPlayer.seek(to: time)
        updateNowPlaying()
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

    /// Retry chip action: re-resolve streams for the current track. The
    /// playurl gate 403s signed URLs intermittently, so one tap usually
    /// brings the stream back without a relaunch.
    func retryStreams() async {
        guard isResolveFailed else { return }
        await refreshBilibiliStreams()
    }

    /// Quality menu action: remember the tier and re-resolve so the video
    /// player actually loads it; nil returns to the default progressive
    /// choice. refreshBilibiliStreams swaps both players, so audio restarts
    /// too — the same re-buffer cost YouTube Music charges on quality change.
    func setVideoQuality(_ id: Int?) {
        guard id != preferredVideoQuality else { return }
        preferredVideoQuality = id
        if let id { LocalQualityStore.save(id) } else { LocalQualityStore.clear() }
        note("quality → \(id.map(String.init) ?? "default")")
        Task { await refreshBilibiliStreams() }
    }

    // MARK: Offline cache stats (Smart Downloads management)

    /// Bytes on disk in Caches/streams; the overflow menu displays it and
    /// refreshed stats lag one play — the warm finishes asynchronously.
    private(set) var cacheBytesUsed = 0

    func refreshCacheStats() {
        cacheBytesUsed = StreamCache.totalBytes(StreamCache.directoryEntries())
        cachedAudioBvids = StreamCache.cachedBvids(from: StreamCache.directoryEntries())
    }

    /// Smart Downloads readout: bvids whose audio already sits in the disk
    /// cache, so queue rows can badge it. A tracked @Observable property —
    /// reading it in a row registers the dependency, so badges refresh as
    /// precacheAudio lands files (a bare filesystem stat would never
    /// invalidate the view). File names carry bvid-cid.kind; BV ids are
    /// alphanumeric, so the last dash separates them.
    private(set) var cachedAudioBvids: Set<String> = []

    func isAudioCached(bvid: String, cid _: UInt64) -> Bool {
        cachedAudioBvids.contains(bvid)
    }

    /// Wipes every cached stream, matching the clear button in YouTube
    /// Music's downloads management.
    func clearStreamCache() {
        StreamCache.clearAll()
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
    /// Session restore fires once per launch, on the first catalog load.
    private var hasRestoredSession = false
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

    /// One track's audio download: resolve, write to the cache, refresh the
    /// badge counts. Shared by the background precache pass and the queue
    /// row's 立即缓存 menu item; false also covers "already on disk" and
    /// "resolve failed" — callers that need to tell those apart check first.
    private func downloadAudio(for target: DemoTrack) async -> Bool {
        let destination = StreamCache.fileURL(for: target.bvid, cid: target.cid, kind: "audio")
        guard !StreamCache.has(destination) else { return false }
        guard let stream = await catalog.resolveStream(bvid: target.bvid, cid: target.cid),
              let audio = stream.audioURL else { return false }
        let ok = await StreamCache.download(from: audio, headers: StreamProxyServer.injectedHeaders, to: destination)
        if ok { refreshCacheStats() }
        return ok
    }

    /// The queue row menu's 立即缓存: downloads this one track now instead of
    /// waiting for the background pass to reach it, with a note so the user
    /// sees the outcome — the pass itself stays quiet by design.
    func cacheTrack(at index: Int) async {
        guard queue.indices.contains(index) else { return }
        let target = queue[index]
        let destination = StreamCache.fileURL(for: target.bvid, cid: target.cid, kind: "audio")
        guard !StreamCache.has(destination) else {
            note("已缓存「\(target.title)」")
            return
        }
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
        let faded = Float(PlaybackState.fadeVolume(secondsRemaining: remaining, fadeSpan: PlaybackState.sleepFadeSpan)) * volume
        audioPlayer.volume = faded
        videoPlayer.volume = faded
    }

    /// Ends a running fade by handing the players their persisted loudness
    /// back. No-op when nothing was fading.
    private func restoreSleepFade() {
        guard isSleepFadeActive else { return }
        isSleepFadeActive = false
        audioPlayer.volume = volume
        videoPlayer.volume = volume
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
        if playbackState.isPlaying {
            saveResumePosition()
            playbackState.pause()
            audioPlayer.pause()
            videoPlayer.pause()
            stopSyncTimer()
            updateNowPlaying()
        }
        note("sleep timer fired")
    }

    /// Menu-side readiness: the 关闭 entry only appears while a timer or
    /// the stop-after-track flag runs.
    var isSleepTimerArmed: Bool { sleepDeadline != nil || isStopAfterTrackArmed }

    private var syncTimer: Timer?
    /// Guards the end-of-track path against duplicate firings (a same-tick
    /// progress poll plus the DidPlayToEnd notification, or both items ending
    /// after a slider drag to the very end).
    private var isHandlingEnd = false
    // Lock-screen integration state; behavior lives in the extension below.
    private var interruptionToken: NSObjectProtocol?
    private var cachedArtwork: MPMediaItemArtwork?
    private var artworkSource: URL?

    /// Progress mirrors the active player's real clock; a stalled or failed
    /// stream keeps the UI honest instead of drifting on a timer.
    private func syncFromPlayer() {
        guard playbackState.isPlaying else { return }
        playbackState.sync(seconds: activePlayer.currentTime().seconds)
        saveResumePosition()
        updateNowPlaying()
        if !playbackState.isPlaying {
            handleTrackEnd()
        }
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
    private func updateNowPlaying() {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPMediaItemPropertyAlbumTitle: track.album,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: playbackState.progress * duration,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
        ]
        if let artwork = cachedArtwork { info[MPMediaItemPropertyArtwork] = artwork }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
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
    }

    private func loadArtworkIfNeeded() {
        guard artworkSource != track.artworkURL else { return }
        artworkSource = track.artworkURL
        cachedArtwork = nil
        themeColor = nil
        updateNowPlaying()
        let source = track.artworkURL
        Task {
            guard let (data, response) = try? await URLSession.shared.data(from: source),
                  (response as? HTTPURLResponse)?.statusCode == 200,
                  let image = UIImage(data: data) else { return }
            let artwork = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
            let average = Self.artworkAverageColor(image)
            await MainActor.run {
                guard artworkSource == source else { return }
                cachedArtwork = artwork
                themeColor = average.map { PlayerStyle.thematicBackground(from: $0) }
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
    private(set) var lastOutcome = "not attempted"
    func load(note: @escaping (String) -> Void = { _ in }) async -> [DemoTrack] {
        var request = URLRequest(url: endpoint)
        request.timeoutInterval = 8
        // Every failure path returns [] rather than a sample fallback: the
        // caller keeps whatever queue it already has, so a transport blip can
        // never downgrade a 63-track queue to the lone sample (run b0f9543's
        // 04-queue shot captured exactly that downgrade).
        guard let (data, response) = try? await URLSession.shared.data(for: request) else {
            lastOutcome = "transport failed"
            note(lastOutcome)
            return []
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? -1
        guard status == 200 else {
            lastOutcome = "http \(status)"
            note(lastOutcome)
            return []
        }
        guard let payload = try? JSONDecoder().decode(MusicCatalogResponse.self, from: data) else {
            lastOutcome = "decode failed, bytes=\(data.count)"
            note(lastOutcome)
            return []
        }
        lastOutcome = "loaded \(payload.items.count)"
        note(lastOutcome)
        return payload.items.map { $0.demoTrack() }
    }

    /// Calls Bilibili's playurl API directly from the device: the API rejects
    /// datacenter IPs, so the worker cannot resolve media on the app's behalf.
    /// Progressive MP4 (platform=html5) is tried first because AVPlayer plays
    /// it far more reliably than fMP4 DASH segments; DASH stays as fallback.
    /// `note` reports each attempt's outcome so a failing build can be
    /// diagnosed straight from the screen.
    func resolveStream(bvid: String, cid: UInt64, preferredVideoID: Int? = nil, note: @escaping (String) -> Void = { _ in }) async -> BilibiliStream? {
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
           let stream = await playurl(dash, note: note) {
            return stream
        }
        if !progressiveFirst,
           let html5 = BilibiliStreamResolver.html5RequestURL(bvid: bvid, cid: cid),
           let stream = await playurl(html5, note: note), stream.audioURL != nil {
            return stream
        }
        return nil
    }

    private func playurl(_ url: URL, note: @escaping (String) -> Void) async -> BilibiliStream? {
        var request = URLRequest(url: url)
        request.setValue("youtube-music-ios/1.0", forHTTPHeaderField: "User-Agent")
        request.setValue("https://www.bilibili.com/", forHTTPHeaderField: "Referer")
        guard let (data, response) = try? await URLSession.shared.data(for: request) else {
            note("playurl transport failed: \(url.query?.suffix(60) ?? "")")
            return nil
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let code = (try? JSONSerialization.jsonObject(with: data))
            .flatMap { ($0 as? [String: Any])?["code"] as? Int }
        note("playurl http=\(status) code=\(code.map(String.init) ?? "?") bytes=\(data.count)")
        guard status == 200 else { return nil }
        return BilibiliStreamResolver.resolve(data)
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
        let parsed = DanmakuParser.parse(data)
        danmakuCache[cid] = parsed
        note("danmaku http=\(status) count=\(parsed.count)")
        return parsed
    }
}

private enum PlayerStyle {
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
}

struct MusicHomeView: View {
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        @Bindable var player = player
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    topBar
                    modePicker
                    artwork(proxy: proxy)
                        .padding(.top, 16)
                    titleBlock
                        .padding(.top, 20)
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
                        .padding(.top, 18)
                    playbackControls
                        .padding(.top, 16)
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
                    Text(player.track.album.uppercased())
                        .font(.callout.weight(.semibold))
                        .tracking(1.5)
                        .foregroundStyle(PlayerStyle.muted)
                        .padding(.top, 28)
                    Button("显示歌词") { player.isLyricsPresented = true }
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.82))
                        .padding(.top, 12)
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
            .background(
                // Thematic background: the artwork's tint once its average
                // color lands, the brand red until then.
                (player.themeColor ?? PlayerStyle.background)
                    .ignoresSafeArea()
                    .animation(.easeInOut(duration: 0.5), value: player.themeColor)
            )
        }
        .sheet(isPresented: $player.isLyricsPresented) {
            let _ = print("HARNESS lyrics sheet content built")
            let _ = fflush(stdout)
            LyricsView().environment(player)
        }
        .sheet(isPresented: $player.isQueuePresented) { QueueView().environment(player) }
        .sheet(isPresented: $player.isCacheManagerPresented) { CacheView().environment(player) }
        .sheet(isPresented: $isArtistPresented) {
            ArtistDetailView(name: artistDetailName)
        }
        .sheet(isPresented: $isAlbumPresented) {
            AlbumDetailView(name: albumDetailName)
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
            })
        }
    }

    private var topBar: some View {
        HStack {
            Button {} label: { Image(systemName: "chevron.down").font(.title3.weight(.medium)) }
                .accessibilityLabel("关闭播放器")
            Spacer()
            Button { player.isQueuePresented = true } label: { Image(systemName: "music.note.list").font(.body) }
                .accessibilityLabel("播放队列")
            Menu {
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
                    Button("清除最近播放", role: .destructive) { player.clearPlayHistory() }
                }
                Section("听歌统计") {
                    Text("累计 \(player.listenStatsTotal) 次播放")
                    Text("最近 7 天 \(player.listenStatsActiveDays(window: 7)) 天在听")
                    ForEach(player.listenStatsTop, id: \.bvid) { entry in
                        Text("\(entry.bvid) · \(entry.count) 次")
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
                Section("歌词字号") {
                    ForEach(LyricScale.steps, id: \.self) { scale in
                        if player.lyricScale == scale {
                            Button("\(LyricScale.label(for: scale)) ✓") { player.setLyricScale(scale) }
                        } else {
                            Button(LyricScale.label(for: scale)) { player.setLyricScale(scale) }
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
            RoutePicker()
                .frame(width: 28, height: 28)
                .accessibilityLabel("隔空播放")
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
        HStack(spacing: 0) {
            ForEach(MusicPlayerModel.PlaybackMode.allCases) { mode in
                Button { if player.mode != mode { player.toggleMode() } } label: {
                    Text(mode.rawValue)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(player.mode == mode ? .white : .white.opacity(0.42))
                        .frame(width: 96, height: 36)
                        .background(player.mode == mode ? Color.white.opacity(0.09) : .clear, in: Capsule())
                }
                .accessibilityLabel("切换到\(mode.rawValue)")
            }
        }
        .background(Color.black.opacity(0.12), in: Capsule())
        .padding(.top, 8)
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
        .frame(width: min(proxy.size.width - 48, 420), height: min(proxy.size.width - 48, 420))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        // Double-tap seek, YouTube Music's video gesture: the left half
        // rewinds 10 seconds, the right half jumps 10 seconds forward. The
        // tap location is artwork-relative, so the split uses the capped
        // frame width, not the reader's.
        .gesture(
            SpatialTapGesture(count: 2).onEnded { value in
                let halfWidth = min(proxy.size.width - 48, 420) / 2
                player.seekRelative(value.location.x < halfWidth ? -10 : 10)
            }
        )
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
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(player.track.title).font(.title2.bold())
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
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, PlayerStyle.sidePadding)
    }

    @State private var isPlaylistPromptPresented = false
    @State private var newPlaylistName = ""
    /// The artist page (YTM's artist page), opened from the title block.
    @State private var isArtistPresented = false
    @State private var artistDetailName = ""
    /// The album page (YTM's album page), opened from the title block's
    /// album line.
    @State private var isAlbumPresented = false
    @State private var albumDetailName = ""
    /// Fullscreen video (YTM's video expand), opened from the square's
    /// corner button and closed from the fullscreen overlay.
    @State private var isVideoFullscreen = false

    private var actionRow: some View {
        HStack(spacing: 10) {
            // Bare number: this chip shares the row with four others and
            // gets compressed, and CJK text under minimumScaleFactor +
            // lineLimit(1) lost its glyph entirely (CI 46895213889). The
            // play icon carries the meaning; the queue row shows the unit.
            actionButton("play.fill", value: "\(player.playCount(for: player.track.bvid))")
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
            actionButton("bubble.left.fill", value: "4")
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
                HStack(spacing: 6) { Image(systemName: "arrowshape.turn.up.right.fill"); Text("90") }
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .background(PlayerStyle.surface, in: Capsule())
            }
            .accessibilityLabel("分享")
        }
        .font(.callout.weight(.semibold))
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, PlayerStyle.sidePadding)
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
            Slider(value: Binding(get: { player.progress }, set: player.seek)).tint(.white).padding(.horizontal, PlayerStyle.sidePadding)
            HStack {
                Text(timeString).font(.caption.monospacedDigit()).foregroundStyle(PlayerStyle.muted)
                Spacer()
                Text(durationString).font(.caption.monospacedDigit()).foregroundStyle(PlayerStyle.muted)
            }.padding(.horizontal, PlayerStyle.sidePadding)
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
                                .font(.system(size: 24, weight: .bold))
                                .foregroundStyle(PlayerStyle.background)
                        }
                    }
                    .frame(width: 56, height: 56)
                    .background(.white, in: Circle())
                }
                .accessibilityLabel(player.isBuffering ? "缓冲中" : (player.isPlaying ? "暂停" : "播放"))
                controlButton("forward.fill", label: "下一首") { Task { await player.skipForward() } }
                controlButton(player.repeatMode == .one ? "repeat.1" : "repeat", label: "循环播放", active: player.repeatMode != .off) { player.cycleRepeatMode() }
            }
        }
    }

    private var timeString: String { let seconds = Int(player.progress * player.duration); return String(format: "%d:%02d", seconds / 60, seconds % 60) }
    private var durationString: String { let seconds = Int(player.duration); return String(format: "%d:%02d", seconds / 60, seconds % 60) }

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

struct LyricsView: View {
    @Environment(MusicPlayerModel.self) private var player
    /// YTMD's pause-on-manual-scroll (docs/player-architecture.md): a drag
    /// within the resume window suppresses the auto-center so reading isn't
    /// yanked back to the active line.
    @State private var lastUserScroll = Date.distantPast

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

    var body: some View {
        ZStack { (player.themeColor ?? PlayerStyle.background).ignoresSafeArea(); ScrollViewReader { proxy in ScrollView { VStack(alignment: .leading, spacing: 22) { Text("歌词").font(.title2.bold()); lyricCalibrationRow; if player.track.lyrics.isEmpty { Text("暂无歌词").foregroundStyle(PlayerStyle.muted) }; ForEach(Array(player.track.lyrics.enumerated()), id: \.element.id) { index, line in HStack(spacing: 16) { Text(line.time).font(.caption.monospacedDigit()).foregroundStyle(PlayerStyle.muted).frame(width: 38, alignment: .leading); Text(line.text).font(index == player.currentLyricIndex ? .system(size: CGFloat(LyricScale.activeSize(for: player.lyricScale)), weight: .bold) : .system(size: CGFloat(LyricScale.restSize(for: player.lyricScale)), weight: .medium)).foregroundStyle(index == player.currentLyricIndex ? .white : PlayerStyle.muted) }
                            // Tap a line to jump there (YTM lyrics); the
                            // currentLyricIndex change drives the auto-scroll.
                            // Long-press opens YTM's line share card: the
                            // quoted line plus where in the song it lands.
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
                            .id(line.id) } }.padding(28) }
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 8).onChanged { _ in lastUserScroll = Date() }
                    )
                .onChange(of: player.currentLyricIndex) { _, index in
                    guard player.track.lyrics.indices.contains(index) else { return }
                    guard Date().timeIntervalSince(lastUserScroll) > 3 else { return }
                    withAnimation { proxy.scrollTo(player.track.lyrics[index].id, anchor: .center) }
                }.onAppear {
                print("HARNESS lyrics onAppear"); fflush(stdout)
                // The sheet state is up and this view mounted, yet the smoke
                // capture still showed the player: record which window the
                // view landed in and whether UIKit actually presented it.
                if let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first {
                    for window in scene.windows {
                        let presented = window.rootViewController?.presentedViewController
                        print("HARNESS window key=\(window.isKeyWindow) hidden=\(window.isHidden) frame=\(window.frame) presented=\(presented != nil ? String(describing: type(of: presented!)) : "nil")"); fflush(stdout)
                    }
                }
                player.note("lyrics view appeared")
            } } }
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
        player.queue.indices.filter {
            PlaybackState.searchPasses(scope: searchScope,
                                       title: player.queue[$0].title,
                                       artist: player.queue[$0].artist,
                                       query: query)
                && PlaybackState.versionPasses(version: player.queue[$0].version,
                                               filter: versionFilter)
        }
    }

    /// Queue indices ordered by most-recent play (YouTube Music History).
    /// Tracks outside this session's queue are unreachable by this client,
    /// so they are skipped; duplicate bvids keep the later position.
    private var historyIndices: [Int] {
        var positions: [String: Int] = [:]
        for (index, item) in player.queue.enumerated() { positions[item.bvid] = index }
        return player.recentBvids.compactMap { positions[$0] }
    }

    /// The same History, grouped the way YouTube Music's History page is:
    /// 今天 / 昨天 / 本周 / 更早 buckets, each most recent first, tracks
    /// outside this session's queue skipped. Empty groups drop out at the
    /// source, so the section list renders exactly what has content.
    private var groupedHistoryIndices: [(label: String, indices: [Int])] {
        var positions: [String: Int] = [:]
        for (index, item) in player.queue.enumerated() { positions[item.bvid] = index }
        return LocalPlayHistory.groups(from: player.historyTally())
            .map { group in (label: group.label, indices: group.bvids.compactMap { positions[$0] }) }
            .filter { !$0.indices.isEmpty }
    }

    /// The render-ready form: Hashable groups carrying queue indices, so
    /// the List's ForEach can key sections by label without tuple keypath
    /// edge cases. Keys stay group-qualified (`label#position`) because a
    /// bare Int would collide with the queue rows' identity above.
    private var historySections: [HistorySection] {
        groupedHistoryIndices.map { HistorySection(label: $0.label, indices: $0.indices) }
    }

    /// Queue indices of liked tracks, in queue order (YouTube Music's
    /// 我喜欢的音乐 section). Liking or unliking folds rows in and out
    /// without touching playback — the section only re-renders.
    private var likedIndices: [Int] {
        player.queue.indices.filter { player.likedBvids.contains(player.queue[$0].bvid) }
    }

    /// Liked rows carrying list-qualified identity, same reasoning as the
    /// history rows' identifiableIndices.
    private var likedIdentifiable: [(id: String, index: Int)] {
        likedIndices.enumerated().map { ("liked#\($0.offset)", $0.element) }
    }

    /// Queue indices of the 热门 50 chart, in ranked order (first place
    /// first). Kept off the List body — that closure already sits near the
    /// type-check cliff, and a playlistOrder call inline pushed a previous
    /// section over it.
    private var chartIndices: [Int] {
        PlaybackState.playlistOrder(catalogBvids: player.queue.map(\.bvid), wanted: player.hotChartBvids)
    }

    /// Chart rows with their rank, carrying list-qualified identity like
    /// the history and liked rows.
    private var chartIdentifiable: [(id: String, rank: Int, index: Int)] {
        chartIndices.enumerated().map { ("chart#\($0.offset)", $0.offset, $0.element) }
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
        NavigationStack {
            ScrollViewReader { proxy in
                VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(PlayerStyle.muted)
                    TextField("搜索队列", text: $query)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onSubmit { recordSearch() }
                    if !query.isEmpty {
                        Button { query = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(PlayerStyle.muted)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: 40)
                .background(PlayerStyle.surface, in: Capsule())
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
                    .foregroundStyle(PlayerStyle.muted)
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
                                    .foregroundStyle(searchScope == scope ? .white : PlayerStyle.muted)
                                    .padding(.horizontal, 14)
                                    .frame(height: 32)
                                    .background(searchScope == scope ? Color.white.opacity(0.22) : PlayerStyle.surface, in: Capsule())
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
                                        .foregroundStyle(versionFilter == filter ? .white : PlayerStyle.muted)
                                        .padding(.horizontal, 14)
                                        .frame(height: 32)
                                        .background(versionFilter == filter ? Color.white.opacity(0.22) : PlayerStyle.surface, in: Capsule())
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
                                    Label(term, systemImage: "clock.arrow.circlepath")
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
                    if !query.isEmpty, visibleIndices.isEmpty {
                        Label("无匹配曲目", systemImage: "magnifyingglass")
                            .foregroundStyle(PlayerStyle.muted)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 24)
                            .listRowBackground(Color.clear)
                    } else if query.isEmpty, player.queue.isEmpty {
                        Label("队列为空", systemImage: "music.note.list")
                            .foregroundStyle(PlayerStyle.muted)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 24)
                            .listRowBackground(Color.clear)
                    }
                    // onMove lives on ForEach (DynamicViewContent), not on
                    // List — chaining it on the List shorthand was a compile
                    // error that cascaded into the modifiers below (run
                    // 46932753651). Filtered offsets are not queue offsets,
                    // so reordering is nil while searching.
                    ForEach(visibleIndices, id: \.self) { index in
                        QueueRow(index: index, icon: "music.note", highlightsPlaying: true)
                            // Row identity for the reader: the playing row
                            // scrolls into view on open and on track advance.
                            .id(index)
                    }
                    .onMove(perform: isReordering && query.isEmpty ? { source, destination in
                        player.moveQueue(from: source, to: destination)
                    } : nil)
                    // 最近播放 (YouTube Music History): the tracks this
                    // queue served, bucketed 今天/昨天/本周/更早 like the
                    // site's History page, each bucket most recent first.
                    // Row ids are group-qualified (see HistorySection) so
                    // sibling buckets never share identity in this List.
                    if query.isEmpty, !historyIndices.isEmpty {
                        Color.clear.frame(height: 1).opacity(0)
                            .id(HistoryScrollAnchor.id)
                        ForEach(historySections) { group in
                            Section("最近播放 · \(group.label)") {
                                ForEach(group.identifiableIndices, id: \.id) { row in
                                    QueueRow(index: row.index, icon: "clock.arrow.circlepath", highlightsPlaying: false)
                                }
                            }
                        }
                    }
                    // 我喜欢的音乐 (YouTube Music's liked songs): every queued
                    // track currently liked, in queue order. Same row
                    // component, so the menu and swipe apply here too.
                    if query.isEmpty, !likedIndices.isEmpty {
                        Section("我喜欢的音乐") {
                            ForEach(likedIdentifiable, id: \.id) { row in
                                QueueRow(index: row.index, icon: "hand.thumbsup.fill", highlightsPlaying: false)
                            }
                        }
                    }
                    // 每日混合 (YTM's Daily Mix): one row over the
                    // personal local-signal mix; tap takes the queue over
                    // in scored order, same takeover as a playlist.
                    if query.isEmpty, !player.dailyMixBvids.isEmpty {
                        Section("每日混合") {
                            DailyMixRow()
                        }
                    }
                    // 热门 50 (YTM's Explore charts): the catalog's
                    // most-played tracks, ranked by local play count. A
                    // numbered row per place, the takeover pill on top.
                    if query.isEmpty, !chartIndices.isEmpty {
                        Section("热门 50") {
                            HotChartHeader()
                            ForEach(chartIdentifiable, id: \.id) { row in
                                HotChartRow(rank: row.rank + 1, index: row.index)
                            }
                        }
                    }
                    // 艺人 section (YTM's library artists): one row per
                    // distinct artist with its catalog count; tap opens the
                    // artist page.
                    if query.isEmpty, !artistGroups.isEmpty {
                        Section("艺人") {
                            ForEach(artistGroups, id: \.name) { group in
                                LibraryGroupRow(icon: "music.person", name: group.name, count: group.count) {
                                    artistDetailName = group.name
                                    isArtistDetailPresented = true
                                }
                            }
                        }
                    }
                    // 专辑 section (YTM's library albums): the same
                    // grouping over album names; tap opens the album page.
                    if query.isEmpty, !albumGroups.isEmpty {
                        Section("专辑") {
                            ForEach(albumGroups, id: \.name) { group in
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
        .preferredColorScheme(.dark)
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

    private var summaries: [(bvid: String, bytes: Int)] {
        StreamCache.groupedSummaries(entries)
    }

    var body: some View {
        NavigationStack {
            List {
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
                    .foregroundStyle(PlayerStyle.muted)
                }
                if summaries.isEmpty {
                    Label("还没有缓存", systemImage: "arrow.down.circle")
                        .foregroundStyle(PlayerStyle.muted)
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
                                .foregroundStyle(PlayerStyle.muted)
                        }
                        Spacer()
                        Text(StreamCache.formattedSize(summary.bytes))
                            .font(.footnote.monospacedDigit())
                            .foregroundStyle(PlayerStyle.muted)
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
            .onAppear {
                player.refreshCacheStats()
                entries = StreamCache.directoryEntries()
            }
        }
        .preferredColorScheme(.dark)
    }

    private func title(for bvid: String) -> String {
        player.queue.first(where: { $0.bvid == bvid })?.title ?? bvid
    }

    private func removeTrack(_ bvid: String) {
        for entry in entries where StreamCache.parsed(entry.name)?.bvid == bvid {
            StreamCache.remove(entry.name)
        }
        entries = StreamCache.directoryEntries()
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
        let count = player.playlistIndices(name: name).count
        let covers = player.playlistCovers(name)
        Button {
            onOpen()
        } label: {
            HStack(spacing: 14) {
                PlaylistCover(covers: covers)
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text("\(count) 首")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.65))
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
                    .foregroundStyle(.white)
            } else {
                let slots = (0..<4).map { covers[$0 % covers.count] }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 1), GridItem(.flexible(), spacing: 1)], spacing: 1) {
                    ForEach(slots.indices, id: \.self) { index in
                        AsyncImage(url: slots[index]) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            PlayerStyle.surface
                        }
                    }
                }
            }
        }
        .frame(width: size, height: size)
        .background(PlayerStyle.surface, in: RoundedRectangle(cornerRadius: size * 0.18))
        .clipShape(RoundedRectangle(cornerRadius: size * 0.18))
    }
}

/// 每日混合's single row (YTM's Daily Mix card): the mix's count and a
/// play action that takes the queue over in scored order. Standalone
/// view, same type-check-cliff rule as PlaylistRow.
private struct DailyMixRow: View {
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        let count = player.dailyMixBvids.count
        Button {
            Task { await player.playDailyMix() }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "sparkles")
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(PlayerStyle.surface, in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 2) {
                    Text("每日混合")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text("\(count) 首")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.65))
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
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(PlayerStyle.surface, in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 2) {
                    Text("热门 50")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text("\(player.hotChartBvids.count) 首")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.65))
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
                .foregroundStyle(rank <= 3 ? .white : PlayerStyle.muted)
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
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(PlayerStyle.surface, in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text("\(count) 首")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.65))
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(PlayerStyle.muted)
            }
            .padding(.vertical, 4)
        }
    }
}

/// 歌单 detail (YTM's playlist page): the list's own tracks in playlist
/// order behind a 播放全部 header; 加入队列 lines the rows up without
/// touching playback, and long-press removes a row from the list.
/// Standalone view, same type-check-cliff rule as PlaylistRow.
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
        let covers = player.playlistCovers(name)
        List {
            // Hero header (YTM's playlist page top): the big collage cover
            // beside the name and track count.
            Section {
                HStack(spacing: 16) {
                    PlaylistCover(covers: covers, size: 92)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(name)
                            .font(.title3.bold())
                            .foregroundStyle(.white)
                            .lineLimit(3)
                        Text(player.runtimeSummary(indices))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.white.opacity(0.65))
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
                            .foregroundStyle(PlayerStyle.muted)
                        TextField("搜索此歌单", text: $query)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .disabled(isReordering)
                        if !query.isEmpty {
                            Button { query = "" } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(PlayerStyle.muted)
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .background(PlayerStyle.surface, in: Capsule())
                }
                .listRowBackground(Color.clear)
            }
            Section {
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
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .frame(height: 42)
                        .background(PlayerStyle.surface, in: Capsule())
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
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .frame(height: 42)
                        .background(PlayerStyle.surface, in: Capsule())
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
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .frame(height: 42)
                        .background(PlayerStyle.surface, in: Capsule())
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
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .frame(height: 42)
                        .background(PlayerStyle.surface, in: Capsule())
                    }
                    .disabled(indices.isEmpty || isCachingAll)
                    }
                }
                ForEach(Array(visible.enumerated()), id: \.offset) { _, index in
                    PlaylistDetailRow(index: index, playlist: name)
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
                        .foregroundStyle(PlayerStyle.muted)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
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
        .environment(\.editMode, .constant(isReordering ? EditMode.active : EditMode.inactive))
        .preferredColorScheme(.dark)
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

    /// The 专辑 section's rows: the artist's own tracks grouped by album
    /// name (YTM's library albums grouping, scoped to this artist). A
    /// single-album artist hides the section — the page already is that
    /// album.
    private var albumGroups: [(name: String, count: Int)] {
        PlaybackState.albumGroups(albums: player.artistIndices(name).map { player.queue[$0].album })
    }

    /// 热门's rows: this artist's tracks with their play tallies, ranked by
    /// the pure helper. Two or more played tracks earn the section — a lone
    /// popular row is noise on a page that already lists everything.
    private var popular: [Int] {
        let pairs = player.artistIndices(name).map { index in
            (index: index, plays: player.playCounts[player.queue[index].bvid] ?? 0)
        }
        return PlaybackState.popularTracks(pairs, limit: 5)
    }

    var body: some View {
        let indices = player.artistIndices(name)
        List {
            Section {
                HStack(spacing: 16) {
                    Image(systemName: "music.person")
                        .font(.system(size: 44))
                        .foregroundStyle(.white)
                        .frame(width: 92, height: 92)
                        .background(PlayerStyle.surface, in: RoundedRectangle(cornerRadius: 16))
                    VStack(alignment: .leading, spacing: 6) {
                        Text("艺人")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.65))
                        Text(name)
                            .font(.title3.bold())
                            .foregroundStyle(.white)
                            .lineLimit(3)
                        Text(player.runtimeSummary(indices))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.white.opacity(0.65))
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
                            .foregroundStyle(.white)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(PlayerStyle.surface, in: Capsule())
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
                            .foregroundStyle(.white)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(PlayerStyle.surface, in: Capsule())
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
                            .foregroundStyle(.white)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(PlayerStyle.surface, in: Capsule())
                        }
                        .disabled(indices.isEmpty)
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
        }
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $isAlbumDetailPresented) {
            AlbumDetailView(name: albumDetailName)
        }
        .preferredColorScheme(.dark)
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

    /// The album's artist: its first catalog track's artist, the same
    /// convention the page's takeover already uses for one-artist albums.
    private var albumArtist: String? {
        player.albumIndices(name).first.map { player.queue[$0].artist }
    }

    var body: some View {
        let indices = player.albumIndices(name)
        List {
            Section {
                HStack(spacing: 16) {
                    Image(systemName: "music.note.list")
                        .font(.system(size: 40))
                        .foregroundStyle(.white)
                        .frame(width: 92, height: 92)
                        .background(PlayerStyle.surface, in: RoundedRectangle(cornerRadius: 16))
                    VStack(alignment: .leading, spacing: 6) {
                        Text("专辑")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.65))
                        Text(name)
                            .font(.title3.bold())
                            .foregroundStyle(.white)
                            .lineLimit(3)
                        Text(player.runtimeSummary(indices))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.white.opacity(0.65))
                        if let artist = albumArtist {
                            // YTM's album-page artist link: the page's one
                            // way out to the artist side.
                            Button {
                                artistDetailName = artist
                                isArtistDetailPresented = true
                            } label: {
                                Text(artist)
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(.white.opacity(0.82))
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
                            .foregroundStyle(.white)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(PlayerStyle.surface, in: Capsule())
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
                            .foregroundStyle(.white)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(PlayerStyle.surface, in: Capsule())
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
                            .foregroundStyle(.white)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(PlayerStyle.surface, in: Capsule())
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
        .preferredColorScheme(.dark)
    }
}

/// One row of the 歌单 detail: tap plays that track, long-press folds it
/// out of the list (YTM's remove from playlist).
private struct PlaylistDetailRow: View {
    @Environment(MusicPlayerModel.self) private var player
    let index: Int
    let playlist: String

    var body: some View {
        let item = player.queue[index]
        Button {
            player.isQueuePresented = false
            Task { await player.play(at: index) }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: index == player.queueIndex ? "speaker.wave.2.fill" : "music.note")
                    .foregroundStyle(index == player.queueIndex ? Color.white : PlayerStyle.muted)
                VStack(alignment: .leading, spacing: 2) {
                    // Version badge (the queue row's release-form pill):
                    // playlist pages carry it too, so 翻唱/DJ版 stay visible
                    // wherever the row lives. Fixed size — squeezed CJK
                    // glyphs vanish (minimumScaleFactor lesson).
                    HStack(spacing: 6) {
                        Text(item.title)
                            .font(index == player.queueIndex ? .body.bold() : .body)
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        if let badge = TrackVersion(raw: item.version) {
                            Text(badge.label)
                                .font(.caption2)
                                .foregroundStyle(PlayerStyle.muted)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(PlayerStyle.muted.opacity(0.15)))
                                .fixedSize()
                        }
                    }
                    Text(item.artist)
                        .font(.footnote)
                        .foregroundStyle(PlayerStyle.muted)
                }
                if player.isAudioCached(bvid: item.bvid, cid: item.cid) {
                    // Smart Downloads badge, same one the queue rows show:
                    // this row plays from disk even with no network.
                    Image(systemName: "arrow.down.circle.fill")
                        .font(.footnote)
                        .foregroundStyle(PlayerStyle.muted)
                }
                Spacer()
            }
        }
        .contextMenu {
            Button(role: .destructive) {
                player.togglePlaylist(playlist, bvid: item.bvid)
            } label: {
                Label("从歌单移除", systemImage: "minus.circle")
            }
        }
    }
}

private struct QueueRow: View {
    @Environment(MusicPlayerModel.self) private var player
    let index: Int
    let icon: String
    let highlightsPlaying: Bool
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
        let item = player.queue[index]
        let isPlaying = highlightsPlaying && index == player.queueIndex
        Button {
            player.isQueuePresented = false
            Task { await player.play(at: index) }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isPlaying ? "speaker.wave.2.fill" : icon)
                    .foregroundStyle(isPlaying ? Color.white : PlayerStyle.muted)
                VStack(alignment: .leading, spacing: 2) {
                    // Version badge (YTM's release-form pill) rides the
                    // title line; fixed font and no scale-to-fit — squeezed
                    // CJK glyphs vanish (minimumScaleFactor lesson).
                    HStack(spacing: 6) {
                        Text(item.title)
                            .font(isPlaying ? .body.bold() : .body)
                            .foregroundStyle(isPlaying ? Color.white : Color.primary)
                        if let badge = TrackVersion(raw: item.version) {
                            Text(badge.label)
                                .font(.caption2)
                                .foregroundStyle(PlayerStyle.muted)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(PlayerStyle.muted.opacity(0.15)))
                                .fixedSize()
                        }
                    }
                    Text(item.artist)
                        .font(.footnote)
                        .foregroundStyle(PlayerStyle.muted)
                }
                if index == player.upcomingIndex, index != player.queueIndex {
                    Text("接下来")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(PlayerStyle.muted)
                }
                Spacer()
                if player.isAudioCached(bvid: item.bvid, cid: item.cid) {
                    // Smart Downloads badge: this row plays
                    // from disk even with no network.
                    Image(systemName: "arrow.down.circle.fill")
                        .font(.footnote)
                        .foregroundStyle(PlayerStyle.muted)
                }
                Text("\(player.playCount(for: item.bvid))\u{00A0}次")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(PlayerStyle.muted)
            }
        }
        // YouTube Music's Up Next long-press menu; the playing
        // row and the already-next row are no-ops.
        .contextMenu {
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
    /// Letterbox instead of crop (the fullscreen cover sets this).
    var fitsBounds = false
    func makeUIView(context: Context) -> VideoPlayerView {
        let view = VideoPlayerView()
        view.player = player
        view.fillsBounds = !fitsBounds
        return view
    }
    func updateUIView(_ view: VideoPlayerView, context: Context) {
        view.player = player
        view.fillsBounds = !fitsBounds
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
    /// Fullscreen playback fits the frame instead of cropping it: the
    /// inline square fills (current look), the fullscreen cover letterboxes.
    var fillsBounds = true {
        didSet { applyGravity() }
    }
    override func layoutSubviews() { super.layoutSubviews(); playerLayer.frame = bounds; applyGravity() }
    private func applyGravity() { playerLayer.videoGravity = fillsBounds ? .resizeAspectFill : .resizeAspect }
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
                let seconds = player.currentTime().seconds
                GeometryReader { proxy in
                    let entries = DanmakuLayout.entries(on: danmaku, at: seconds, window: window)
                        .filter { DanmakuSettings.allows(mode: $0.comment.mode, scrolling: allowScrolling, top: allowTop, bottom: allowBottom) }
                    ZStack {
                        ForEach(entries, id: \.id) { entry in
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
            .font(.system(size: 15, weight: .medium))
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
            HStack(spacing: 10) {
                modeChip("滚动", isOn: allowScrolling) { allowScrolling.toggle() }
                modeChip("顶部", isOn: allowTop) { allowTop.toggle() }
                modeChip("底部", isOn: allowBottom) { allowBottom.toggle() }
                Spacer()
            }
        }
        .padding(20)
        .background(Color.black.opacity(0.85), in: RoundedRectangle(cornerRadius: 18))
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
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
private struct VideoFullscreenView: View {
    let model: MusicPlayerModel
    let onClose: () -> Void
    @State private var showsControls = true
    /// Bilibili's danmaku toggle: session-local, defaulting on, so a user
    /// who wants a clean picture can silence the overlay without touching
    /// the archive fetch.
    @State private var showsDanmaku = true
    /// The settings drawer's live values (all session-local, B站 defaults):
    /// the drawer writes, the overlay reads through the mount below.
    @State private var danmakuOpacity = 1.0
    @State private var danmakuSpeed = 1.0
    @State private var allowScrolling = true
    @State private var allowTop = true
    @State private var allowBottom = true
    @State private var showsDanmakuSettings = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            RemoteVideoView(player: model.videoPlayer, fitsBounds: true)
                .ignoresSafeArea()
            // The comments ride above the picture, below the controls, and
            // only when this track's archive actually has some. Safe-area
            // respecting on purpose: run 47144469724's 05 capture showed
            // lane 0 colliding with the status bar when the overlay went
            // edge-to-edge, so the lanes now start below the notch.
            if !model.danmaku.isEmpty, showsDanmaku {
                DanmakuOverlayView(player: model.videoPlayer, danmaku: model.danmaku,
                                   opacity: danmakuOpacity,
                                   window: DanmakuSettings.travelWindow(speedScale: danmakuSpeed),
                                   allowScrolling: allowScrolling,
                                   allowTop: allowTop,
                                   allowBottom: allowBottom)
            }
            if showsControls {
                controls
                    .transition(.opacity)
            }
            if showsDanmakuSettings {
                DanmakuSettingsDrawer(showsDanmaku: $showsDanmaku,
                                      opacity: $danmakuOpacity,
                                      speed: $danmakuSpeed,
                                      allowScrolling: $allowScrolling,
                                      allowTop: $allowTop,
                                      allowBottom: $allowBottom)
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
                Slider(value: Binding(get: { model.progress }, set: model.seek)).tint(.white)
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

    private var elapsed: String { let seconds = Int(model.progress * model.duration); return String(format: "%d:%02d", seconds / 60, seconds % 60) }
    private var total: String { let seconds = Int(model.duration); return String(format: "%d:%02d", seconds / 60, seconds % 60) }
}
