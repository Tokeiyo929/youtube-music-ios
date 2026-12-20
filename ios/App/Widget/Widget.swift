import SwiftUI
import WidgetKit

/// 桌面小组件 (YTM's home-screen widget): 三个静态入口——点封面回主
/// 界面, 队列/搜索直达对应 sheet。没有 App Group 可用, 跨进程只有
/// widgetURL 一条路, 所以做成入口组而不是正在播放卡片; 路由由主 App
/// 的 onOpenURL 解析 host 分流。feat 118 补锁屏 accessory 两族, 走
/// 同一入口组。
struct WidgetEntry: TimelineEntry {
    let date: Date
}

struct WidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> WidgetEntry { WidgetEntry(date: Date()) }

    func getSnapshot(in context: Context, completion: @escaping (WidgetEntry) -> Void) {
        completion(WidgetEntry(date: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<WidgetEntry>) -> Void) {
        completion(Timeline(entries: [WidgetEntry(date: Date())], policy: .never))
    }
}

/// Entry rows share one pill style: full-width tappable, semibold label
/// plus its system glyph, translucent card on the dark tile.
private struct WidgetLink: View {
    let title: String
    let icon: String
    let destination: String

    var body: some View {
        Link(destination: URL(string: destination)!) {
            Label(title, systemImage: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 40)
                .background(RoundedRectangle(cornerRadius: 10).fill(.white.opacity(0.12)))
        }
    }
}

struct WidgetRootView: View {
    @Environment(\.widgetFamily) private var family
    var entry: WidgetProvider.Entry

    var body: some View {
        if family == .accessoryCircular {
            // feat 118 锁屏: the circular lock-screen slot is one glyph —
            // the whole face is the tap target back to the now-playing
            // home (same youtubemusic://open parse surface, no new router).
            Link(destination: URL(string: "youtubemusic://open")!) {
                Image(systemName: "play.circle.fill")
                    .font(.system(size: 28, weight: .semibold))
            }
            .containerBackground(for: .widget) { Color.clear }
        } else if family == .accessoryRectangular {
            // The rectangular slot carries a two-line face: the bold title
            // is the whole tap target; the caption names the destination.
            VStack(alignment: .leading, spacing: 2) {
                Link(destination: URL(string: "youtubemusic://open")!) {
                    Label("正在播放", systemImage: "play.circle.fill")
                        .font(.system(size: 13, weight: .bold))
                }
                Text("打开播放页 · 队列 · 搜索")
                    .font(.system(size: 10, weight: .regular))
                    .opacity(0.65)
            }
            .containerBackground(for: .widget) { Color.clear }
        } else if family == .systemSmall {
            // Small tiles get one big entry: the widget's whole face
            // returns to the now-playing home.
            Link(destination: URL(string: "youtubemusic://open")!) {
                Label("正在播放", systemImage: "play.circle.fill")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 60)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color(red: 0.80, green: 0.11, blue: 0.15)))
            }
            .containerBackground(for: .widget) { Color(red: 0.08, green: 0.08, blue: 0.10) }
        } else if family == .systemLarge {
            // feat 116 大尺寸: the medium's three-row face grows one
            // catalog row — liked rides the same host parse surface
            // (youtubemusic://liked), so the large tile is the medium
            // plus rows, never a second router.
            VStack(alignment: .leading, spacing: 12) {
                Link(destination: URL(string: "youtubemusic://open")!) {
                    Label("正在播放", systemImage: "play.circle.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color(red: 0.80, green: 0.11, blue: 0.15)))
                }
                WidgetLink(title: "播放队列", icon: "list.bullet", destination: "youtubemusic://queue")
                WidgetLink(title: "搜索", icon: "magnifyingglass", destination: "youtubemusic://search")
                WidgetLink(title: "喜欢的歌曲", icon: "heart.fill", destination: "youtubemusic://liked")
            }
            .containerBackground(for: .widget) { Color(red: 0.08, green: 0.08, blue: 0.10) }
        } else {
            VStack(alignment: .leading, spacing: 14) {
                Link(destination: URL(string: "youtubemusic://open")!) {
                    Label("正在播放", systemImage: "play.circle.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color(red: 0.80, green: 0.11, blue: 0.15)))
                }
                WidgetLink(title: "播放队列", icon: "list.bullet", destination: "youtubemusic://queue")
                WidgetLink(title: "搜索", icon: "magnifyingglass", destination: "youtubemusic://search")
            }
            .containerBackground(for: .widget) { Color(red: 0.08, green: 0.08, blue: 0.10) }
        }
    }
}

struct QuickPlayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "QuickPlayWidget", provider: WidgetProvider()) { entry in
            WidgetRootView(entry: entry)
        }
        .configurationDisplayName("快捷播放")
        .description("直达正在播放、播放队列、搜索与曲库收藏")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge,
                            .accessoryCircular, .accessoryRectangular])
    }
}

