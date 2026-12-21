import SwiftUI
import UIKit

private struct LyricLineRow: View {
    @Environment(MusicPlayerModel.self) private var player
    @ScaledMetric(relativeTo: .title2) private var fontScale: Double = 1
    let line: LyricLine
    let isActive: Bool
    let distance: Int
    let immersive: Bool
    let scale: Double
    let translated: String?
    let seek: () -> Void
    let sweepEnd: Double?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: seek) {
            content
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isActive ? .isSelected : [])
        .accessibilityHint("跳到这一句")
        .contextMenu {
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
                lineText(size: size)
                if let translated {
                    Text(translated)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white.opacity(0.55))
                }
            }
        }
    }

    @ViewBuilder
    private func lineText(size: Double) -> some View {
        let font = Font.system(size: CGFloat(size * fontScale), weight: isActive ? .bold : .medium)
        if let sweepEnd, !reduceMotion {
            TimelineView(.animation(minimumInterval: 0.05, paused: !player.isPlaying || player.isBuffering)) { _ in
                // feat 345: sweep 的 now 侧吃偏移 (行起点保持原始秒), 与
                // lyricIndex 的生效侧同源——同一时刻同一偏移语义。
                let count = KaraokeSweep.highlightedCount(text: line.text, start: line.seconds,
                                                         end: sweepEnd, now: player.liveLyricSeconds + player.lyricOffset)
                SweptLyric(text: line.text, count: count)
                    .equatable()
                    .font(font)
            }
        } else {
            Text(line.text)
                .font(font)
                .foregroundStyle(immersive ? .white : (isActive ? .white : PlayerStyle.muted))
                .opacity(immersive ? LyricScale.immersiveOpacity(distance: distance) : 1)
        }
    }
}

/// Keep line wrapping and accessibility identical throughout the sweep.
private struct SweptLyric: View, Equatable {
    let text: String
    let count: Int

    var body: some View {
        Text(highlighted)
            .foregroundStyle(.white.opacity(0.55))
    }

    private var highlighted: AttributedString {
        var result = AttributedString(text)
        let end = result.characters.index(result.startIndex, offsetBy: count)
        result[result.startIndex..<end].foregroundColor = .white
        return result
    }
}

