import SwiftUI
import UIKit
import CoreImage
import CoreImage.CIFilterBuiltins

/// 封面的进程级内存图层：AsyncImage 没有任何内存缓存，每次重新出现都要
/// 走一遍异步加载跳变（URLCache 命中也一样），列表滚动时封面先灰后亮。
/// 这里按绝对 URL 字符串存解码好的 UIImage，命中即同步直出——无占位帧。
/// 磁盘/HTTP 层仍是 AppDelegate init 里扩容的 URLCache.shared（B 站封面
/// CDN 回 max-age=1y 且 URL 稳定），这只消除内存命中外的那个异步跳变。
enum ArtworkMemoryCache {
    static let shared: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 256
        return cache
    }()
}

/// CachedArtwork / CachedArtworkPhase：AsyncImage 的封面专用替身，两个
/// struct 分担两种调用面（同名双 init 会让单闭包的 phase 调用被误绑到
/// content 形参，故不合并）。语义逐字对齐 AsyncImage：内存命中同步出图，
/// 未命中经 URLSession.shared 拉取（吃 URLCache 磁盘层），about:blank 等
/// 不可加载形状永久落占位，file:// 同步直读（烟测 fixture）。失败态用
/// .empty 表达（现网无 site 读 phase.error，行为等价）。
@MainActor
enum ArtworkImageLoader {
    static func phase(for url: URL?) async -> AsyncImagePhase {
        guard let url else { return .empty }
        let key = url.absoluteString as NSString
        if let hit = ArtworkMemoryCache.shared.object(forKey: key) {
            return .success(Image(uiImage: hit))
        }
        if url.isFileURL {
            if let local = UIImage(contentsOfFile: url.path) {
                ArtworkMemoryCache.shared.setObject(local, forKey: key)
                return .success(Image(uiImage: local))
            }
            return .empty
        }
        guard let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" else {
            return .empty
        }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            if let decoded = UIImage(data: data) {
                ArtworkMemoryCache.shared.setObject(decoded, forKey: key)
                return .success(Image(uiImage: decoded))
            }
        } catch {
            // 取消或网络失败保持 .empty——占位面与 AsyncImage 的失败面一致
        }
        return .empty
    }
}

/// AsyncImage(url:content:placeholder:) 的缓存替身——封面调用点
/// （两闭包形）的一字换名面。
struct CachedArtwork<Content: View, Placeholder: View>: View {
    private let url: URL?
    private let content: (Image) -> Content
    private let placeholder: () -> Placeholder
    @State private var phase: AsyncImagePhase = .empty

    init(url: URL?,
         @ViewBuilder content: @escaping (Image) -> Content,
         @ViewBuilder placeholder: @escaping () -> Placeholder) {
        self.url = url
        self.content = content
        self.placeholder = placeholder
    }

    var body: some View {
        Group {
            if let image = phase.image {
                content(image)
            } else {
                placeholder()
            }
        }
        .task(id: url) {
            phase = await ArtworkImageLoader.phase(for: url)
        }
    }
}

/// AsyncImage(url:content:) 的缓存替身——phase 形调用点的换名面。
/// 失败落 .empty（无 site 读 error），与 AsyncImage 现网行为等价。
struct CachedArtworkPhase<Content: View>: View {
    private let url: URL?
    private let render: (AsyncImagePhase) -> Content
    @State private var phase: AsyncImagePhase = .empty

    init(url: URL?, @ViewBuilder content: @escaping (AsyncImagePhase) -> Content) {
        self.url = url
        self.render = content
    }

    var body: some View {
        render(phase)
            .task(id: url) {
                phase = await ArtworkImageLoader.phase(for: url)
            }
    }
}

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

