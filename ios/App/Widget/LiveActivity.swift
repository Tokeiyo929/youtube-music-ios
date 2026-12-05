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
                .activitySystemLeadingIcon("waveform")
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
                    ActivityProgress(state: context.state)
                }
            } compactLeading: {
                Image(systemName: "waveform")
                    .foregroundStyle(Color(red: 0.95, green: 0.25, blue: 0.30))
            } compactTrailing: {
                // 只做状态指示不做按钮: 锁屏顶部与耳机端已有系统播放控制,
                // activity 内的 AppIntent 按钮是后续增强。
                Image(systemName: context.state.rate > 0 ? "pause.fill" : "play.fill")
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
            if state.rate > 0 {
                let start = state.rateStart.addingTimeInterval(-state.elapsed)
                ProgressView(timerInterval: start...start.addingTimeInterval(max(state.duration, 1)), countsDown: false)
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
            ActivityProgress(state: state)
        }
        .padding(4)
    }
}
