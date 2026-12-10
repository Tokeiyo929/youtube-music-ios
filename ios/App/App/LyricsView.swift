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
        Button {
            player.seekToLyric(seconds: line.seconds)
        } label: {
            content
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isActive ? .isSelected : [])
        .accessibilityHint("跳到这一句")
        .contextMenu {
            ShareLink(item: PlaybackState.lyricShareText(line: line.text, track: player.track.title, artist: player.track.artist, at: line.seconds)) {
                Label("分享歌词", systemImage: "square.and.arrow.up")
            }
            Button("复制歌词", systemImage: "doc.on.doc") { UIPasteboard.general.string = line.text }
        }
    }

    private var content: some View {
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
    }
}

struct LyricsView: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var isDraggingLyrics = false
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
        let lines = player.lyricsFace
        let translations = translationOn ? translationBySeconds : [:]
        VStack(spacing: 0) {
            lyricToolbar
            if lines.isEmpty {
                Text("暂无歌词")
                    .foregroundStyle(PlayerStyle.muted)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 22) {
                            ForEach(lines.indices, id: \.self) { index in
                                let line = lines[index]
                                LyricLineRow(
                                    line: line,
                                    isActive: index == player.currentLyricIndex,
                                    distance: abs(index - player.currentLyricIndex),
                                    immersive: immersive,
                                    scale: player.lyricScale,
                                    translated: translations[line.seconds]
                                )
                                .id(index)
                            }
                        }
                        .padding(.horizontal, 28)
                        .padding(.vertical, 20)
                    }
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 8)
                            .updating($isDraggingLyrics) { _, isDragging, _ in isDragging = true }
                    )
                    .onChange(of: isDraggingLyrics) { _, dragging in
                        if !dragging { lastUserScroll = .now }
                    }
                    .task(id: player.trackSelection) {
                        lastUserScroll = .distantPast
                        await Task.yield()
                        guard !Task.isCancelled, lines.indices.contains(player.currentLyricIndex) else { return }
                        proxy.scrollTo(player.currentLyricIndex, anchor: .center)
                    }
                    .onChange(of: player.currentLyricIndex) { _, index in
                        guard lines.indices.contains(index), !isDraggingLyrics,
                              Date().timeIntervalSince(lastUserScroll) > 3 else { return }
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                            proxy.scrollTo(index, anchor: .center)
                        }
                    }
                }
            }
        }
        .foregroundStyle(.white)
        .background((player.themeColor ?? PlayerStyle.background).ignoresSafeArea())
        #if DEBUG
        .onAppear {
            immersive = LyricScale.LyricsImmersiveSeed.consume()
            player.note("lyrics view appeared")
        }
        #endif
        .sheet(isPresented: $player.isLyricCardPresented) {
            LyricShareCardSheet(player: player)
        }
    }

    private var lyricToolbar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                if !immersive { Text("歌词").font(.title2.bold()) }
                Spacer()
                immersiveToggle
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("关闭歌词")
            }
            if !immersive, !player.lyricsFace.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        lyricCalibrationRow
                        if !player.track.lyricsTranslation.isEmpty { translationToggle }
                        lyricCardButton
                    }
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }
}