/// Only the selected row observes transport state. A pending lookup for
/// another row is owned by that row and does not change this indicator.
struct CurrentTrackIndicator: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if player.isResolveFailed {
                Image(systemName: "arrow.clockwise").accessibilityLabel("播放失败，点按重试")
            } else if player.isBuffering {
                ProgressView().controlSize(.small).accessibilityLabel("缓冲中")
            } else if !player.isPlaying {
                Image(systemName: "play.fill").accessibilityLabel("已暂停")
            } else if reduceMotion {
                Image(systemName: "speaker.wave.2.fill").accessibilityLabel("正在播放")
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 24)) { context in
                    let t = context.date.timeIntervalSinceReferenceDate
                    HStack(alignment: .bottom, spacing: 2) {
                        ForEach(0..<3, id: \.self) { i in
                            RoundedRectangle(cornerRadius: 1)
                                .frame(width: 3, height: 6 + 6 * abs(sin(t * 3 + Double(i) * 0.9)))
                        }
                    }
                    .frame(height: 14, alignment: .bottom)
                }
                .accessibilityLabel("正在播放")
            }
        }
        .font(.footnote)
        .frame(width: 20, height: 20)
    }
}

/// Previews the drag locally and seeks on release.
struct ScrubSlider: View {
    private struct ScrubContext: Hashable {
        let selection: UUID
        let mode: MusicPlayerModel.PlaybackMode
    }

    let model: MusicPlayerModel
    var touchHeight: CGFloat = 32
    var showsPlaybackButton = false
    var surfacePreview: Double?
    var onScrubbingChanged: ((Bool) -> Void)?
    @GestureState private var preview: Double? = nil

    private var fraction: Double {
        if let preview { return preview }
        if let surfacePreview, model.duration > 0 { return min(max(surfacePreview / model.duration, 0), 1) }
        return model.progress
    }

    var body: some View {
        VStack(spacing: 0) {
            slider
            HStack {
                Text(PlaybackState.clockText(fraction * model.duration))
                    .accessibilityHidden(true)
                Spacer()
                let remaining = model.showsRemainingClock
                let label = PlaybackState.scrubTailLabel(showsRemaining: remaining,
                                                         elapsed: fraction * model.duration, duration: model.duration)
                Button {
                    model.setRemainingClockShown(!remaining)
                } label: {
                    Text(label)
                        .frame(minWidth: 56, minHeight: showsPlaybackButton ? 44 : 32, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(remaining ? "剩余时间" : "总时长")
                .accessibilityValue(label)
                .accessibilityHint(remaining ? "切换为总时长" : "切换为剩余时间")
            }
            .font(showsPlaybackButton ? .caption.monospacedDigit() : .caption2.monospacedDigit())
            .foregroundStyle(PlayerStyle.muted)
            .overlay {
                if showsPlaybackButton {
                    PlaybackToggleButton(model: model, size: 44, iconSize: 18, tint: .white)
                }
            }
        }
        .onChange(of: preview != nil) { _, scrubbing in onScrubbingChanged?(scrubbing) }
        .onDisappear { onScrubbingChanged?(false) }
    }

    private var slider: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let buffered = model.bufferedProgress(at: fraction * model.duration)
            let context = ScrubContext(selection: model.trackSelection, mode: model.mode)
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
                        guard width > 0, model.duration > 0 else { return }
                        preview = min(max(value.location.x / width, 0), 1)
                    }
                    .onEnded { value in
                        guard width > 0, model.duration > 0,
                              context.selection == model.trackSelection, context.mode == model.mode else { return }
                        let fraction = min(max(value.location.x / width, 0), 1)
                        model.seek(to: fraction * model.duration)
                    }
            )
            .id(context)
            .disabled(model.duration == 0)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("播放进度")
            .accessibilityValue(PlaybackState.clockText(fraction * model.duration))
        }
        .frame(height: touchHeight)
    }
}

/// feat 122 触觉反馈 (YTM's tap feedback): transport 和喜欢动作用轻
/// impact，点赞确认用 notification success。挂在动作位而不是状态
/// 触发器上——状态 trigger 会把自然切歌也振成"用户按了"；模拟器上
/// 生成器自动 no-op，不影响 smoke。
enum Haptics {
    /// feat 167 开关门: 读与模型态同一存储, 关闭后所有动作位静默。
    static var isEnabled: Bool { LocalHapticsPrefStore.isOn() }

