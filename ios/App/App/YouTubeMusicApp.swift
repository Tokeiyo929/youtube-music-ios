import SwiftUI
import AVKit
import AVFoundation
import Observation

@main
struct YouTubeMusicApp: App {
    @State private var player = MusicPlayerModel()
    var body: some Scene { WindowGroup { MusicHomeView().environment(player).preferredColorScheme(.dark).task { TestHarness.startIfRequested() } } }
}

@MainActor @Observable
final class MusicPlayerModel {
    enum PlaybackMode: String, CaseIterable, Identifiable { case audio = "音频", video = "视频"; var id: String { rawValue } }
    let track = DemoTrack.sample
    var mode: PlaybackMode = .audio
    var isPlaying = false
    var progress = 0.23
    var currentLyricIndex = 2
    var isLyricsPresented = false
    var isQueuePresented = false
    private let duration: Double = 224
    let audioPlayer: AVPlayer
    let videoPlayer: AVPlayer
    private var timer: Timer?

    init() {
        audioPlayer = AVPlayer(url: DemoTrack.sample.audioURL)
        videoPlayer = AVPlayer(url: DemoTrack.sample.videoURL)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    func togglePlayback() {
        isPlaying.toggle(); timer?.invalidate()
        if isPlaying {
            if mode == .audio { audioPlayer.play() } else { videoPlayer.play() }
        } else {
            audioPlayer.pause(); videoPlayer.pause(); return
        }
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isPlaying else { return }
                self.progress = min(1, self.progress + 0.006)
                self.currentLyricIndex = self.track.lyrics.index(at: self.progress * self.duration)
                if self.progress >= 1 { self.isPlaying = false; self.audioPlayer.pause(); self.videoPlayer.pause() }
            }
        }
    }
    func seek(_ value: Double) {
        progress = min(max(value, 0), 1)
        currentLyricIndex = track.lyrics.index(at: progress * duration)
        let time = CMTime(seconds: progress * duration, preferredTimescale: 600)
        audioPlayer.seek(to: time)
        videoPlayer.seek(to: time)
    }

    func toggleMode() {
        let wasPlaying = isPlaying
        if wasPlaying { audioPlayer.pause(); videoPlayer.pause() }
        mode = mode == .audio ? .video : .audio
        seek(progress)
        if wasPlaying { if mode == .audio { audioPlayer.play() } else { videoPlayer.play() } }
    }
}

struct DemoTrack {
    let title: String; let artist: String; let album: String; let artworkURL: URL; let audioURL: URL; let videoURL: URL; let lyrics: [LyricLine]
    static let sample = DemoTrack(title: "Midnight City", artist: "M83", album: "Hurry Up, We’re Dreaming", artworkURL: URL(string: "https://images.unsplash.com/photo-1519608487953-e999c86e7455?w=1200&q=80")!, audioURL: URL(string: "https://www.soundhelix.com/examples/mp3/SoundHelix-Song-1.mp3")!, videoURL: URL(string: "https://storage.googleapis.com/coverr-main/mp4/Mt_Baker.mp4")!, lyrics: [
        LyricLine(time: "0:00", text: "Waiting in the car"), LyricLine(time: "0:06", text: "Waiting for the ride in the dark"), LyricLine(time: "0:12", text: "The night city grows"), LyricLine(time: "0:18", text: "Look and see the lights glow"), LyricLine(time: "0:24", text: "Waiting in the car"), LyricLine(time: "0:30", text: "Drinking in the night"), LyricLine(time: "0:36", text: "Follow the city lights")
    ])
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
}

private extension Array where Element == LyricLine {
    func index(at seconds: Double) -> Int { lastIndex(where: { $0.seconds <= seconds }) ?? 0 }
}

