import SwiftUI
import AVFoundation
import Observation
import AVKit

@main
struct YouTubeMusicApp: App {
    @State private var player = MusicPlayerModel()

    var body: some Scene {
        WindowGroup {
            MusicHomeView()
                .environment(player)
                .preferredColorScheme(.dark)
                .task { TestHarness.startIfRequested() }
                .task { await player.loadCatalog() }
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
    var duration: Double { playbackState.duration }
    let audioPlayer: AVPlayer
    let videoPlayer: AVPlayer
    private let catalog = MusicCatalog()

    init() {
        audioPlayer = AVPlayer(url: DemoTrack.bilibiliSample.audioURL)
        videoPlayer = AVPlayer(url: DemoTrack.bilibiliSample.videoURL)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    func loadCatalog() async {
        // Resolve playable streams before anything else: the playurl call is the
        // only path playback depends on, while the catalog endpoint can hang for
        // the session's full timeout when its domain is unreachable — users who
        // press play during that window would get nothing but a stalled sample.
        await refreshBilibiliStreams()
        guard let remote = await catalog.load().first else { return }
        let bvidChanged = remote.bvid != track.bvid
        track = remote
        playbackState = PlaybackState(duration: remote.duration, lyricTimes: remote.lyrics.map(\.seconds))
        if bvidChanged { await refreshBilibiliStreams() }
    }

    private func refreshBilibiliStreams() async {
        guard let stream = await catalog.resolveStream(bvid: track.bvid, cid: track.cid) else { return }
        // Mature AVPlayer-based clients never rely on AVURLAssetHTTPHeader-
        // FieldsKey: AVPlayer silently drops custom request headers on real
        // devices and Bilibili's CDN 403s without a Referer. Route the CDN
        // URLs through the loopback proxy, which adds the headers server-side;
        // the undocumented asset option stays only as a last-resort fallback.
        await StreamProxyServer.shared.start()
        if let audio = stream.audioURL { audioPlayer.replaceCurrentItem(with: mediaItem(for: audio)) }
        if let video = stream.videoURL { videoPlayer.replaceCurrentItem(with: mediaItem(for: video)) }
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
            playbackState.pause()
            audioPlayer.pause()
            videoPlayer.pause()
            syncTimer?.invalidate()
            syncTimer = nil
        } else {
            playbackState.play()
            activePlayer.play()
            syncTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
                Task { @MainActor [weak self] in self?.syncFromPlayer() }
            }
        }
    }

    func toggleMode() {
        let wasPlaying = isPlaying
        activePlayer.pause()
        mode = mode == .audio ? .video : .audio
        seek(progress)
        if wasPlaying { activePlayer.play() }
    }

    func seek(_ value: Double) {
        playbackState.seek(progress: value)
        let time = CMTime(seconds: playbackState.progress * duration, preferredTimescale: 600)
        audioPlayer.seek(to: time)
        videoPlayer.seek(to: time)
    }

    private var activePlayer: AVPlayer { mode == .audio ? audioPlayer : videoPlayer }

    private var syncTimer: Timer?

    /// Progress mirrors the active player's real clock; a stalled or failed
    /// stream keeps the UI honest instead of drifting on a timer.
    private func syncFromPlayer() {
        guard playbackState.isPlaying else { return }
        playbackState.sync(seconds: activePlayer.currentTime().seconds)
        if !playbackState.isPlaying {
            syncTimer?.invalidate()
            syncTimer = nil
            audioPlayer.pause()
            videoPlayer.pause()
        }
    }
}

struct DemoTrack {
    let title: String
    let artist: String
    let album: String
    let artworkURL: URL
    let audioURL: URL
    let videoURL: URL
    let lyrics: [LyricLine]
    let bilibiliURL: URL
    let bvid: String
    let cid: UInt64
    let duration: Double