    static func tap() {
        guard isEnabled else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func success() {
        guard isEnabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}

struct PlaybackToggleButton: View {
    let model: MusicPlayerModel
    let size: CGFloat
    let iconSize: CGFloat
    var tint: Color = .primary
    var background: Color = .clear

    private var action: (symbol: String, label: String) {
        if model.isResolveFailed { return ("arrow.clockwise", "重新连接") }
        if model.queueEnded { return ("arrow.counterclockwise", "重新播放队列") }
        return model.isPlaying ? ("pause.fill", "暂停") : ("play.fill", "播放")
    }

    var body: some View {
        let action = action
        Button {
            Haptics.tap()
            model.togglePlayback()
        } label: {
            ZStack {
                Image(systemName: action.symbol)
                    .font(.system(size: iconSize, weight: .semibold))
                if model.isBuffering {
                    ProgressView()
                        .tint(tint)
                        .controlSize(.mini)
                        .offset(x: size * 0.32, y: -size * 0.32)
                }
            }
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(background, in: Circle())
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(action.label)
        .accessibilityValue(model.isBuffering ? "缓冲中" : "")
    }
}

struct PlayerToast: View {
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        if let message = player.appendToast {
            Text(message)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(.black.opacity(0.8), in: Capsule())
                .padding(.horizontal, PlayerStyle.sidePadding)
                .allowsHitTesting(false)
        }
    }
}

struct MiniPlayerBar: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.colorScheme) private var colorScheme
    let openPlayer: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button(action: openPlayer) {
                HStack(spacing: 12) {
                    CachedArtwork(url: player.track.artworkURL) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        Color.gray.opacity(0.3)
                    }
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 4))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(player.track.title)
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

            PlaybackToggleButton(model: player, size: 44, iconSize: 18)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) { MiniPlayerProgress() }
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

struct SleepTimerMenu: View {
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        let timer = player.sleepTimer
        Menu {
            ForEach(SleepTimer.choices, id: \.self) { minutes in
                Button("\(minutes) 分钟") { player.setSleepTimer(.minutes(minutes)) }
            }
            Button("播完本曲停止", systemImage: timer == .afterTrack ? "checkmark" : "stop.circle") {
                player.setSleepTimer(timer == .afterTrack ? .off : .afterTrack)
            }
            Button("播完队列停止", systemImage: timer == .afterQueue ? "checkmark" : "stop.circle") {
                player.setSleepTimer(timer == .afterQueue ? .off : .afterQueue)
            }
            if timer != .off {
                Button("关闭定时器") { player.setSleepTimer(.off) }
            }
        } label: {
            Label("睡眠定时器", systemImage: timer == .off ? "moon.zzz" : "moon.zzz.fill")
        }
    }
}

struct SleepTimerLabel: View {
    let timer: SleepTimer

    var body: some View {
        if let deadline = timer.deadline {
            let start = deadline.addingTimeInterval(-ceil(deadline.timeIntervalSinceNow / 60) * 60)
            TimelineView(.periodic(from: start, by: 60)) { context in
                label(at: context.date)
            }
        } else {
            label(at: .now)
        }
    }

    @ViewBuilder
    private func label(at date: Date) -> some View {
        if let caption = timer.caption(at: date) {
            Label(caption, systemImage: "moon.zzz")
                .labelStyle(.titleAndIcon)
                .accessibilityLabel("睡眠定时器已开启 " + caption)
        }
    }
}

struct PlayerPreferencesView: View {
    private enum Destination: String, Identifiable {
        case cache, recap

        var id: String { rawValue }
    }

    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    @State private var loudnessTarget = LocalLoudnessTargetStore.target()
    @State private var destination: Destination?

