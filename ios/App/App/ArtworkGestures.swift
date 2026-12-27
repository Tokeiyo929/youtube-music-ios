import SwiftUI

/// Keep hit testing within the visible frame, even when the video is scaled.
struct InlineVideoGestures: View {
    @Environment(MusicPlayerModel.self) private var player
    let size: CGSize

    @GestureState private var dragging = false
    @GestureState private var pinching = false
    private enum Adjustment { case brightness, volume, ignored }
    @State private var adjustment: Adjustment?

    var body: some View {
        Color.clear
            .contentShape(RoundedRectangle(cornerRadius: 14))
            .simultaneousGesture(drag)
            .highPriorityGesture(pinch)
            .onChange(of: dragging) { _, active in
                if !active { endDrag() }
            }
            .onChange(of: pinching) { _, active in
                if active {
                    endDrag()
                } else {
                    player.endVideoZoom()
                }
            }
            .onDisappear {
                endDrag()
                player.endVideoZoom()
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
                let dy = Double(value.translation.height)
                if adjustment == nil {
                    let x = Double(value.startLocation.x)
                    let width = Double(size.width)
                    let dx = Double(value.translation.width)
                    if PlaybackState.brightnessDragQualifies(startX: x, width: width, translationX: dx, translationY: dy) {
                        adjustment = .brightness
                    } else if PlaybackState.volumeDragQualifies(startX: x, width: width, translationX: dx, translationY: dy) {
                        adjustment = .volume
                    } else {
                        adjustment = .ignored
                    }
                }
                switch adjustment {
                case .brightness:
                    player.applyBrightnessDrag(gateActive: true, translationY: dy, containerHeight: Double(size.height))
                case .volume:
                    player.applyVolumeDrag(gateActive: true, translationY: dy, containerHeight: Double(size.height))
                case .ignored, nil:
                    break
                }
            }
    }

    private func endDrag() {
        adjustment = nil
        player.endBrightnessDrag()
        player.endVolumeDrag()
    }
}