    static let bilibiliSample = DemoTrack(
        title: "金玉良缘 DJ 降调版",
        artist: "守家老锤石",
        album: "国风大慢摇",
        artworkURL: URL(string: "https://images.unsplash.com/photo-1519608487953-e999c86e7455?w=1200&q=80")!,
        audioURL: URL(string: "https://www.soundhelix.com/examples/mp3/SoundHelix-Song-1.mp3")!,
        videoURL: URL(string: "https://www.bilibili.com/video/BV1d6Et6WE8E")!,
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
        duration: 181
    )
}

struct MusicCatalogResponse: Decodable { let items: [RemoteTrack] }
struct RemoteTrack: Decodable {
    let title: String; let artist: String; let album: String; let bilibili_url: String; let bvid: String; let cover_url: String; let audio_url: String; let video_url: String; let lyrics_url: String; let subtitle_url: String; let lyrics_text: String; let duration_seconds: Int?; let cid: UInt64?
    func demoTrack() -> DemoTrack {
        let base = DemoTrack.bilibiliSample
        let lines = lyrics_text.split(separator: "\n").compactMap { LyricLine(lrc: String($0)) }
        return DemoTrack(title: title.isEmpty ? base.title : title, artist: artist.isEmpty ? base.artist : artist, album: album.isEmpty ? base.album : album, artworkURL: URL(string: cover_url) ?? base.artworkURL, audioURL: URL(string: audio_url) ?? base.audioURL, videoURL: URL(string: video_url) ?? base.videoURL, lyrics: lines.isEmpty ? base.lyrics : lines, bilibiliURL: URL(string: bilibili_url) ?? base.bilibiliURL, bvid: bvid, cid: cid ?? base.cid, duration: Double(duration_seconds ?? Int(base.duration)))
    }
}

@MainActor final class MusicCatalog {
    private let endpoint = URL(string: "https://myfood.tuqingyu.xyz/api/music/tracks")!
    func load() async -> [DemoTrack] {
        var request = URLRequest(url: endpoint)
        request.timeoutInterval = 8
        guard let (data, response) = try? await URLSession.shared.data(for: request), (response as? HTTPURLResponse)?.statusCode == 200, let payload = try? JSONDecoder().decode(MusicCatalogResponse.self, from: data) else { return [DemoTrack.bilibiliSample] }
        return payload.items.map { $0.demoTrack() }
    }

    /// Calls Bilibili's playurl API directly from the device: the API rejects
    /// datacenter IPs, so the worker cannot resolve media on the app's behalf.
    func resolveStream(bvid: String, cid: UInt64) async -> BilibiliStream? {
        guard let url = BilibiliStreamResolver.requestURL(bvid: bvid, cid: cid) else { return nil }
        var request = URLRequest(url: url)
        request.setValue("youtube-music-ios/1.0", forHTTPHeaderField: "User-Agent")
        request.setValue("https://www.bilibili.com/", forHTTPHeaderField: "Referer")
        guard let (data, response) = try? await URLSession.shared.data(for: request), (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return BilibiliStreamResolver.resolve(data)
    }
}

struct LyricLine: Identifiable {
    let id = UUID()
    let seconds: Double
    let time: String
    let text: String

    init(time: String, text: String) {
        self.time = time
        self.text = text
        let parts = time.split(separator: ":").compactMap { Double($0) }
        self.seconds = parts.count == 2 ? parts[0] * 60 + parts[1] : 0
    }