    var body: some View {
        NavigationStack {
            Form {
                playbackPreferences
                networkPreferences
                appearancePreferences
                historyPreferences
            }
            .sheet(item: $destination) { destination in
                switch destination {
                case .cache:
                    CacheView()
                        .overlay(alignment: .bottom) { PlayerToast().padding(.bottom, 12) }
                case .recap: RecapSheet()
                }
            }
            .navigationTitle("播放设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .appColorScheme()
    }

    private var playbackPreferences: some View {
        @Bindable var player = player
        return Section("播放") {
            Toggle("相关视频接续播放", isOn: Binding(
                get: { player.isRadioOn },
                set: { player.setRadio(on: $0) }
            ))
            Picker("曲间过渡", selection: $player.crossfadeSeconds) {
                ForEach(PlaybackState.crossfadeSpans, id: \.self) { span in
                    Text(PlaybackState.crossfadeLabel(span)).tag(span)
                }
            }
            Toggle("响度均衡", isOn: Binding(
                get: { player.isLoudnessNormalizationOn },
                set: { player.setLoudnessNormalization($0) }
            ))
            if player.isLoudnessNormalizationOn {
                Picker("目标响度", selection: $loudnessTarget) {
                    ForEach(LocalLoudnessTargetStore.choices, id: \.self) { target in
                        Text("\(Int(target)) LUFS").tag(target)
                    }
                }
                .onChange(of: loudnessTarget) { _, target in player.setLoudnessTarget(target) }
            }
            Toggle("跳过静音", isOn: Binding(
                get: { player.isSkipSilenceOn },
                set: { player.setSkipSilence($0) }
            ))
            Toggle("触感反馈", isOn: Binding(
                get: { player.isHapticsOn },
                set: { player.setHaptics($0) }
            ))
            Toggle("耳机回连自动播放", isOn: Binding(
                get: { player.isRouteResumeOn },
                set: { player.setRouteResume($0) }
            ))
            Toggle("断网恢复自动播放", isOn: Binding(
                get: { player.isNetworkResumeOn },
                set: { player.setNetworkResume($0) }
            ))
        }
    }

    private var networkPreferences: some View {
        @Bindable var player = player
        return Section("网络与离线") {
            Toggle("允许播放视频", isOn: Binding(
                get: { player.isVideoPlaybackOn },
                set: { player.setVideoPlayback($0) }
            ))
            Toggle("蜂窝网络仅播音频", isOn: $player.isDataSaverOn)
            // feat 243 低电量自动省流: 系统低电量与省流开关并联武装同一
            // 挂载门——只读行照真态, 不是开关 (状态由系统驱动)。
            LabeledContent("低电量自动省流", value: player.isLowPowerMode ? "开" : "关")
            Toggle("仅 Wi-Fi 预缓存", isOn: $player.isPrecacheWifiOnly)
            // feat 221 智能下载: 点赞把行排进离线暖身 (182 引擎), 关掉
            // 则点赞停在收藏域。
            Toggle("智能下载点赞歌曲", isOn: $player.isSmartDownloadsOn)
            // feat 305 下载完成通知: post 静态门读同一存储, 关闭即刻静默。
            Toggle("下载完成通知", isOn: Binding(
                get: { player.isDownloadNotifyOn },
                set: { player.setDownloadNotify($0) }
            ))
            LabeledContent("已缓存", value: StreamCache.formattedSize(player.cacheBytesUsed))
            Button("管理缓存") { destination = .cache }
        }
    }

    private var appearancePreferences: some View {
        Section("显示") {
            Toggle("字幕", isOn: Binding(
                get: { player.isSubtitlesOn },
                set: { player.setSubtitlesOn($0) }
            ))
            // feat 209: CC 字幕语言——清单 >1 行才露面(单语言视频没有
            // 选择可言); 空串 tag = 跟随默认(zh 族优先), 选择持久化进
            // LocalSubtitleLanguageStore 并强制重载清单重新挑选。
            if player.subtitles.languages.count > 1 {
                Picker("字幕语言", selection: Binding(
                    get: { player.subtitles.pickerLanguage },
                    set: { lan in Task { await player.setSubtitleLanguage(lan) } }
                )) {
                    Text("跟随默认").tag("")
                    ForEach(player.subtitles.languages) { row in
                        Text(row.lanDoc.isEmpty ? row.lan : row.lanDoc).tag(row.lan)
                    }
                }
            }
            // feat 180: 锁屏卡片显示当前歌词行(仅在换行时推送更新)。
            Toggle("锁屏歌词", isOn: Binding(
                get: { player.lockScreenLyricsOn },
                set: { player.setLockScreenLyrics($0) }
            ))
            // feat 182: 订阅的收藏夹进后台自动同步(≥6h 陈账才真跑,
            // 系统预算粗粒度不承诺时刻); 手动腿在歌单详情页。
            Toggle("收藏夹自动同步", isOn: Binding(
                get: { player.favSyncAutoOn },
                set: { player.setFavSyncAuto($0) }
            ))
            // feat 112: 账号页入口——置旗走独立 sheet(同 smoke probe 的
            // 呈现路径),不用 NavigationLink 嵌套栈。
            Button("账号") { player.isAccountPresented = true }
            // 片5: 关于页入口——同账号页的独立 sheet 旗,smoke probe
            // 走同一条呈现路径。
            Button("关于") { player.isAboutPresented = true }
            Picker("歌词字号", selection: Binding(
                get: { player.lyricScale },
                set: { player.setLyricScale($0) }
            )) {
                ForEach(LyricScale.steps, id: \.self) { scale in
                    Text(LyricScale.label(for: scale)).tag(scale)
                }
            }
            Picker("外观", selection: Binding(
                get: { player.appearance },
                set: { player.setAppearance($0) }
            )) {
                ForEach(LocalColorSchemeStore.Option.allCases, id: \.self) { option in
                    Text(option.label).tag(option)
                }
            }
        }
    }

    private var historyPreferences: some View {
        Section("播放记录") {
            // feat 286 清除播放历史二次确认: 菜单项只挂起闸, 真清理在
            // 确认键触发 (284 范式, 与曲库历史页菜单共用一把闸)。
            Button("清除最近播放", role: .destructive) { player.beginHistoryClear() }
            Button("查看我的回顾") { destination = .recap }
            LabeledContent("累计播放", value: "\(player.listenStatsTotal) 次")
            LabeledContent("最近 7 天收听", value: "\(player.listenStatsActiveDays(window: 7)) 天")
            ForEach(player.listenStatsTop, id: \.bvid) { entry in
                LabeledContent(player.historyTrack(bvid: entry.bvid)?.title ?? entry.bvid, value: "\(entry.count) 次")
            }
        }
        .confirmationDialog(
            Text(PlaybackState.HistoryClearPrompt.confirmTitle()),
            isPresented: Binding(
                get: { player.pendingHistoryClear },
                set: { if !$0 { player.cancelHistoryClear() } }
            ),
            titleVisibility: .visible
        ) {
            Button(role: .destructive) {
                player.confirmHistoryClear()
            } label: {
                Text(PlaybackState.HistoryClearPrompt.actionLabel())
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text(PlaybackState.HistoryClearPrompt.confirmMessage(count: player.recentBvids.count))
        }
    }
}

/// feat 112 (账号页): nav 端点的账户域二次消费——wbi key 腿在
/// BiliDirectClient.wbiKeyWithRefresh 已消费同一响应的 data 节点，这里
/// 把身份面展示出来。三形状优雅降级：已登录（头像+昵称+UID）、未登录
/// （引导粘贴 SESSDATA）、挑战或网络失败（可重试空态）。
struct AccountView: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    @State private var account: BiliNavAccount?
    @State private var loadFailed = false
    @State private var hasCredential = false
    @State private var confirmSignOut = false

    var body: some View {
        NavigationStack {
            Form {
            Section {
                if let account {
                    // feat 188: 过期与未登录在 nav 形状上同形,靠本地凭据
                    // 存在性区分(纯函数钉在 core)。hasCredential 在
                    // refresh() 时捕获,扫码确认后 onChange 重读自动翻面。
                    let verdict = BiliCredentialVerdict.verdict(
                        hasCredentials: hasCredential,
                        isLogin: account.isLogin)
                    if verdict == .ok {
                        HStack(spacing: 12) {
                            AsyncImage(url: account.faceURL) { image in
                                image.resizable().scaledToFill()
                            } placeholder: {
                                Color(uiColor: .tertiarySystemFill)
                            }
                            .frame(width: 52, height: 52)
                            .clipShape(Circle())
                            VStack(alignment: .leading, spacing: 4) {
                                Text(account.uname).font(.headline)
                                LabeledContent("UID", value: account.mid.map(String.init) ?? "—")
                            }
                        }
                    } else if verdict == .expired {
                        VStack(alignment: .leading, spacing: 6) {
                            Label("登录已过期", systemImage: "exclamationmark.circle")
                                .font(.headline)
                            Text("凭据可能已失效，登录后解锁的功能（CC 字幕/收藏/点赞）暂时不可用。")
                                .font(.footnote)
                                .foregroundStyle(Color.secondary)
                            Button {
                                player.isQRLoginPresented = true
                            } label: {
                                Label("扫码重新登录", systemImage: "qrcode")
                            }
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("未登录").font(.headline)
                            Text("扫码登录后解锁 CC 字幕、评论点赞与收藏。")
                                .font(.footnote)
                                .foregroundStyle(Color.secondary)
                        }
                    }
                } else if loadFailed {
                    ContentUnavailableView {
                        Label("查询失败", systemImage: "exclamationmark.triangle")
                    } description: {
                        Text("B 站拒绝了这次请求，稍后再试。")
                    } actions: {
                        Button("重试") { Task { await refresh() } }
                    }
                } else {
                    ProgressView()
                }
            }
            Section {
                Button {
                    Task { await refresh() }
                } label: {
                    Label("刷新身份", systemImage: "arrow.clockwise")
                }
                // feat 177: 人点入口和 smoke probe 走同一条旗驱动推进。
                Button {
                    player.isQRLoginPresented = true
                } label: {
                    Label("扫码登录", systemImage: "qrcode")
                }
                // feat 252: 退出登录——清两键+落旗 (装机种子门), 账号行由
                // refresh() 重读翻面。凭据不存在时按钮无意义, 不呈现。
                if hasCredential {
                    Button(role: .destructive) {
                        confirmSignOut = true
                    } label: {
                        Label("退出登录", systemImage: "rectangle.portrait.and.arrow.right")
                    }
                }
            } footer: {
                Text("未登录也能浏览，扫码登录后解锁 CC 字幕、评论点赞与收藏。")
            }
            }
            .navigationTitle("账号")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(isPresented: Binding(
                get: { player.isQRLoginPresented },
                set: { player.isQRLoginPresented = $0 }
            )) {
                BiliQRLoginView()
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        player.isAccountPresented = false
                        dismiss()
                    }
                }
            }
        }
        .task { if account == nil { await refresh() } }
        // 扫码登录确认后返回自动重读身份——不依赖用户记得点「刷新身份」。
        .onChange(of: player.isQRLoginPresented) { _, isPresented in
            if !isPresented { Task { await refresh() } }
        }
        // feat 252: 退出登录二次确认——清凭据不可逆, 走 destructive alert。
        .alert("退出登录？", isPresented: $confirmSignOut) {
            Button("退出登录", role: .destructive) {
                player.signOutBiliCredentials()
                Task { await refresh() }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将清除本机保存的 SESSDATA 与 bili_jct。登录后解锁的功能（CC 字幕、评论点赞、收藏）回到未登录形状。")
        }
    }

    private func refresh() async {
        // 凭据存在性与 nav 同拍捕获:扫码确认后 onChange 重读这里,
        // expired 行会自动翻回登录行,不依赖用户再点「刷新身份」。
        hasCredential = BiliSessdataKey.value() != nil
        do {
            account = try await BiliDirectClient.shared.navInfo()
            loadFailed = false
        } catch {
            loadFailed = true
        }
    }
}

/// feat 177 (扫码登录): passport 二维码登录面。generate 出真二维码
/// (CoreImage 现渲), 轮询腿每 2s 打 poll 端点: waiting/scanned 留在页
/// 面, expired 自动换码重生成, confirmed 停轮询并把登录成功落状态行
/// (凭据已在 qrPoll 落库, 返回账号页 onChange 自动重读身份)。全程
/// 免签名端点, 轮询是读操作, 无扫描就只是等待+失效重生成。
struct BiliQRLoginView: View {
    @Environment(MusicPlayerModel.self) private var player
    @State private var qrImage: UIImage?
    @State private var status = "正在获取二维码…"
    @State private var confirmed = false

