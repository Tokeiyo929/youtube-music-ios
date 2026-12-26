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
        let text = LyricLine.displayText(line.text)
        let translation = translated.map(LyricLine.displayText) ?? ""
        Button(action: seek) {
            VStack(alignment: .leading, spacing: 6) {
                lineText(text)
                    .font(.system(size: LyricScale.fontSize(for: scale) * fontScale, weight: .semibold))
                    .lineSpacing(4)
                if !translation.isEmpty {
                    Text(translation)
                        .font(.system(size: LyricScale.translationSize(for: scale) * fontScale, weight: .medium))
                        .lineSpacing(3)
                        .foregroundStyle(.white.opacity(isActive ? 0.8 : LyricScale.opacity(distance: distance)))
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isActive ? .isSelected : [])
        .accessibilityHint("跳到这一句")
        .contextMenu {
            if !text.isEmpty {
                Button("复制歌词", systemImage: "doc.on.doc") { UIPasteboard.general.string = text }
            }
        }
    }

    @ViewBuilder
    private func lineText(_ text: String) -> some View {
        if text.isEmpty {
            Text("•••")
                .tracking(5)
                .foregroundStyle(.white.opacity(LyricScale.opacity(distance: distance)))
                .accessibilityLabel("间奏")
        } else if let sweepEnd, !reduceMotion, player.isPlaying, !player.isBuffering {
            let length = text.count
            TimelineView(.animation(minimumInterval: 0.05)) { _ in
                let count = KaraokeSweep.highlightedCount(length: length, start: line.seconds,
                                                         end: sweepEnd, now: player.liveLyricSeconds)
                SweptLyric(text: text, count: count).equatable()
            }
        } else {
            Text(text)
                .foregroundStyle(.white.opacity(LyricScale.opacity(distance: distance)))
        }
    }
}

/// Keep line wrapping and accessibility identical throughout the sweep.
private struct SweptLyric: View, Equatable {
    let text: String
    let count: Int

    var body: some View {
        Text(highlighted)
            .foregroundStyle(.white.opacity(0.74))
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

    @Environment(\.verticalSizeClass) private var verticalSizeClass

    private var translationToggle: some View {
        Button {
            translationOn.toggle()
        } label: {
            Text("译")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(translationOn ? player.themeColor : .white)
                .frame(width: 30, height: 30)
                .background(translationOn ? Color.white : PlayerStyle.surface, in: Circle())
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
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
            if verticalSizeClass != .compact {
                ScrubSlider(model: player, showsPlaybackButton: true)
                    .padding(.horizontal, 28)
                    .padding(.bottom, 8)
            }
        }
        .foregroundStyle(.white)
        .background {
            LinearGradient(colors: [player.themeColor, Color(white: 0.055)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .overlay(alignment: .top) {
                    if let color = player.artworkColor {
                        LinearGradient(colors: [color.color.opacity(0.22), .clear],
                                       startPoint: .top, endPoint: .center)
                    }
                }
                .ignoresSafeArea()
        }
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
        HStack(spacing: 4) {
            CachedArtwork(url: player.track.artworkURL) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                PlayerStyle.surface.overlay { Image(systemName: "waveform") }
            }
            .frame(width: 44, height: 44)
            .clipShape(RoundedRectangle(cornerRadius: 9))
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(player.track.title)
                    .font(.subheadline.weight(.semibold))
                Text(player.track.artist)
                    .font(.caption)
                    .foregroundStyle(PlayerStyle.muted)
            }
            .lineLimit(1)
            .padding(.leading, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            if !player.lyricsFace.isEmpty,
               (!player.track.lyricsTranslation.isEmpty || player.subtitleDualAvailable) {
                translationToggle
            }
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.headline)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("关闭歌词")
        }
        .buttonStyle(.plain)
        .padding(.leading, 28)
        .padding(.trailing, 16)
        .padding(.vertical, 16)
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
        let activeIndex = max(0, player.currentLyricIndex)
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
                .scrollIndicators(.hidden)
                .contentMargins(.top, geometry.size.height * 0.10, for: .scrollContent)
                .contentMargins(.bottom, geometry.size.height * 0.60, for: .scrollContent)
                .mask {
                    LinearGradient(stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .black, location: 0.07),
                        .init(color: .black, location: 0.88),
                        .init(color: .clear, location: 1)
                    ], startPoint: .top, endPoint: .bottom)
                }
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
            proxy.scrollTo(index, anchor: UnitPoint(x: 0.5, y: 0.38))
        }
    }
}

private extension View {
    @MainActor
    func subtitleTranslation(_ player: MusicPlayerModel, enabled: Bool) -> some View {
        let revision = enabled && player.subtitleDualAvailable ? player.subtitles.revision : nil
        return task(id: revision) {
            if revision != nil { await player.loadSubtitleTranslationIfNeeded() }
        }
    }
}