struct LyricsView: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    @State private var translationOn = LyricsTranslationPreference.isOn()

    /// 翻译开关 (YTM 的 lyrics translation toggle): 本曲无翻译数据时整颗
    /// 不渲染。样式沿用 bordered 胶囊,active 态同 controlButton
    /// (实白 vs 42% 白)。feat 210: CC 双语同颗开关——worker 歌词无翻译
    /// 而字幕轨承载歌词面且清单 ≥2 行时同样露面;打开时若对照行还没拉
    /// (加载时开关是关的)走一次补拉。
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

    /// feat 345 歌词偏移校准: 微调 per-track 显示时间轴 (±10s, 0.5s 步进)。
    /// 歌词比音频早出选「延后」(负偏移), 晚出选「提前」(正偏移); 行原始
    /// 时间戳不动, 译文表/点击跳行都不受影响。菜单展开态是 UIKit Menu
    /// 拍不到, 判据面走模型合同 (probe 直驱 calibrateLyricOffset)。
    private var offsetMenu: some View {
        Menu {
            Section("歌词偏移") {
                Button("歌词提前 0.5 秒") { player.calibrateLyricOffset(by: 0.5) }
                Button("歌词延后 0.5 秒") { player.calibrateLyricOffset(by: -0.5) }
                Button("重置歌词偏移", systemImage: "arrow.counterclockwise") {
                    player.resetLyricOffset()
                }
                .disabled(player.lyricOffset == 0)
            }
        } label: {
            Label(offsetMenuLabel, systemImage: "metronome")
                .font(.caption.weight(.semibold))
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .tint(player.lyricOffset == 0 ? Color.white.opacity(0.42) : .white)
        .accessibilityLabel("歌词偏移校准")
    }

    /// 菜单门面现值: 0 → 「偏移」, 非零带符号 (正=提前、负=延后)。
    private var offsetMenuLabel: String {
        guard player.lyricOffset != 0 else { return "偏移" }
        return String(format: "偏移 %+.1fs", player.lyricOffset)
    }

    /// 译文按原文行的时间戳索引:渲染时逐行查表,某行没有对应译文
    /// (远端曲目/部分行缺译)就只渲染原文。feat 210: 歌词面由 CC 字幕
    /// 承载(track 无 worker 歌词)时改查对照轨行——两轨时间戳已在
    /// Model 加载时吸附到主轨,同一张表直接命中。
    private var translationBySeconds: [Double: String] {
        if player.subtitleDualAvailable {
            return player.subtitles.translations
        }
        return Dictionary(player.track.lyricsTranslation.map { ($0.seconds, $0.text) },
                          uniquingKeysWith: { first, _ in first })
    }

    var body: some View {
        @Bindable var player = player
        let lines = player.lyricsFace
        let translations = translationOn ? translationBySeconds : [:]
        VStack(spacing: 0) {
            lyricToolbar
            if lines.isEmpty {
                lyricAvailability
            } else {
                LyricsTimeline(lines: lines, translations: translations, immersive: true)
                    .id(player.trackSelection)
                    .task(id: translationOn && player.subtitleDualAvailable ? player.subtitles.revision : nil) {
                        guard translationOn, player.subtitleDualAvailable else { return }
                        await player.loadSubtitleTranslationIfNeeded()
                    }
            }
        }
        .foregroundStyle(.white)
        .background((player.themeColor ?? PlayerStyle.background).ignoresSafeArea())
        #if DEBUG
        .onAppear {
            player.note("lyrics view appeared")
        }
        #endif
    }

    @ViewBuilder
    private var lyricAvailability: some View {
        Group {
            switch player.subtitles.state {
            case .idle where player.shouldLoadSubtitles, .loading:
                ProgressView("正在加载歌词")
            case .requiresLogin, .failed:
                let needsLogin = player.subtitles.state == .requiresLogin
                ContentUnavailableView {
                    if needsLogin {
                        Label("这首歌的字幕需要登录", systemImage: "person.crop.circle")
                    } else {
                        Label("歌词加载失败", systemImage: "exclamationmark.triangle")
                    }
                } description: {
                    if needsLogin { Text(PlaybackState.biliLoginHint) }
                } actions: {
                    Button("重试") { Task { await player.loadSubtitlesIfNeeded() } }
                }
            default:
                ContentUnavailableView("暂无歌词", systemImage: "text.quote")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var lyricToolbar: some View {
        HStack(spacing: 8) {
            Spacer()
            if !player.lyricsFace.isEmpty {
                offsetMenu
            }
            if !player.lyricsFace.isEmpty,
               (!player.track.lyricsTranslation.isEmpty || player.subtitleDualAvailable) {
                translationToggle
            }
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("关闭歌词")
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }
}

private struct LyricsTimeline: View {
    private enum FollowState: Equatable {
        case following, dragging, preview(UUID)
    }

    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var isDragging = false
    @State private var followState = FollowState.following

    let lines: [LyricLine]
    let translations: [Double: String]
    let immersive: Bool

    var body: some View {
        let activeIndex = player.currentLyricIndex
        GeometryReader { geometry in
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 22) {
                        ForEach(lines.indices, id: \.self) { index in
                            lyricRow(proxy, index: index, activeIndex: activeIndex)
                        }
                    }
                    .padding(.horizontal, 28)
                }
                .contentMargins(.vertical, geometry.size.height * 0.42, for: .scrollContent)
                .simultaneousGesture(
                    DragGesture(minimumDistance: 8)
                        .updating($isDragging) { value, dragging, _ in
                            if abs(value.translation.height) > abs(value.translation.width) { dragging = true }
                        }
                )
                .onChange(of: isDragging) { _, dragging in
                    if dragging {
                        followState = .dragging
                    } else if followState == .dragging {
                        followState = .preview(UUID())
                    }
                }
                .task(id: lines.first?.id) {
                    await Task.yield()
                    if !Task.isCancelled, followState == .following { scrollToCurrent(proxy, animated: false) }
                }
                .task(id: followState) {
                    guard case .preview = followState else { return }
                    do { try await Task.sleep(for: .seconds(4)) } catch { return }
                    guard !Task.isCancelled, !isDragging else { return }
                    follow(proxy)
                }
                .onChange(of: activeIndex) { _, _ in recenterIfFollowing(proxy) }
                .onChange(of: immersive) { _, _ in recenterIfFollowing(proxy) }
                .onChange(of: translations.isEmpty) { _, _ in recenterIfFollowing(proxy) }
                .onChange(of: player.lyricScale) { _, _ in recenterIfFollowing(proxy) }
                .overlay(alignment: .bottom) {
                    if case .preview = followState {
                        Button {
                            follow(proxy)
                        } label: {
                            Label("回到当前歌词", systemImage: "scope")
                                .font(.callout.weight(.semibold))
                                .frame(minHeight: 44)
                        }
                        .buttonStyle(.borderedProminent)
                        .buttonBorderShape(.capsule)
                        .tint(.white.opacity(0.2))
                        .padding(.bottom, 8)
                    }
                }
            }
        }
    }

    private func recenterIfFollowing(_ proxy: ScrollViewProxy) {
        if followState == .following && !isDragging { scrollToCurrent(proxy) }
    }

    private func lyricRow(_ proxy: ScrollViewProxy, index: Int, activeIndex: Int) -> LyricLineRow {
        LyricLineRow(
            line: lines[index],
            isActive: index == activeIndex,
            distance: immersive ? abs(index - activeIndex) : 0,
            immersive: immersive,
            scale: player.lyricScale,
            translated: translations[lines[index].seconds],
            seek: {
                let previous = player.currentLyricIndex
                player.seekToLyric(seconds: lines[index].seconds)
                followState = .following
                if player.currentLyricIndex == previous { scrollToCurrent(proxy) }
            },
            sweepEnd: immersive && index == activeIndex ? KaraokeSweep.lineEnd(in: lines, at: index) : nil
        )
    }

    private func follow(_ proxy: ScrollViewProxy) {
        followState = .following
        scrollToCurrent(proxy)
    }

    private func scrollToCurrent(_ proxy: ScrollViewProxy, animated: Bool = true) {
        let index = max(0, player.currentLyricIndex)
        guard lines.indices.contains(index) else { return }
        withAnimation(animated && !reduceMotion ? .easeInOut(duration: 0.25) : nil) {
            proxy.scrollTo(index, anchor: .center)
        }
    }
}