    var body: some View {
        Form {
            Section {
                HStack {
                    Spacer()
                    if let qrImage {
                        Image(uiImage: qrImage)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 200, height: 200)
                            .accessibilityLabel("登录二维码")
                    } else {
                        ProgressView()
                            .frame(width: 200, height: 200)
                    }
                    Spacer()
                }
            } header: {
                Text("哔哩哔哩")
            } footer: {
                Text("用手机 B 站客户端扫码即可登录，凭据只保存在本机。二维码约 3 分钟失效，失效后会自动刷新。")
            }
            Section {
                LabeledContent("状态", value: status)
                if confirmed {
                    Button("返回账号页") { player.isQRLoginPresented = false }
                }
            }
        }
        .navigationTitle("扫码登录")
        .navigationBarTitleDisplayMode(.inline)
        .task { await runLoginLoop() }
    }

    /// generate→poll 循环。视图消失 (.task 取消) 即停; confirmed 后
    /// 停轮询留在成功面, 由用户返回。
    private func runLoginLoop() async {
        let client = BiliDirectClient.shared
        while !Task.isCancelled && !confirmed {
            let payload: BiliQRCodePayload
            do {
                payload = try await client.qrGenerate()
            } catch {
                status = "二维码获取失败，5 秒后重试…"
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                continue
            }
            qrImage = Self.makeQR(payload.qrURL)
            player.note("qr login generated img=\(qrImage != nil) urlch=\(payload.qrURL.count)")
            status = "等待扫描…"
            let key = payload.key
            while !Task.isCancelled && !confirmed {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                if Task.isCancelled || confirmed { break }
                do {
                    let state = try await client.qrPoll(key: key)
                    switch state.phase {
                    case .confirmed:
                        confirmed = true
                        status = "登录成功，返回账号页即可看到新身份。"
                    case .expired:
                        status = "二维码已失效，重新生成…"
                    case .scanned:
                        status = state.message.isEmpty ? "已扫描，请在手机上确认" : state.message
                    case .waiting:
                        status = "等待扫描…"
                    case .unknown(let m):
                        status = m.isEmpty ? "未知状态" : m
                    }
                    // expired 跳出内层去重生成, 其余状态继续转。
                    if state.phase == .expired { break }
                } catch {
                    status = "轮询失败，继续尝试…"
                }
            }
        }
    }

