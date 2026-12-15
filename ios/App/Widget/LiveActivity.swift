import SwiftUI
import ActivityKit
import WidgetKit

/// 锁屏/灵动岛正在播放卡片 (YTM's Live Activity)。进度条用
/// ProgressView(timerInterval:) 由系统按采样的 rateStart 走针, 所以
/// app 只在 play/pause/seek/换歌时推一次 update; 封面走 AsyncImage——
/// 跨进程传不了 UIImage。
struct PlaybackLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PlaybackActivityAttributes.self) { context in
            LockScreenPlaybackView(state: context.state)
                .activityBackgroundTint(Color(red: 0.08, green: 0.08, blue: 0.10))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    ActivityArtwork(state: context.state)
                        .frame(width: 44, height: 44)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.state.title)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(context.state.artist)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 10) {
                        ActivityProgress(state: context.state)
                        ActivityControls(state: context.state)
                    }
                }
            } compactLeading: {
                Image(systemName: "waveform")
                    .foregroundStyle(Color(red: 0.95, green: 0.25, blue: 0.30))
            } compactTrailing: {
                // 只做状态指示不做按钮: compact 槽太小, 播控按钮在锁屏卡
                // 与灵动岛展开区 (feat 120)。
                Image(systemName: context.state.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(.white)
            } minimal: {
                Image(systemName: "waveform")
                    .foregroundStyle(Color(red: 0.95, green: 0.25, blue: 0.30))
            }
        }
    }
}

private let islandTint = Color(red: 0.95, green: 0.25, blue: 0.30)

private struct ActivityArtwork: View {
    let state: PlaybackActivityAttributes.ContentState

    var body: some View {
        if let url = state.artworkURL {
            AsyncImage(url: url) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Rectangle().fill(.white.opacity(0.12))
            }
        } else {
            Rectangle().fill(islandTint.opacity(0.3))
        }
    }
}

/// 播放中让系统自己走针 (playStart…playStart+duration); 暂停时回退到
/// 静态 value, 避免停在错误的进度上。
private struct ActivityProgress: View {
    let state: PlaybackActivityAttributes.ContentState

    private var fraction: Double {
        guard state.duration > 0 else { return 0 }
        return min(max(state.elapsed / state.duration, 0), 1)
    }

    var body: some View {
        Group {
            if state.rate > 0, state.duration > 0 {
                let start = state.rateStart.addingTimeInterval(-state.elapsed / state.rate)
                let end = start.addingTimeInterval(state.duration / state.rate)
                ProgressView(timerInterval: start...end, countsDown: false)
            } else {
                ProgressView(value: fraction)
            }
        }
        .progressViewStyle(.linear)
        .tint(islandTint)
    }
}

private struct LockScreenPlaybackView: View {
    let state: PlaybackActivityAttributes.ContentState

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                ActivityArtwork(state: state)
                    .frame(width: 52, height: 52)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 3) {
                    Text(state.title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(state.artist)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    HStack(spacing: 4) {
                        Image(systemName: state.isVideo ? "play.tv" : "music.note")
                            .font(.system(size: 10))
                        Text(state.isVideo ? "视频" : "音频")
                            .font(.system(size: 10, weight: .medium))
                    }
                    .foregroundStyle(islandTint)
                }
                Spacer(minLength: 0)
            }
            // feat 180 锁屏歌词: the app pushes the current line on every
            // lyric change; absent/blank renders as no row, never a gap.
            // Plain lineLimit(1) truncation only — minimumScaleFactor drops
            // CJK glyphs entirely at these widths.
            if let lyric = state.lyricLine, !lyric.isEmpty {
                Text(lyric)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.78))
                    .italic()
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            ActivityProgress(state: state)
            ActivityControls(state: state)
        }
        .padding(4)
    }
}

/// feat 120 播控按钮 (YTM 锁屏卡片的播放/下一首): intent 面在
/// PlaybackControlIntent (双 target 编译), 点击经 AudioPlaybackIntent
/// 在 App 进程内执行——不前台化, 后台也能续播。命令走线串
/// "activity:<cmd>", App 侧 ActivityCommand.route 折叠。
private struct ActivityControls: View {
    let state: PlaybackActivityAttributes.ContentState

    var body: some View {
        HStack(spacing: 8) {
            Button(intent: PlaybackControlIntent(command: "playPause")) {
                Image(systemName: state.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(state.isPlaying ? "暂停" : "播放")
            Button(intent: PlaybackControlIntent(command: "next")) {
                Image(systemName: "forward.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("下一首")
            .disabled(!state.canSkipForward)
            .opacity(state.canSkipForward ? 1 : 0.4)
        }
        .foregroundStyle(.white)
        .buttonStyle(.plain)
    }
}
