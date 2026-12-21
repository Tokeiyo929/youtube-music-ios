import SwiftUI
import AVFoundation
import AVKit
import Combine
import UIKit

struct RemoteVideoView: UIViewRepresentable {
    let player: AVPlayer?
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
        if view.player !== player { view.player = player }
        let mode = PlaybackState.sanitizedVideoGravity(gravity)
        if view.gravityMode != mode { view.gravityMode = mode }
    }

    static func dismantleUIView(_ view: VideoPlayerView, coordinator: ()) {
        view.player = nil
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

extension View {
    @MainActor
    func subtitleTranslation(_ player: MusicPlayerModel, enabled: Bool) -> some View {
        let revision = enabled && player.subtitleDualAvailable ? player.subtitles.revision : nil
        return task(id: revision) {
            if revision != nil { await player.loadSubtitleTranslationIfNeeded() }
        }
    }
}

private struct SubtitleOverlayView: View {
    let model: MusicPlayerModel
    let translationOn: Bool
    @State private var observer: AnyCancellable?
    @State private var cue: SubtitleCue?

    var body: some View {
        let timeline = model.subtitles.timeline
        if !timeline.isEmpty {
            ZStack {
                if let cue {
                    let translation = translationOn ? model.subtitles.translations[cue.lyricSeconds] : nil
                    VStack(spacing: 2) {
                        Text(cue.text)
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                        if let translation {
                            Text(translation)
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundStyle(.white.opacity(0.7))
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 10))
                    .padding(.horizontal, 24)
                    .transition(.opacity)
                    .animation(.easeInOut(duration: 0.2), value: cue.text)
                }
            }
            .allowsHitTesting(false)
            .onAppear {
                observer = PlaybackClock.observeBoundaries(on: model.videoPlayer, at: timeline.boundaries) {
                    cue = timeline.cue(at: model.livePlaybackSeconds)
                }
            }
            .onChange(of: model.elapsedSeconds, initial: true) { _, _ in
                cue = timeline.cue(at: model.livePlaybackSeconds)
            }
            .onDisappear { observer = nil }
        }
    }
}

struct VideoFullscreenView: View {
    let model: MusicPlayerModel
    @Environment(\.dismiss) private var dismiss
    @State private var showsControls = true
    private struct SurfaceScrub {
        let selection: UUID
        let origin: Double
        let duration: Double
        let width: Double
        var offset: Double

        var target: Double {
            PlaybackState.scrubTarget(elapsed: origin, offset: offset, duration: duration)
        }

        func offset(at translation: CGFloat) -> Double {
            PlaybackState.dragSeconds(anchorX: 0, currentX: translation, width: width, duration: duration)
        }
    }

    @State private var surfaceScrub: SurfaceScrub?
    @State private var ignoresDrag = false
    @State private var isTimelineScrubbing = false
    @GestureState private var isSurfaceDragging = false
    @State private var lastControlTap = UUID()
    /// CC 叠加层译文开关 (feat 210 歌词面同颗偏好): 全屏控制条 chip,
    /// 仅 CC 承载词面且双面可用时露面。
    @AppStorage(LyricsTranslationPreference.storageKey) private var translationOn = true

    private var hideControlsRequest: UUID? {
        guard showsControls, model.isPlaying, !model.isBuffering,
              !isTimelineScrubbing, surfaceScrub == nil else { return nil }
        return lastControlTap
    }

    private var allowsSurfaceScrubbing: Bool {
        model.mode == .video && model.duration > 0 && !isTimelineScrubbing
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            RemoteVideoView(player: model.videoPlayer, gravity: model.videoGravity)
                .ignoresSafeArea()
            videoGestureSurface
            controls
            if let scrub = surfaceScrub {
                Text(PlaybackState.scrubBubble(elapsed: scrub.origin, offset: scrub.offset, duration: scrub.duration))
                    .font(.title3.monospacedDigit().weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18).padding(.vertical, 10)
                    .background(Capsule().fill(Color.black.opacity(0.55)))
                    .allowsHitTesting(false)
            }
        }
        .task(id: hideControlsRequest) {
            guard let request = hideControlsRequest else { return }
            do { try await Task.sleep(for: .seconds(3)) } catch { return }
            guard !Task.isCancelled, request == hideControlsRequest else { return }
            withAnimation(.easeInOut(duration: 0.2)) { showsControls = false }
        }
        .onChange(of: isSurfaceDragging) { _, dragging in
            if !dragging { clearSurfaceScrub() }
        }
        .onChange(of: model.trackSelection) { _, _ in
            cancelSurfaceScrub()
            lastControlTap = UUID()
        }
        .onChange(of: allowsSurfaceScrubbing) { _, allowed in
            if !allowed { cancelSurfaceScrub() }
        }
        .onChange(of: model.isPlaying) { _, playing in
            if !playing { showsControls = true }
        }
        .onChange(of: model.isResolveFailed) { _, failed in
            if failed { showsControls = true }
        }
        #if DEBUG
        .onAppear {
            if let offset = TestHarness.fullscreenScrubOffset {
                TestHarness.fullscreenScrubOffset = nil
                surfaceScrub = SurfaceScrub(selection: model.trackSelection, origin: model.elapsedSeconds,
                                            duration: model.duration, width: 1, offset: offset)
            }
        }
        #endif
        .overlay { PlayerToast().environment(model) }
    }

    private var videoGestureSurface: some View {
        GeometryReader { proxy in
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture {
                    withAnimation(.easeInOut(duration: 0.2)) { showsControls.toggle() }
                }
                .gesture(
                    DragGesture(minimumDistance: 20)
                        .updating($isSurfaceDragging) { _, dragging, _ in dragging = true }
                        .onChanged { value in
                            guard allowsSurfaceScrubbing, !ignoresDrag else { return }
                            if surfaceScrub == nil {
                                guard abs(value.translation.width) > abs(value.translation.height) else {
                                    ignoresDrag = true
                                    return
                                }
                                surfaceScrub = SurfaceScrub(selection: model.trackSelection,
                                                            origin: model.livePlaybackSeconds,
                                                            duration: model.duration,
                                                            width: max(proxy.size.width, 1), offset: 0)
                            }
                            guard let scrub = surfaceScrub, scrub.selection == model.trackSelection else { return }
                            surfaceScrub?.offset = scrub.offset(at: value.translation.width)
                        }
                        .onEnded { value in
                            defer { clearSurfaceScrub() }
                            guard allowsSurfaceScrubbing, !ignoresDrag, var scrub = surfaceScrub,
                                  scrub.selection == model.trackSelection else { return }
                            scrub.offset = scrub.offset(at: value.translation.width)
                            model.seek(to: scrub.target)
                        }
                )
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func cancelSurfaceScrub() {
        surfaceScrub = nil
        ignoresDrag = isSurfaceDragging
    }

    private func clearSurfaceScrub() {
        surfaceScrub = nil
        ignoresDrag = false
    }

    private var controls: some View {
        VStack(spacing: 0) {
            if showsControls {
                header
                    .transition(.opacity)
            }
            Spacer(minLength: 0)
            if model.isSubtitlesOn {
                SubtitleOverlayView(model: model, translationOn: translationOn)
                    .id(model.subtitles.revision)
                    .subtitleTranslation(model, enabled: translationOn)
                    .padding(.bottom, showsControls ? 8 : 24)
            }
            if showsControls {
                footer
                    .simultaneousGesture(TapGesture().onEnded { lastControlTap = UUID() })
                    .transition(.opacity)
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button { dismiss() } label: {
                Image(systemName: "arrow.down.right.and.arrow.up.left")
                    .font(.body.weight(.bold))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("退出全屏")
            Text(model.track.title)
                .font(.callout.weight(.semibold))
                .lineLimit(1)
                .allowsHitTesting(false)
            Spacer()
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .background {
            LinearGradient(colors: [.black.opacity(0.6), .clear], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .top)
                .allowsHitTesting(false)
        }
    }

    private var footer: some View {
        VStack(spacing: 0) {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    option(PlaybackState.videoGravityLabel(for: model.videoGravity)) {
                        model.setVideoGravity(PlaybackState.nextVideoGravity(after: model.videoGravity))
                    }
                    .accessibilityLabel("画面比例")
                    .accessibilityValue(PlaybackState.videoGravityLabel(for: model.videoGravity))

                    let loop = PlaybackState.abLoopLabel(start: model.abLoopStart, end: model.abLoopEnd)
                    option(loop, active: model.abLoopStart != nil, action: model.cycleABLoop)
                        .disabled(model.duration <= 0 && model.abLoopEnd == nil)
                        .accessibilityLabel("A-B 循环")
                        .accessibilityValue(loop)
                        .accessibilityHint(model.abLoopEnd != nil ? "取消循环" : model.abLoopStart != nil ? "设置终点" : "设置起点")

                    if model.isSubtitlesOn && model.subtitleDualAvailable {
                        option("翻译", active: translationOn) { translationOn.toggle() }
                            .accessibilityLabel(translationOn ? "关闭字幕翻译" : "开启字幕翻译")
                    }
                }
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .fixedSize(horizontal: false, vertical: true)
            ScrubSlider(model: model, touchHeight: 44, showsPlaybackButton: true,
                        surfacePreview: surfaceScrub?.target, onScrubbingChanged: { isTimelineScrubbing = $0 })
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .background {
            LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
        }
    }

    private func option(_ title: String, active: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(active ? Color.black : .white)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(active ? Color.white : .black.opacity(0.4), in: Capsule())
                .overlay { Capsule().strokeBorder(.white.opacity(0.5)) }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