    /// CoreImage 现渲二维码: 按 200pt 目标整比放大出位图, 避免
    /// UIImage(ciImage:) 点尺寸漂移; 生成失败回 nil 走 ProgressView 面。
    static func makeQR(_ text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let base = filter.outputImage, !base.extent.isEmpty else { return nil }
        let scale = 200.0 / base.extent.width
        let scaled = base.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        guard let cg = CIContext().createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}

/// 片5 (关于页): PlayerSheet.about 的内容面——版本行 + 数据来源说明。
/// 自包 NavigationStack + 完成 按钮（sheet-bare-presentation 教训），
/// 呈现契约与账号页同族：播放设置"关于"入口置旗，smoke probe 走
/// 同一条独立 sheet 路径。
struct AboutSheet: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss

    static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"

    var body: some View {
        NavigationStack {
            Form {
                Section("关于本应用") {
                    LabeledContent("版本", value: Self.version)
                    LabeledContent("数据来源", value: "哔哩哔哩")
                    LabeledContent("界面参考", value: "YouTube Music")
                }
                Section {
                    Text("本应用为个人使用而构建，音频与元数据均来自哔哩哔哩站内资源，仅供个人离线欣赏。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("关于")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        player.isAboutPresented = false
                        dismiss()
                    }
                }
            }
        }
    }
}

