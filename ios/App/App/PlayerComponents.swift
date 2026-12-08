import SwiftUI
import UIKit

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

/// The progress bar (Apple Music's scrubber): dragging previews the target
/// time without firing seeks — the old live binding hammered the CDN with a
/// stream request per pixel — and the seek commits on release, with the
/// preview time in a capsule under the thumb. Shared by the player page and
/// the fullscreen video; the model arrives as a plain property because
/// @Observable environment propagation into presentations has burned this
/// app before (VideoFullscreenView injects the same way).
struct ScrubSlider: View {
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
