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
    private struct ScrubContext: Hashable {
        let selection: UUID
        let mode: MusicPlayerModel.PlaybackMode
    }

    let model: MusicPlayerModel
    var showsTimeLabels = false
    var touchHeight: CGFloat = 32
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

    private var symbol: String {
        if model.isResolveFailed { return "arrow.clockwise" }
        return model.isPlaying ? "pause.fill" : "play.fill"
    }

    var body: some View {
        Button {
            Haptics.tap()
            model.togglePlayback()
        } label: {
            ZStack {
                Image(systemName: symbol)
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
        .accessibilityLabel(model.isResolveFailed ? "重新连接" : (model.isPlaying ? "暂停" : "播放"))
        .accessibilityValue(model.isBuffering ? "缓冲中" : "")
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

            PlaybackToggleButton(model: player, size: 44, iconSize: 18)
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
                case .cache: CacheView()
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
            Toggle("仅 Wi-Fi 预缓存", isOn: $player.isPrecacheWifiOnly)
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
            // feat 112: 账号页入口——置旗走独立 sheet(同 smoke probe 的
            // 呈现路径),不用 NavigationLink 嵌套栈。
            Button("账号") { player.isAccountPresented = true }
            // 片5: 关于页入口——同账号页的独立 sheet 旗,smoke probe
            // 走同一条呈现路径。
            Button("关于") { player.isAboutPresented = true }
            NavigationLink("B 站字幕登录") {
                SubtitleLoginView()
            }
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
            Toggle("暂停记录最近播放", isOn: Binding(
                get: { player.isWatchHistoryPaused },
                set: { player.setWatchHistoryPaused($0) }
            ))
            Toggle("无痕播放", isOn: Binding(
                get: { player.isIncognitoOn },
                set: { player.setIncognitoPlayback($0) }
            ))
            Button("清除最近播放", role: .destructive) { player.clearPlayHistory() }
            Button("查看我的回顾") { destination = .recap }
            LabeledContent("累计播放", value: "\(player.listenStatsTotal) 次")
            LabeledContent("最近 7 天收听", value: "\(player.listenStatsActiveDays(window: 7)) 天")
            ForEach(player.listenStatsTop, id: \.bvid) { entry in
                LabeledContent(player.displayName(for: entry.bvid, fallback: entry.bvid), value: "\(entry.count) 次")
            }
        }
    }
}

private struct SubtitleLoginView: View {
    @State private var sessdata = BiliSessdataKey.value() ?? ""
    @State private var jct = BiliJctKey.value() ?? ""

