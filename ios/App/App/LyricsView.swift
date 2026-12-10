import SwiftUI
import UIKit

/// One lyric line's full render for both modes: the plain sheet keeps the
/// timestamp column at the sheet's base sizes; the immersive mode (YTM's
/// immersive lyrics) drops the timestamp, lifts the active line past the
/// largest font step, and fades lines by their distance from the playhead.
/// Extracted as its own struct so neither the sheet body nor the ForEach
/// closure carries inline conditional view logic (the type-check cliff
/// contract).
private struct LyricLineRow: View {
    @Environment(MusicPlayerModel.self) private var player
    let line: LyricLine
    let isActive: Bool
    let distance: Int
    let immersive: Bool
    let scale: Double
    let translated: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: immersive ? 0 : 16) {
            if !immersive {
                Text(line.time)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(PlayerStyle.muted)
                    .frame(width: 38, alignment: .leading)
            }
            VStack(alignment: .leading, spacing: 3) {
                let size = immersive
                    ? (isActive ? LyricScale.immersiveActiveSize(for: scale) : LyricScale.immersiveRestSize(for: scale))
                    : (isActive ? LyricScale.activeSize(for: scale) : LyricScale.restSize(for: scale))
                Text(line.text)
                    .font(.system(size: CGFloat(size), weight: isActive ? .bold : .medium))
                    .foregroundStyle(immersive ? .white : (isActive ? .white : PlayerStyle.muted))
                    .opacity(immersive ? LyricScale.immersiveOpacity(distance: distance) : 1)
                if let translated {
                    Text(translated)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white.opacity(0.55))
                }
            }
        }
        // Tap a line to jump there (YTM lyrics); the currentLyricIndex
        // change drives the auto-scroll. Long-press opens YTM's line share
        // card: the quoted line plus where in the song it lands.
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
    }
}

struct LyricsView: View {
    @Environment(MusicPlayerModel.self) private var player
    /// YTMD's pause-on-manual-scroll (docs/player-architecture.md): a drag
    /// within the resume window suppresses the auto-center so reading isn't
    /// yanked back to the active line.
    @State private var lastUserScroll = Date.distantPast

    /// 翻译显隐,初值读持久开关;切换时先写 UserDefaults 再同步内存,
    /// 重启后偏好不丢。
    @State private var translationOn = LyricsTranslationPreference.isOn()

    /// 沉浸歌词 (YouTube Music's immersive lyrics): 会话态开关,不持久化——
    /// 和 YTM 一样进入下一曲/重开会退回普通模式。chrome 隐去、活动行放大、
    /// 远行渐隐 (LyricScale.immersive* 的纯函数消费方)。
    @State private var immersive = false

    /// 沉浸开关,样式沿用校准/翻译行的 bordered 胶囊;沉浸中实白以保证在
    /// 纯歌词画面上仍可见可按。
    private var immersiveToggle: some View {
        Button {
            withAnimation { immersive.toggle() }
        } label: {
            Label(immersive ? "退出沉浸" : "沉浸",
                  systemImage: immersive ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                .font(.caption.weight(.semibold))
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .tint(immersive ? .white : Color.white.opacity(0.42))
        .accessibilityLabel(immersive ? "退出沉浸歌词" : "沉浸歌词")
    }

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

    /// 翻译开关 (YTM 的 lyrics translation toggle): 本曲无翻译数据时整颗
    /// 不渲染。样式沿用校准行的 bordered 胶囊,active 态同 controlButton
    /// (实白 vs 42% 白)。
    private var translationToggle: some View {
        Button {
            let next = !translationOn
            LyricsTranslationPreference.set(next)
            translationOn = next
        } label: {
            Label("翻译", systemImage: translationOn ? "character.book.closed.fill" : "character.book.closed")
                .font(.caption.weight(.semibold))
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .tint(translationOn ? .white : Color.white.opacity(0.42))
        .accessibilityLabel(translationOn ? "关闭歌词翻译" : "开启歌词翻译")
    }

    /// 歌词卡片分享入口 (YTM 的 share-lyrics): 本曲无歌词时整颗不渲染。
    /// 点开 LyricShareCardSheet, 以当前行窗口离屏渲染分享图。样式沿用
    /// 校准/翻译行的 bordered 胶囊。
    private var lyricCardButton: some View {
        Button {
            player.isLyricCardPresented = true
        } label: {
            Label("歌词卡片", systemImage: "text.quote")
                .font(.caption.weight(.semibold))
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .tint(.white)
        .accessibilityLabel("分享歌词卡片")
    }

    /// 译文按原文行的时间戳索引:渲染时逐行查表,某行没有对应译文
    /// (远端曲目/部分行缺译)就只渲染原文。
    private var translationBySeconds: [Double: String] {
        Dictionary(player.track.lyricsTranslation.map { ($0.seconds, $0.text) },
                   uniquingKeysWith: { first, _ in first })
    }

    var body: some View {
        @Bindable var player = player
        let translations = translationOn ? translationBySeconds : [:]
        ZStack {
            (player.themeColor ?? PlayerStyle.background).ignoresSafeArea()
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        if immersive {
                            // 沉浸态的顶行只留退出钮 (右上角);标题与校准/
                            // 翻译行全部隐去 (YTM 的 immersive lyrics)。
                            HStack { Spacer(); immersiveToggle }
                        } else {
                            Text("歌词").font(.title2.bold())
                            HStack {
                                lyricCalibrationRow
                                Spacer()
                                if !player.lyricsFace.isEmpty { lyricCardButton }
                                if !player.track.lyricsTranslation.isEmpty { translationToggle }
                                immersiveToggle
                            }
                        }
                        if player.lyricsFace.isEmpty {
                            Text("暂无歌词").foregroundStyle(PlayerStyle.muted)
                        }
                        // feat 100: 种子歌词空时回落 B站 CC 字幕行(lyricsFace),
                        // active-line 与行数组同源。
                        ForEach(Array(player.lyricsFace.enumerated()), id: \.element.id) { index, line in
                            LyricLineRow(
                                line: line,
                                isActive: index == player.currentLyricIndex,
                                distance: abs(index - player.currentLyricIndex),
                                immersive: immersive,
                                scale: player.lyricScale,
                                translated: translations[line.seconds])
                                .id(line.id)
                        }
                    }
                    .padding(28)
                }
                .simultaneousGesture(
                    DragGesture(minimumDistance: 8).onChanged { _ in lastUserScroll = Date() }
                )
                .onChange(of: player.currentLyricIndex) { _, index in
                    guard player.lyricsFace.indices.contains(index) else { return }
                    guard Date().timeIntervalSince(lastUserScroll) > 3 else { return }
                    withAnimation { proxy.scrollTo(player.lyricsFace[index].id, anchor: .center) }
                }.onAppear {
                // 22 的演练键在此消费即清：smoke probe 呈现前种入，正常
                // 打开键不存在读到 false——产品语义仍是会话态（重开退回
                // 普通模式），smoke 层唯一的受控入口。
                immersive = LyricScale.LyricsImmersiveSeed.consume()
                player.note("lyrics view appeared")
            } }
        }
        // 歌词卡片锚在本 LyricsView 的 ZStack 上 (sheet 叠 sheet 必须挂
        // 在被呈现层自身, 跨上下文唤起会静默失效——22/24 的同一铁律)。
        .sheet(isPresented: $player.isLyricCardPresented) {
            LyricShareCardSheet(player: player)
        }
    }
}