/// 播放控制面板 (YTM's media controls widget): 上一首/播放暂停/下一首
/// 三个 transport 按钮加点赞 (feat 329, 与控制中心控件同词)。feat 121 交互化——按钮从 youtubemusic://command
/// 的 Link 换成 AudioPlaybackIntent 的真 Button: 点击在 App 进程内后台
/// 执行, 不再前台化; 命令走 ActivityCommandBus 同一条线串, 与 Live
/// Activity 播控按钮 (feat 120) 共面。没有 App Group 可用, 按钮不知道
/// 当前是否在播, 中键固定 playpause 双态字形由 App 自行判定 (与系统
/// 媒体遥控的合一切换同形)。
private struct WidgetCommandButton: View {
    let icon: String
    let command: String

    var body: some View {
        Button(intent: PlaybackControlIntent(command: command)) {
            Image(systemName: icon)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(RoundedRectangle(cornerRadius: 12).fill(.white.opacity(0.12)))
        }
        .buttonStyle(.plain)
    }
}

struct PlaybackControlWidgetRootView: View {
    var entry: WidgetProvider.Entry

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("播放控制", systemImage: "waveform")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.white.opacity(0.75))
            HStack(spacing: 10) {
                WidgetCommandButton(icon: "backward.fill", command: "prev")
                WidgetCommandButton(icon: "playpause.fill", command: "playPause")
                WidgetCommandButton(icon: "forward.fill", command: "next")
                WidgetCommandButton(icon: "heart.fill", command: "like")
            }
        }
        .containerBackground(for: .widget) { Color(red: 0.08, green: 0.08, blue: 0.10) }
    }
}

struct PlaybackControlWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "PlaybackControlWidget", provider: WidgetProvider()) { entry in
            PlaybackControlWidgetRootView(entry: entry)
        }
        .configurationDisplayName("播放控制")
        .description("上一首、播放暂停、下一首与点赞直达控制")
        .supportedFamilies([.systemMedium])
    }
}

/// feat 123 控制中心控件 (iOS 18 ControlWidget): 每个控件占一个控制中心
/// 槽位, 点击复用 PlaybackControlIntent——perform 在 App 进程内后台执行,
/// 与桌面播控 Widget (feat 121) 和锁屏卡片 (feat 120) 同一条 bus+route
/// 线, 冷启动也可靠。控件拿不到播放状态 (无 App Group, 与桌面 Widget
/// 同案), 字形固定 playpause/forward 双态形由 App 自行判定。deployment
/// target 17.0 不受阻: WidgetBundle body 用 if #available 门控注册
/// (Xcode 16 的 @WidgetBundleBuilder 支持 buildLimitedAvailability),
/// iOS 17 上走空分支自然忽略。
@available(iOS 18.0, *)
struct PlayPauseControlWidget: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "PlayPauseControlWidget") {
            ControlWidgetButton(action: PlaybackControlIntent(command: "playPause")) {
                Image(systemName: "playpause.fill")
            }
        }
        .displayName("播放暂停")
        .description("控制中心直达播放切换")
    }
}

@available(iOS 18.0, *)
struct NextTrackControlWidget: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "NextTrackControlWidget") {
            ControlWidgetButton(action: PlaybackControlIntent(command: "next")) {
                Image(systemName: "forward.fill")
            }
        }
        .displayName("下一首")
        .description("控制中心直达切歌")
    }
}

/// feat 329 控制中心点赞控件：同一 intent 补第三个命令面——"like" 经
/// ActivityCommand.route (feat 128 已钉) 折到 toggleLike, 语义是切换
/// (再点一次取消收藏, 与 Siri 收藏面同案), 控件不读播放状态 (无 App
/// Group, 同 PlayPause/NextTrack 案), 字形固定实心心。
@available(iOS 18.0, *)
struct LikeTrackControlWidget: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "LikeTrackControlWidget") {
            ControlWidgetButton(action: PlaybackControlIntent(command: "like")) {
                Image(systemName: "heart.fill")
            }
        }
        .displayName("点赞当前曲")
        .description("控制中心直达点赞当前播放曲")
    }
}

/// 一个 extension 只能有一个 @main 入口: bundle 把桌面小组件和
/// Live Activity 注册进同一个进程。body 的返回类型按 SDK 签名写
/// some Widget——@WidgetBundleBuilder 在此生成 bundle 内容。
@main
struct QuickPlayWidgetBundle: WidgetBundle {
    @WidgetBundleBuilder
    var body: some Widget {
        QuickPlayWidget()
        PlaybackControlWidget()
        PlaybackLiveActivity()
        if #available(iOS 18.0, *) {
            PlayPauseControlWidget()
            NextTrackControlWidget()
            LikeTrackControlWidget()
        }
    }
}