/// 片5 (封面放大): fullscreen artwork viewer over the audio cover —
/// tap anywhere folds back to the player. The image is the same AsyncImage
/// payload as the stage, just unscaled by the card frame; dismissal writes
/// the model flag so smoke probe raises/lowers the same surface.
struct CoverZoomViewer: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            CachedArtwork(url: player.track.artworkURL) { image in
                image.resizable().scaledToFit()
            } placeholder: {
                Image(systemName: "music.note")
                    .font(.system(size: 44).weight(.light))
                    .foregroundStyle(PlayerStyle.muted)
            }
            .padding(16)
        }
        .onTapGesture {
            player.isCoverZoomPresented = false
            dismiss()
        }
    }
}

struct TrackMenuActions: View {
    enum Context { case standard, queue, cache, collection }

    @Environment(MusicPlayerModel.self) private var player
    @Environment(PlaylistPicker.self) private var picker
    let track: DemoTrack
    var context: Context = .standard

    var body: some View {
        if context == .standard && track.mediaID != player.track.mediaID {
            Button {
                player.enqueueNext(track)
            } label: {
                Label("下一首播放", systemImage: "text.line.first.and.arrowtriangle.forward")
            }
        }
        Button {
            picker.present(.toggle(item: track))
        } label: {
            Label("加入歌单", systemImage: "music.note.list")
        }
        Button {
            player.appendToQueue([track])
        } label: {
            Label("加入队列", systemImage: "text.badge.plus")
        }
        TrackFeedbackActions(bvid: track.bvid, track: track)
        if context != .cache {
            TrackDownloadButton(track: track) { player.downloadTracks([track]) }
        }
        TrackLinkActions(url: track.bilibiliURL)
    }
}

