import SwiftUI
import UIKit

private struct LyricLineRow: View {
    @Environment(MusicPlayerModel.self) private var player
    @ScaledMetric(relativeTo: .title2) private var fontScale: Double = 1
    let line: LyricLine
    let isActive: Bool
    let distance: Int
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
        VStack(alignment: .leading, spacing: 3) {
            lineText(size: isActive ? LyricScale.activeSize(for: scale) : LyricScale.restSize(for: scale))
            if let translated {
                Text(translated)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.55))
            }
        }
    }

    @ViewBuilder
    private func lineText(size: Double) -> some View {
        let font = Font.system(size: CGFloat(size * fontScale), weight: isActive ? .bold : .medium)
        if let sweepEnd, !reduceMotion {
            let length = line.text.count
            TimelineView(.animation(minimumInterval: 0.05, paused: !player.isPlaying || player.isBuffering)) { _ in
                let count = KaraokeSweep.highlightedCount(length: length, start: line.seconds,
                                                         end: sweepEnd, now: player.liveLyricSeconds)
                SweptLyric(text: line.text, count: count)
                    .equatable()
                    .font(font)
            }
        } else {
            Text(line.text)
                .font(font)
                .foregroundStyle(.white)
                .opacity(LyricScale.opacity(distance: distance))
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
    @AppStorage(LyricsTranslationPreference.storageKey) private var translationOn = true

    private var translationToggle: some View {
        Button {
            translationOn.toggle()
        } label: {
            Label("翻译", systemImage: translationOn ? "character.book.closed.fill" : "character.book.closed")
                .font(.caption.weight(.semibold))
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .tint(translationOn ? .white : Color.white.opacity(0.42))
        .accessibilityLabel(translationOn ? "关闭歌词翻译" : "开启歌词翻译")
    }

    private var translationBySeconds: [Double: String] {
        if player.subtitleDualAvailable {
            return player.subtitles.translations
        }
        return Dictionary(player.track.lyricsTranslation.map { ($0.seconds, $0.text) },
                          uniquingKeysWith: { first, _ in first })
    }

    var body: some View {
        let lines = player.lyricsFace
        let translations = translationOn ? translationBySeconds : [:]
        VStack(spacing: 0) {
            lyricToolbar
            if lines.isEmpty {
                lyricAvailability
            } else {
                LyricsTimeline(lines: lines, translations: translations)
                    .id(player.trackSelection)
                    .subtitleTranslation(player, enabled: translationOn)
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
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var isDragging = false
    @State private var previewing = false
    @State private var centeredLine: Int?

    // Keep delaying follow while a flick carries the list past new lines.
    private var previewAnchor: Int? {
        previewing && !isDragging ? (centeredLine ?? -1) : nil
    }

    let lines: [LyricLine]
    let translations: [Double: String]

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
                    .scrollTargetLayout()
                    .padding(.horizontal, 28)
                }
                .scrollPosition(id: $centeredLine, anchor: .center)
                .contentMargins(.vertical, geometry.size.height * 0.42, for: .scrollContent)
                .simultaneousGesture(
                    DragGesture(minimumDistance: 8)
                        .updating($isDragging) { value, dragging, _ in
                            if abs(value.translation.height) > abs(value.translation.width) { dragging = true }
                        }
                )
                .onChange(of: isDragging) { _, dragging in
                    if dragging { previewing = true }
                }
                .task(id: lines.first?.id) {
                    await Task.yield()
                    if !Task.isCancelled, !previewing { scrollToCurrent(proxy, animated: false) }
                }
                .task(id: previewAnchor) {
                    guard previewAnchor != nil else { return }
                    do { try await Task.sleep(for: .seconds(4)) } catch { return }
                    guard !Task.isCancelled, !isDragging else { return }
                    follow(proxy)
                }
                .onChange(of: activeIndex) { _, _ in recenterIfFollowing(proxy) }
                .onChange(of: translations.isEmpty) { _, _ in recenterIfFollowing(proxy) }
                .onChange(of: player.lyricScale) { _, _ in recenterIfFollowing(proxy) }
                .overlay(alignment: .bottom) {
                    if previewAnchor != nil {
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
        if !previewing && !isDragging { scrollToCurrent(proxy) }
    }

    private func lyricRow(_ proxy: ScrollViewProxy, index: Int, activeIndex: Int) -> LyricLineRow {
        LyricLineRow(
            line: lines[index],
            isActive: index == activeIndex,
            distance: abs(index - activeIndex),
            scale: player.lyricScale,
            translated: translations[lines[index].seconds],
            seek: {
                let previous = player.currentLyricIndex
                player.seek(to: lines[index].seconds)
                previewing = false
                if player.currentLyricIndex == previous { scrollToCurrent(proxy) }
            },
            sweepEnd: index == activeIndex ? KaraokeSweep.lineEnd(in: lines, at: index) : nil
        )
    }

    private func follow(_ proxy: ScrollViewProxy) {
        previewing = false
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
