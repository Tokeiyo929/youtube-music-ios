import SwiftUI
import UIKit
import CoreImage
import CoreImage.CIFilterBuiltins

enum PlayerStyle {
    static let background = Color(white: 0.012)
    static let bar = Color(white: 0.129)
    static let surface = Color.white.opacity(0.1)
    static let muted = Color.white.opacity(0.78)
    static let sidePadding: CGFloat = 32
    static let margin: CGFloat = 14
    static let rowHeight: CGFloat = 60
    static let art: CGFloat = 60
    static let rowGap: CGFloat = 14
    static let songTitle = Font.system(size: 16, weight: .bold)
    static let songSubtitle = Font.system(size: 16)
    static let heading = Font.system(size: 26, weight: .heavy)

    static func thematicBackground(from sample: ArtworkColor) -> Color {
        Color(red: 0.04 + 0.28 * Double(sample.red) / 255,
              green: 0.04 + 0.28 * Double(sample.green) / 255,
              blue: 0.04 + 0.28 * Double(sample.blue) / 255)
    }
}

/// The three primary screens share the color already sampled by the player.
/// Changing tabs never starts a second artwork download.
struct MusicPageBackdrop: View {
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        let tint = player.artworkColor == nil ? PlayerStyle.bar : player.themeColor
        PlayerStyle.background
            .overlay(alignment: .top) {
                LinearGradient(colors: [tint, .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: 414)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
    }
}

/// A single 44pt rail with page-specific actions. Center overlays (the
/// audio/video selector) are independent of the two groups' widths.
struct MusicPageHeader<Leading: View, Actions: View>: View {
    let leading: Leading
    let actions: Actions

    init(@ViewBuilder leading: () -> Leading, @ViewBuilder actions: () -> Actions) {
        self.leading = leading()
        self.actions = actions()
    }

    var body: some View {
        HStack(spacing: 0) {
            leading
            Spacer(minLength: 0)
            actions
        }
        .font(.system(size: 17))
        .frame(height: 44)
        .padding(.horizontal, PlayerStyle.margin)
        .foregroundStyle(.white)
        .buttonStyle(.plain)
    }
}

struct MusicEntryLabel<Icon: View>: View {
    let title: String
    let detail: String?
    let icon: Icon

    init(title: String, detail: String? = nil, @ViewBuilder icon: () -> Icon) {
        self.title = title
        self.detail = detail
        self.icon = icon()
    }

    var body: some View {
        HStack(spacing: 0) {
            icon
                .frame(width: 24, height: 24)
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .accessibilityHidden(true)
            Text(title).font(.system(size: 18, weight: .semibold))
                .padding(.leading, 29)
            Spacer(minLength: 8)
            if let detail {
                Text(detail).font(.subheadline).foregroundStyle(PlayerStyle.muted)
                    .lineLimit(1).minimumScaleFactor(0.8)
                    .padding(.trailing, 10)
            }
            Image(systemName: "chevron.right").font(.body).accessibilityHidden(true)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}

extension View {
    func musicPageBackground() -> some View {
        background { MusicPageBackdrop() }
            .environment(\.colorScheme, .dark)
    }

    func musicFilter(selected: Bool) -> some View {
        self.font(.system(size: 15, weight: selected ? .semibold : .regular))
            .lineLimit(1)
            .foregroundStyle(Color.primary.opacity(selected ? 1 : 0.65))
            .padding(.horizontal, 10)
            .frame(minWidth: 44, minHeight: 44)
            .overlay(alignment: .bottom) {
                if selected {
                    Capsule().fill(Color.primary).frame(width: 22, height: 2)
                        .padding(.bottom, 4)
                }
            }
            .contentShape(Rectangle())
    }

    func musicList(onPage: Bool = false) -> some View {
        listStyle(.plain)
            .environment(\.defaultMinListRowHeight, PlayerStyle.rowHeight)
            .scrollContentBackground(.hidden)
            .background(onPage ? Color.clear : Color(uiColor: .systemBackground))
            .scrollDismissesKeyboard(.interactively)
            .contentMargins(.bottom, 24, for: .scrollContent)
            .listSectionSpacing(.compact)
    }

    func songRow() -> some View {
        listRowInsets(EdgeInsets(top: 4, leading: PlayerStyle.margin, bottom: 4, trailing: 12))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }

    func settingsList() -> some View {
        listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Color(uiColor: .systemBackground))
            .environment(\.defaultMinListRowHeight, 56)
            .listSectionSpacing(18)
            .scrollDismissesKeyboard(.interactively)
    }
}

struct SongThumbnail: View {
    let url: URL?
    var size: CGFloat = PlayerStyle.art

