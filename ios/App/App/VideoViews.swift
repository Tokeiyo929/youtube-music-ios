import SwiftUI
import AVFoundation
import AVKit
import UIKit

struct RemoteVideoView: UIViewRepresentable {
    let player: AVPlayer?
    /// "fill" crops (the inline square), "fit" letterboxes (the fullscreen
    /// cover seeds this from the model's persisted 画面比例, feat 49).
    var gravity = "fill"
    var showsPicture = true
    func makeUIView(context: Context) -> VideoPlayerView {
        let view = VideoPlayerView()
        view.showsPicture = showsPicture
        view.player = player
        view.gravityMode = PlaybackState.sanitizedVideoGravity(gravity)
        return view
    }
    func updateUIView(_ view: VideoPlayerView, context: Context) {
        if view.player !== player { view.player = player }
        if view.showsPicture != showsPicture { view.showsPicture = showsPicture }
        let mode = PlaybackState.sanitizedVideoGravity(gravity)
        if view.gravityMode != mode { view.gravityMode = mode }
    }

    static func dismantleUIView(_ view: VideoPlayerView, coordinator: ()) {
        view.player = nil
    }
}

final class VideoPlayerView: UIView {
    var player: AVPlayer? {
        didSet {
            playerLayer.player = player
            updatePicture()
        }
    }
    var showsPicture = true {
        didSet {
            pipController?.canStartPictureInPictureAutomaticallyFromInline = showsPicture
            updatePicture()
        }
    }
    private var readyObserver: NSKeyValueObservation?

    private func updatePicture() {
        let visible = showsPicture && player != nil && playerLayer.isReadyForDisplay
        let target: CGFloat = visible ? 1 : 0
        guard alpha != target else { return }
        if visible && !UIAccessibility.isReduceMotionEnabled {
            UIView.animate(withDuration: 0.16, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
                self.alpha = 1
            }
        } else {
            layer.removeAllAnimations()
            alpha = target
        }
    }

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
        alpha = 0
        layer.addSublayer(playerLayer)
        readyObserver = playerLayer.observe(\.isReadyForDisplay, options: [.new]) { [weak self] _, _ in
            Task { @MainActor in self?.updatePicture() }
        }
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

/// Use the actual presenting scene. A connected scene chosen by enumeration
/// may belong to a different window, and onAppear can precede attachment.
private struct FullscreenRotation: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController {
        private weak var videoWindow: UIWindow?
        private var previous: UIInterfaceOrientation = .unknown

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard videoWindow == nil, let window = view.window, let scene = window.windowScene else { return }
            videoWindow = window
            previous = scene.interfaceOrientation
            AppDelegate.fullscreenVideoWindow = window
            rotate(window, to: .landscape)
        }

        override func viewDidDisappear(_ animated: Bool) {
            super.viewDidDisappear(animated)
            guard let window = videoWindow, window === AppDelegate.fullscreenVideoWindow else { return }
            videoWindow = nil
            AppDelegate.fullscreenVideoWindow = nil
            let target: UIInterfaceOrientationMask
            switch previous {
            case .landscapeLeft: target = .landscapeLeft
            case .landscapeRight: target = .landscapeRight
            default: target = .portrait
            }
            rotate(window, to: AppDelegate.isLandscapeAllowed ? target : .portrait)
        }

        private func rotate(_ window: UIWindow, to mask: UIInterfaceOrientationMask) {
            guard let scene = window.windowScene else { return }
            var top = window.rootViewController
            top?.setNeedsUpdateOfSupportedInterfaceOrientations()
            while let next = top?.presentedViewController {
                top = next
                next.setNeedsUpdateOfSupportedInterfaceOrientations()
            }
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { error in
                // Split View and managed windows may disallow this rotation.
                // Keep the same player and controls usable at the available size.
                print("[fullscreen] rotation unavailable: \(error.localizedDescription)")
            }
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
        .background { FullscreenRotation().allowsHitTesting(false) }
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
