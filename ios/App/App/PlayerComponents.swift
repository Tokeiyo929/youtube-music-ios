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

/// Previews the drag locally and seeks on release.
struct ScrubSlider: View {
    let model: MusicPlayerModel
    var showsTimeLabels = false
    var onScrubbingChanged: ((Bool) -> Void)?
    @GestureState private var preview: Double? = nil

    var body: some View {
        VStack(spacing: 0) {
            slider
            if showsTimeLabels {
                HStack {
                    Text(PlaybackState.clockText((preview ?? model.progress) * model.duration))
                    Spacer()
                    Text(PlaybackState.clockText(model.duration))
                }
                .font(.caption2.monospacedDigit())
                .foregroundStyle(PlayerStyle.muted)
                .accessibilityHidden(true)
            }
        }
        .onChange(of: preview != nil) { _, scrubbing in onScrubbingChanged?(scrubbing) }
        .onDisappear { onScrubbingChanged?(false) }
    }

    private var slider: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let fraction = preview ?? model.progress
            let buffered = min(max(model.bufferedProgress, 0), 1)
            let selection = model.trackSelection
            let mode = model.mode
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.3)).frame(height: 3)
                Capsule().fill(.white.opacity(0.45)).frame(width: buffered * width, height: 3)
                Capsule().fill(.white).frame(width: fraction * width, height: 3)
                Circle().fill(.white).frame(width: 12, height: 12)
                    .offset(x: fraction * width - 6)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .updating($preview) { value, preview, _ in
                        guard width > 0 else { return }
                        preview = min(max(value.location.x / width, 0), 1)
                    }
                    .onEnded { value in
                        guard width > 0, selection == model.trackSelection, mode == model.mode else { return }
                        model.seek(min(max(value.location.x / width, 0), 1))
                    }
            )
            .id(selection)
            .overlay(alignment: .bottom) {
                if let preview, !showsTimeLabels {
                    Text(PlaybackState.clockText(preview * model.duration))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.9))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(.black.opacity(0.55), in: Capsule())
                        .offset(y: 16)
                        .allowsHitTesting(false)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("播放进度")
            .accessibilityValue(PlaybackState.clockText(fraction * model.duration))
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: model.seekRelative(10)
                case .decrement: model.seekRelative(-10)
                @unknown default: break
                }
            }
        }
        .frame(height: 32)
    }
}

struct MiniPlayerBar: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.colorScheme) private var colorScheme
    var allowsSwipeToOpen = true
    let openPlayer: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button(action: openPlayer) {
                HStack(spacing: 12) {
                    AsyncImage(url: player.track.artworkURL) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        Color.gray.opacity(0.3)
                    }
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 4))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(player.displayName(for: player.track.bvid, fallback: player.track.title))
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                        Text(player.track.artist)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("打开播放器")

            Button(action: player.togglePlayback) {
                Group {
                    if player.isBuffering {
                        ProgressView()
                    } else {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 18))
                    }
                }
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(player.isPlaying ? "暂停" : "播放")
            .accessibilityValue(player.isBuffering ? "缓冲中" : "")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) { MiniPlayerProgress() }
        .simultaneousGesture(
            DragGesture(minimumDistance: 22).onEnded { value in
                guard allowsSwipeToOpen, value.translation.height < -32,
                      -value.translation.height > abs(value.translation.width) else { return }
                openPlayer()
            }
        )
        .background(colorScheme == .dark
                    ? Color(red: 0.11, green: 0.11, blue: 0.12)
                    : Color(.secondarySystemBackground))
    }
}

private struct MiniPlayerProgress: View {
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        GeometryReader { proxy in
            Rectangle()
                .fill(Color.primary.opacity(0.38))
                .frame(width: proxy.size.width * player.progress)
        }
        .frame(height: 2)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
