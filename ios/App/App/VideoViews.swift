import SwiftUI
import AVFoundation
import AVKit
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

/// Keep the clock local to each overlay. Paused playback and buffering
/// need only a static frame, updated by seeks through the model.
private struct VideoOverlayClock<Content: View>: View {
    let model: MusicPlayerModel
    let fps: Double
    @ViewBuilder var content: (Double) -> Content

    var body: some View {
        if model.isPlaying && !model.isBuffering {
            TimelineView(.animation(minimumInterval: 1 / fps)) { _ in
                content(model.livePlaybackSeconds)
            }
        } else {
            content(model.livePlaybackSeconds)
        }
    }
}

private struct SubtitleOverlayView: View {
    let model: MusicPlayerModel

    var body: some View {
        let timeline = model.subtitles.timeline
        if !timeline.isEmpty {
            VideoOverlayClock(model: model, fps: 15) { seconds in
                // 双语行: 译文开关 (feat 210 同颗偏好) 在帧闭包内直读——
                // chip 拨动后下一帧 (≤1/15s) 即生效, 无需 @Observable 追踪。
                // 译文表键 = 主轨 cue.from (加载时已吸附对齐), 同表直查;
                // 某行缺译只渲染原文。
                if let cue = timeline.cue(at: seconds) {
                    let translation = LyricsTranslationPreference.isOn()
                        ? model.subtitles.translations[cue.from]
                        : nil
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
                    .padding(.bottom, 86)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .transition(.opacity)
                    .animation(.easeInOut(duration: 0.2), value: cue.text)
                }
            }
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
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
struct VideoFullscreenView: View {
    let model: MusicPlayerModel
    let onClose: () -> Void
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
    @State private var translationOn = LyricsTranslationPreference.isOn()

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
            if model.isSubtitlesOn {
                SubtitleOverlayView(model: model)
            }
            if let scrub = surfaceScrub {
                Text(PlaybackState.scrubBubble(elapsed: scrub.origin, offset: scrub.offset, duration: scrub.duration))
                    .font(.title3.monospacedDigit().weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18).padding(.vertical, 10)
                    .background(Capsule().fill(Color.black.opacity(0.55)))
                    .allowsHitTesting(false)
            }
            if showsControls {
                controls
                    .simultaneousGesture(TapGesture().onEnded { lastControlTap = UUID() })
                    .transition(.opacity)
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
        .onAppear {
            // 92's scrub drill: the same onAppear-consumes-the-key pattern
            // as the drawer and lock drills — a probe arms the channel
            // with a Double second-offset payload before the fullscreen
            // view presents, so onAppear lands with the scrub bubble
            // already riding the mid-drag surface (no UI automation can
            // hold a finger down for a capture). The key is cleared here
            // so a user-driven re-presentation never bubbles on its own.
            if let armed = UserDefaults.standard.object(forKey: "fullscreen_scrub_armed") as? Double {
                UserDefaults.standard.removeObject(forKey: "fullscreen_scrub_armed")
                surfaceScrub = SurfaceScrub(selection: model.trackSelection, origin: model.elapsedSeconds,
                                            duration: model.duration, width: 1, offset: armed)
                model.note("scrub drill armed")
            }
        }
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
            HStack(spacing: 12) {
                Button { onClose() } label: {
                    Image(systemName: "arrow.down.right.and.arrow.up.left")
                        .font(.body.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("退出全屏")
                Text(model.displayName(for: model.track))
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Spacer()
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
                    Button(action: model.cycleABLoop) {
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
                    .disabled(model.duration <= 0 && model.abLoopEnd == nil)
                    .accessibilityLabel("A-B 循环")
                    .accessibilityValue(PlaybackState.abLoopLabel(start: model.abLoopStart, end: model.abLoopEnd))
                    .accessibilityHint(model.abLoopEnd != nil ? "取消循环" : model.abLoopStart != nil ? "设置终点" : "设置起点")
                    // CC 译文 chip: 与歌词面同一颗偏好, 开态白底黑字同
                    // A-B 激活样式。开时若对照行还没拉走一次补拉 (歌词面
                    // 同款时序); 已有缓存段只翻转可见性, 零腿。
                    if model.isSubtitlesOn && model.subtitleDualAvailable {
                        Button {
                            let next = !translationOn
                            LyricsTranslationPreference.set(next)
                            translationOn = next
                            if next {
                                Task { await model.loadSubtitleTranslationIfNeeded() }
                            }
                        } label: {
                            Text("翻译")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(translationOn ? Color.black : .white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background {
                                    if translationOn {
                                        Capsule().fill(Color.white)
                                    } else {
                                        Capsule().strokeBorder(Color.white.opacity(0.5), lineWidth: 1)
                                    }
                                }
                        }
                        .accessibilityLabel(translationOn ? "关闭字幕翻译" : "开启字幕翻译")
                    }
                    Spacer()
                }
                ScrubSlider(model: model, touchHeight: 44, showsPlaybackButton: true,
                            surfacePreview: surfaceScrub?.target, onScrubbingChanged: { isTimelineScrubbing = $0 })
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
    }

}