    init?(lrc: String) {
        let parts = lrc.split(separator: "]", maxSplits: 1, omittingEmptySubsequences: false)
        let timestamp = parts.first.map { $0.dropFirst().split(separator: ":").compactMap { Double($0) } } ?? []
        guard parts.count == 2, parts[0].hasPrefix("["), timestamp.count == 2 else { return nil }
        self.init(time: String(parts[0].dropFirst()), text: String(parts[1]).trimmingCharacters(in: .whitespaces))
    }
}

private extension Array where Element == LyricLine {
    func index(at seconds: Double) -> Int { lastIndex(where: { $0.seconds <= seconds }) ?? 0 }
}

private enum PlayerStyle {
    static let background = Color(red: 0.16, green: 0.035, blue: 0.04)
    static let surface = Color.white.opacity(0.12)
    static let muted = Color.white.opacity(0.68)
    static let sidePadding: CGFloat = 32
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
                        .padding(.top, 48)
                    titleBlock
                        .padding(.top, 48)
                    actionRow
                        .padding(.top, 42)
                    playbackControls
                        .padding(.top, 34)
                    Text(player.track.album.uppercased())
                        .font(.headline.weight(.semibold))
                        .tracking(1.5)
                        .foregroundStyle(PlayerStyle.muted)
                        .padding(.top, 86)
                    Button("显示歌词") { player.isLyricsPresented = true }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.82))
                        .padding(.top, 18)
                }
                .frame(maxWidth: .infinity)
                .padding(.bottom, 54)
            }
            .scrollIndicators(.hidden)
            .background(PlayerStyle.background.ignoresSafeArea())
        }
        .sheet(isPresented: $player.isLyricsPresented) { LyricsView().environment(player) }
        .sheet(isPresented: $player.isQueuePresented) { QueueView().environment(player) }
    }

    private var topBar: some View {
        HStack {
            Button {} label: { Image(systemName: "chevron.down").font(.title2.weight(.medium)) }
                .accessibilityLabel("关闭播放器")
            Spacer()
            Button { player.isQueuePresented = true } label: { Image(systemName: "dot.radiowaves.left.and.right").font(.title2) }
                .accessibilityLabel("投放到设备")
            Button {} label: { Image(systemName: "ellipsis").font(.title2.weight(.bold)) }
                .accessibilityLabel("更多操作")
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 28)
        .padding(.top, 18)
    }

    private var modePicker: some View {
        HStack(spacing: 0) {
            ForEach(MusicPlayerModel.PlaybackMode.allCases) { mode in
                Button { if player.mode != mode { player.toggleMode() } } label: {
                    Text(mode.rawValue)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(player.mode == mode ? .white : .white.opacity(0.42))
                        .frame(width: 118, height: 54)
                        .background(player.mode == mode ? Color.white.opacity(0.09) : .clear, in: Capsule())
                }
                .accessibilityLabel("切换到\(mode.rawValue)")
            }
        }
        .background(Color.black.opacity(0.12), in: Capsule())
        .padding(.top, 24)
    }

    private func artwork(proxy: GeometryProxy) -> some View {
        Group {
            if player.mode == .video {
                RemoteVideoView(player: player.videoPlayer)
            } else {
                Color.clear
            }
        }
        .frame(width: min(proxy.size.width - 64, 700), height: min(proxy.size.width - 64, 700))
        .clipShape(RoundedRectangle(cornerRadius: 26))
        .overlay(alignment: .bottomTrailing) {
            if player.mode == .audio {
                Image(systemName: "music.note")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 58, height: 58)
                    .background(.black.opacity(0.42), in: Circle())
                    .padding(18)
            }
        }
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(player.track.title).font(.system(size: 30, weight: .bold, design: .default))
            Text(player.track.artist).font(.title2).foregroundStyle(PlayerStyle.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, PlayerStyle.sidePadding)
    }

    private var actionRow: some View {
        HStack(spacing: 14) {
            HStack(spacing: 14) { Image(systemName: "hand.thumbsup.fill"); Text("615"); Divider().frame(height: 36); Image(systemName: "hand.thumbsdown") }
                .padding(.horizontal, 14)
                .frame(height: 56)
            actionButton("bubble.left.fill", value: "4")
            actionButton("text.line.first.and.arrowtriangle.forward", value: "Save")
            actionButton("arrowshape.turn.up.right.fill", value: "90")
        }
        .font(.title3.weight(.semibold))
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, PlayerStyle.sidePadding)
    }

    private func actionButton(_ symbol: String, value: String) -> some View {
        HStack(spacing: 10) { Image(systemName: symbol); Text(value) }
            .padding(.horizontal, 18)
            .frame(height: 56)
            .background(PlayerStyle.surface, in: Capsule())
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }

    private var playbackControls: some View {
        VStack(spacing: 20) {
            Slider(value: Binding(get: { player.progress }, set: player.seek)).tint(.white).padding(.horizontal, PlayerStyle.sidePadding)
            HStack { Text(timeString).font(.subheadline).foregroundStyle(PlayerStyle.muted); Spacer(); Text(durationString).font(.subheadline).foregroundStyle(PlayerStyle.muted) }.padding(.horizontal, PlayerStyle.sidePadding)
            HStack(spacing: 18) {
                controlButton("shuffle", label: "随机播放")
                controlButton("backward.fill", label: "上一首")
                Button { player.togglePlayback() } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(PlayerStyle.background)
                        .frame(width: 112, height: 112)
                        .background(.white, in: Circle())
                }
                .accessibilityLabel(player.isPlaying ? "暂停" : "播放")
                controlButton("forward.fill", label: "下一首")
                controlButton("repeat", label: "循环播放")
            }
            .foregroundStyle(.white)
        }
    }

    private var timeString: String { let seconds = Int(player.progress * player.duration); return String(format: "%d:%02d", seconds / 60, seconds % 60) }
    private var durationString: String { let seconds = Int(player.duration); return String(format: "%d:%02d", seconds / 60, seconds % 60) }

    private func controlButton(_ symbol: String, label: String) -> some View {
        Button {} label: { Image(systemName: symbol).font(.system(size: 30, weight: .medium)).frame(width: 44, height: 44) }.accessibilityLabel(label)
    }
}