    var body: some View {
        Form {
            Section {
                SecureField("SESSDATA", text: $sessdata)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .onSubmit { BiliSessdataKey.save(sessdata) }
                SecureField("bili_jct", text: $jct)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .onSubmit { BiliJctKey.save(jct) }
            } footer: {
                Text("用于加载需要登录的 B 站字幕和评论点赞。两个值都在浏览器登录后的 Cookie 里（开发者工具 → Application → Cookies）。")
            }
        }
        .navigationTitle("B 站字幕登录")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear {
            BiliSessdataKey.save(sessdata)
            BiliJctKey.save(jct)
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

    var body: some View {
        NavigationStack {
            Form {
            Section {
                if let account {
                    if account.isLogin {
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
                    } else {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("未登录").font(.headline)
                            Text("粘贴 SESSDATA 后刷新即可识别身份。")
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
                NavigationLink("B 站字幕登录") {
                    SubtitleLoginView()
                }
            } footer: {
                Text("SESSDATA 在浏览器登录 B 站后的 Cookie 里。未登录也能浏览，登录后解锁 CC 字幕与评论点赞。")
            }
            }
            .navigationTitle("账号")
            .navigationBarTitleDisplayMode(.inline)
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
    }

    private func refresh() async {
        do {
            account = try await BiliDirectClient.shared.navInfo()
            loadFailed = false
        } catch {
            loadFailed = true
        }
    }
}

/// feat 107 弹幕高能条: the density miniature under the player page's
/// scrubber — one bar per time bucket, height normalized against the
/// busiest bucket. Rendered straight off `DanmakuHeat.buckets` so the
/// shape read lives in the core-pinned function and this view only draws.
/// An empty bucket array (no archive, no finite duration, or the toggle
/// off upstream) collapses to nothing rather than a flat line.
struct DanmakuHeatStrip: View {
    let buckets: [Double]

    var body: some View {
        if buckets.isEmpty {
            Color.clear.frame(height: 0)
        } else {
            HStack(alignment: .bottom, spacing: 1.5) {
                ForEach(buckets.indices, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Color.white.opacity(0.55))
                        .frame(height: max(2, 18 * buckets[index]))
                }
            }
            .frame(height: 18, alignment: .bottom)
            .accessibilityLabel("弹幕高能条")
        }
    }
}

/// feat 141 投币 sheet（B 站 web 端投币面板的同源简化）：预检
/// archive/coins 读已投枚数，1/2 枚双档 POST coin/add。未登录（无
/// SESSDATA）与拒绝都有确定性降级面——CI 无凭据，未登录面就是
/// smoke 的稳定截图表面。成功后留在 sheet 内推进本地计数并提示，
/// 与 B 站 web 端一致不自动关闭。自包 NavigationStack（工具栏只有
/// 包在 NavigationStack 里才渲染，sheet-bare-presentation 教训）。
struct CoinSheetView: View {
    let bvid: String
    @Environment(\.dismiss) private var dismiss
    @State private var status: BiliCoinStatus?
    @State private var hint: String?
    @State private var busy = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                Image(systemName: "bitcoinsign.circle.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(Color.yellow)
                Text("投币支持这个视频").font(.title3.bold())
                statusLine
                HStack(spacing: 12) {
                    coinButton(multiply: 1, title: "投 1 枚")
                    coinButton(multiply: 2, title: "投 2 枚")
                }
                if let hint {
                    Text(hint)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                Spacer()
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .top)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .navigationTitle("投币")
            .navigationBarTitleDisplayMode(.inline)
            .task { await preflight() }
        }
    }

    @ViewBuilder private var statusLine: some View {
        switch status {
        case .coined(let n):
            Text(n == 0 ? "还没有给这个视频投过硬币" : "已投 \(n) 枚硬币")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        case .notLoggedIn:
            Text("登录后才能投币：到「设置 → 账号」填入 B 站凭据")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        case .rejected:
            Text("投币状态获取失败，稍后再试")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        case nil:
            Text("正在查询投币状态…")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private func coinButton(multiply: Int, title: String) -> some View {
        let remaining = BiliCoin.remaining(status: status)
        let enabled = !busy && remaining >= multiply
        return Button(title) {
            guard enabled else { return }
            busy = true
            Haptics.tap()
            Task { await coin(multiply: multiply) }
        }
        .buttonStyle(.borderedProminent)
        .tint(Color.yellow)
        .foregroundStyle(Color.black)
        .disabled(!enabled)
    }

    private func preflight() async {
        do {
            status = try await BiliDirectClient.shared.coinStatus(bvid: bvid)
        } catch {
            status = .rejected
        }
    }

    private func coin(multiply: Int) async {
        do {
            switch try await BiliDirectClient.shared.coinVideo(bvid: bvid, multiply: multiply) {
            case .ok:
                Haptics.success()
                if case let .coined(n) = status { status = .coined(n + multiply) }
                else { status = .coined(multiply) }
                hint = "投币成功，谢谢支持！"
            case .notLoggedIn:
                status = .notLoggedIn
                hint = "登录后才能投币"
            case .rejected:
                hint = "投币失败，稍后再试"
            }
        } catch {
            hint = "投币失败，稍后再试"
        }
        busy = false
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
            AsyncImage(url: player.track.artworkURL) { image in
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