    var body: some View {
        CachedArtwork(url: url) { image in
            image.resizable().scaledToFill()
        } placeholder: {
            Color.secondary.opacity(0.12).overlay {
                Image(systemName: "music.note").foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .accessibilityHidden(true)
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

/// PlayMusicViewController uses the system circle symbol for its thumb.
/// Leave seeking to ScrubSlider so cancelled drags never commit.
private struct MusicSliderTrack: UIViewRepresentable {
    let value: Double

    func makeUIView(context: Context) -> UISlider {
        let slider = UISlider()
        slider.isUserInteractionEnabled = false
        slider.minimumTrackTintColor = .white
        slider.tintColor = .white
        let thumb = UIImage(systemName: "circle.fill")?.withTintColor(.white, renderingMode: .alwaysOriginal)
        slider.setThumbImage(thumb, for: .normal)
        slider.maximumTrackTintColor = .clear
        slider.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return slider
    }

    func updateUIView(_ slider: UISlider, context: Context) {
        slider.setValue(Float(value), animated: false)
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
    var folded = false
    var nativeTrack = false
    var showsPlaybackButton = false
    var surfacePreview: Double?
    var onScrubbingChanged: ((Bool) -> Void)?
    @GestureState private var preview: Double? = nil

    private var fraction: Double {
        if let preview { return preview }
        if let surfacePreview, model.duration > 0 { return min(max(surfacePreview / model.duration, 0), 1) }
        return model.progress
    }

    private func displayClock(_ text: String) -> String {
        nativeTrack ? PlayMusicLayout.clock(text) : text
    }

    var body: some View {
        VStack(spacing: nativeTrack && !folded ? PlayMusicLayout.clockSpacing : 0) {
            slider
            HStack {
                Text(displayClock(PlaybackState.clockText(fraction * model.duration)))
                    .accessibilityHidden(true)
                Spacer()
                let remaining = model.showsRemainingClock
                let label = PlaybackState.scrubTailLabel(showsRemaining: remaining,
                                                         elapsed: fraction * model.duration, duration: model.duration)
                Button {
                    model.setRemainingClockShown(!remaining)
                } label: {
                    Text(displayClock(label))
                        .frame(minWidth: 56, minHeight: showsPlaybackButton ? 44 : PlayMusicLayout.clockHeight, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(remaining ? "剩余时间" : "总时长")
                .accessibilityValue(label)
                .accessibilityHint(remaining ? "切换为总时长" : "切换为剩余时间")
            }
            .font(.system(size: nativeTrack || showsPlaybackButton ? 14 : 16, weight: .semibold).monospacedDigit())
            .foregroundStyle(nativeTrack ? Color(uiColor: .lightGray) : Color.white.opacity(0.92))
            .overlay {
                if showsPlaybackButton {
                    PlaybackToggleButton(model: model, size: 44, iconSize: 18, tint: .white)
                }
            }
            .frame(height: folded ? 0 : nil)
            .scaleEffect(folded ? 0 : 1)
            .opacity(folded ? 0 : 1)
            .accessibilityHidden(folded)
            .allowsHitTesting(!folded)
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
                let thickness: CGFloat = preview == nil ? 3 : 5
                Capsule().fill(nativeTrack ? Color(uiColor: .darkGray) : Color.white.opacity(0.18))
                    .frame(height: thickness)
                Capsule().fill(.white.opacity(0.3)).frame(width: buffered * width, height: thickness)
                if nativeTrack && !folded {
                    MusicSliderTrack(value: fraction)
                        .frame(width: width, height: 32)
                        .allowsHitTesting(false)
                } else {
                    Capsule().fill(.white).frame(width: fraction * width, height: thickness)
                    if !folded {
                        let thumb: CGFloat = showsPlaybackButton ? 12 : (preview == nil ? 24 : 28)
                        Circle().fill(.white).frame(width: thumb, height: thumb)
                            .offset(x: max(0, width - thumb) * fraction)
                    }
                }
            }
            .frame(width: width, height: geo.size.height, alignment: .leading)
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
            .disabled(model.duration == 0 || folded)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("播放进度")
            .accessibilityValue(PlaybackState.clockText(fraction * model.duration))
        }
        .frame(height: folded ? 2 : touchHeight)
        .clipped()
        .allowsHitTesting(!folded)
        .accessibilityHidden(folded)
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
                    .resizable().scaledToFit()
                    .frame(width: iconSize, height: iconSize)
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

/// The queue and lyrics keep their existing previous-track action.
struct PanelTransportBar: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    let openPlayer: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button(action: openPlayer) {
                HStack(spacing: PlayerStyle.rowGap) {
                    SongThumbnail(url: player.track.artworkURL, size: PlayMusicLayout.foldedArt)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(player.track.title).font(.system(size: 18, weight: .bold)).minimumScaleFactor(0.8)
                        Text(player.track.artist).font(PlayerStyle.songSubtitle).foregroundStyle(PlayerStyle.muted)
                    }
                    .lineLimit(1)
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .accessibilityHint("返回播放页")
            Button { player.skipBackward() } label: {
                Image(systemName: "backward.end.fill").frame(width: 44, height: 44)
            }
            .accessibilityLabel("上一首")
            PlaybackToggleButton(model: player, size: 44, iconSize: 17, tint: .white)
            Button { player.skipForward() } label: {
                Image(systemName: "forward.end.fill").frame(width: 44, height: 44)
            }
            .accessibilityLabel("下一首")
            .disabled(!player.canSkipForward)
        }
        .buttonStyle(.plain)
        .font(.system(size: 17))
        .foregroundStyle(.white)
        .padding(.horizontal, PlayerStyle.margin)
        .frame(height: PlayMusicLayout.foldedHeight)
        .overlay(alignment: .bottom) {
            if !player.isLyricsPresented || verticalSizeClass == .compact { MiniPlayerProgress() }
        }
        .background(PlayerStyle.bar)
    }
}

struct MiniPlayerProgress: View {
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        GeometryReader { proxy in
            Rectangle()
                .fill(.white)
                .frame(width: proxy.size.width * player.progress)
        }
        .frame(height: 3)
        .background(.white.opacity(0.24))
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
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    @State private var loudnessTarget = LocalLoudnessTargetStore.target()

    var body: some View {
        NavigationStack {
            Form {
                playbackPreferences
                networkPreferences
                Section {
                    Button { player.isAccountPresented = true } label: {
                        HStack {
                            Label("账号", systemImage: "person.crop.circle")
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .settingsList()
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
        return Section("网络") {
            Toggle("允许自动播放视频", isOn: Binding(
                get: { player.isVideoPlaybackOn },
                set: { player.setVideoPlayback($0) }
            ))
            Toggle("蜂窝网络默认仅播音频", isOn: $player.isDataSaverOn)
            // feat 243 低电量自动省流: 系统低电量与省流开关并联武装同一
            // 挂载门——只读行照真态, 不是开关 (状态由系统驱动)。
            LabeledContent("低电量自动省流", value: player.isLowPowerMode ? "开" : "关")
        }
    }
}

struct MusicSyncSection: View {
    @Environment(MusicCloud.self) private var cloud

    var body: some View {
        Section {
            HStack {
                if cloud.busy { ProgressView().controlSize(.small) }
                Text(cloud.status).font(.footnote).foregroundStyle(.secondary)
            }
        } header: { Text("云同步") } footer: {
            Text("曲库、点赞、收藏、历史、队列和设置自动同步到 Neon。退出或切换 B 站账号不会切换曲库。")
        }
    }
}

struct AccountView: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    @State private var account: BiliNavAccount?
    @State private var loadFailed = false
    @State private var hasCredential = false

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
                            Text("凭据可能已失效，登录后解锁的功能（收藏/点赞）暂时不可用。")
                                .font(.footnote)
                                .foregroundStyle(Color.secondary)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("未登录").font(.headline)
                            Text("扫码登录后解锁 评论点赞与收藏。")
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
                if !hasCredential || account?.isLogin != true {
                    Button { player.isQRLoginPresented = true } label: {
                        Label("扫码登录", systemImage: "qrcode")
                    }
                }
                // feat 252: 退出登录——清两键+落旗 (装机种子门), 账号行由
                // refresh() 重读翻面。凭据不存在时按钮无意义, 不呈现。
                if hasCredential {
                    Button(role: .destructive) {
                        player.beginBiliSignOut()
                    } label: {
                        Label(PlaybackState.SignOutPrompt.actionLabel(), systemImage: "rectangle.portrait.and.arrow.right")
                    }
                }
            } footer: {
                Text("未登录也能浏览，扫码登录后解锁 评论点赞与收藏。")
            }
            MusicSyncSection()
            }
            .settingsList()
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
        // feat 347: 退出登录二次确认迁 284 pending 闸三件套 (334 同族)——
        // 闸住 model, 弹窗随 isPresented 消失, 确认腿走 confirmBiliSignOut
        // 摘闸后原路调 signOutBiliCredentials (252)。文案三件走 SignOutPrompt
        // 单源, 确认键与菜单按钮同词。
        .alert(PlaybackState.SignOutPrompt.confirmTitle(), isPresented: Binding(
            get: { player.pendingBiliSignOut },
            set: { if !$0 { player.cancelBiliSignOut() } }
        )) {
            Button(PlaybackState.SignOutPrompt.actionLabel(), role: .destructive) {
                player.confirmBiliSignOut()
                Task { await refresh() }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text(PlaybackState.SignOutPrompt.confirmMessage())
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
                            .padding(16)
                            .background(.white, in: RoundedRectangle(cornerRadius: 16))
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
                Text("用 B 站客户端扫码登录。二维码约 3 分钟后自动刷新。")
            }
            Section {
                LabeledContent("状态", value: status)
                if confirmed {
                    Button("返回账号页") { player.isQRLoginPresented = false }
                }
            }
        }
        .settingsList()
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
                        client.invalidateAccountMidCache()
                        player.didSignInToBilibili()
                        status = "登录成功"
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

struct TrackMenuActions: View {
    enum Context { case standard, queue, cache, collection }

    @Environment(MusicPlayerModel.self) private var player
    let track: DemoTrack
    var context: Context = .standard

    // 队列成员资格按媒体 ID 语义判定 (VideoMenuActions/搜索行同款「已在
    // 队列」门): 队列行对自己的行不再渲染永远无效的「加入队列」, 历史行
    // (同宿主 QueueRow) 不在队列仍可入队。
    private var isQueued: Bool {
        player.queue.contains(where: { $0.mediaID == track.mediaID })
    }

    var body: some View {
        if context == .standard && track.mediaID != player.track.mediaID {
            Button {
                player.enqueueNext(track)
            } label: {
                Label("下一首播放", systemImage: "text.line.first.and.arrowtriangle.forward")
            }
        }
        Button {
            player.appendToQueue([track])
        } label: {
            Label(isQueued ? "已在队列" : "加入队列",
                  systemImage: isQueued ? "checkmark" : "text.badge.plus")
        }
        .disabled(isQueued)
        TrackFeedbackActions(bvid: track.bvid, track: track)
        if context != .cache {
            TrackDownloadButton(track: track) { player.downloadTracks([track]) }
        }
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

struct TrackActionLabel: View {
    let title: String
    let artist: String
    let artwork: URL?
    let icon: String
    var pending = false

    var body: some View {
        HStack(spacing: 12) {
            SongThumbnail(url: artwork)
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