struct LyricsView: View {
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        ZStack { PlayerStyle.background.ignoresSafeArea(); ScrollViewReader { proxy in ScrollView { VStack(alignment: .leading, spacing: 22) { Text("歌词").font(.title2.bold()); ForEach(Array(player.track.lyrics.enumerated()), id: \.element.id) { index, line in HStack(spacing: 16) { Text(line.time).font(.caption.monospacedDigit()).foregroundStyle(PlayerStyle.muted).frame(width: 38, alignment: .leading); Text(line.text).font(index == player.currentLyricIndex ? .title2.bold() : .title3.weight(.medium)).foregroundStyle(index == player.currentLyricIndex ? .white : PlayerStyle.muted) }.id(line.id) } }.padding(28) }.onChange(of: player.currentLyricIndex) { _, index in withAnimation { proxy.scrollTo(player.track.lyrics[index].id, anchor: .center) } } } }
    }
}

struct QueueView: View {
    @Environment(MusicPlayerModel.self) private var player
    var body: some View { NavigationStack { List { Section("正在播放") { Label(player.track.title, systemImage: "waveform"); Label("Outro", systemImage: "music.note"); Label("Wait", systemImage: "music.note") } }.navigationTitle("播放队列").toolbar { ToolbarItem(placement: .topBarTrailing) { Button("完成") { player.isQueuePresented = false } } } } }
}

struct RemoteVideoView: UIViewRepresentable {
    let player: AVPlayer
    func makeUIView(context: Context) -> VideoPlayerView {
        let view = VideoPlayerView()
        view.player = player
        return view
    }
    func updateUIView(_ view: VideoPlayerView, context: Context) {
        view.player = player
    }
}

final class VideoPlayerView: UIView {
    var player: AVPlayer? { didSet { playerLayer.player = player } }
    private let playerLayer = AVPlayerLayer()
    override init(frame: CGRect) { super.init(frame: frame); backgroundColor = .black; layer.addSublayer(playerLayer) }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override func layoutSubviews() { super.layoutSubviews(); playerLayer.frame = bounds; playerLayer.videoGravity = .resizeAspectFill }
}
