import SwiftUI

/// Keep hit testing within the visible frame, even when the video is scaled.
struct ArtworkGestures: View {
    @Environment(MusicPlayerModel.self) private var player
    let size: CGSize
    let mode: MusicPlayerModel.PlaybackMode

    @GestureState private var holding = false
    @GestureState private var dragging = false
    @GestureState private var pinching = false
    @State private var horizontal: Bool?

    var body: some View {
        Color.clear
            .contentShape(RoundedRectangle(cornerRadius: 14))
            .gesture(taps)
            .simultaneousGesture(hold.exclusively(before: drag))
            .highPriorityGesture(pinch, including: mode == .video ? .all : .subviews)
            .onChange(of: holding) { _, active in
                player.setHoldSpeed(on: active && !pinching)
            }
            .onChange(of: dragging) { _, active in
                if !active { endDrag() }
            }
            .onChange(of: pinching) { _, active in
                if active {
                    endDrag()
                    player.setHoldSpeed(on: false)
                } else {
                    player.endVideoZoom()
                }
            }
            .onDisappear {
                endDrag()
                player.endVideoZoom()
                player.setHoldSpeed(on: false)
            }
    }

    private var taps: some Gesture {
        SpatialTapGesture(count: 2)
            .exclusively(before: TapGesture())
            .onEnded { gesture in
                switch gesture {
                case .first(let tap):
                    switch PlaybackState.doubleTapCoverAction(isAudio: mode == .audio,
                                                              inLeftHalf: tap.location.x < size.width / 2) {
                    case .like:
                        let wasLiked = player.isLiked
                        player.doubleTapLike()
                        if wasLiked { Haptics.tap() } else { Haptics.success() }
                    case .seekBack: player.seekRelative(-10)
                    case .seekForward: player.seekRelative(10)
                    }
                case .second:
                    if mode == .audio { player.isCoverZoomPresented = true }
                }
            }
    }

    private var hold: some Gesture {
        LongPressGesture(minimumDuration: 0.35, maximumDistance: 20)
            .sequenced(before: DragGesture(minimumDistance: 0))
            .updating($holding) { phase, active, _ in
                if case .second(true, _) = phase { active = true }
            }
    }

    private var pinch: some Gesture {
        MagnifyGesture()
            .updating($pinching) { _, active, _ in active = true }
            .onChanged { value in
                player.applyVideoZoom(magnification: Double(value.magnification))
            }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 24)
            .updating($dragging) { _, active, _ in active = true }
            .onChanged { value in
                guard !pinching else { return }
                let dx = value.translation.width
                let dy = value.translation.height
                if horizontal == nil { horizontal = abs(dx) > abs(dy) }
                guard mode == .video, horizontal == false else { return }
                if value.startLocation.x < size.width / 2 {
                    player.applyBrightnessDrag(gateActive: true, translationY: Double(dy), containerHeight: Double(size.height))
                } else {
                    player.applyVolumeDrag(gateActive: true, translationY: Double(dy), containerHeight: Double(size.height))
                }
            }
            .onEnded { value in
                defer { endDrag() }
                let dx = value.translation.width
                guard !pinching, horizontal == true, abs(dx) > 42,
                      abs(dx) > abs(value.translation.height) else { return }
                Task { dx < 0 ? await player.skipForward() : await player.skipBackward() }
            }
    }

    private func endDrag() {
        horizontal = nil
        player.endBrightnessDrag()
        player.endVolumeDrag()
    }
}