struct TrackFeedbackActions: View {
    @Environment(MusicPlayerModel.self) private var player
    let bvid: String
    let track: DemoTrack?
    var title: String? = nil

    var body: some View {
        let liked = player.likedBvids.contains(bvid)
        let saved = player.bilibiliFavBvids.contains(bvid)
        Button {
            player.toggleLike(bvid: bvid, item: track, title: title)
        } label: {
            Label(liked ? "取消点赞" : "点赞", systemImage: liked ? "hand.thumbsup.fill" : "hand.thumbsup")
        }
        Button {
            player.favToBilibili(bvid: bvid)
        } label: {
            Label(saved ? "已收进 B 站收藏夹" : "收进 B 站收藏夹", systemImage: saved ? "star.fill" : "star")
        }
    }
}

struct TrackDownloadButton: View {
    @Environment(MusicPlayerModel.self) private var player
    let track: DemoTrack?
    let download: () -> Void

    var body: some View {
        let cached = track.map { player.isAudioCached($0) } ?? false
        let downloading = track.map { player.isDownloading($0) } ?? false
        Button(action: download) {
            Label(cached ? "已缓存" : (downloading ? "缓存中" : "立即缓存"),
                  systemImage: cached ? "checkmark.circle" : "arrow.down.circle")
        }
        .disabled(cached || downloading)
    }
}

struct TrackLinkActions: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.openURL) private var openURL
    let url: URL

    var body: some View {
        Button {
            player.copyTrackLink(url)
        } label: {
            Label("复制链接", systemImage: "link")
        }
        Button {
            openURL(url)
        } label: {
            Label("在 B 站打开", systemImage: "safari")
        }
    }
}

struct TrackActionLabel: View {
    let title: String
    let artist: String
    let artwork: URL?
    let icon: String
    var pending = false

    var body: some View {
        HStack(spacing: 12) {
            CachedArtwork(url: artwork) { image in
                image.resizable().aspectRatio(contentMode: .fill)
            } placeholder: {
                Color(uiColor: .systemGray5)
            }
            .frame(width: 44, height: 44)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body).lineLimit(1)
                Text(artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            if pending {
                ProgressView()
            } else {
                Image(systemName: icon).foregroundStyle(.secondary)
            }
        }
        .contentShape(Rectangle())
    }
}