struct MusicHomeView: View {
    @Environment(MusicPlayerModel.self) private var player
    var body: some View {
        @Bindable var player = player
        NavigationStack {
            ScrollView { VStack(alignment: .leading, spacing: 22) { header; playerSurface; trackInfo; transport; lyricsPreview; nextUp }.padding(20).padding(.bottom, 90) }
                .background(Color.black).navigationBarHidden(true)
                .sheet(isPresented: $player.isLyricsPresented) { LyricsView().environment(player) }
                .sheet(isPresented: $player.isQueuePresented) { QueueView().environment(player) }
        }
    }
    private var header: some View { HStack { VStack(alignment: .leading, spacing: 4) { Text("正在播放").font(.title2.bold()); Text("Music for your moment").font(.subheadline).foregroundStyle(.secondary) }; Spacer(); Button { player.isQueuePresented = true } label: { Image(systemName: "list.bullet").frame(width: 44, height: 44).background(.white.opacity(0.1), in: Circle()) }.accessibilityLabel("打开播放队列") } }
    private var playerSurface: some View { ZStack(alignment: .bottom) {
        if player.mode == .video { VideoPlayer(player: player.videoPlayer).frame(height: 280).clipShape(RoundedRectangle(cornerRadius: 22)) }
        else { AsyncImage(url: player.track.artworkURL) { phase in if case .success(let image) = phase { image.resizable().scaledToFill() } else { artworkPlaceholder } }.frame(height: 280).clipShape(RoundedRectangle(cornerRadius: 22)) }
        LinearGradient(colors: [.clear, .black.opacity(0.8)], startPoint: .top, endPoint: .bottom).clipShape(RoundedRectangle(cornerRadius: 22))
        HStack { Label(player.mode == .video ? "视频" : "音频", systemImage: player.mode == .video ? "video.fill" : "waveform").font(.caption.bold()).padding(10).background(.black.opacity(0.65), in: Capsule()); Spacer(); Button { player.toggleMode() } label: { Image(systemName: player.mode == .audio ? "video.fill" : "waveform").frame(width: 40, height: 40).background(.white.opacity(0.18), in: Circle()) }.accessibilityLabel(player.mode == .audio ? "切换到视频" : "切换到音频") }.padding(16)
    } }
    private var artworkPlaceholder: some View { LinearGradient(colors: [.indigo, .purple, .orange], startPoint: .topLeading, endPoint: .bottomTrailing).overlay { Image(systemName: "music.note").font(.system(size: 66)).foregroundStyle(.white.opacity(0.75)) } }
    private var trackInfo: some View { HStack(alignment: .top) { VStack(alignment: .leading, spacing: 5) { Text(player.track.title).font(.title3.bold()); Text(player.track.artist + " · " + player.track.album).foregroundStyle(.secondary) }; Spacer(); Button {} label: { Image(systemName: "ellipsis") }.accessibilityLabel("更多操作") } }
    private var transport: some View { VStack(spacing: 10) { Slider(value: Binding(get: { player.progress }, set: player.seek)).tint(.white); HStack { Text(timeString).font(.caption.monospacedDigit()).foregroundStyle(.secondary); Spacer(); Text("3:44").font(.caption.monospacedDigit()).foregroundStyle(.secondary) }; HStack(spacing: 28) { Button {} label: { Image(systemName: "shuffle") }; Button {} label: { Image(systemName: "backward.fill") }; Button { player.togglePlayback() } label: { Image(systemName: player.isPlaying ? "pause.fill" : "play.fill").font(.title2).frame(width: 64, height: 64).background(.white, in: Circle()).foregroundStyle(.black) }.accessibilityLabel(player.isPlaying ? "暂停" : "播放"); Button {} label: { Image(systemName: "forward.fill") }; Button {} label: { Image(systemName: "repeat") } } }.frame(maxWidth: .infinity) }
    private var timeString: String { let seconds = Int(player.progress * 224); return String(format: "%d:%02d", seconds / 60, seconds % 60) }
    private var lyricsPreview: some View { VStack(alignment: .leading, spacing: 12) { HStack { Text("歌词").font(.headline); Spacer(); Button("查看全部") { player.isLyricsPresented = true }.font(.subheadline.bold()) }; VStack(alignment: .leading, spacing: 9) { ForEach(Array(player.track.lyrics[player.currentLyricIndex...].prefix(3))) { line in Text(line.text).font(line.id == player.track.lyrics[player.currentLyricIndex].id ? .title3.bold() : .body).foregroundStyle(line.id == player.track.lyrics[player.currentLyricIndex].id ? .white : .secondary) } }.padding(18).frame(maxWidth: .infinity, alignment: .leading).background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 18)) } }
    private var nextUp: some View { VStack(alignment: .leading, spacing: 12) { Text("接下来播放").font(.headline); HStack { artworkPlaceholder.frame(width: 58, height: 58).clipShape(RoundedRectangle(cornerRadius: 12)); VStack(alignment: .leading) { Text("Outro").font(.subheadline.bold()); Text("M83 · Hurry Up, We’re Dreaming").font(.caption).foregroundStyle(.secondary) }; Spacer(); Image(systemName: "line.3.horizontal") } } }
}

struct LyricsView: View {
    @Environment(MusicPlayerModel.self) private var player
    var body: some View { ZStack { Color.black.ignoresSafeArea(); ScrollViewReader { proxy in ScrollView { VStack(alignment: .leading, spacing: 22) { Text("歌词").font(.title2.bold()); ForEach(Array(player.track.lyrics.enumerated()), id: \.element.id) { index, line in HStack(spacing: 16) { Text(line.time).font(.caption.monospacedDigit()).foregroundStyle(.secondary).frame(width: 38, alignment: .leading); Text(line.text).font(index == player.currentLyricIndex ? .title2.bold() : .title3.weight(.medium)).foregroundStyle(index == player.currentLyricIndex ? .white : .secondary) }.id(line.id) } }.padding(24) }.onChange(of: player.currentLyricIndex) { _, index in withAnimation { proxy.scrollTo(player.track.lyrics[index].id, anchor: .center) } } } } }
}
struct QueueView: View { @Environment(MusicPlayerModel.self) private var player; var body: some View { NavigationStack { List { Section("正在播放") { Label(player.track.title, systemImage: "waveform"); Label("Outro", systemImage: "music.note"); Label("Wait", systemImage: "music.note") } }.navigationTitle("播放队列").toolbar { ToolbarItem(placement: .topBarTrailing) { Button("完成") { player.isQueuePresented = false } } } } } }
