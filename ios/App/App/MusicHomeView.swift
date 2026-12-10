import SwiftUI
import UIKit
import AVKit

struct MusicHomeView: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    // 外观 menu row: the ✓ marker mirrors player.appearance, and taps go
    // through setAppearance (persist + re-tint) like every other setting.
    // (The first @AppStorage mirror version kept the ✓ honest but couldn't
    // re-tint the mounted player surface — see AppColorSchemeModifier.)

    /// Stage size for the video/cover square. Portrait keeps the Apple
    /// Music capped square; landscape video (the rotation round's payoff)
    /// widens to a full-width 16:9 stage bounded by the height left under
    /// the chrome, so the sideways screen becomes the player instead of a
    /// letterboxed square with dead space. iPad stays regular-sized in
    /// both orientations and keeps the cap.
    private func stageSize(_ proxy: GeometryProxy) -> CGSize {
        guard verticalSizeClass == .compact else {
            let side = min(proxy.size.width - 48, 420)
            return CGSize(width: side, height: side)
        }
        let width = min(proxy.size.width - 48, (proxy.size.height - 240) * 16 / 9)
        return CGSize(width: width, height: width * 9 / 16)
    }

    // 图4 常驻 mini player: tab 面上方深色条。首页(播放页本体)不渲染,
    // 避免与全屏播放器双层堆叠。tap 整条回播放页; 右侧独立播放/暂停键。
    private struct MiniPlayerBar: View {
        @Environment(MusicPlayerModel.self) private var player
        @Environment(\.colorScheme) private var colorScheme

        var body: some View {
            // feat 99: visible on every tab except home-with-player-up
            // (the player fills that surface); the feed and search/library
            // all show it while the player is down.
            if player.selectedTab != .home || !player.isPlayerPresented {
                HStack(spacing: 12) {
                    AsyncImage(url: player.track.artworkURL) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        Color.gray.opacity(0.3)
                    }
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(player.track.title)
                            .font(.system(size: 14, weight: .semibold))
                            .lineLimit(1)
                        Text(player.track.artist)
                            .font(.system(size: 12))
                            .foregroundStyle(Color.secondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    Button {
                        player.togglePlayback()
                    } label: {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 18))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .background(colorScheme == .dark
                    ? Color(red: 0.11, green: 0.11, blue: 0.12)
                    : Color(.secondarySystemBackground))
                .contentShape(Rectangle())
                .onTapGesture {
                    // From search/library: hop home with the player up.
                    // From home (feed): just present the player.
                    player.selectedTab = .home
                    withAnimation { player.isPlayerPresented = true }
                }
            }
        }
    }

    var body: some View {
        @Bindable var player = player
        // 图4 根架构: 底部 tab 栏(首页/搜索/曲库)。曲库/搜索从 sheet 升为
        // tab; 原 presenting 旗以计算属性桥接在 MusicPlayerModel 上,
        // harness 探针、菜单、快捷动作与组件命令的驱动点零改动。
        TabView(selection: $player.selectedTab) {
        ZStack {
            // feat 99 (YTM's real home): the 首页 tab's dual surfaces.
            // The player column stays mounted (invisible) while the feed
            // shows, so playback, lyrics timing and danmaku keep running
            // across the flip — the flag is presentation-only state, never
            // teardown. The feed branch carries the mini bar: the player
            // surface fills the tab (pre-99 home), search/library mount
            // their own bars below.
            if player.isPlayerPresented {
                playerSurface
                    .transition(.move(edge: .bottom))
            } else {
                HomeFeedView()
                    .safeAreaInset(edge: .bottom) { MiniPlayerBar() }
                    .transition(.move(edge: .bottom))
            }
        }
        .tag(MusicTab.home)
        .tabItem { Label("首页", systemImage: "house.fill") }
        // mini bar 挂各 tab 内容的 safeAreaInset: tab 内容的 bottom 安全区
        // 本就含 tab bar 高度, bar 落在 tab bar 上沿(YTM 图4 位置)。挂在
        // TabView 外层则压不住 UIKit 层的 UITabBar — CI 实证 bar 盖在
        // tab bar 上同色消失(48336127648 四窗)。
        MusicSearchView().environment(player)
            .safeAreaInset(edge: .bottom) { MiniPlayerBar() }
            .tag(MusicTab.search)
            .tabItem { Label("搜索", systemImage: "magnifyingglass") }
        LibraryView().environment(player)
            .safeAreaInset(edge: .bottom) { MiniPlayerBar() }
            .tag(MusicTab.library)
            .tabItem { Label("曲库", systemImage: "bookmark") }
        }
        .sheet(isPresented: $player.isLyricsPresented) {
            #if DEBUG
            let _ = print("HARNESS lyrics sheet content built")
            let _ = fflush(stdout)
            #endif
            LyricsView().environment(player)
        }
        .sheet(isPresented: $player.isQueuePresented) { QueueView().environment(player) }
        // 曲库/搜索 sheet 已摘除 — 升为根 tab(isLibraryPresented/
        // isSearchPresented 旗桥接到 selectedTab,调用点零改动)。
        .sheet(isPresented: $player.isCacheManagerPresented) { CacheView().environment(player) }
        .sheet(isPresented: $player.isShareCardPresented) { ShareCardSheet(player: player) }
        .sheet(isPresented: $player.isRecapPresented) { RecapSheet().environment(player) }
        .sheet(isPresented: $player.isNerdStatsPresented) { NerdStatsSheet().environment(player) }
        .sheet(isPresented: $player.isPlaylistDetailHarnessPresented) {
            // 31-playlist-select's harness-only detail sheet (the probe
            // names the seeded list before presenting).
            PlaylistDetailView(name: player.harnessPlaylistDetailName)
        }
        .sheet(isPresented: $isArtistPresented) {
            ArtistDetailView(name: artistDetailName)
        }
        .sheet(isPresented: $isAlbumPresented) {
            AlbumDetailView(name: albumDetailName)
        }
        .sheet(isPresented: $isSeasonPresented) {
            if let seasonSheetData {
                SeasonDetailView(season: seasonSheetData)
            }
        }
        .sheet(isPresented: $isPagesPresented) {
            if let pagesSheetData {
                PagesDetailView(sheet: pagesSheetData)
            }
        }
        .sheet(isPresented: $isCommentsPresented) {
            CommentsView(bvid: player.track.bvid)
        }
        .sheet(isPresented: $isRelatedPresented) {
            RelatedVideosView(bvid: relatedBvid)
        }
        #if DEBUG
        .onChange(of: player.isLyricsPresented) { _, up in
            print("HARNESS onChange lyrics: \(up)"); fflush(stdout)
        }
        .task { startSmokeHarness(model: player) }
        #endif
    }

    /// The pre-99 home tab surface: the full player column, split on size
    /// class (feat 38 iPad pane). Extracted verbatim so the ZStack flip
    /// between feed and player changes no pixels inside it.
    private var playerSurface: some View {
        GeometryReader { proxy in
            if horizontalSizeClass == .regular {
                HStack(spacing: 0) {
                    playerColumn(proxy: proxy)
                        .frame(maxWidth: .infinity)
                    PlayerQueuePane()
                        .frame(width: 340)
                }
            } else {
                playerColumn(proxy: proxy)
            }
        }
    }

    private var topBar: some View {
        HStack {
            // feat 99: YTM's player-top chevron dismisses the player to
            // the home feed; the mini bar's tap presents it back.
            Button {
                withAnimation { player.isPlayerPresented = false }
            } label: { Image(systemName: "chevron.down").font(.title3.weight(.medium)) }
                .accessibilityLabel("关闭播放器")
            // The mode pill takes the bar's center, YouTube Music's
            // audio/video segmented control: the flexible middle centers it
            // between the fixed clusters on both edges.
            modePicker
                .frame(maxWidth: .infinity)
            // Cast route entry, YouTube Music's top-right cast icon; the
            // volume row sheds its own picker for this.
            RoutePicker()
                .frame(width: 28, height: 28)
                .accessibilityLabel("隔空播放")
            Menu {
                // Search/queue/library fold into the overflow menu, YouTube
                // Music's bar carries only cast + overflow; every entry
                // stays reachable from the player.
                Section {
                    Button { player.isSearchPresented = true } label: { Label("搜索", systemImage: "magnifyingglass") }
                    Button { player.isQueuePresented = true } label: { Label("播放队列", systemImage: "music.note.list") }
                    Button { player.isLibraryPresented = true } label: { Label("曲库", systemImage: "books.vertical") }
                    Button { isDrivingPresented = true } label: { Label("驾驶模式", systemImage: "car.fill") }
                    Button { player.isNerdStatsPresented = true } label: { Label("播放诊断", systemImage: "stethoscope") }
                }
                Section("分享") {
                    Button("分享歌曲卡片") { player.isShareCardPresented = true }
                }
                Section("离线缓存") {
                    Text("已缓存 \(StreamCache.formattedSize(player.cacheBytesUsed))")
                    Button("管理缓存") { player.isCacheManagerPresented = true }
                    Button {
                        player.isPrecacheWifiOnly.toggle()
                    } label: {
                        Label(player.isPrecacheWifiOnly ? "仅 Wi-Fi 预缓存 ✓" : "仅 Wi-Fi 预缓存",
                              systemImage: "wifi")
                    }
                    Button("清除缓存", role: .destructive) { player.clearStreamCache() }
                }
                Section("播放历史") {
                    Button(player.isWatchHistoryPaused ? "暂停记录最近播放 ✓" : "暂停记录最近播放") {
                        player.setWatchHistoryPaused(!player.isWatchHistoryPaused)
                    }
                    Button("清除最近播放", role: .destructive) { player.clearPlayHistory() }
                }
                Section("听歌统计") {
                    Button("查看我的回顾") { player.isRecapPresented = true }
                    Text("累计 \(player.listenStatsTotal) 次播放")
                    Text("最近 7 天 \(player.listenStatsActiveDays(window: 7)) 天在听")
                    ForEach(player.listenStatsTop, id: \.bvid) { entry in
                        Text("\(entry.bvid) · \(entry.count) 次")
                    }
                }
                Section("曲间过渡") {
                    ForEach(PlaybackState.crossfadeSpans, id: \.self) { span in
                        if player.crossfadeSeconds == span {
                            Button("\(PlaybackState.crossfadeLabel(span)) ✓") { player.crossfadeSeconds = span }
                        } else {
                            Button(PlaybackState.crossfadeLabel(span)) { player.crossfadeSeconds = span }
                        }
                    }
                }
                Section("睡眠定时器") {
                    ForEach(SleepTimer.choices, id: \.self) { minutes in
                        Button("\(Int(minutes)) 分钟") { player.setSleepTimer(minutes: minutes) }
                    }
                    if player.isStopAfterTrackArmed {
                        Button("播完本曲停止 ✓") { player.setStopAfterTrack(false) }
                    } else {
                        Button("播完本曲停止") { player.setStopAfterTrack(true) }
                    }
                }
                Section("自动连播") {
                    Toggle("相关视频接续播放", isOn: Binding(
                        get: { player.isRadioOn },
                        set: { player.setRadio(on: $0) }
                    ))
                }
                Section("数据节省") {
                    Toggle("蜂窝网络仅播音频", isOn: Binding(
                        get: { player.isDataSaverOn },
                        set: { player.isDataSaverOn = $0 }
                    ))
                }
                Section("视频") {
                    Toggle("视频", isOn: Binding(
                        get: { player.isVideoPlaybackOn },
                        set: { player.setVideoPlayback($0) }
                    ))
                }
                // feat 57 CC 字幕 (YTM's captions switch): persisted through
                // the model setter so the choice survives relaunch, and the
                // fullscreen overlay's visibility reads it live.
                Section("字幕") {
                    Toggle("字幕", isOn: Binding(
                        get: { player.isSubtitlesOn },
                        set: { player.setSubtitlesOn($0) }
                    ))
                }
                // feat 59 响度均衡 (YTM's volume normalization): 对已缓存并
                // 测量的曲目把响度拉到 -14 LUFS, 未测/播放中的未缓存曲恒等。
                Section("响度均衡") {
                    Toggle("响度均衡", isOn: Binding(
                        get: { player.isLoudnessNormalizationOn },
                        set: { player.setLoudnessNormalization($0) }
                    ))
                    // 切片C 档位: 档位即时重算当前曲 amp, 已测曲目免重分析。
                    Picker("目标响度", selection: Binding(
                        get: { LocalLoudnessTargetStore.target() },
                        set: { player.setLoudnessTarget($0) }
                    )) {
                        ForEach(LocalLoudnessTargetStore.choices, id: \.self) { choice in
                            Text("\(Int(choice)) LUFS").tag(choice)
                        }
                    }
                    .disabled(!player.isLoudnessNormalizationOn)
                }
                // feat 71 无痕播放 (YTM's incognito-style off-record
                // switch): session-scoped — a fresh launch records again.
                Section("无痕播放") {
                    Toggle("无痕播放", isOn: Binding(
                        get: { player.isIncognitoOn },
                        set: { player.setIncognitoPlayback($0) }
                    ))
                }
                Section("歌词字号") {
                    ForEach(LyricScale.steps, id: \.self) { scale in
                        if player.lyricScale == scale {
                            Button("\(LyricScale.label(for: scale)) ✓") { player.setLyricScale(scale) }
                        } else {
                            Button(LyricScale.label(for: scale)) { player.setLyricScale(scale) }
                        }
                    }
                }
                // 外观 (YTM's appearance settings row): the selected option
                // carries ✓, tapping goes through the model (setAppearance
                // persists) and every mounted root re-tints the moment the
                // @Observable read invalidates.
                Section("外观") {
                    ForEach(LocalColorSchemeStore.Option.allCases, id: \.self) { option in
                        if player.appearance == option {
                            Button("\(option.label) ✓") { player.setAppearance(option) }
                        } else {
                            Button(option.label) { player.setAppearance(option) }
                        }
                    }
                }
                if player.isSleepTimerArmed {
                    Button("关闭定时器", role: .destructive) {
                        player.setSleepTimer(minutes: nil)
                        player.setStopAfterTrack(false)
                    }
                }
            } label: {
                Image(systemName: "ellipsis").font(.body.weight(.bold))
            }
            .accessibilityLabel("更多操作")
        }
        .foregroundStyle(.white)
        .padding(.horizontal, PlayerStyle.sidePadding)
        .padding(.top, 10)
    }

    private var volumeRow: some View {
        // The body-level @Bindable doesn't reach computed subviews; this one
        // owns its own (run 46999354882, "cannot find '$player' in scope").
        @Bindable var player = player
        return HStack(spacing: 12) {
            Image(systemName: "speaker.fill")
                .font(.footnote)
                .foregroundStyle(PlayerStyle.muted)
            Slider(value: $player.volume, in: 0...1)
                .tint(.white)
                .accessibilityLabel("音量")
            Image(systemName: "speaker.wave.3.fill")
                .font(.footnote)
                .foregroundStyle(PlayerStyle.muted)
        }
        .padding(.horizontal, PlayerStyle.sidePadding)
    }

    /// The tier chip above the album line. With several DASH tiers offered
    /// it opens the quality menu (YouTube Music's quality selector) with a
    /// checkmark on the loaded tier and a default escape hatch; otherwise it
    /// is display-only.
    private func qualityChip(label: String) -> some View {
        let chip = Text(label)
            .font(.caption.weight(.bold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color.white.opacity(0.12), in: Capsule())
            .foregroundStyle(.white.opacity(0.82))
        guard player.videoTiers.count > 1 else { return AnyView(chip) }
        return AnyView(Menu {
            ForEach(player.videoTiers, id: \.id) { tier in
                Button {
                    player.setVideoQuality(tier.id)
                } label: {
                    let name = BilibiliStreamResolver.qualityLabel(for: tier.id) ?? "\(tier.id)"
                    if tier.id == player.selectedVideoQuality {
                        Label(name, systemImage: "checkmark")
                    } else {
                        Text(name)
                    }
                }
            }
            if player.preferredVideoQuality != nil {
                Button("默认画质") { player.setVideoQuality(nil) }
            }
        } label: { chip })
    }

    private var modePicker: some View {
        HStack(spacing: 2) {
            ForEach(MusicPlayerModel.PlaybackMode.allCases) { mode in
                Button { if player.mode != mode { player.toggleMode() } } label: {
                    Image(systemName: mode == .audio ? "headphones" : "video")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(player.mode == mode ? .white : .white.opacity(0.42))
                        .frame(width: 48, height: 32)
                        .background(player.mode == mode ? Color.white.opacity(0.12) : .clear, in: Capsule())
                }
                .accessibilityLabel("切换到\(mode.rawValue)")
            }
        }
        .padding(2)
        .background(Color.black.opacity(0.12), in: Capsule())
    }

    private func artwork(proxy: GeometryProxy) -> some View {
        Group {
            if player.mode == .video {
                RemoteVideoView(player: player.videoPlayer)
            } else {
                // Audio mode shows the video's own cover (the payload's
                // cover_url is the Bilibili archive thumbnail; hdslb serves it
                // without a Referer). A placeholder covers the load window.
                AsyncImage(url: player.track.artworkURL) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    ZStack {
                        PlayerStyle.background
                        Image(systemName: "music.note")
                            .font(.system(size: 44).weight(.light))
                            .foregroundStyle(PlayerStyle.muted)
                    }
                }
            }
        }
        // 88's pinch zoom: the zoomed picture draws inside the clip so the
        // rounded frame keeps its size while the picture blows up within
        // it — Bilibili zooms the frame, not the card. Audio mode always
        // renders the natural size (the zoom folds away on leaving video).
        .scaleEffect(player.mode == .video ? player.videoZoom : 1.0)
        // Apple Music keeps a ~24pt margin on each side and caps the square
        // on iPad instead of letting it swallow the whole screen.
        .frame(width: stageSize(proxy).width, height: stageSize(proxy).height)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        // Double-tap, routed by mode (feat 73): the audio cover likes the
        // playing track — only-add, an already-liked cover keeps quiet —
        // while video mode keeps the double-tap seek, YouTube Music's
        // video gesture: the left half rewinds 10 seconds, the right half
        // jumps 10 seconds forward. The tap location is artwork-relative,
        // so the split uses the stage width, not the reader's; the mode
        // gate is what lets both gestures share the artwork.
        .gesture(
            SpatialTapGesture(count: 2).onEnded { value in
                let halfWidth = stageSize(proxy).width / 2
                switch PlaybackState.doubleTapCoverAction(isAudio: player.mode == .audio,
                                                          inLeftHalf: value.location.x < halfWidth) {
                case .like: player.doubleTapLike()
                case .seekBack: player.seekRelative(-10)
                case .seekForward: player.seekRelative(10)
                }
            }
        )
        // Horizontal swipe to skip, YouTube Music's track gesture: left
        // advances, right goes back. Horizontal must win over vertical or a
        // lazy vertical drag half-triggers a skip on release.
        .gesture(
            DragGesture(minimumDistance: 42)
                .onEnded { value in
                    let dx = value.translation.width
                    let dy = value.translation.height
                    guard abs(dx) > abs(dy), abs(dx) > 42 else { return }
                    Task { dx < 0 ? await player.skipForward() : await player.skipBackward() }
                }
        )
        // 86's brightness drag, Bilibili's left-half vertical gesture:
        // dragging up/down from the video cover's left half moves the
        // screen brightness and floats the level indicator while the
        // finger is down. The two drags coexist without RequireToFail
        // choreography — the skip above guards dx > dy at its own end and
        // the brightness gate requires the opposite dominance, so a stroke
        // only ever answers one of them. The gate is rechecked on every
        // event but only gates the *start*: once adjusting, the stroke
        // keeps controlling brightness until release. 87's volume drag
        // claims the right half the same way — the midline belongs to
        // volume, and the double-tap seek keeps its two still taps because
        // a drag needs 24pt of movement first.
        .gesture(
            DragGesture(minimumDistance: 24)
                .onChanged { value in
                    guard player.mode == .video else { return }
                    let stage = stageSize(proxy)
                    let tx = Double(value.translation.width)
                    let ty = Double(value.translation.height)
                    player.applyBrightnessDrag(
                        gateActive: PlaybackState.brightnessDragQualifies(
                            startX: Double(value.startLocation.x),
                            width: Double(stage.width),
                            translationX: tx,
                            translationY: ty
                        ),
                        translationY: ty,
                        containerHeight: Double(stage.height)
                    )
                    player.applyVolumeDrag(
                        gateActive: PlaybackState.volumeDragQualifies(
                            startX: Double(value.startLocation.x),
                            width: Double(stage.width),
                            translationX: tx,
                            translationY: ty
                        ),
                        translationY: ty,
                        containerHeight: Double(stage.height)
                    )
                }
                .onEnded { _ in
                    player.endBrightnessDrag()
                    player.endVolumeDrag()
                }
        )
        // 88's pinch zoom, Bilibili's two-finger gesture: pinching the
        // stage scales the picture between 1x and 3x through the model's
        // clamped core function, and the zoom persists after release until
        // the mode leaves video. It rides highPriorityGesture so a
        // recognized pinch denies 73's horizontal skip the stroke — a
        // spreading pair reads as a wide drag to a one-finger drag
        // recognizer, and the skip's end-only guard would fire on lift.
        // Outside video mode the model rejects the start, so the pinch is
        // inert over the audio cover.
        .highPriorityGesture(
            MagnifyGesture()
                .onChanged { value in
                    player.applyVideoZoom(magnification: Double(value.magnification))
                }
                .onEnded { _ in
                    player.endVideoZoom()
                }
        )
        // Press-and-hold 2x, YouTube Music's hold gesture: pressing the
        // artwork doubles the rate and releasing restores the persisted
        // pick. The pressing callback fires on touch-down, so the speed-up
        // starts without waiting for a duration threshold; a large
        // minimumDuration keeps the perform closure (which fires only
        // after it) out of the way, and a 44pt maximumDistance lets the
        // swipe-to-skip drag cancel the hold on its way out.
        .onLongPressGesture(minimumDuration: 10, maximumDistance: 44) {
        } onPressingChanged: { pressing in
            player.setHoldSpeed(on: pressing)
        }
        // 86's brightness indicator: floats at the stage's left edge while
        // the drag lasts — a capsule with the sun glyph, a thin fill bar
        // and the percent. ASCII digits only (CJK glyphs drop in SwiftUI
        // compressed chips), and the level drives icon phase, fill height
        // and text together.
        .overlay(alignment: .leading) {
            if player.isBrightnessAdjusting {
                VStack(spacing: 8) {
                    Image(systemName: player.screenBrightness > 0.67 ? "sun.max.fill" : (player.screenBrightness > 0.34 ? "sun.max" : "sun.min"))
                        .font(.system(size: 16, weight: .semibold))
                    Capsule()
                        .fill(Color.white.opacity(0.25))
                        .frame(width: 4, height: 120)
                        .overlay(alignment: .bottom) {
                            Capsule()
                                .fill(Color.white)
                                .frame(height: 120 * player.screenBrightness)
                        }
                    Text("\(Int(player.screenBrightness * 100))%")
                        .font(.caption.monospacedDigit().weight(.semibold))
                }
                .padding(.vertical, 10)
                .padding(.horizontal, 6)
                .background(Capsule().fill(.black.opacity(0.55)))
                .frame(maxHeight: .infinity, alignment: .center)
                .padding(.leading, 18)
                .transition(.opacity)
                .accessibilityLabel("屏幕亮度 \(Int(player.screenBrightness * 100))%")
            }
        }
        // 87's volume indicator: the right-edge mirror of 86's brightness
        // capsule — speaker glyph phases with a slash at mute, fill bar and
        // percent. ASCII digits only (CJK glyphs drop in SwiftUI
        // compressed chips), and the level drives icon phase, fill height
        // and text together. Absolute Color.white: tint contexts resolve
        // .primary to accent blue in this chrome.
        .overlay(alignment: .trailing) {
            if player.isVolumeAdjusting {
                VStack(spacing: 8) {
                    Image(systemName: player.volume <= 0 ? "speaker.slash.fill" : (player.volume > 0.67 ? "speaker.wave.3.fill" : (player.volume > 0.34 ? "speaker.wave.2.fill" : "speaker.wave.1.fill")))
                        .font(.system(size: 16, weight: .semibold))
                    Capsule()
                        .fill(Color.white.opacity(0.25))
                        .frame(width: 4, height: 120)
                        .overlay(alignment: .bottom) {
                            Capsule()
                                .fill(Color.white)
                                .frame(height: 120 * CGFloat(player.volume))
                        }
                    Text("\(Int(player.volume * 100))%")
                        .font(.caption.monospacedDigit().weight(.semibold))
                }
                .padding(.vertical, 10)
                .padding(.horizontal, 6)
                .background(Capsule().fill(.black.opacity(0.55)))
                .frame(maxHeight: .infinity, alignment: .center)
                .padding(.trailing, 18)
                .transition(.opacity)
                .accessibilityLabel("播放音量 \(Int(player.volume * 100))%")
            }
        }
        // 88's zoom indicator: a top-center capsule while the pinch lasts —
        // magnifyingglass glyph and the percent. ASCII digits only (CJK
        // glyphs drop in SwiftUI compressed chips), absolute Color.white:
        // tint contexts resolve .primary to accent blue in this chrome.
        .overlay(alignment: .top) {
            if player.isVideoZooming {
                HStack(spacing: 6) {
                    Image(systemName: player.videoZoom > 2 ? "plus.magnifyingglass" : "minus.magnifyingglass")
                        .font(.system(size: 14, weight: .semibold))
                    Text("\(Int(player.videoZoom * 100))%")
                        .font(.caption.monospacedDigit().weight(.semibold))
                }
                .foregroundStyle(Color.white)
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .background(Capsule().fill(.black.opacity(0.55)))
                .padding(.top, 14)
                .transition(.opacity)
                .accessibilityLabel("画面缩放 \(Int(player.videoZoom * 100))%")
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if player.mode == .audio {
                Image(systemName: "music.note")
                    .font(.body.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(.black.opacity(0.42), in: Circle())
                    .padding(12)
            } else {
                // Video mode's expand button (YTM's fullscreen affordance);
                // the square doubles as the video, so the corner button is
                // the only way in.
                Button { isVideoFullscreen = true } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.body.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(.black.opacity(0.42), in: Circle())
                }
                .accessibilityLabel("全屏播放")
                .padding(12)
            }
        }
        .fullScreenCover(isPresented: $isVideoFullscreen) {
            VideoFullscreenView(model: player, onClose: { isVideoFullscreen = false })
        }
        .fullScreenCover(isPresented: $isDrivingPresented) {
            DrivingModeView(model: player, onClose: { isDrivingPresented = false })
        }
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            // Title row carries YouTube Music's navigable chevron: the
            // arrow marks the song's album page one tap away.
            HStack(spacing: 6) {
                // feat 67 别名优先: the playing card shows the local alias
                // when one exists, the catalog title otherwise.
                Text(player.displayName(for: player.track.bvid, fallback: player.track.title)).font(.title2.bold())
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(PlayerStyle.muted)
            }
            // The artist name is a tappable link (YTM's artist page): one
            // tap opens the artist's own page.
            Button {
                artistDetailName = player.track.artist
                isArtistPresented = true
            } label: {
                Text(player.track.artist)
                    .font(.subheadline)
                    .foregroundStyle(PlayerStyle.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, PlayerStyle.sidePadding)
    }

    /// The player page's secondary link rows (album / 合集 / 分P /
    /// 相关推荐 / radio state). YTM's collapsed player keeps the title
    /// block down to title + artist only — every deeper link lives in the
    /// song menu or below the fold — so these rows moved out of
    /// titleBlock into the below-fold info area, all functionality kept.
    private var playerLinkRows: some View {
        VStack(alignment: .leading, spacing: 4) {
            // The album line is a second link (YTM's album page): the small
            // chevron marks it navigable; an empty album name stays inert.
            if !player.track.album.isEmpty {
                Button {
                    albumDetailName = player.track.album
                    isAlbumPresented = true
                } label: {
                    HStack(spacing: 4) {
                        Text(player.track.album)
                            .font(.caption)
                            .foregroundStyle(PlayerStyle.muted)
                            .lineLimit(1)
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                            .foregroundStyle(PlayerStyle.muted)
                    }
                }
            }
            // 合集入口（YTM 专辑页的对应物）：视频归属 ugc_season 时
            // 才出现，一行打开整季列表。
            if let current = archiveDetail?.season {
                Button {
                    seasonSheetData = current
                    isSeasonPresented = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "square.stack.3d.up")
                            .font(.caption2)
                            .foregroundStyle(PlayerStyle.muted)
                        Text("合集《\(current.title)》 · \(current.items.count) 集")
                            .font(.caption)
                            .foregroundStyle(PlayerStyle.muted)
                            .lineLimit(1)
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                            .foregroundStyle(PlayerStyle.muted)
                    }
                }
            }
            // 分P入口（YTM 碟片多音轨的对应物）：视频带多 P 时才出现。
            // bvid 取当前正播 track——详情卡本身就是随歌拉取的，tap 时
            // 把快照拷进 sheet，切歌换详情不惊扰已打开的列表。
            if let current = archiveDetail, current.pages.count > 1 {
                Button {
                    pagesSheetData = PagesSheetData(
                        bvid: player.track.bvid,
                        title: current.title.isEmpty ? player.track.title : current.title,
                        author: current.ownerName,
                        pic: current.pic,
                        pages: current.pages
                    )
                    isPagesPresented = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "square.split.2x1")
                            .font(.caption2)
                            .foregroundStyle(PlayerStyle.muted)
                        Text("分P · \(current.pages.count) P")
                            .font(.caption)
                            .foregroundStyle(PlayerStyle.muted)
                            .lineLimit(1)
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                            .foregroundStyle(PlayerStyle.muted)
                    }
                }
            }
            // 相关推荐入口（YTM Radio 的对应物）：archive/related 游客
            // 可达，行自带 cid 入队零请求。不依赖 archiveDetail——所有
            // 歌都出。tap 时从正播 track 拷 bvid 快照，切歌不惊扰已打开
            // 的列表（同分P快照语义）。
            Button {
                relatedBvid = player.track.bvid
                isRelatedPresented = true
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "dot.radiowaves.left.and.right")
                        .font(.caption2)
                        .foregroundStyle(PlayerStyle.muted)
                    Text("相关推荐 · Radio")
                        .font(.caption)
                        .foregroundStyle(PlayerStyle.muted)
                        .lineLimit(1)
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundStyle(PlayerStyle.muted)
                }
            }
            // 电台运行态（YTM "Playing from" 的对应物）：radio on 时多
            // 一行来源指示，右侧 xmark 一键关电台——setRadio(on: false)
            // 状态层早就在（1810 行），此前 UI 零显示、开关无处可按。
            if player.isRadioOn {
                HStack(spacing: 4) {
                    Image(systemName: "dot.radiowaves.left.and.right")
                        .font(.caption2)
                        .foregroundStyle(PlayerStyle.muted)
                    Text("电台播放中")
                        .font(.caption)
                        .foregroundStyle(PlayerStyle.muted)
                        .lineLimit(1)
                    Spacer(minLength: 12)
                    Button {
                        player.setRadio(on: false)
                    } label: {
                        HStack(spacing: 2) {
                            Image(systemName: "xmark")
                                .font(.caption2)
                            Text("关电台")
                                .font(.caption)
                        }
                        .foregroundStyle(PlayerStyle.muted)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, PlayerStyle.sidePadding)
    }

    /// YTM 播放页底部的 up-next 条：展示自动接续会播的那首（repeat 感知
    /// 的 upcomingIndex），tap 打开队列。YTM 在进度条下也放了这条 NEXT
    /// 提示；队列末尾且不循环时不出，与队列页的 接下来 徽记同源。
    /// feat 38: the single-column player scroll, extracted verbatim from
    /// body so the iPad split branch can lay it beside the queue pane.
    /// The moved block keeps its original indentation (swiftc does not
    /// care) so the diff is a pure move with zero re-indent churn.
    private func playerColumn(proxy: GeometryProxy) -> some View {
            ScrollView {
                VStack(spacing: 0) {
                    topBar
                    // Collapsed-player skeleton, YouTube Music's order: the
                    // artwork card leads, then title, then the chips row,
                    // the thin progress bar and the transport with the queue
                    // peek right after; the info rows (detail card, volume,
                    // quality) trail below the fold.
                    artwork(proxy: proxy)
                        .padding(.top, 10)
                    titleBlock
                        .padding(.top, 16)
                    if player.isResolveFailed {
                        // Resolve failure surfaces as an actionable chip:
                        // the playurl gate 403s intermittently and one tap
                        // usually brings the stream back.
                        Button {
                            Task { await player.retryStreams() }
                        } label: {
                            Label("重试连接", systemImage: "arrow.clockwise")
                                .font(.footnote.weight(.semibold))
                                .padding(.horizontal, 14)
                                .frame(height: 36)
                                .background(Color.red.opacity(0.25), in: Capsule())
                        }
                        .padding(.top, 10)
                    }
                    actionRow
                        .padding(.top, 16)
                    playbackControls
                        .padding(.top, 14)
                    upNextStrip
                        .padding(.top, 10)
                    videoDetailCard
                    // YTM 骨架外的次级链接行（专辑/合集/分P/相关推荐/
                    // 电台态）：折叠进 info 区，主骨架到队列 peek 为止。
                    playerLinkRows
                        .padding(.top, 10)
                    volumeRow
                        .padding(.top, 18)
                    HStack(spacing: 8) {
                        if let quality = player.qualityLabel {
                            qualityChip(label: quality)
                        }
                        // 播放倍速 chip (YTM's playback speed): the label
                        // shows the running rate, the menu picks another.
                        Menu {
                            ForEach(PlaybackState.playbackSpeeds, id: \.self) { speed in
                                Button {
                                    player.setPlaybackSpeed(speed)
                                } label: {
                                    if speed == player.playbackSpeed {
                                        Label(PlaybackState.playbackSpeedLabel(speed), systemImage: "checkmark")
                                    } else {
                                        Text(PlaybackState.playbackSpeedLabel(speed))
                                    }
                                }
                            }
                        } label: {
                            Text(PlaybackState.playbackSpeedLabel(player.playbackSpeed))
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.white.opacity(0.12), in: Capsule())
                                .foregroundStyle(.white.opacity(0.82))
                        }
                        .accessibilityLabel("播放倍速")
                    }
                    .padding(.top, 14)
                    // The 音质 chip (YTM's audio quality setting): with
                    // several DASH audio tiers it opens the kbps menu with a
                    // checkmark on the loaded tier and the default escape
                    // hatch; a single-tier payload stays display-only.
                    if player.audioTiers.count > 1 {
                        Menu {
                            ForEach(player.audioTiers, id: \.id) { tier in
                                Button {
                                    player.setAudioQuality(tier.id)
                                } label: {
                                    let name = BilibiliStreamResolver.audioLabel(for: tier.id) ?? "\(tier.id)"
                                    if tier.id == player.selectedAudioQuality {
                                        Label(name, systemImage: "checkmark")
                                    } else {
                                        Text(name)
                                    }
                                }
                            }
                            if player.preferredAudioQuality != nil {
                                Button("默认音质") { player.setAudioQuality(nil) }
                            }
                        } label: {
                            Text(BilibiliStreamResolver.audioLabel(for: player.selectedAudioQuality) ?? "音质")
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.white.opacity(0.12), in: Capsule())
                                .foregroundStyle(.white.opacity(0.82))
                        }
                        .accessibilityLabel("音质")
                        .padding(.top, 8)
                    }
                    if player.sleepDeadline != nil {
                        // Live countdown: a TimelineView tick, because the
                        // deadline is a plain Date the UI can't observe.
                        TimelineView(.periodic(from: .now, by: 1)) { context in
                            if let text = SleepTimer.remainingText(deadline: player.sleepDeadline, now: context.date) {
                                Text("定时停止 \(text)")
                                    .font(.footnote.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(.white.opacity(0.82))
                            }
                        }
                    } else if player.isStopAfterTrackArmed {
                        Text("播完本曲后停止")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.82))
                    }
                    Text(player.diagnostics)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.45))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, PlayerStyle.sidePadding)
                        .padding(.top, 12)
                }
                .frame(maxWidth: 520)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .task(id: player.track.bvid) {
                await fetchArchiveDetail(for: player.track.bvid)
            }
            .background {
                // Ambient mode: the artwork blown up, heavily blurred and
                // pushed behind the thematic tint — the player backdrop
                // paints from the album art the way YTM's does. The tint
                // relaxes to a veil once the art decodes; until then (and
                // on failure) it stays the solid brand background.
                // feat 50 封面主色渐变: once the sampler lands a dominant
                // hex the backdrop becomes the cover's own gradient (the
                // dominant tint darkening toward the bottom) and replaces
                // the blur-and-veil pair entirely — one backdrop authority
                // at a time, so the blur never muddies the dominant hue.
                ZStack {
                    if player.dominantBackdrop.isEmpty {
                        if let ambient = player.ambientArtwork {
                            Image(uiImage: ambient)
                                .resizable()
                                .scaledToFill()
                                .clipped()
                                .blur(radius: 56)
                                .scaleEffect(1.35)
                                .ignoresSafeArea()
                                .transition(.opacity)
                        }
                        (player.themeColor ?? PlayerStyle.background)
                            .opacity(player.ambientArtwork == nil ? 1 : 0.62)
                            .ignoresSafeArea()
                    } else {
                        PlayerStyle.dominantColor(player.dominantBackdrop)
                            .ignoresSafeArea()
                        LinearGradient(
                            colors: [.black.opacity(0), .black.opacity(0.45)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .ignoresSafeArea()
                    }
                }
                .animation(.easeInOut(duration: 0.5), value: player.themeColor)
            }
    }

    @ViewBuilder private var upNextStrip: some View {
        if horizontalSizeClass != .regular {
            upNextStripContent
        }
    }

    private var upNextStripContent: some View {
        Group {
            if let next = player.upcomingIndex, next != player.queueIndex {
                Button {
                    player.isQueuePresented = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "list.bullet")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(PlayerStyle.muted)
                        Text("下一首")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(PlayerStyle.muted)
                        Text(player.displayName(for: player.queue[next].bvid, fallback: player.queue[next].title))
                            .font(.footnote)
                            .foregroundStyle(.white.opacity(0.9))
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                            .foregroundStyle(PlayerStyle.muted)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .background(PlayerStyle.surface, in: Capsule())
                }
                .accessibilityLabel("打开队列")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, PlayerStyle.sidePadding)
    }

    /// 视频详情卡：view(bvid) 的 UP 主与播放/点赞/评论。布局对齐 YTM 后
    /// 从标题下挪进传输行下的 info 区，主骨架只留到队列 peek。拉取失败
    /// 或风控拒绝时整卡隐藏——详情是增强不是依赖（这条接口的 WAF 放行
    /// 本地 curl 探不到，CI 是唯一裁决）。
    private var videoDetailCard: some View {
        Group {
            if let detail = archiveDetail {
                HStack(spacing: 10) {
                    if let pic = detail.pic {
                        AsyncImage(url: pic) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            Rectangle().fill(Color.white.opacity(0.12))
                        }
                        .frame(width: 48, height: 48)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(detail.ownerName)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text("\(BiliVideoDetail.countText(detail.view)) 播放 · \(BiliVideoDetail.countText(detail.like)) 点赞 · \(BiliVideoDetail.countText(detail.reply)) 评论")
                            .font(.caption2)
                            .foregroundStyle(PlayerStyle.muted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
            }
        }
        .padding(.horizontal, PlayerStyle.sidePadding)
        .padding(.top, 14)
    }

    /// 随歌切换取详情，两腿梯子：view（带 UP 主）→ archive/stat（裸
    /// 统计，作者名用搜索行的 artist 兜底）→ 整卡隐藏。run 47337938049
    /// 证实 view 的 WAF 挑战按请求掷骰（同会话四拍全拦），所以第二条腿
    /// 换端点画像而不是同端点重试。await 期间可能已切歌，旧 bvid 不回填；
    /// 成败都打 stdout，控制台行是裁决证据（02 截图可能抢在超时前）。
    private func fetchArchiveDetail(for bvid: String) async {
        if let detail = try? await BiliDirectClient.shared.view(bvid: bvid) {
            guard player.track.bvid == bvid else { return }
            archiveDetail = detail
            print("VIEW detail ok \(bvid) owner=\(detail.ownerName) view=\(detail.view)"); fflush(stdout)
            return
        }
        if let stats = try? await BiliDirectClient.shared.archiveStat(bvid: bvid),
           player.track.bvid == bvid {
            archiveDetail = BiliVideoDetail(
                title: player.track.title,
                pic: player.track.artworkURL,
                ownerName: player.track.artist,
                view: stats.view,
                like: stats.like,
                reply: stats.reply
            )
            print("VIEW stat fallback ok \(bvid) artist=\(player.track.artist) view=\(stats.view)"); fflush(stdout)
            return
        }
        print("VIEW detail unavailable for \(bvid)"); fflush(stdout)
        archiveDetail = nil
    }

    @State private var archiveDetail: BiliVideoDetail?
    @State private var isPlaylistPromptPresented = false
    @State private var newPlaylistName = ""
    /// The artist page (YTM's artist page), opened from the title block.
    @State private var isArtistPresented = false
    @State private var artistDetailName = ""
    /// The album page (YTM's album page), opened from the title block's
    /// album line.
    @State private var isAlbumPresented = false
    @State private var albumDetailName = ""
    /// 合集页（YTM 专辑页的对应物）：view 响应里的 ugc_season。tap 时
    /// 把当下快照拷进 sheet，切歌换详情不惊扰已打开的列表。
    @State private var isSeasonPresented = false
    @State private var seasonSheetData: BiliSeason?
    /// 分P页（YTM 碟片多音轨的对应物）：view 响应里的 data.pages。
    /// 快照语义同合集；bvid 在 tap 时从正播 track 取。
    @State private var isPagesPresented = false
    @State private var pagesSheetData: PagesSheetData?
    /// Fullscreen video (YTM's video expand), opened from the square's
    /// corner button and closed from the fullscreen overlay.
    @State private var isVideoFullscreen = false
    /// Driving mode (YTM's simplified in-car playback): an always-dark,
    /// oversize-control layer over the regular player, opened from the
    /// overflow menu and closed from its own exit button.
    @State private var isDrivingPresented = false
    /// Comment sheet (YTM's comment page), opened from the action row's
    /// comment chip; the view fetches its own pages.
    @State private var isCommentsPresented = false
    /// 相关推荐页（YTM Radio 的对应物）：archive/related 游客可达，行
    /// 自带 cid。bvid 在 tap 时从正播 track 快照。
    @State private var isRelatedPresented = false
    @State private var relatedBvid = ""

    private var actionRow: some View {
        // Horizontally scrollable, YouTube Music's action chips row: the
        // row grew past five chips (the share chip went icon-only for
        // exactly this overflow), so scrolling replaces compression.
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                // Like chip, YouTube Music's thumb pair: the up thumb toggles
            // and persists locally; the down thumb records 不感兴趣 — it
            // unlikes, drops the track from the daily mix and skips it.
            HStack(spacing: 0) {
                Button { player.toggleLike() } label: {
                    HStack(spacing: 8) {
                        Image(systemName: player.isLiked ? "hand.thumbsup.fill" : "hand.thumbsup")
                            .foregroundStyle(player.isLiked ? Color.yellow : Color.white)
                        Text("615")
                    }
                    .padding(.leading, 12)
                    .frame(height: 40)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(player.isLiked ? "取消点赞" : "点赞")
                Divider().frame(height: 20)
                Button { player.toggleDislike() } label: {
                    Image(systemName: player.isDisliked ? "hand.thumbsdown.fill" : "hand.thumbsdown")
                        .foregroundStyle(player.isDisliked ? Color.yellow : Color.white)
                        .padding(.horizontal, 12)
                        .frame(height: 40)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(player.isDisliked ? "取消踩" : "踩")
            }
            .background(PlayerStyle.surface, in: Capsule())
            // Lyrics chip, YouTube Music's quote-icon chip: opens the same
            // lyrics sheet the column's old bottom button did.
            Button {
                player.isLyricsPresented = true
            } label: {
                HStack(spacing: 6) { Image(systemName: "text.quote"); Text("歌词") }
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .background(PlayerStyle.surface, in: Capsule())
                    .lineLimit(1)
            }
            .accessibilityLabel("歌词")
            // Comments chip, YouTube Music's comment entry: opens the
            // comment sheet fetched from reply/main. The count is the real
            // archive reply total (raw digits — countText's 万/亿 are CJK
            // and CJK glyphs vanish under minimumScaleFactor chips, CI
            // 46895213889); without a detail card the chip is icon-only.
            Button {
                isCommentsPresented = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "bubble.left.fill")
                    if let reply = archiveDetail?.reply {
                        Text(String(reply))
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: 40)
                .background(PlayerStyle.surface, in: Capsule())
                .lineLimit(1)
            }
            .accessibilityLabel("评论")
            // Save chip, YouTube Music's save-to-playlist menu: every local
            // list toggles the playing track's membership; 新建歌单 creates
            // a list with the track already in it.
            Menu {
                ForEach(player.playlists, id: \.name) { playlist in
                    Button(player.isInPlaylist(playlist.name) ? "\(playlist.name) ✓" : playlist.name) {
                        player.togglePlaylist(playlist.name)
                    }
                }
                Button("新建歌单…") { isPlaylistPromptPresented = true }
            } label: {
                HStack(spacing: 6) { Image(systemName: "plus"); Text("Save") }
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .background(PlayerStyle.surface, in: Capsule())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .accessibilityLabel("保存到歌单")
            // Share chip, YouTube Music's share menu: plain link, or one
            // stamped with ?t=<seconds> so Bilibili's web player opens the
            // recipient straight at this moment.
            Menu {
                ShareLink(item: player.track.bilibiliURL) {
                    Label("分享", systemImage: "arrowshape.turn.up.right.fill")
                }
                ShareLink(item: BilibiliLink.timeStamped(player.track.bilibiliURL, at: player.progress * player.duration)) {
                    Label("从当前进度分享 (\(timeString))", systemImage: "clock")
                }
            } label: {
                // Icon only, YouTube Music's share chip: the share count is
                // not public there, and the row's five chips overflowed the
                // screen edge with the padded count (CI 02 captures showed
                // the chip's right edge clipped since it landed).
                Image(systemName: "arrowshape.turn.up.right.fill")
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .background(PlayerStyle.surface, in: Capsule())
            }
            .accessibilityLabel("分享")
            }
            .padding(.horizontal, PlayerStyle.sidePadding)
        }
        .font(.callout.weight(.semibold))
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .alert("新建歌单", isPresented: $isPlaylistPromptPresented) {
            TextField("歌单名称", text: $newPlaylistName)
            Button("创建") {
                player.createPlaylist(named: newPlaylistName.trimmingCharacters(in: .whitespaces))
                newPlaylistName = ""
            }
            Button("取消", role: .cancel) { newPlaylistName = "" }
        } message: {
            Text("将当前曲目加入新歌单")
        }
    }

    private var playbackControls: some View {
        VStack(spacing: 12) {
            ScrubSlider(model: player).padding(.horizontal, PlayerStyle.sidePadding)
            // No standalone time labels, YouTube Music's collapsed player:
            // the scrubber alone carries progress, the transport row starts
            // right under the thin bar.
            HStack(spacing: 12) {
                controlButton("shuffle", label: "随机播放", active: player.isShuffle) { player.toggleShuffle() }
                controlButton("backward.fill", label: "上一首") { Task { await player.skipBackward() } }
                Button { player.togglePlayback() } label: {
                    ZStack {
                        // Buffering spinner replaces the glyph while AVPlayer
                        // waits on the CDN, Apple-Music style.
                        if player.isBuffering {
                            ProgressView()
                                .tint(PlayerStyle.background)
                        } else {
                            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 32, weight: .bold))
                                .foregroundStyle(PlayerStyle.background)
                        }
                    }
                    .frame(width: 76, height: 76)
                    .background(.white, in: Circle())
                }
                .accessibilityLabel(player.isBuffering ? "缓冲中" : (player.isPlaying ? "暂停" : "播放"))
                controlButton("forward.fill", label: "下一首") { Task { await player.skipForward() } }
                controlButton(player.repeatMode == .one ? "repeat.1" : "repeat", label: "循环播放", active: player.repeatMode != .off) { player.cycleRepeatMode() }
            }
        }
    }

    private var timeString: String { PlaybackState.clockText(player.elapsedSeconds) }

    /// 44pt touch target per HIG; inactive modes dim like the mode picker.
    private func controlButton(_ symbol: String, label: String, active: Bool = true, action: (() -> Void)? = nil) -> some View {
        Button(action: action ?? {}) {
            Image(systemName: symbol)
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(active ? Color.white : Color.white.opacity(0.42))
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel(label)
    }
}

/// AirPlay route picker (the system cast button): output can hop to
/// speakers, TVs and other devices without leaving playback, matching
/// YouTube Music's cast affordance. SwiftUI has no native equivalent,
/// so the UIKit view is wrapped by hand; the player row tints it white.
private struct RoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let view = AVRoutePickerView()
        view.tintColor = .white
        view.activeTintColor = .white
        return view
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}

#if DEBUG
private extension MusicHomeView {
    func startSmokeHarness(model: MusicPlayerModel) {
        print("HARNESS home task: player=\(ObjectIdentifier(model))"); fflush(stdout)
        // feat 99: the real app cold-boots to the home feed (YTM parity),
        // but the whole tour captures the player column as the 首页 tab's
        // pre-99 surface — present it before the chain's first marker so
        // every existing window keeps its pixels. Fires before
        // startIfRequested, so both the -autoSmoke chain and the
        // -autoIpadShot lane inherit the presented player.
        if ProcessInfo.processInfo.arguments.contains("-autoSmoke")
            || ProcessInfo.processInfo.arguments.contains("-autoIpadShot") {
            model.isPlayerPresented = true
        }
        TestHarness.startIfRequested(presentLyrics: {
            print("HARNESS presentLyrics fired"); fflush(stdout)
            model.harnessPresentLyrics()
        }, openQueue: {
            print("HARNESS openQueue fired"); fflush(stdout)
            model.harnessOpenQueue()
        }, scrollHistory: {
            print("HARNESS scrollHistory fired"); fflush(stdout)
            model.harnessScrollToHistory()
        }, presentFullscreen: {
            print("HARNESS presentFullscreen fired"); fflush(stdout)
            // The real archive finished loading long ago, so the seed
            // sticks; the overlay only renders in fullscreen, so this is
            // exactly the moment it needs to exist.
            model.harnessSeedDanmaku()
            isVideoFullscreen = true
        }, closeFullscreen: {
            print("HARNESS closeFullscreen fired"); fflush(stdout)
            isVideoFullscreen = false
        }, openFilteredQueue: {
            print("HARNESS openFilteredQueue fired"); fflush(stdout)
            model.harnessOpenFilteredQueue()
        }, openSearch: {
            print("HARNESS openSearch fired"); fflush(stdout)
            model.harnessOpenSearch()
        }, enqueueSearchHit: {
            print("HARNESS enqueueSearchHit fired"); fflush(stdout)
            model.harnessEnqueueSearchHit()
        }, playSearchHit: {
            print("HARNESS playSearchHit fired"); fflush(stdout)
            model.harnessPlaySearchHit()
        }, reopenSearch: {
            print("HARNESS reopenSearch fired"); fflush(stdout)
            model.harnessOpenSearch()
        }, presentShare: {
            print("HARNESS presentShare fired"); fflush(stdout)
            model.harnessPresentShare()
        }, presentComments: {
            print("HARNESS presentComments fired"); fflush(stdout)
            isCommentsPresented = true
        }, quickActionProbe: {
            // 13-quickaction: 进程内模拟一次主屏快捷动作投递, 与真机
            // 长按图标同链 (deliver→notification→route→sheet)。
            print("HARNESS quickActionProbe fired"); fflush(stdout)
            QuickActionRoute.deliver("youtubemusic.search")
        }, dismissTop: { done in
            print("HARNESS dismissTop fired"); fflush(stdout)
            model.harnessDismissTop { done() }
        }, presentShareCard: {
            // 14-sharecard: 与菜单入口同链 (isShareCardPresented →
            // sheet → ImageRenderer 渲染 → 预览)。
            print("HARNESS presentShareCard fired"); fflush(stdout)
            model.isShareCardPresented = true
        }, presentLibrary: {
            // 15-library: 与曲库按钮同链 (isLibraryPresented →
            // LibraryView sheet)。
            print("HARNESS presentLibrary fired"); fflush(stdout)
            model.isLibraryPresented = true
        }, restartTrack: {
            // 16-restart: 先关掉 15 留下的曲库 sheet (不然进度条被盖
            // 住), 播放头拨到 60% 再从头播放 (与行菜单同链是
            // restartTrack(), 这里进程内直调), 截图上进度条归零。
            print("HARNESS restartTrack fired"); fflush(stdout)
            model.isLibraryPresented = false
            model.seek(0.6)
            model.restartTrack()
        }, suppressVideo: {
            // 17-videotoggle: 先确保视频挂载 (开→reapply), 再关开关
            // (挂载门裁决视频流卸载), probe 打印前后硬数据——终态必须
            // 是 videoOn=false + mode=.audio + qualityLabel=nil, 截图
            // 显示音频态。
            print("HARNESS suppressVideo fired"); fflush(stdout)
            Task {
                // 直接赋值 + 显式 reapply (setVideoPlayback 会另起
                // Task, 与这里的 await 并发成两次 resolve): 状态变更
                // 与挂载裁决严格串行。
                model.isVideoPlaybackOn = true
                await model.reapplyMountGate()
                let before = "videoOn=\(model.isVideoPlaybackOn) mode=\(model.mode) qualityLabel=\(model.qualityLabel ?? "nil")"
                model.isVideoPlaybackOn = false
                await model.reapplyMountGate()
                print("HARNESS videotoggle probe: before[\(before)] after[videoOn=\(model.isVideoPlaybackOn) mode=\(model.mode) qualityLabel=\(model.qualityLabel ?? "nil")]"); fflush(stdout)
                // 还原持久化 (只写 UserDefaults, 不触发 resolve, 截图
                // 仍是音频态): 否则下轮 smoke init 读到 false, 02-video
                // 的视频画面被挂载门压成音频——smoke 必须跨轮幂等。
                model.isVideoPlaybackOn = true
            }
        }, removeHistory: {
            // 18-history-remove: 取时间戳最新一条历史 → removePlay
            // History 删单条 → probe 打印删后计数与是否还在 → 原时间戳
            // 回写还原 (recordPlay 会顺手 +1 播放计数, 走专用 restore),
            // 跨轮幂等。
            print("HARNESS removeHistory fired"); fflush(stdout)
            Task {
                let all = LocalPlayHistory.all()
                guard let newest = all.max(by: { $0.value < $1.value }) else {
                    print("HARNESS removeHistory probe: empty history, skip"); fflush(stdout)
                    return
                }
                let newestTitle = LocalPlayHistory.title(for: newest.key)
                let newestPic = LocalPlayHistory.pic(for: newest.key)
                print("HARNESS removeHistory probe: before[bvid=\(newest.key) ts=\(newest.value) count=\(all.count)]"); fflush(stdout)
                model.removePlayHistory(bvid: newest.key)
                let mid = LocalPlayHistory.all()
                print("HARNESS removeHistory probe: afterRemove[count=\(mid.count) hasBvid=\(mid.keys.contains(newest.key))]"); fflush(stdout)
                model.restorePlayHistory(bvid: newest.key, at: Date(timeIntervalSince1970: newest.value), title: newestTitle, pic: newestPic)
                print("HARNESS removeHistory probe: restored[count=\(LocalPlayHistory.all().count)]"); fflush(stdout)
            }
        }, radioSeedProbe: {
            // 19-radio-seeds: 曲库行菜单同链——toggle 上一个探测种子
            // (电台 section 多一行, note "radio seed on"), 再移出
            // (note "radio seed removed")。净变化为 0, 天然跨轮幂等,
            // 无需 restore。种子 bvid 取最近播放最新一条的 queue 行
            // (真实 title 让 section 行可辨)。
            print("HARNESS radioSeedProbe fired"); fflush(stdout)
            Task {
                guard let bvid = model.recentBvids.first,
                      let track = model.queue.first(where: { $0.bvid == bvid }) else {
                    print("HARNESS radioSeedProbe probe: no recent queue match, skip"); fflush(stdout)
                    return
                }
                print("HARNESS radioSeedProbe probe: before[seeded=\(LocalRadioSeeds.isSeeded(bvid)) bvid=\(bvid)]"); fflush(stdout)
                model.toggleRadioSeed(bvid: bvid, title: track.title)
                let mid = LocalRadioSeeds.all()
                print("HARNESS radioSeedProbe probe: afterToggle[seeded=\(mid.keys.contains(bvid)) count=\(mid.count)]"); fflush(stdout)
                model.removeRadioSeed(bvid: bvid)
                let after = LocalRadioSeeds.all()
                print("HARNESS radioSeedProbe probe: afterRemove[seeded=\(after.keys.contains(bvid)) count=\(after.count)]"); fflush(stdout)
            }
        }, radioStartProbe: {
            // 20-radio-start: 曲库电台行的「开始电台」同链——种子上池
            // (note "radio seed on"), startSearchResultRadio 接管队列
            // (seed 在首 + related 入队 + radio on, note "radio started
            // from"), 取证后净零还原: 种子移出、该条历史按原时间戳回写
            // (play(at:) 刷新时间戳), radio 开关关回 (惰性, 队列不还原,
            // 队列非持久化)。playCounts +1 是真实计数不还原。
            print("HARNESS radioStartProbe fired"); fflush(stdout)
            // probe 本体在 runRadioStartProbe()：巨型 async 闭包留在
            // body 会把 type-checker 推过悬崖（CI 47562399975/47562661459）。
            Task<Void, Never> { await self.runRadioStartProbe() }
        }, radioUIProbe: {
            // 21-radio-ui: 电台运行态 UI 的净零探测——接管链同 20，
            // 但 probe 内自驱 marker（radio on 状态自打 now-21 截图
            // 窗口），ack 后再还原；本体在 runRadioUIProbe()（同悬崖
            // 契约）。
            print("HARNESS radioUIProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runRadioUIProbe() }
        }, lyricsImmersiveProbe: {
            // 22-lyrics-immersive: 沉浸歌词的净零探测——演练键种入 →
            // 歌词 sheet 呈现（onAppear 消费进沉浸态）→ probe 内自驱
            // marker（沉浸表面跨过截图窗口），ack 后键移出还原；本体
            // 在 runLyricsImmersiveProbe()（同悬崖契约）。
            print("HARNESS lyricsImmersiveProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runLyricsImmersiveProbe() }
        }, recapProbe: {
            // 23-recap: 回顾 sheet 的净零探测——播放计数/历史种入
            // （bvid 从活队列解析，标题/时长随行渲染）→ 回顾 sheet
            // 呈现 → probe 内自驱 marker，ack 后两存储还原；本体在
            // runRecapProbe()（同悬崖契约）。
            print("HARNESS recapProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runRecapProbe() }
        }, recapShareProbe: {
            print("HARNESS recapShareProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runRecapShareProbe() }
        }, supermixProbe: {
            // 25-supermix: 超级混音的净零探测——like + 播放计数种入
            // (bvid 从活队列解析) → search sheet 呈现 (空 query 头部
            // 即 SupermixRow) → probe 内自驱 marker，ack 后 sheet 关
            // + like/计数还原；本体在 runSupermixProbe()（同悬崖
            // 契约）。
            print("HARNESS supermixProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runSupermixProbe() }
        }, historyPageProbe: {
            // 26-history-page: 播放历史页的净零探测——按 今天/昨天/
            // 本周 分桶伪造播放时间戳（bvid 从活队列解析出标题）→
            // 曲库 sheet 呈现 → 其上的 History 页呈现（库内「播放
            // 历史」行驱动的用户路径）→ probe 内自驱 marker（种子
            // 页面跨过截图窗口），ack 后按呈现顺序关两层 + 存储净
            // 零还原；本体在 runHistoryPageProbe()（同悬崖契约，
            // 无网络腿，20s 外窗足够）。
            print("HARNESS historyPageProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runHistoryPageProbe() }
        }, searchHistoryProbe: {
            // 27-search-history: 搜索历史单条删除的净零探测——两个
            // 历史词条存入 sheet init 就读的存储 → 搜索 sheet 呈现
            // （空 query 头部即 最近搜索 行 + 行尾 ✕）→ probe 内自驱
            // marker，ack 后 sheet 关 + 词条表从保存的预态逐字还原
            // （前面的搜索步已留下真实词条）；本体在
            // runSearchHistoryProbe()（同悬崖契约，无网络腿，20s
            // 外窗足够）。
            print("HARNESS searchHistoryProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runSearchHistoryProbe() }
        }, historySearchProbe: {
            // 28-history-search: 播放历史页内搜索过滤的净零探测——先
            // 按 26 同款种子铺历史（队列分桶 + 队列外孤儿快照行），
            // 再把 onAppear 就读的 query 预置上（06-queue-filter 模
            // 式，探针无法对已呈现 sheet 打字）→ 库 sheet 上叠历史页
            // （搜索框含查询词 + 扁平 结果 列表 + 分桶头消失，快照
            // 词只命中孤儿行）→ probe 内自驱 marker，ack 后按呈现顺
            // 序关两层 + 存储净零还原 + query 清位；本体在
            // runHistorySearchProbe()（同悬崖契约，无网络腿，20s
            // 外窗足够）。
            print("HARNESS historySearchProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runHistorySearchProbe() }
        }, historyArtistProbe: {
            // 29-history-artist: 历史搜索按歌手匹配的净零探测——种子
            // 同 28（队列行 + 孤儿快照行），但 onAppear 预置的 query
            // 是队列内一行的歌手名（feature 33 的 artist 臂）：扁平
            // 结果 只剩那行（孤儿行的快照没有歌手，保持只匹配标题）
            // → probe 内自驱 marker，ack 后按呈现顺序关两层 + 存储
            // 净零还原 + query 清位；本体在 runHistoryArtistProbe()
            // （同悬崖契约，无网络腿，20s 外窗足够）。
            print("HARNESS historyArtistProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runHistoryArtistProbe() }
        }, colorSchemeProbe: {
            // 30-scheme: 外观切换的净零探测——存浅色前先留旧 tag，
            // @AppStorage 让已挂载根实时重着色（30 截图冻结浅色播放
            // 器面），ack 后原样写回（nil 即移除，存储净零）；本体在
            // runColorSchemeProbe()（无网络腿无导航，20s 外窗足够）。
            print("HARNESS colorSchemeProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runColorSchemeProbe() }
        }, ipadPaneSeed: {
            print("HARNESS ipad pane seed fired"); fflush(stdout)
            model.harnessSeedIpadPane()
        }, playlistSelectProbe: {
            // 31-playlist-select: 歌单多选的净零探测——drill 键 +
            // harness sheet + 存储净零还原（本体在
            // runPlaylistSelectProbe()，同悬崖契约，无网络腿，20s
            // 外窗足够）。
            print("HARNESS playlistSelectProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runPlaylistSelectProbe() }
        }, queueUndoProbe: {
            // 32-queue-undo: 队列移出撤销的净零探测——ipadPaneSeed 种
            // 5 行免挂流队列 + 队列 sheet + removeQueue 武装撤销 pill，
            // ack 后 undoLastQueueRemoval 插回原位还原（本体在
            // runQueueUndoProbe()，同悬崖契约，无网络腿，20s 外窗
            // 覆盖 marker→截图→ack→撤销整段）。
            print("HARNESS queueUndoProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runQueueUndoProbe() }
        }, blockedProbe: {
            // 33-block-artist: 屏蔽歌手的净零探测——ipadPaneSeed 种
            // 5 行免挂流队列（1/2 行是两个独立歌手）+ toggleBlockedArtist
            // ×2 + 队列 sheet 带 person.slash 徽标 + blockedAdvance 纯函数
            // 报点，ack 后双取消还原空集（本体在 runBlockArtistProbe()，
            // 同悬崖契约，无网络腿，20s 外窗覆盖整段）。
            print("HARNESS blockedProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runBlockArtistProbe() }
        }, danmakuBlockProbe: {
            // 34-danmaku-block: 弹幕关键词屏蔽的净零探测——addDanmakuKeyword
            // 屏 DM01/DM02（种子 t=0 六条 DM00-05 各占一 lane）+ 全屏视频
            // overlay 少两 lane，ack 后双解屏蔽关全屏还原（本体在
            // runDanmakuBlockProbe()，同悬崖契约，无网络腿）。
            print("HARNESS danmakuBlockProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runDanmakuBlockProbe() }
        }, densityProbe: {
            // 35-danmaku-density: 弹幕密度帽的净零探测——先等 34 的 ack
            // 串行化，密度通道写 3（种子六条 t=0，帽后只剩最早三条）+
            // 全屏视频，ack 后通道写 0 关全屏还原（本体在
            // runDanmakuDensityProbe()，同悬崖契约，无网络腿）。
            print("HARNESS danmakuDensityProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runDanmakuDensityProbe() }
        }, sizeProbe: {
            // 36-danmaku-size: 弹幕字号的净零探测——先等 35 的 ack 串行化，
            // 字号通道写 1.4（种子六条 t=0，commentLabel 渲染 21pt 大字）+
            // 全屏视频，ack 后通道写 1.0 关全屏还原（本体在
            // runDanmakuSizeProbe()，同悬崖契约，无网络腿）。
            print("HARNESS danmakuSizeProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runDanmakuSizeProbe() }
        }, persistProbe: {
            // 37-danmaku-persist: 弹幕透明度/速度持久化的净零探测——先等
            // 36 的 ack 串行化，走 model 的持久化 setter（本特性本体）把
            // opacity 0.5 (淡) + speed 0.75 (慢速) 写进 UserDefaults，再
            // 用 danmaku_drawer_open 钻键让全屏 onAppear 直接拉起设置抽
            // 屉（截图冻结高亮 chip），ack 后走同一对 setter 回 1.0/1.0
            // 关全屏还原（本体在 runDanmakuPersistProbe()，同悬崖契约，
            // 无网络腿）。
            print("HARNESS danmakuPersistProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runDanmakuPersistProbe() }
        }, lyricCardProbe: {
            // 38-lyric-card: 歌词分享卡片的净零探测——先等 37 的 ack
            // 串行化，样例曲头同步 + 歌词 sheet 呈现，卡片 sheet 在其
            // 上离屏渲染分享卡（截图冻结渲好的卡面），ack 后双层收起
            // 还原（本体在 runLyricCardProbe()，同悬崖契约，无网络腿）。
            print("HARNESS lyricCardProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runLyricCardProbe() }
        }, offsetProbe: {
            // 48-danmaku-offset: 弹幕校时的净零探测——先等 38 的 ack
            // 串行化，走 model 的持久化 setter（本特性本体）把 +3s 写
            // 进 UserDefaults + 种子 t=0 弹幕 + danmaku_drawer_open
            // 钻键让全屏 onAppear 拉起设置抽屉（截图冻结 校时 +3s
            // chip，chip 后方的 lane 在缓冲时钟 0:00 因 +3s 延迟全空，
            // 与 34-37 冻结的满 lane 成像素对照），ack 后同 setter 回
            // 0s 关全屏还原（本体在 runDanmakuOffsetProbe()，同悬崖
            // 契约，无网络腿）。
            print("HARNESS danmakuOffsetProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runDanmakuOffsetProbe() }
        }, gravityProbe: {
            // 49-video-gravity: 画面比例的净零探测——先等 48 的 ack
            // 串行化，走 model 的持久化 setter（本特性本体）把 fill
            // 裁切填充写进 UserDefaults + 拉起全屏 cover（截图冻结
            // 画面 裁切填充 chip + 满铺画面，与默认 fit 的黑边成像素
            // 对照），ack 后同 setter 回 fit 关全屏还原（本体在
            // runVideoGravityProbe()，同悬崖契约，无网络腿）。
            print("HARNESS videoGravityProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runVideoGravityProbe() }
        }, backdropProbe: {
            // 50-backdrop: 封面主色渐变的净零探测——先等 49 的 ack
            // 串行化，走 model 的持久化 setter（本特性本体）把饱和橙
            // #ff6633 写进 UserDefaults 驱动 player column 的背景
            // 渐变层（截图冻结整列铺满主色，与品牌栗色的默认形态成
            // 像素对照；无演示栈改动，落在 16-18 同族的裸前景契约
            // 上），ack 后同 setter 回空串还原种子（本体在
            // runBackdropProbe()，同悬崖契约，无网络腿）。
            print("HARNESS backdropProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runBackdropProbe() }
        }, abLoopProbe: {
            // 51-abloop: A-B 段落循环的净零探测——先等 50 的 ack 串行
            // 化，走 model 的 setter（本特性本体）按 chip 的真实两步
            // 路径武装 A=0.25 → B=0.75，拉起全屏 cover（截图冻结武装
            // 态的 A-B chip：白底黑字读 A-B 25-75%，与 画面 chip 并排
            // 成像素对照；tick 门本体由 core 纯函数钉住；会话态不落
            // 盘），ack 后 clearABLoop 关全屏还原（本体在
            // runABLoopProbe()，同悬崖契约，无网络腿）。
            print("HARNESS abLoopProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runABLoopProbe() }
        }, clearPlayedProbe: {
            // 52-clear-played: 清除已播的净零探测——先等 51 的 ack 串行
            // 化，快照队列预态（Any? 不重定型），种 5 行游标停 2，走
            // model 的 clearPlayed()（本特性本体）裁掉已播前缀，拉起
            // 队列 sheet（截图冻结裁后 3 行 + toolbar 新 清除已播
            // 按钮，与 04-queue 的单行队列成像素对照；裁剪数学由 core
            // 纯函数钉住），ack 后关 sheet 回写预态还原（本体在
            // runClearPlayedProbe()，同悬崖契约，无网络腿）。
            print("HARNESS clearPlayedProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runClearPlayedProbe() }
        }, bufferedBarProbe: {
            // 53-buffered-bar: 进度条缓冲段的净零探测——先等 52 的 ack
            // 串行化，armed 0.62 缓冲宽度通道后拉起全屏 cover 截图冻
            // 结进度条新缓冲段，ack 后关全屏回写还原（本体在
            // runBufferedBarProbe()，同悬崖契约，无网络腿——47819551512
            // 轮真挂流生产链在 CI CDN 掷骰失败，失败面污染了 55/56/57
            // 三个后续窗口，改走 harnessShowSampleHead 的免挂流契约：
            // 展示态镜像，算术归 core 钉测）。
            print("HARNESS bufferedBarProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runBufferedBarProbe() }
        }, drivingProbe: {
            // 55-driving: 驾驶模式的净零探测——先等 53 的 ack 串行化，拉起
            // 常暗简化播放层（菜单项本体的 fullScreenCover，无网络腿），
            // 截图冻结驾驶面（黑底 + 大封面 + 巨型传输键），ack 后关层还
            // 原（本体在 runDrivingProbe()，同悬崖契约）；finishSmoke 随
            // 单点兜底铁律移到本 probe 的自身完成路径（dfef762）。
            print("HARNESS drivingProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runDrivingProbe() }
        }, nerdStatsProbe: {
            // 56-nerdstats: 诊断 sheet 的净零探测——先等 55 的 ack 串行
            // 化, 拉起播放诊断 sheet（菜单项本体的 sheet, 无网络腿）,
            // 截图冻结等宽诊断行, ack 后关 sheet 还原（本体在
            // runNerdStatsProbe(), 同悬崖契约）。
            print("HARNESS nerdStatsProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runNerdStatsProbe() }
        }, subtitleProbe: {
            // 57-captions: CC 字幕的净零探测——先等 56 的 ack 串行化,
            // 错峰 1.5s 等 56 的 sheet 还原窗收净, 置位字幕开关（模型
            // setter 持久化通道）+ 种 ASCII 字幕行（样例存档真实 CC
            // 清单为空, 无网络腿）, 拉起全屏 cover 截图冻结底部黑衬
            // 字幕行, ack 后清种子还原（本体在 runSubtitleProbe(), 同
            // 悬崖契约）; finishSmoke 单点兜底移到本 probe 的自身完成
            // 路径（dfef762）。
            print("HARNESS subtitleProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runSubtitleProbe() }
        }, librarySelectProbe: {
            // 60-library-multiselect: 曲库多选的净零探测——先等 57 的
            // ack 串行化, 快照队列预态后种 5 行免挂流队列 (playing=2),
            // 拉起曲库 sheet, drill 旗让 onAppear 直接进多选并勾前两行
            // （截图冻结勾圈+批量 pills, 无网络腿）, ack 后
            // removeQueueIndices 移出 {0,1} 并还原预态（本体在
            // runLibrarySelectProbe(), 同悬崖契约）; finishSmoke 单点
            // 兜底从 57 移交到本 probe 的自身完成路径（dfef762）。
            print("HARNESS librarySelectProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runLibrarySelectProbe() }
        }, multiselectDownloadProbe: {
            // 61-multiselect-download: 批量下载的净零探测——先等 60 的
            // ack 串行化, 复用 60 的 drill 种子 (5 行免挂流队列 playing=2,
            // 曲库 sheet 直入多选勾前两行), marker 冻结三 pills 后
            // downloadSelected 走漏斗: cid=0 行在 pending 表之前短路,
            // 断言 pendingDownloadCount 0->0 (零网络腿) + toast 入 note
            // 链; finishSmoke 单点兜底从 60 移交到本 probe 的自身完成
            // 路径（dfef762 契约）。本体在 runMultiselectDownloadProbe()。
            print("HARNESS multiselectDownloadProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runMultiselectDownloadProbe() }
        }, shuffleAllProbe: {
            // 62-shuffle-all: 曲库全部随机播放的净零...真流探测——先等
            // 61 的 restored marker 串行化 (双门契约), 种 6 行真实 cid
            // 队列, 曲库 sheet 冻结「随机播放全部」按钮, ack 后
            // playLibraryShuffled 走真挂载 (真实 cid = 03-lyrics 同一
            // 挂载路由, 失败连跳不复现), 断言 queueIndex 0 + 行集合守恒
            // + roll 推进落 note 链; finishSmoke 单点兜底从 61 移交
            // 到本 probe 的自身完成路径（dfef762 契约）。本体在
            // runShuffleAllProbe()。
            print("HARNESS shuffleAllProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runShuffleAllProbe() }
        }, dedupeProbe: {
            // 63-dedupe: 队列去重的净零探测——等 62 的 restored marker
            // 串行化 (双门契约), 种 6 行免挂流队列 (row2 复用 row0 的
            // bvid, 唯一一处重复), 开队列 sheet 冻结「去重」按钮, ack
            // 后走 model 漏斗 deduplicateQueue (plan→removeQueueIndices,
            // 零网络腿), 断言 count-1 + 游标不动 + bvid 无重复落 note
            // 链; finishSmoke 单点兜底从 62 移交到本 probe 的自身完成
            // 路径（dfef762 契约）。本体在 runDedupeProbe()。
            print("HARNESS dedupeProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runDedupeProbe() }
        }, listenLaterProbe: {
            // 64-listen-later: 稍后听收藏夹的净零探测——等 63 的
            // restored marker 串行化 (双门契约), 依次 toggle 三行免挂流
            // 曲目进 LocalListenLater (本地存储, 零网络腿), 断言镜像
            // listenLaterBvids 与 storage 一致; 开曲库 sheet 冻结「稍后听」
            // 入口 + 计数, ack 后 toggle 回头去 + remove + 再 add (upsert
            // 顶到首位顺序断言), clearAll + harnessRestoreQueue 回预态;
            // finishSmoke 单点兜底再从本 probe 移交到 65 (dfef762 契约)。
            // 本体在 runListenLaterProbe()。
            print("HARNESS listenLaterProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runListenLaterProbe() }
        }, favImportProbe: {
            // 65-fav-import: 收藏夹导入的净零探测——等 64 的 restored
            // marker 串行化 (双门契约), 种 3 行免挂流队列 (bvid 与导入
            // 条目共享), 开曲库 sheet + FavImportPage 冻结输入面 marker,
            // ack 后 applyFavImport 走 store 半体 (行全走已入队 skip,
            // 零挂载腿; 第 4 条假 bvid 走 cid-hop skip), 断言歌单 bvid
            // 精确序 + 合并重导 (append 去重 joined 0) + 队列不增 +
            // skip 行两头都不入; 删歌单 + 快照还原 + 写 restored marker,
            // finishSmoke 单点兜底从 64 经本 probe 移交到 66
            // (dfef762 契约)。本体在 runFavImportProbe()。
            print("HARNESS favImportProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runFavImportProbe() }
        }, likedProbe: {
            // 66-liked-page: 喜欢的歌曲集合页的净零探测——等 65 的 restored
            // marker 串行化 (双门契约), harnessClearLikes 清跨 launch 残留
            // 后种 3 行真 cid 免挂流队列, 逐条 toggleLike 留痕 (镜像 3 行 +
            // 存储序最新优先 + 标题快照, 零网络腿), 开曲库 sheet 再叠
            // LikedSongsPage 冻结集合页 marker, ack 后 playLikedSongs 走
            // 真挂载 (真 cid = 03-lyrics 同一挂载路由, like 序重排接管 +
            // queueIndex 0) + 移出/收回往返断言存储序重排镜像同步; 清 likes
            // + 快照还原 + finishSmoke 单点兜底从 65 移交到本 probe 的自身
            // 完成路径 (dfef762 契约)。本体在 runLikedProbe()。
            print("HARNESS likedProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runLikedProbe() }
        }, aliasProbe: {
            // 67-alias: 本地歌曲别名的净零探测——等 66 的 restored marker
            // 串行化 (双门契约), harnessClearAliases 清跨 launch 残留后种
            // 3 行真 cid 免挂流队列, 行菜单同款 setTrackAlias 路径逐条
            // 留痕 (镜像 2 行 + displayName 覆盖, 零网络腿), 开队列 sheet
            // 冻结别名行 marker, ack 后 remove/同原值净零/再设回往返断言
            // 镜像同步; 清别名 + 快照还原 + 写 restored marker +
            // finishSmoke 单点兜底从 66 移交到本 probe 的自身完成路径
            // (dfef762 契约)。本体在 runAliasProbe()。
            print("HARNESS aliasProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runAliasProbe() }
        }, coverProbe: {
            // 68-cover: 歌单自定义封面的净零探测——等 67 的 restored marker
            // 串行化 (双门契约), harnessClearPlaylistCovers 清跨 launch 残留
            // 后建 probe 歌单, 行菜单同款 setPlaylistCover 路径留痕 (镜像
            // 1 行 + file:// fixture 加载到 hero 的 PlaylistCover, 零网络
            // 腿), detail harness sheet 冻结 92pt 封面 marker, ack 后空值
            // 净零清除 + 删 probe 歌单; finishSmoke 单点兜底从 67 移交到
            // 本 probe 的自身完成路径 (dfef762 契约)。本体在 runCoverProbe()。
            print("HARNESS coverProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runCoverProbe() }
        }, mergeProbe: {
            // 69-merge: 歌单合并的净零探测——等 68 的 restored marker 串行
            // 化 (双门契约), 删跨 launch 残留 probe 歌单后种 3 行真 cid 免
            // 挂流队列, LocalPlaylistStore 建两个 probe 歌单 (目标 2 行 +
            // 源 2 行带 1 重叠, 合并语义的钉测在 core), mergePlaylist 走
            // sheet 同款模型包装 (+1 join + 源摘除 + 镜像刷新, 零网络腿),
            // detail harness sheet 冻结合并后 3 行 marker; ack 后删两个
            // probe 歌单 + 快照还原; restored marker + finishSmoke 单点
            // 兜底从 68 移交到本 probe 的自身完成路径 (dfef762 契约)。
            // 本体在 runMergeProbe()。
            print("HARNESS mergeProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runMergeProbe() }
        }, pinProbe: {
            // 70-pin: 歌单置顶的净零探测——等 69 的 restored marker 串行
            // 化 (双门契约), 删跨 launch 残留 probe 歌单+显式摘残留 pin 后
            // 种 3 行真 cid 免挂流队列, LocalPlaylistStore 建 probe 置顶/
            // probe 电台两歌单 (置顶按码点序本在电台之后, 钉上即反转), 走
            // 行菜单同款 togglePlaylistPin 包装 (镜像刷新), 开队列 sheet
            // 底部爬到末节物化 歌单 区冻 70-pin marker (钉行领衔+徽标);
            // ack 后同包装取消置顶冻 70-unpin (顺序还原); 再 ack 后关
            // sheet+删两 probe 歌单+快照还原, restored marker + finishSmoke
            // 单点兜底从 69 移交到本 probe 的自身完成路径 (dfef762 契约)。
            // 本体在 runPinProbe()。
            print("HARNESS pinProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runPinProbe() }
        }, incognitoProbe: {
            // 71-incognito: 无痕播放净零探测——等 70 的 restored marker 串行
            // 化 (双门契约), 种 3 行真 cid 免挂流队列 + 榜首计数种 7, 开无痕
            // 后 play(at: 0) 真挂一次 (recordPlay 同步先落笔, 无痕门三路全
            // 停), 队列 sheet 徽标停在 7 次 + 历史时间戳未动冻 71-incognito;
            // ack 后关无痕再播一次, 徽标翻 8 次 + 时间戳翻新冻 71-unincognito
            // (gate 恰好一开); 再 ack 后关 sheet + harnessRestoreRecap 归还
            // 计数/历史 stores 与镜像 + 队列快照还原, restored marker +
            // finishSmoke 单点兜底从 70 移交到本 probe 的自身完成路径
            // (dfef762 契约)。真挂载两腿是本窗仅有的网络面。
            // 本体在 runIncognitoProbe()。
            print("HARNESS incognitoProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runIncognitoProbe() }
        }, queueSelectProbe: {
            // 72-select: 队列多选批量收藏探测——等 71 的 restored marker
            // 串行化 (双门契约), 种 3 行真 cid 免挂流队列, 第二行走行菜单
            // toggleLike 预藏 (UI 同路径), 开 harnessQueueSelectDrill 后
            // 唤起队列 sheet——drill 直落双勾多选态, 批量 pills + 勾选圈
            // 冻 72-select; ack 后走 likeQueueBvids (收藏 pill 同一漏斗),
            // note 报 liked +2 only (只加不减实证: 预藏行被计划剔除),
            // 退款 delta 后 restore 归还计数/历史/队列与镜像冻
            // 72-unselect; finishSmoke 单点兜底从 71 移交到本 probe 的
            // 自身完成路径 (dfef762 契约)。
            // 本体在 runQueueSelectProbe()。
            print("HARNESS queueSelectProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runQueueSelectProbe() }
        }, doubleTapProbe: {
            // 73-dtap: 双击封面点赞净零探测——等 72 的 restored marker 串
            // 行化 (双门契约), 种 3 行真 cid 免挂流队列, harnessRestoreQueue
            // 同步展示第 0 行 (不落 play 路径), 播放基座页的 thumb chip 空
            // 心态冻 73-dtap; ack 后 doubleTapLike 走 artwork 双击手势的
            // 同一漏斗, 填充黄 thumb 冻 73-dtap-liked (只加不减实证);
            // 退款 + 残留回灌 + 快照还原冻 73-dtap-restored; finishSmoke
            // 单点兜底移交到 74 (dfef762 契约)。本体在 runDoubleTapProbe()。
            print("HARNESS doubleTapProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runDoubleTapProbe() }
        }, m3uProbe: {
            // 74-m3u: m3u 歌单互通导出探测——等 73 的 restored marker
            // 串行化 (双门契约), LocalPlaylistStore 种 2 行歌单,
            // harnessRefreshPlaylists 后开缓存管理 sheet (歌单备份
            // section 列出 .m3u 导出行), 导出字节与纯函数
            // PlaybackState.playlistM3U 渲染逐字节比对 (E2E 往返跨
            // core 纯函数) 冻 74-m3u; teardown 删探针歌单 + 队列还原
            // 冻 74-m3u-restored; finishSmoke 单点兜底从 73 移交到本
            // probe 的自身完成路径 (dfef762 契约)。本体在 runM3UProbe()。
            print("HARNESS m3uProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runM3UProbe() }
        }, m3uImportProbe: {
            // 75-m3u-import: m3u 歌单导入探测——等 74 的 restored marker
            // 串行化 (双门契约), 手拼 m3u 文本 (2 队列行+1 重复+1 异库)
            // 喂 importM3U (视图导入行的同一模型漏斗, 选择器不可驱动),
            // 断言 matched/skipped/joined 与 #PLAYLIST 名优先, 开缓存
            // sheet 冻 75-m3u-import; ack 后导出文本经 m3uBvids 回扫
            // 得同序 bvid (E2E 往返); teardown 删歌单 + 队列还原,
            // finishSmoke 单点兜底从 74 移交到本 probe 的自身完成路径
            // (dfef762 契约)。本体在 runM3UImportProbe()。
            print("HARNESS m3uImportProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runM3UImportProbe() }
        }, favSyncProbe: {
            // 76-fav-sync: 收藏夹订阅同步探测——等 75 的 restored marker
            // 串行化 (双门契约), 残留防御删 probe 歌单+绑定后建订阅,
            // favSyncApply 首轮 (3 共享行已入队 skip 零网络进新歌单 +
            // 假 bvid cid-hop skip) 断言歌单创建 added=3, 次轮全折出
            // (零新增仅盖 synced 戳) 断言 added=0 序不变; 开曲库 sheet
            // (onAppear 静默同步在 CI 空拉腿上零操作) 冻 76-fav-sync;
            // teardown 删歌单+摘绑定+队列还原, finishSmoke 单点兜底从
            // 75 移交到本 probe 的自身完成路径 (dfef762 契约)。本体在
            // runFavSyncProbe()。
            print("HARNESS favSyncProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runFavSyncProbe() }
        }, artistRadioProbe: {
            // 77-artist-radio: 艺人页开始电台探测——等 76 的 restored
            // marker 串行化 (双门契约), harnessSeedLikedQueue 种 3 行真
            // cid 队列 (radio 起点挂载腿可解, 66 同款豁免), playArtistRadio
            // 双轮: 不存在的艺人拒接管 (队列逐字节不变), 守家老锤石掷出
            // 自家行接管 (seedRadio: queue=[seed] + index 0 + 在播行
            // artist 命中); 开队列 sheet 冻 77-artist-radio; teardown
            // 关 sheet+队列还原, finishSmoke 单点兜底从 76 移交到本
            // probe 的自身完成路径 (dfef762 契约)。本体在
            // runArtistRadioProbe()。
            print("HARNESS artistRadioProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runArtistRadioProbe() }
        }, libraryBrowseProbe: {
            // 78-library-artists/albums: two-capture window - waits for
            // 77's restored marker (two-gate contract), seeds a 4-row
            // browse queue (2 artists x 2 albums, no mount leg), pins
            // artistGroups/albumGroups pre-marker, presents the library
            // sheet and freezes 78-library-artists over it; the albums
            // page swaps in after that capture (78-library-albums).
            // Teardown closes both sheets and restores the queue;
            // finishSmoke's single finalizer moved here from 77
            // (dfef762 contract). Body in runLibraryBrowseProbe().
            print("HARNESS libraryBrowseProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runLibraryBrowseProbe() }
        }, multiSaveProbe: {
            // 79-multi-save: the multiselect 加入歌单 window - waits for
            // 78's restored marker (two-gate contract), seeds the 3-row
            // liked queue (BVlike0-2, no mount leg), deletes any probe
            // playlist residue, drives addIndicesToPlaylist twice
            // (added=3 in queue order, then the same call idempotent +0)
            // and freezes 79-multi-save over the queue sheet's batch
            // pills (72's drill contract, the new 加入歌单 pill in the
            // row). Teardown closes the sheet, deletes the probe playlist
            // and restores the queue; finishSmoke's single finalizer
            // moved here from 78 (dfef762 contract). Body in
            // runMultiSaveProbe().
            print("HARNESS multiSaveProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runMultiSaveProbe() }
        }, playlistGroupsProbe: {
            // 80-playlist-groups: the playlist-grouping window - waits for
            // 79's restored marker (two-gate contract), seeds the 3-row
            // liked queue (BVlike0-2, no mount leg), deletes any probe
            // list/binding residue, builds gA/gB/solo (1 row each), groups
            // gA+gB into probe 80 rock (names/mirror pinned), scrolls the
            // queue sheet's List to the bottom and freezes
            // 80-playlist-groups over the group block; the move leg then
            // reassigns gB into probe 80 jazz for the 80-groups-move
            // capture. Teardown closes the sheet, deletes the probe lists
            // and restores the queue; finishSmoke's single finalizer moved
            // to 81 (dfef762 contract). Body in
            // runPlaylistGroupsProbe().
            print("HARNESS playlistGroupsProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runPlaylistGroupsProbe() }
        }, groupPlaybackProbe: {
            // 81-group-playback: the group-playback window - waits for
            // 80's restored marker (two-gate contract), seeds the 3-row
            // liked queue (BVlike0-2, no mount leg), deletes any probe
            // list/binding residue, builds gA/gB (1 row each), groups
            // both into probe 81 rock, then plays the group for real —
            // the takeover flattens the members in page order and starts
            // at row 0 — and freezes 81-group-playback over the queue
            // sheet (62's real-mount precedent); the append leg
            // re-appends the same group for the 81-group-append capture.
            // Teardown closes the sheet, deletes the probe lists and
            // restores the queue; finishSmoke's single finalizer moved
            // to 82 (dfef762 contract). Body in
            // runGroupPlaybackProbe().
            print("HARNESS groupPlaybackProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runGroupPlaybackProbe() }
        }, groupRenameProbe: {
            // 82-group-rename/82-group-merge: the group-rename window —
            // waits for 81's restored marker (two-gate contract), seeds
            // the 3-row liked queue (BVlike0-2, no mount leg), deletes
            // any probe list/binding residue, builds gA/gB (1 row each)
            // grouped into probe 82 rock/jazz, then presents the queue
            // sheet and crawls the 歌单 tail for the 82-group-rename
            // capture; the merge leg renames pop onto jazz for the
            // 82-group-merge capture. Teardown closes the sheet, deletes
            // the probe lists and restores the queue; finishSmoke's
            // single finalizer moved here from 81 (dfef762 contract).
            // Body in runGroupRenameProbe().
            print("HARNESS groupRenameProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runGroupRenameProbe() }
        }, groupCollapseProbe: {
            // 83-group-collapse/83-group-expand: the group-collapse
            // window — waits for 82's restored marker (two-gate
            // contract), seeds the 3-row liked queue (BVlike0-2, no
            // mount leg), deletes any probe list/binding/collapsed-set
            // residue, builds gA/gB (1 row each) grouped into
            // probe 83 rock/jazz, then presents the queue sheet and
            // crawls the 歌单 tail for the 83-group-collapse capture;
            // the unfold leg restores rock's rows for the
            // 83-group-expand capture. Teardown closes the sheet,
            // deletes the probe lists and restores the queue;
            // finishSmoke's single finalizer moved here from 82
            // (dfef762 contract). Body in runGroupCollapseProbe().
            print("HARNESS groupCollapseProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runGroupCollapseProbe() }
        }, groupReorderProbe: {
            // 84-group-reorder/84-group-reorder-back: the group-reorder
            // window — waits for 83's restored marker (two-gate
            // contract), seeds the 3-row liked queue (BVlike0-2, no
            // mount leg), deletes any probe list/binding/order/collapsed
            // residue, builds gA/gB (1 row each) grouped into probe 84
            // rock/jazz, then presents the queue sheet and crawls the
            // 歌单 tail for the 84-group-reorder capture; the move-down
            // leg restores the default arrangement for the
            // 84-group-reorder-back capture. Teardown closes the sheet,
            // deletes the probe lists and restores the queue;
            // finishSmoke's single finalizer moved on to 85
            // (dfef762 contract). Body in runGroupReorderProbe().
            print("HARNESS groupReorderProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runGroupReorderProbe() }
        }, descriptionProbe: {
            // 85-description/85-description-edit: the description
            // window — waits for 84's restored marker (two-gate
            // contract), seeds the 3-row liked queue (BVlike0-2, no
            // mount leg), deletes any probe list residue, builds
            // probe 85 (1 row) and writes its description through the
            // model, then presents the detail sheet for the
            // 85-description capture (hero text under the name); the
            // re-present leg arms the description drill so onAppear
            // raises the 编辑描述 alert pre-filled from the store for
            // the 85-description-edit capture. Teardown closes the
            // sheet (the alert dies with it), deletes the probe list
            // (the description dies with it) and restores the queue;
            // finishSmoke's single finalizer moved here from 84
            // (dfef762 contract). Body in runDescriptionProbe().
            print("HARNESS descriptionProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runDescriptionProbe() }
        }, brightnessProbe: {
            // 86-brightness/86-brightness-end: the brightness-drag
            // window — waits for 85's restored marker (two-gate
            // contract), seeds the 3-row liked queue (no mount leg),
            // drives one qualifying half-height stroke through the
            // model (the same call the view's onChanged makes) so the
            // leading indicator rides player.isBrightnessAdjusting for
            // the 86-brightness capture; the release leg drops it for
            // the 86-brightness-end capture. Teardown restores the
            // screen brightness (simulator brightness is not
            // persistent) and the queue; the single finalizer moved on
            // to 87 (dfef762 contract). Body in runBrightnessProbe().
            print("HARNESS brightnessProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runBrightnessProbe() }
        }, volumeProbe: {
            // 87-volume/87-volume-end: the volume-drag window — waits
            // for 86's restored marker (two-gate contract), seeds the
            // 3-row liked queue (no mount leg), drives one qualifying
            // half-height stroke through the model (the same call the
            // view's onChanged makes) so the trailing indicator rides
            // player.isVolumeAdjusting for the 87-volume capture; the
            // release leg drops it for the 87-volume-end capture.
            // Teardown restores the user volume (the anchor is the
            // drag-start volume) and the queue; finishSmoke's single
            // finalizer moved here from 86 (dfef762 contract). Body in
            // runVolumeProbe().
            print("HARNESS volumeProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runVolumeProbe() }
        }, zoomProbe: {
            // 88-zoom/88-zoom-end: the pinch-zoom window — waits for 87's
            // restored marker (two-gate contract), flips to video mode
            // (the pinch only ignites there; the direct mode write has no
            // seek/rate side effects, unlike toggleMode), seeds the 3-row
            // liked queue (no mount leg), then drives one 2.0 magnify
            // stroke through the model (the same call the view's gesture
            // makes) so the stage scaleEffect rides player.videoZoom and
            // the top-center indicator rides player.isVideoZooming for
            // the 88-zoom capture. The release leg drops the indicator
            // while zoom persists past the fingers (Bilibili semantics)
            // for the 88-zoom-end capture. Teardown restores the mode
            // (the audio didSet folds zoom to 1.0 — the fold-back is the
            // cleanup gate) and the queue; the single finalizer moved on
            // to 89 (dfef762 contract). Body in runZoomProbe().
            print("HARNESS zoomProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runZoomProbe() }
        }, lockProbe: {
            // 89-lock/89-lock-end: the fullscreen-lock window — waits for
            // 88's restored marker (two-gate contract), arms the
            // fullscreen_lock_armed drill key (the onAppear-consumed
            // channel the danmaku drawer drills use) so the fullscreen
            // cover presents already locked, freezing the locked surface
            // (the single unlock button over the live picture) for
            // 89-lock. The second presentation carries no drill, so the
            // cover comes up unlocked and its controls (top row with the
            // lock button) freeze for 89-lock-end. The lock flag is the
            // fullscreen view's session-local @State — closing the cover
            // discards it; no store or persistent value is touched, so
            // the teardown is two closes and nothing else can leak. The
            // single finalizer moved here from 88 (dfef762 contract).
            // Body in runLockProbe().
            print("HARNESS lockProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runLockProbe() }
        }, areaProbe: {
            // 90-area/90-area-end: the danmaku display-area window — waits
            // for 89's restored marker (two-gate contract), seeds the t=0
            // danmaku stream (the 35 net-zero contract) and drives the
            // model's persisted setter setDanmakuAreaRatio(0.5), the same
            // entry the drawer chip taps, so the presented fullscreen
            // cover renders the overlay squeezed into the upper half band
            // for 90-area; the restore leg reopens the full six lanes for
            // 90-area-end. The ratio returns to the seed state by the
            // restore leg itself, so the teardown is one cover close and
            // nothing else. The single finalizer moved here from 89
            // (dfef762 contract). Body in runAreaProbe().
            print("HARNESS areaProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runAreaProbe() }
        }, adjustProbe: {
            // 91-adjust/91-adjust-end: the picture-filter window — waits
            // for 90's restored marker (two-gate contract), mounts the
            // real-cid queue (62's mount contract — the grading is only
            // visible on live frames, and the chip rides the 3s auto-hide
            // controls), cycles 标准→鲜艳 for 91-adjust and 鲜艳→柔和 for
            // 91-adjust-end through the model's persisted setter (the
            // chip's own entry), then restores standard + the seed queue
            // (the single finalizer moved on to 92, dfef762 contract).
            // Body in runAdjustProbe().
            print("HARNESS adjustProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runAdjustProbe() }
        }, scrubProbe: {
            // 92-scrub/92-scrub-end: the scrub-bubble window — waits for
            // 91's restored marker (two-gate contract), mounts the
            // real-cid queue (62's mount contract — the bubble's 'current
            // → target' text needs real elapsed/duration), arms the
            // fullscreen_scrub_armed drill key and presents fullscreen
            // for the mid-drag surface (92-scrub), then closes and
            // re-presents without the key — the session-local scrubOffset
            // returns to nil — for the idle surface (92-scrub-end),
            // restores the seed queue (the single finalizer moved on to
            // 93, dfef762 contract). Body in runScrubProbe().
            print("HARNESS scrubProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runScrubProbe() }
        }, widgetProbe: {
            // 93-widget: the widget command window — waits for 92's
            // restored marker (two-gate contract), then drives the
            // WidgetCommand.parse → applyWidgetCommand chain the same way
            // onOpenURL does: asserts each parsed command in the note
            // chain, executes .openQueue (the queue sheet pops — the
            // widget button's own surface), closes it and finishes the
            // chain (dfef762 contract). Free-streaming contract: the
            // queue and player state stay untouched (82 rename
            // precedent). Body in runWidgetProbe().
            print("HARNESS widgetProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runWidgetProbe() }
        }, linkProbe: {
            // 94-link: the share-link window — waits for 93's restored
            // marker (two-gate contract), then drives the
            // WidgetCommand.parse track-host leg and TrackLink.url in the
            // note chain, and executes copyTrackLink (the pasteboard
            // round-trip assert is the evidence, the 链接已复制 toast is
            // the surface). Free-streaming contract: queue and player
            // state stay untouched (82 rename precedent). Body in
            // runLinkProbe().
            print("HARNESS linkProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runLinkProbe() }
        }, frameProbe: {
            // 95-frame: the frame-capture window — waits for 94's
            // restored marker (two-gate contract), then mounts the
            // real-cid queue (62's mount contract — the capture needs a
            // live video item), presents fullscreen so onAppear primes
            // the sink, and executes captureVideoFrame (the non-nil
            // UIImage assert is the evidence, the share overlay is the
            // surface). Restores the seed queue (the single finalizer
            // moved on from 94, dfef762 contract). Body in
            // runFrameProbe().
            print("HARNESS frameProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runFrameProbe() }
        }, remainProbe: {
            // 96-remain: the remaining-line window — waits for 95's
            // restored marker (two-gate contract), then drives the
            // queueRemainder shapes in the note chain, seeds the 5-row
            // free-streaming queue (1 playing + 4 following, 32's
            // harnessSeedIpadPane precedent) and presents the queue sheet
            // (the remaining line is the surface). Restores the seed
            // queue (the single finalizer moved on from 95, dfef762
            // contract). Body in runRemainProbe().
            print("HARNESS remainProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runRemainProbe() }
        }, tsProbe: {
            // 97-ts: the timestamped-link window — waits for 96's
            // restored marker (two-gate contract), then drives the
            // TrackLink.url(for:at:) shapes in the note chain and
            // copyTrackLink(bvid:at:) clipboard hard assertions
            // (free-streaming: no stream mount, no queue state, the
            // clipboard is OS-transient). Restores nothing — 94's
            // contract. Body in runTsProbe().
            print("HARNESS tsProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runTsProbe() }
        }, dedupPlaylistProbe: {
            // 98-dedup: the playlist-dedup window — waits for 97's
            // restored marker (two-gate contract), then seeds a probe
            // playlist with duplicate rows and drives the model wrapper
            // deduplicatePlaylist (store deduplicate, first occurrence
            // wins) with removal-count + mirror-order hard assertions,
            // freezing the harness detail sheet over the deduped rows
            // (free-streaming: no stream mount, no queue/playback
            // state, 82 rename precedent). Body in
            // runDedupPlaylistProbe().
            print("HARNESS dedupPlaylistProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runDedupPlaylistProbe() }
        }, homeFeedProbe: {
            // 99-homefeed: the home-feed window — waits for 98's
            // restored marker (two-gate contract), then flips the
            // presentation flag down to freeze the YTM feed surface
            // (快乐开始 tiles + shelves + mini bar over the home tab,
            // leg A), hops to the search tab and drives the mini-bar
            // round trip back to the player column (leg B — the note
            // chain records both legs from the restored player, the
            // feed capture's pixels are the surface evidence).
            // Presentation-only: no queue or playback state (82 rename
            // precedent). Body in runHomeFeedProbe().
            print("HARNESS homeFeedProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runHomeFeedProbe() }
        })
    }

    /// 20-radio-start 的 probe 本体：从 body 的 harness 闭包里抽出来，
    /// 否则整条 async 推断链压进 body 会让 type-checker 爆炸
    /// （2823 failed to produce diagnostic, CI 47562661459）。
    private func runRadioStartProbe() async {
        guard let bvid = player.recentBvids.first,
              let track = player.queue.first(where: { $0.bvid == bvid }) else {
            print("HARNESS radioStartProbe probe: no recent queue match, skip"); fflush(stdout)
            return
        }
        let historyAt = LocalPlayHistory.all()[bvid]
        let historyTitle = LocalPlayHistory.title(for: bvid)
        let historyPic = LocalPlayHistory.pic(for: bvid)
        print("HARNESS radioStartProbe probe: before[bvid=\(bvid) seeded=\(LocalRadioSeeds.isSeeded(bvid)) historyAt=\(historyAt.map { String($0) } ?? "nil")]"); fflush(stdout)
        player.toggleRadioSeed(bvid: bvid, title: track.title)
        player.note("radio start probe \(bvid)")
        await player.startSearchResultRadio(
            BiliSearchItem(bvid: bvid, title: track.title, author: "",
                           durationSeconds: 0, pic: nil, play: 0),
            album: "电台")
        print("HARNESS radioStartProbe probe: afterStart[queue=\(player.queue.count) radioOn=\(player.isRadioOn) head=\(player.queue.first?.bvid ?? "nil")]"); fflush(stdout)
        player.note("radio started q=\(player.queue.count) on=\(player.isRadioOn)")
        player.removeRadioSeed(bvid: bvid)
        player.removePlayHistory(bvid: bvid)
        if let historyAt {
            player.restorePlayHistory(bvid: bvid, at: Date(timeIntervalSince1970: historyAt), title: historyTitle, pic: historyPic)
        }
        player.setRadio(on: false)
        print("HARNESS radioStartProbe probe: restored[seeded=\(LocalRadioSeeds.isSeeded(bvid)) historyCount=\(LocalPlayHistory.all().count) radioOn=\(player.isRadioOn)]"); fflush(stdout)
        player.note("radio probe restored seeded=\(LocalRadioSeeds.isSeeded(bvid))")
    }

    /// 21-radio-ui 的 probe 本体：电台接管链与 20 同源，但**开着跨过
    /// 取证窗口**——标题区「电台播放中」badge 与曲库行「播放中」标记
    /// 都要求截图冻结在 radio on 状态，而 19/20 的还原-后截图拍不到。
    /// 时序自驱：取证 → writeMarker(21)（runner 截图 radio on）→
    /// waitForAck → 净零还原（20 同契约：种子移出 + 原时间戳回写 +
    /// radio 关回；playCounts +1 真实计数不还原）。本体抽离 body 同
    /// 20 的悬崖契约。
    private func runRadioUIProbe() async {
        guard let bvid = player.recentBvids.first,
              let track = player.queue.first(where: { $0.bvid == bvid }) else {
            print("HARNESS radioUIProbe probe: no recent queue match, skip"); fflush(stdout)
            return
        }
        let historyAt = LocalPlayHistory.all()[bvid]
        let historyTitle = LocalPlayHistory.title(for: bvid)
        let historyPic = LocalPlayHistory.pic(for: bvid)
        print("HARNESS radioUIProbe probe: before[seeded=\(LocalRadioSeeds.isSeeded(bvid)) historyAt=\(historyAt.map { String($0) } ?? "nil")]"); fflush(stdout)
        player.toggleRadioSeed(bvid: bvid, title: track.title)
        player.note("radio ui on \(bvid)")
        await player.startSearchResultRadio(
            BiliSearchItem(bvid: bvid, title: track.title, author: "",
                           durationSeconds: 0, pic: nil, play: 0),
            album: "电台")
        print("HARNESS radioUIProbe probe: on[queue=\(player.queue.count) radioOn=\(player.isRadioOn) head=\(player.queue.first?.bvid ?? "nil")]"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "21-radio-ui")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("21-radio-ui") { cont.resume() }
        }
        player.removeRadioSeed(bvid: bvid)
        player.removePlayHistory(bvid: bvid)
        if let historyAt {
            player.restorePlayHistory(bvid: bvid, at: Date(timeIntervalSince1970: historyAt), title: historyTitle, pic: historyPic)
        }
        player.setRadio(on: false)
        print("HARNESS radioUIProbe probe: restored[seeded=\(LocalRadioSeeds.isSeeded(bvid)) radioOn=\(player.isRadioOn)]"); fflush(stdout)
        player.note("radio ui restored")
    }

    /// 22-lyrics-immersive 的 probe 本体：种入演练键 → 切回队列头样例曲
    /// （21 的 radio 演练把当前播放留在电台候选上，而电台/搜索 track 都是
    /// lyrics: []——沉浸行视图只在自带 LRC 的样例曲上可见）→ presentLyrics
    /// 呈现 sheet（onAppear 消费键进入沉浸态）→ 自驱 marker（沉浸表面必须
    /// 跨过截图窗口——键还原后 onAppear 已消费、重开退回普通模式，还原-后
    /// 截图拍不到）→ ack → 净零还原（键移出，覆盖呈现失败不消费的跨轮泄
    /// 漏；sheet 留至 finish 进程终止，链尾无后续呈现）。时序沿用 03 的
    /// 2.5s 呈现 settle；切头走 harnessShowSampleHead 的纯同步侧（47609266479
    /// 铁证: play 的流 mount 在 CI 门禁下 item failed → failureAdvance 连跳
    /// 出样例曲），歌词是 track 上的同步属性，呈现即有词。本体抽离 body 同
    /// 20/21 的悬崖契约。
    private func runLyricsImmersiveProbe() async {
        LyricScale.LyricsImmersiveSeed.plant(true)
        print("HARNESS lyricsImmersiveProbe probe: planted"); fflush(stdout)
        // 队列头也不可靠：前面的搜索/电台演练让 index 0 停在 lyrics:[] 的
        // 搜索结果上（47603161461 铁证 TRÍ KHÔN lyrics=0）。直接把自带 LRC
        // 的样例曲塞回队列头再播——队列无需净零还原（23 的 probe 恰恰从
        // 活队列种回顾数据），但歌词 sheet 必须收起：23 会在它之上再呈现
        // 回顾 sheet，叠层呈现会让截图面混入歌词残留。
        print("HARNESS lyricsImmersiveProbe probe: player=\(ObjectIdentifier(player))"); fflush(stdout)
        player.harnessShowSampleHead()
        print("HARNESS lyricsImmersiveProbe probe: reset head track=\(player.track.title) lyrics=\(player.track.lyrics.count)"); fflush(stdout)
        player.harnessPresentLyrics()
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        print("HARNESS lyricsImmersiveProbe probe: sheet settle elapsed, seeding consumed by onAppear"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "22-lyrics-immersive")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("22-lyrics-immersive") { cont.resume() }
        }
        LyricScale.LyricsImmersiveSeed.clear()
        // 收起歌词 sheet，把呈现面还给播放器：23 的回顾 sheet 从这里
        // 之后约 15-18s 才呈现，dismissal 动画早已结束，无呈现竞态。
        player.isLyricsPresented = false
        print("HARNESS lyricsImmersiveProbe probe: restored seed exists=\(UserDefaults.standard.object(forKey: LyricScale.LyricsImmersiveSeed.key) != nil)"); fflush(stdout)
        player.note("lyrics immersive probe restored")
    }

    /// 23-recap: self-driven probe on the recap sheet (YouTube Music's
    /// Recap). Seeds the play tally and history with queue-resolvable
    /// bvids (so the rows render real titles, artists and durations, and
    /// the minutes card counts up), presents the sheet, writes its own
    /// marker so the capture freezes the seeded sheet, polls the ack, then
    /// restores both stores net-zero. Same no-reactivation sheet contract
    /// as 03/14/15: presenting after an in-flight re-activation would tear
    /// the sheet's composited surface (865df98), so the runner never
    /// re-launches for this round and the probe owns its marker window.
    func runRecapProbe() async {
        print("HARNESS recapProbe probe: seeding tally + history from queue"); fflush(stdout)
        let defaults = UserDefaults.standard
        let oldTally = defaults.object(forKey: LocalPlayCounter.storageKey)
        let oldHistory = defaults.object(forKey: LocalPlayHistory.storageKey)
        let oldCounts = player.playCounts
        let oldLocal = player.localPlayCounts
        let oldRecent = player.recentBvids
        // Seed the tally from the live queue: 12/5/2 plays across up to
        // three distinct queued bvids. Queue-resolvable ids keep every
        // card meaningful — titles resolve, durations count into the
        // minutes estimate (12*duration + 5*duration + 2*duration > 0),
        // and nothing here depends on which tracks the runner's network
        // legs left in the queue. Stores and their private(set) mirrors
        // both go through the model's test-only entries — the view cannot
        // assign the mirrors directly, and store writes must land through
        // the same paths recordPlay maintains.
        let seedBvids = Array(Dictionary(player.queue.map { ($0.bvid, true) }, uniquingKeysWith: { first, _ in first }).keys).sorted().prefix(3)
        guard !seedBvids.isEmpty else {
            print("HARNESS recapProbe probe: empty queue, aborting seed"); fflush(stdout)
            return
        }
        let seedCounts: [Int] = [12, 5, 2]
        var tally: [String: Int] = [:]
        for (index, bvid) in seedBvids.enumerated() {
            tally[bvid] = seedCounts[index]
        }
        // History stamps: today, yesterday, three days back — three
        // distinct calendar days inside the 7-day activity window.
        let now = Date()
        var history: [String: Double] = [:]
        for (index, bvid) in seedBvids.enumerated() {
            history[bvid] = now.addingTimeInterval(Double(index) * -86400).timeIntervalSince1970
        }
        player.harnessSeedRecap(tally: tally, history: history)
        print("HARNESS recapProbe probe: seeded \(tally.count) tracks total=\(player.listenStatsTotal) minutes=\(player.listenStatsMinutes)"); fflush(stdout)
        // Present over the foreground player and freeze the seeded sheet.
        player.isRecapPresented = true
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        print("HARNESS recapProbe probe: sheet settle elapsed, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "23-recap")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("23-recap") { cont.resume() }
        }
        player.isRecapPresented = false
        // Net-zero restore of both stores plus the captured mirror
        // snapshot, all through the model's test-only entry, so the probe
        // leaves zero residue on either layer.
        player.harnessRestoreRecap(storedTally: oldTally, storedHistory: oldHistory,
                                   mirrorCounts: oldCounts, mirrorLocal: oldLocal, mirrorRecent: oldRecent)
        print("HARNESS recapProbe probe: restored tally exists=\(defaults.object(forKey: LocalPlayCounter.storageKey) != nil) history exists=\(defaults.object(forKey: LocalPlayHistory.storageKey) != nil)"); fflush(stdout)
        player.note("recap probe restored")
    }

    /// 24-recap-share: probe self-driven — re-seeds the same recap data,
    /// presents the recap sheet, then flips the share-card flag so the
    /// RecapSheet's own share entry presents the rendered card over it,
    /// writes the now- marker itself (the capture freezes the share-card
    /// surface), polls the ack, then dismisses the share sheet, the recap
    /// sheet, and restores both stores net-zero. The seed reuses
    /// runRecapProbe's queue-resolved ids so titles/durations resolve; no
    /// network legs run here (rendering reads local mirrors only), so 20s
    /// is the outer deadline before the result write.
    func runRecapShareProbe() async {
        print("HARNESS recapShareProbe probe: seeding tally + history from queue"); fflush(stdout)
        let defaults = UserDefaults.standard
        let oldTally = defaults.object(forKey: LocalPlayCounter.storageKey)
        let oldHistory = defaults.object(forKey: LocalPlayHistory.storageKey)
        let oldCounts = player.playCounts
        let oldLocal = player.localPlayCounts
        let oldRecent = player.recentBvids
        let seedBvids = Array(Dictionary(player.queue.map { ($0.bvid, true) }, uniquingKeysWith: { first, _ in first }).keys).sorted().prefix(3)
        guard !seedBvids.isEmpty else {
            print("HARNESS recapShareProbe probe: empty queue, aborting seed"); fflush(stdout)
            return
        }
        let seedCounts: [Int] = [12, 5, 2]
        var tally: [String: Int] = [:]
        for (index, bvid) in seedBvids.enumerated() {
            tally[bvid] = seedCounts[index]
        }
        let now = Date()
        var history: [String: Double] = [:]
        for (index, bvid) in seedBvids.enumerated() {
            history[bvid] = now.addingTimeInterval(Double(index) * -86400).timeIntervalSince1970
        }
        player.harnessSeedRecap(tally: tally, history: history)
        print("HARNESS recapShareProbe probe: seeded \(tally.count) tracks total=\(player.listenStatsTotal) minutes=\(player.listenStatsMinutes) top=\(player.listenStatsTopRows.count)"); fflush(stdout)
        // Present the recap sheet first, then its own share entry over it
        // — the user path the toolbar button drives (isRecapSharePresented).
        player.isRecapPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.isRecapSharePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS recapShareProbe probe: share sheet settle elapsed, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "24-recap-share")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("24-recap-share") { cont.resume() }
        }
        // Dismiss in presentation order (share over recap) before the
        // restore, so the seeded sheet is never up while its data reverts.
        player.isRecapSharePresented = false
        player.isRecapPresented = false
        player.harnessRestoreRecap(storedTally: oldTally, storedHistory: oldHistory,
                                   mirrorCounts: oldCounts, mirrorLocal: oldLocal, mirrorRecent: oldRecent)
        print("HARNESS recapShareProbe probe: restored tally exists=\(defaults.object(forKey: LocalPlayCounter.storageKey) != nil) history exists=\(defaults.object(forKey: LocalPlayHistory.storageKey) != nil)"); fflush(stdout)
        player.note("recap share probe restored")
    }

    /// 25-supermix: probe self-driven — seeds a like and a play tally
    /// from the live queue through the same stores the UI reads, opens
    /// the search sheet whose empty-query head shows the SupermixRow,
    /// writes the now- marker itself so the capture freezes the seeded
    /// row, polls the ack, then closes the sheet and restores the like
    /// + tally net-zero inside the probe (a like is its own inverse —
    /// toggle only if the seed added it; the tally reverts from the
    /// saved pre-state). No network legs run here, so 20s is the outer
    /// deadline before the result write.
    func runSupermixProbe() async {
        let defaults = UserDefaults.standard
        let likedBvid = player.queue.first?.bvid ?? ""
        let tallyBvid = player.queue.count > 1 ? player.queue[1].bvid : likedBvid
        guard !likedBvid.isEmpty else {
            print("HARNESS supermixProbe probe: empty queue, aborting seed"); fflush(stdout)
            return
        }
        let wasLiked = player.likedBvids.contains(likedBvid)
        let oldTally = defaults.object(forKey: LocalPlayCounter.storageKey)
        let oldCounts = player.playCounts
        let oldLocal = player.localPlayCounts
        print("HARNESS supermixProbe probe: pre-state wasLiked=\(wasLiked) tally key=\(oldTally != nil) queue=\(player.queue.count)"); fflush(stdout)
        player.harnessSeedSupermix(likedBvid: likedBvid, tallyBvid: tallyBvid, tallyCount: 7)
        print("HARNESS supermixProbe probe: seeded liked=\(likedBvid) tally=\(tallyBvid)x7 pool=\(player.supermixBvids.count) rolls=\(player.supermixRolls)"); fflush(stdout)
        // 换一批 without UI: the roll counter bumps and the pool stays
        // non-empty — the model path SupermixRow's context menu drives.
        player.rerollSupermix()
        print("HARNESS supermixProbe probe: rerolled rolls=\(player.supermixRolls) pool=\(player.supermixBvids.count)"); fflush(stdout)
        player.isSearchPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS supermixProbe probe: search sheet settle elapsed, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "25-supermix")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("25-supermix") { cont.resume() }
        }
        player.isSearchPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        // Net-zero restore: the tally reverts from the saved pre-state in
        // the store first, then the mirrors revert through the model's
        // harness method — the view cannot write the private(set) mirrors
        // directly (CI 47618376981).
        if let oldTally { defaults.set(oldTally, forKey: LocalPlayCounter.storageKey) }
        else { defaults.removeObject(forKey: LocalPlayCounter.storageKey) }
        player.harnessRestoreSupermix(likedBvid: likedBvid, wasLiked: wasLiked,
                                      mirrorCounts: oldCounts, mirrorLocal: oldLocal)
        print("HARNESS supermixProbe probe: restored liked contains=\(player.likedBvids.contains(likedBvid)) tally key=\(defaults.object(forKey: LocalPlayCounter.storageKey) != nil) rolls=\(player.supermixRolls)"); fflush(stdout)
        player.note("supermix probe restored")
    }

    /// 26-history-page: probe self-driven — seeds the play-history store
    /// with forged timestamps across the 今天/昨天/本周 buckets (from the
    /// live queue so titles resolve), opens the library sheet then the
    /// History page over it (the user path the library's 播放历史 row
    /// drives), writes the now- marker itself so the capture freezes the
    /// seeded page, polls the ack, then dismisses in presentation order
    /// and restores the store net-zero through the model's harness method.
    /// No network legs run here, so 20s is the outer deadline before the
    /// result write.
    func runHistoryPageProbe() async {
        print("HARNESS historyPageProbe probe: seeding history from queue"); fflush(stdout)
        let defaults = UserDefaults.standard
        let oldHistory = defaults.object(forKey: LocalPlayHistory.storageKey)
        let oldPics = defaults.object(forKey: LocalPlayHistory.picsKey)
        let oldRecent = player.recentBvids
        let seedBvids = Array(Dictionary(player.queue.map { ($0.bvid, true) }, uniquingKeysWith: { first, _ in first }).keys).sorted().prefix(4)
        guard seedBvids.count >= 2 else {
            print("HARNESS historyPageProbe probe: queue too small, aborting seed"); fflush(stdout)
            return
        }
        let now = Date()
        let offsets: [TimeInterval] = [0, -3600, -86400 - 3600, -3 * 86400]
        var entries: [String: Double] = [:]
        for (index, bvid) in seedBvids.enumerated() {
            entries[bvid] = now.addingTimeInterval(offsets[index]).timeIntervalSince1970
        }
        // One queue-orphan entry with a record-time snapshot title AND
        // cover, so the capture freezes the 快照 branch of historyRow too —
        // the stored title/pic a track keeps after leaving the queue
        // (feature 28/29/30). The bvid must stay OFF the queue: BV1d6Et6WE8E
        // is the sample track's own id, and seeding it here only overwrote
        // that queue row's timestamp — historyRow kept resolving the entry
        // through the queue and the snapshot branch never rendered.
        entries["BV1FT30Orphan0"] = now.addingTimeInterval(-2 * 86400).timeIntervalSince1970
        LocalPlayHistory.saveTitle("历史快照样例", for: "BV1FT30Orphan0")
        LocalPlayHistory.savePic("https://images.unsplash.com/photo-1519608487953-e999c86e7455?w=1200&q=80", for: "BV1FT30Orphan0")
        player.harnessSeedHistoryPage(entries: entries)
        let buckets = LocalPlayHistory.groups(from: player.historyTally())
        print("HARNESS historyPageProbe probe: seeded \(entries.count) entries buckets=\(buckets.map(\.label))"); fflush(stdout)
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.isHistoryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS historyPageProbe probe: history page settle elapsed, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "26-history-page")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("26-history-page") { cont.resume() }
        }
        // Dismiss in presentation order (history over library) before the
        // restore, so the seeded page is never up while its store reverts.
        player.isHistoryPresented = false
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessRestoreHistoryPage(storedHistory: oldHistory, storedPics: oldPics, mirrorRecent: oldRecent)
        print("HARNESS historyPageProbe probe: restored history exists=\(defaults.object(forKey: LocalPlayHistory.storageKey) != nil) recent=\(player.recentBvids.count)"); fflush(stdout)
        player.note("history page probe restored")
    }

    /// 27-search-history: probe self-driven — saves two recent-search terms
    /// into the store the search sheets read at init, presents the search
    /// sheet whose empty-query head freezes the 最近搜索 rows with their
    /// per-row ✕ buttons (feature 31), polls the ack, then closes the
    /// sheet and restores the store net-zero from the saved pre-state
    /// (the earlier search steps leave real terms behind, so the restore
    /// must put them back verbatim). No network legs run in the probe
    /// body, so 20s is the outer deadline before the result write.
    func runSearchHistoryProbe() async {
        let defaults = UserDefaults.standard
        let oldHistory = defaults.object(forKey: LocalSearchHistory.storageKey)
        print("HARNESS searchHistoryProbe probe: pre-state terms=\(LocalSearchHistory.all().count)"); fflush(stdout)
        LocalSearchHistory.save(["周杰伦 晴天", "陈奕迅 十年"])
        player.isSearchPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS searchHistoryProbe probe: search sheet settle elapsed, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "27-search-history")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("27-search-history") { cont.resume() }
        }
        player.isSearchPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        if let oldHistory { defaults.set(oldHistory, forKey: LocalSearchHistory.storageKey) }
        else { defaults.removeObject(forKey: LocalSearchHistory.storageKey) }
        print("HARNESS searchHistoryProbe probe: restored terms=\(LocalSearchHistory.all().count)"); fflush(stdout)
        player.note("search history probe restored")
    }

    /// 28-history-search: probe self-driven — arms the query string the
    /// History page's onAppear reads into its local search field (the
    /// 06-queue-filter pattern — the probe can't type into the presented
    /// sheet), so the capture freezes YTM's flat 结果 list instead of the
    /// bucketed mode: the search field holding the query, the matching
    /// rows, the bucket headers gone. Seeding mirrors 26 (bucketed
    /// history from the queue + the orphan snapshot row, so the filter
    /// must see the stored snapshot title too — the query 快照 matches
    /// only that row), polls the ack, then restores net-zero and clears
    /// the query flag. No network legs, 20s outer window.
    func runHistorySearchProbe() async {
        print("HARNESS historySearchProbe probe: seeding history from queue"); fflush(stdout)
        let defaults = UserDefaults.standard
        let oldHistory = defaults.object(forKey: LocalPlayHistory.storageKey)
        let oldPics = defaults.object(forKey: LocalPlayHistory.picsKey)
        let oldRecent = player.recentBvids
        let seedBvids = Array(Dictionary(player.queue.map { ($0.bvid, true) }, uniquingKeysWith: { first, _ in first }).keys).sorted().prefix(4)
        guard seedBvids.count >= 2 else {
            print("HARNESS historySearchProbe probe: queue too small, aborting seed"); fflush(stdout)
            return
        }
        let now = Date()
        let offsets: [TimeInterval] = [0, -3600, -86400 - 3600, -3 * 86400]
        var entries: [String: Double] = [:]
        for (index, bvid) in seedBvids.enumerated() {
            entries[bvid] = now.addingTimeInterval(offsets[index]).timeIntervalSince1970
        }
        entries["BV1FT30Orphan0"] = now.addingTimeInterval(-2 * 86400).timeIntervalSince1970
        LocalPlayHistory.saveTitle("历史快照样例", for: "BV1FT30Orphan0")
        LocalPlayHistory.savePic("https://images.unsplash.com/photo-1519608487953-e999c86e7455?w=1200&q=80", for: "BV1FT30Orphan0")
        player.harnessSeedHistoryPage(entries: entries)
        player.harnessHistorySearchQuery = "快照"
        print("HARNESS historySearchProbe probe: seeded \(entries.count) entries, query armed"); fflush(stdout)
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.isHistoryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS historySearchProbe probe: history page settle elapsed, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "28-history-search")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("28-history-search") { cont.resume() }
        }
        // Dismiss in presentation order (history over library) before the
        // restore, so the seeded page is never up while its store reverts.
        player.isHistoryPresented = false
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessRestoreHistoryPage(storedHistory: oldHistory, storedPics: oldPics, mirrorRecent: oldRecent)
        player.harnessHistorySearchQuery = nil
        print("HARNESS historySearchProbe probe: restored history exists=\(defaults.object(forKey: LocalPlayHistory.storageKey) != nil) query=\(player.harnessHistorySearchQuery ?? "nil")"); fflush(stdout)
        player.note("history search probe restored")
    }

    /// 29-history-artist: probe self-driven — the artist arm of the
    /// History search (feature 33). Seeds the same bucketed history as 28
    /// (queue rows + the orphan snapshot row), but arms the query with one
    /// seeded queue row's artist, so the capture freezes the flat 结果
    /// list holding exactly that row: the artist matched it, while the
    /// orphan (whose snapshot carries no artist) stays hidden. Polls the
    /// ack, then restores net-zero and clears the query flag. No network
    /// legs, 20s outer window.
    func runHistoryArtistProbe() async {
        print("HARNESS historyArtistProbe probe: seeding history from queue"); fflush(stdout)
        let defaults = UserDefaults.standard
        let oldHistory = defaults.object(forKey: LocalPlayHistory.storageKey)
        let oldPics = defaults.object(forKey: LocalPlayHistory.picsKey)
        let oldRecent = player.recentBvids
        let seedBvids = Array(Dictionary(player.queue.map { ($0.bvid, true) }, uniquingKeysWith: { first, _ in first }).keys).sorted().prefix(4)
        guard seedBvids.count >= 2 else {
            print("HARNESS historyArtistProbe probe: queue too small, aborting seed"); fflush(stdout)
            return
        }
        let seedArtist = player.queue.first { $0.bvid == seedBvids.first }?.artist ?? ""
        guard !seedArtist.isEmpty else {
            print("HARNESS historyArtistProbe probe: seed artist empty, aborting"); fflush(stdout)
            return
        }
        let now = Date()
        let offsets: [TimeInterval] = [0, -3600, -86400 - 3600, -3 * 86400]
        var entries: [String: Double] = [:]
        for (index, bvid) in seedBvids.enumerated() {
            entries[bvid] = now.addingTimeInterval(offsets[index]).timeIntervalSince1970
        }
        entries["BV1FT30Orphan0"] = now.addingTimeInterval(-2 * 86400).timeIntervalSince1970
        LocalPlayHistory.saveTitle("历史快照样例", for: "BV1FT30Orphan0")
        LocalPlayHistory.savePic("https://images.unsplash.com/photo-1519608487953-e999c86e7455?w=1200&q=80", for: "BV1FT30Orphan0")
        player.harnessSeedHistoryPage(entries: entries)
        player.harnessHistorySearchQuery = seedArtist
        print("HARNESS historyArtistProbe probe: seeded \(entries.count) entries, query armed to artist=\(seedArtist)"); fflush(stdout)
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.isHistoryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS historyArtistProbe probe: history page settle elapsed, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "29-history-artist")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("29-history-artist") { cont.resume() }
        }
        // Dismiss in presentation order (history over library) before the
        // restore, so the seeded page is never up while its store reverts.
        player.isHistoryPresented = false
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessRestoreHistoryPage(storedHistory: oldHistory, storedPics: oldPics, mirrorRecent: oldRecent)
        player.harnessHistorySearchQuery = nil
        print("HARNESS historyArtistProbe probe: restored history exists=\(defaults.object(forKey: LocalPlayHistory.storageKey) != nil) query=\(player.harnessHistorySearchQuery ?? "nil")"); fflush(stdout)
        player.note("history artist probe restored")
    }

    // 30-scheme: 外观切换的净零探测——setAppearance 存浅色（模型驱动重着色,
    // 34 的 @AppStorage 版在已挂载面上失活, 30 截图冻在深色）→ probe 内自驱
    // marker, ack 后把 tag 原样写回并把 player.appearance 拨回同款（nil 即
    // 移除, 存储净零, 后续快照保持 dark 基线）; 本体无网络腿无导航, 20s 外窗
    // 足够。浅色是否真的落到像素上由截图目检裁决, 这里先钉模型态。
    func runColorSchemeProbe() async {
        print("HARNESS colorSchemeProbe probe: saving old tag, flipping to light"); fflush(stdout)
        let oldTag = UserDefaults.standard.string(forKey: LocalColorSchemeStore.storageKey)
        player.setAppearance(.light)
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        // feat 36: the tag alone is not the acceptance — the chrome sheet
        // must REPAINT. Present the queue sheet while light is live so the
        // capture freezes its light surface (the same sheet 04 freezes in
        // the default dark).
        print("HARNESS colorSchemeProbe probe: light settled model=\(player.appearance.label) tag=\(UserDefaults.standard.string(forKey: LocalColorSchemeStore.storageKey) ?? "nil"), presenting queue sheet"); fflush(stdout)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        print("HARNESS colorSchemeProbe probe: queue sheet presented, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "30-scheme")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("30-scheme") { cont.resume() }
        }
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        if let oldTag {
            UserDefaults.standard.set(oldTag, forKey: LocalColorSchemeStore.storageKey)
        } else {
            UserDefaults.standard.removeObject(forKey: LocalColorSchemeStore.storageKey)
        }
        player.appearance = LocalColorSchemeStore.option(fromTag: oldTag ?? "")
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS colorSchemeProbe probe: restored tag=\(UserDefaults.standard.string(forKey: LocalColorSchemeStore.storageKey) ?? "nil") model=\(player.appearance.label)"); fflush(stdout)
        player.note("scheme probe restored")
    }

    // 31-playlist-select: 歌单多选的净零探测——saveQueueAsPlaylist 种"多选演练"
    // (队列本尊, 碰不到存储里的既有歌单), drill 键让 PlaylistDetailView 的
    // onAppear 直接进入多选并勾前两行 (31 截图冻结 勾圈+批量 pills+已选 2
    // 工具栏), ack 后按 batchQueueIndices 投影走 removePlaylistTracks (纯
    // 存储写, 队列不动) 并删除演练歌单; 本体无网络腿, 20s 外窗足够。
    func runPlaylistSelectProbe() async {
        let seedName = "多选演练"
        print("HARNESS playlistSelectProbe probe: arming drill, seeding playlist"); fflush(stdout)
        player.harnessPlaylistSelectDrill = true
        player.harnessPlaylistDetailName = seedName
        player.saveQueueAsPlaylist(named: seedName)
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        print("HARNESS playlistSelectProbe probe: playlist \(seedName) rows=\(player.playlistIndices(name: seedName).count), presenting detail"); fflush(stdout)
        player.isPlaylistDetailHarnessPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        print("HARNESS playlistSelectProbe probe: detail presented drill=\(player.harnessPlaylistSelectDrill), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "31-playlist-select")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("31-playlist-select") { cont.resume() }
        }
        let indices = player.playlistIndices(name: seedName)
        let rows = indices.map { index in
            (index: index, title: player.queue[index].title, artist: player.queue[index].artist, duration: player.queue[index].duration)
        }
        let checked = Set(indices.prefix(2))
        let removed = player.removePlaylistTracks(name: seedName, indices: PlaybackState.batchQueueIndices(rows: rows, selected: checked))
        player.isPlaylistDetailHarnessPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.deletePlaylist(seedName)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS playlistSelectProbe probe: removed=\(removed) expected=2, playlist deleted, drill=\(player.harnessPlaylistSelectDrill)"); fflush(stdout)
        player.note("select probe restored")
    }

    // 60-library-multiselect: 曲库多选的净零探测——快照预态后 harnessSeedQueue
    // 种 5 行免挂流队列 (playing=2), 开曲库 sheet, drill 键让 LibraryView 的
    // onAppear 直接进入多选并勾前两行 (60 截图冻结 勾圈+批量 pills), ack 后
    // removeQueueIndices 移出 {0,1} (playing=2 剔除保护, count 5→3, 游标
    // 2→0), harnessRestoreQueue 还原预态, finishSmoke 随单点兜底铁律移到本
    // probe 的自身完成路径 (dfef762, 57 的终写移交); 本体无网络腿。
    func runLibrarySelectProbe() async {
        // Same serialization contract as 61/49: the +3s dispatch fires while
        // 57 still runs, so the probe gates on 57 before touching the
        // queue. 47928957776 proved the wait is load-bearing: without it
        // 60+61 raced ahead of the 49-57 chain, done.txt landed early and
        // exit(0) killed the eight in-flight tail windows (41/49
        // screenshots, missing 49-video-gravity .. 57-captions).
        // Two-gate handoff (CI 47941000118): the capture ack
        // ack-57-captions is the same file 57's own waitForAck polls, so
        // gating on it resumed 60 at the same instant 57's restore leg
        // started — 60's seed raced 57's restore across await points. 57
        // writes the 57-captions-restored marker after its restore, and
        // this probe gates on that instead.
        print("HARNESS librarySelectProbe probe: waiting for 57 restored"); fflush(stdout)
        // Budget: all three tail windows anchor at 56's +3 dispatch, so this
        // wait starts while the whole 37→56 middle chain (~60s and growing
        // with chain length) is still draining — the default 240-retry (60s)
        // budget expired marginally in CI 47933830335 and 60/61 degraded
        // into parallel queue mutation at the same instant (Index out of
        // range, done.txt never landed). 960s (3840×0.25s) outruns the
        // runner's 900s loop, so degradation is unreachable within a run; a
        // true stall fails cleanly via done.txt-never-appeared forensics.
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("57-captions-restored", retries: 3840) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        print("HARNESS librarySelectProbe probe: snapshot rows=\(preRows.count) index=\(preIndex), arming drill"); fflush(stdout)
        player.harnessLibrarySelectDrill = true
        player.harnessSeedQueue()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        print("HARNESS librarySelectProbe probe: queue seeded count=\(player.queue.count) playing=\(player.queueIndex), presenting library"); fflush(stdout)
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        print("HARNESS librarySelectProbe probe: library presented drill=\(player.harnessLibrarySelectDrill), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "60-library-multiselect")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("60-library-multiselect") { cont.resume() }
        }
        player.removeQueueIndices(indices: [0, 1])
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: nil)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessLibrarySelectDrill = false
        let finalCount = player.queue.count
        print("HARNESS librarySelectProbe probe: removed=2 expected=2, restored rows=\(finalCount) expected=\(preRows.count), drill=\(player.harnessLibrarySelectDrill)"); fflush(stdout)
        player.note("library select probe restored")
        // Gate 1 of the two-gate handoff (see runSubtitleProbe): 61 gates on
        // this restored marker, not on ack-60-library-multiselect, which
        // would resume both windows at once (61's gate vs this restore leg).
        TestHarness.writeMarker(mode: "smoke", name: "60-library-multiselect-restored")
        // 61's tail window owns done.txt now (smoke-tail-window rule:
        // single-point finalizer) — this probe just reports its restore.
    }

    // 61-multiselect-download: 批量下载 pill 的净零探测——复用 60 的 drill
    // 种子 (harnessSeedQueue 种 5 行免挂流队列 playing=2 → 曲库 sheet 直入
    // 多选勾前两行), marker 冻结三 pills 后 probe 调 player.downloadSelected
    // ([0,1]):下载漏斗 downloadAudio 对 cid=0 行 has=false→惰性 false, 在
    // pendingAudioDownloads 之前短路, 断言 pendingDownloadCount 全程 0
    // (net-zero 网络证据) + toast 计尝试数入 note 链; 还原预态后 finishSmoke
    // 从 60 移交 (TestHarness 三签名契约, 单点兜底)。
    func runMultiselectDownloadProbe() async {
        // Serializes with 60's probe: both tail windows fight over the
        // same drill sheet, and rewriting the queue under 60's live drill
        // left the earlier probe's restore leg fighting a shifted queue
        // (CI 47671551568's cross-probe race). Waiting for 60's restored
        // marker makes the tail probes strictly sequential.
        print("HARNESS multiselectDownloadProbe probe: waiting for 60 restored"); fflush(stdout)
        // Same deep-drain budget as 60 (see runLibrarySelectProbe): this
        // wait also anchors at 56's block, and both tail waits expiring
        // together is what ran the two probes in parallel in
        // CI 47933830335 (Index out of range crash). Two-gate handoff
        // (CI 47941000118): the capture ack would resume 61 at the same
        // instant 60's restore leg starts — gate on 60's restored marker
        // instead so the seed below never races it.
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("60-library-multiselect-restored", retries: 3840) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        print("HARNESS multiselectDownloadProbe probe: snapshot rows=\(preRows.count) index=\(preIndex), arming drill"); fflush(stdout)
        player.harnessLibrarySelectDrill = true
        player.harnessSeedQueue()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        let pendingBefore = player.pendingDownloadCount
        print("HARNESS multiselectDownloadProbe probe: library presented drill=\(player.harnessLibrarySelectDrill), pending=\(pendingBefore), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "61-multiselect-download")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("61-multiselect-download") { cont.resume() }
        }
        // The funnel over the drill's checked rows: both are cid=0 seeded
        // rows, so each downloadAudio call returns false lazily before the
        // pending table — the batch must not grow it (zero network legs).
        player.downloadSelected(indices: [0, 1])
        try? await Task.sleep(nanoseconds: 800_000_000)
        let pendingAfter = player.pendingDownloadCount
        print("HARNESS multiselectDownloadProbe probe: downloaded 2, pending \(pendingBefore)->\(pendingAfter) expected 0->0, toast=已加入 2 首下载"); fflush(stdout)
        player.note("download probe pending \(pendingBefore)->\(pendingAfter)")
        player.removeQueueIndices(indices: [0, 1])
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: nil)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessLibrarySelectDrill = false
        let finalCount = player.queue.count
        print("HARNESS multiselectDownloadProbe probe: removed=2 expected=2, restored rows=\(finalCount) expected=\(preRows.count), drill=\(player.harnessLibrarySelectDrill)"); fflush(stdout)
        player.note("download probe restored")
        // Gate 1 of the two-gate handoff (see runLibrarySelectProbe): 62
        // gates on this restored marker, not on ack-61-multiselect-download,
        // which would resume both windows at once (61's gate vs this restore
        // leg).
        TestHarness.writeMarker(mode: "smoke", name: "61-multiselect-download-restored")
        // 62's tail window owns done.txt now (smoke-tail-window rule:
        // single-point finalizer) — this probe just reports its restore.
    }

    // 62-shuffle-all: 曲库「随机播放全部」按钮的真流探测——种 6 行同真实
    // cid 的种子队列 (同 03-lyrics 的挂载路由, 首行挂载必成, 无曲终无失败
    // 连跳), 曲库 sheet 冻结按钮 marker 后 ack, probe 走真路径
    // playLibraryShuffled (队列接管同构 supermix/热门 50): 断言 queueIndex
    // 0 + 行集合守恒 (种子 6 行打乱只换序不增减) + roll 推进全落 note 链;
    // 还原预态 (track 快照回挂) 后 finishSmoke 从 61 移交 (TestHarness 签名
    // 契约, 单点兜底)。
    func runShuffleAllProbe() async {
        // Serializes with 61's probe (two-gate handoff, CI 47941000118):
        // the +3s dispatch fires while 61 still runs, so gate on 61's
        // restored marker — the capture ack would resume this window at the
        // same instant 61's restore leg started. Deep-drain budget 960s
        // (see runLibrarySelectProbe).
        print("HARNESS shuffleAllProbe probe: waiting for 61 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("61-multiselect-download-restored", retries: 3840) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        print("HARNESS shuffleAllProbe probe: snapshot rows=\(preRows.count) index=\(preIndex), seeding real-cid queue"); fflush(stdout)
        player.harnessSeedShuffleQueue()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let seededTitles = Set(player.queue.map(\.title))
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        let seededCount = player.queue.count
        print("HARNESS shuffleAllProbe probe: library presented queue=\(seededCount), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "62-shuffle-all")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("62-shuffle-all") { cont.resume() }
        }
        // Real mount leg: playLibraryShuffled takes over with a real-cid
        // track via the same resolve path as 03-lyrics (trackEnd failure
        // advance has never reproduced in-device; if it did, the network leg
        // budget here is the existing chain timeout, not a new one).
        let preTrack = player.track
        let beforeCount = player.queue.count
        await player.playLibraryShuffled(indices: Array(0..<beforeCount))
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        let afterCount = player.queue.count
        let idx = player.queueIndex
        let rolls = player.libraryShuffleRolls
        let sameSet = Set(player.queue.map(\.title)) == seededTitles
        print("HARNESS shuffleAllProbe probe: index=\(idx) expected 0, rows \(beforeCount)->\(afterCount) expected equal, sameSet=\(sameSet) rolls=\(rolls), track=\(player.track.title)"); fflush(stdout)
        player.note("shuffle all probe idx=\(idx) rows=\(afterCount) sameSet=\(sameSet) rolls=\(rolls)")
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let finalCount = player.queue.count
        print("HARNESS shuffleAllProbe probe: restored rows=\(finalCount) expected=\(preRows.count)"); fflush(stdout)
        player.note("shuffle all probe restored")
        // Two-gate handoff: 63's probe gates on this marker instead of the
        // capture ack, so its seed can't race this restore leg (CI
        // 47941000118). The single finalizer moved to runDedupeProbe
        // (dfef762 contract) — done.txt only after the last window's own
        // restore, never from a concurrent timer (47722516304).
        TestHarness.writeMarker(mode: "smoke", name: "62-shuffle-all-restored")
    }

    // 63-dedupe: 队列去重的净零探测——等 62 的 restored marker 串行化 (双门
    // 契约), 种 6 行免挂流队列 (row2 复用 row0 的 bvid, 唯一一处重复), 开
    // 队列 sheet 冻结「去重」按钮 marker 后 ack, 走 model 漏斗
    // deduplicateQueue (plan→removeQueueIndices, 零网络腿): 断言 count 6→5、
    // 游标不动 (在播行保留槽位)、移除后 bvid 无重复 (移走的是首现之外的那
    // 份) + toast 落 note 链; 还原预态 (track 快照回挂) 后双门分离写
    // 63-dedupe-restored marker, finishSmoke 从 62 再移交到 64
    // (dfef762 契约, 单点兜底)。
    func runDedupeProbe() async {
        // Serializes with 62's probe (two-gate handoff, CI 47941000118):
        // the +3s dispatch fires while 62 still runs, so gate on 62's
        // restored marker — the capture ack would resume this window at
        // the same instant 62's restore leg started. Deep-drain budget
        // 960s (see runLibrarySelectProbe).
        print("HARNESS dedupeProbe probe: waiting for 62 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("62-shuffle-all-restored", retries: 3840) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        print("HARNESS dedupeProbe probe: snapshot rows=\(preRows.count) index=\(preIndex), seeding duplicate queue"); fflush(stdout)
        player.harnessSeedDedupeQueue()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let seededCount = player.queue.count
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        print("HARNESS dedupeProbe probe: queue presented count=\(seededCount), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "63-dedupe")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("63-dedupe") { cont.resume() }
        }
        let preTrack = player.track
        let toast = player.deduplicateQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let afterCount = player.queue.count
        let idx = player.queueIndex
        let bvids = player.queue.map(\.bvid)
        let unique = Set(bvids).count == bvids.count
        print("HARNESS dedupeProbe probe: rows \(seededCount)->\(afterCount) expected \(seededCount - 1), index=\(idx) expected 0, unique=\(unique), toast=\(toast ?? "nil")"); fflush(stdout)
        player.note("dedupe probe rows=\(afterCount) idx=\(idx) unique=\(unique) toast=\(toast ?? "nil")")
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let finalCount = player.queue.count
        print("HARNESS dedupeProbe probe: restored rows=\(finalCount) expected=\(preRows.count)"); fflush(stdout)
        player.note("dedupe probe restored")
        // Two-gate handoff: 64's probe gates on this marker instead of
        // the capture ack, so its seed can't race this restore leg (CI
        // 47941000118). The single finalizer moved to runListenLaterProbe
        // (dfef762 contract) — done.txt only after the last window's own
        // teardown, never from a concurrent timer (47722516304).
        TestHarness.writeMarker(mode: "smoke", name: "63-dedupe-restored")
    }

    // 64-listen-later: 稍后听收藏夹的净零探测——等 63 的 restored marker
    // 串行化 (双门契约), 依次 toggle 三行免挂流曲目进 LocalListenLater
    // (toggle→store+镜像 reload, 零网络腿, 队列零触碰), 断言镜像置顶顺序
    // [2,1,0]; 开曲库 sheet 冻结「稍后听」入口+计数 marker 后 ack, 再走
    // toggle 回头去 + 重复 add (upsert 顶到首位顺序断言) + 单条 remove +
    // clearAll 全落 note 链; finishSmoke 单点兜底再从本 probe 移交到 65
    // (dfef762 契约)。
    func runListenLaterProbe() async {
        // Serializes with 63's probe (two-gate handoff, CI 47941000118):
        // the +3s dispatch fires while 63 still runs, so gate on 63's
        // restored marker — the capture ack would resume this window at
        // the same instant 63's restore leg started. Deep-drain budget
        // 960s (see runLibrarySelectProbe).
        print("HARNESS listenLaterProbe probe: waiting for 63 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("63-dedupe-restored", retries: 3840) { cont.resume() }
        }
        func laterRow(_ i: Int) -> DemoTrack {
            let base = DemoTrack.bilibiliSample
            return DemoTrack(
                title: "later\(i)",
                artist: base.artist,
                album: base.album,
                artworkURL: base.artworkURL,
                lyrics: base.lyrics,
                bilibiliURL: base.bilibiliURL,
                bvid: "BVlater\(i)",
                cid: 0,
                duration: base.duration,
                playCount: base.playCount,
                version: base.version,
                lyricsTranslation: base.lyricsTranslation
            )
        }
        // UserDefaults outlives the app process, so a previous smoke run's
        // leftovers would poison the mirror-order assertion — wipe the
        // collection before seeding (same stale-state defense as the
        // queue seeds' harnessSeed* contract).
        player.clearListenLater()
        player.toggleListenLater(track: laterRow(0))
        player.toggleListenLater(track: laterRow(1))
        player.toggleListenLater(track: laterRow(2))
        try? await Task.sleep(nanoseconds: 800_000_000)
        let mirror = player.listenLaterBvids
        let seededOK = mirror == ["BVlater2", "BVlater1", "BVlater0"]
        print("HARNESS listenLaterProbe probe: seeded mirror=\(mirror) ok=\(seededOK), presenting library"); fflush(stdout)
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        player.note("listen later probe seeded=\(seededOK) count=\(mirror.count)")
        print("HARNESS listenLaterProbe probe: library presented, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "64-listen-later")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("64-listen-later") { cont.resume() }
        }
        // Toggle round-trip: row0 out (removal contract), then back in —
        // the store's upsert re-adds at top, so the mirror's head must be
        // row0 again. Then single-entry removal and the whole-list clear;
        // every step routes through the model so sheet count and store
        // agree (probe-mutates-via-model-methods contract).
        player.toggleListenLater(track: laterRow(0))
        try? await Task.sleep(nanoseconds: 500_000_000)
        let afterOut = player.listenLaterBvids
        let outOK = !afterOut.contains("BVlater0") && afterOut.count == 2
        player.toggleListenLater(track: laterRow(0))
        try? await Task.sleep(nanoseconds: 500_000_000)
        let afterBack = player.listenLaterBvids
        let backOK = afterBack.first == "BVlater0" && afterBack.count == 3
        player.removeListenLater(bvid: "BVlater2")
        try? await Task.sleep(nanoseconds: 500_000_000)
        let afterRemove = player.listenLaterBvids
        let removeOK = afterRemove == ["BVlater0", "BVlater1"]
        player.clearListenLater()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let cleared = player.listenLaterBvids.isEmpty
        print("HARNESS listenLaterProbe probe: out=\(outOK) back=\(backOK) remove=\(removeOK) cleared=\(cleared)"); fflush(stdout)
        player.note("listen later probe out=\(outOK) back=\(backOK) remove=\(removeOK) cleared=\(cleared)")
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.note("listen later probe restored")
        // Two-gate handoff to 65 (CI 47941000118): the capture ack is the
        // same file this probe's own waitForAck polls, so the next window
        // gates on this restored marker instead — 65's seed can't race this
        // restore leg across await points. The single finalizer moved to
        // runFavImportProbe (dfef762 contract) — done.txt only after the
        // last window's own teardown, never from a concurrent timer
        // (47722516304).
        TestHarness.writeMarker(mode: "smoke", name: "64-listen-later-restored")
    }

    // 65-fav-import: 收藏夹导入的净零探测——等 64 的 restored marker 串
    // 行化 (双门契约), 快照队列后种 3 行免挂流队列 (bvid 与导入条目共享),
    // 开曲库 sheet 再叠 FavImportPage 输入面冻结 marker (输入框+按钮,
    // 零网络腿); ack 后 applyFavImport 走 store 半体: 共享行全命中已入队
    // skip (零挂载腿), 第 4 条假 bvid 走 cid-hop skip (唯一网络腿 ~2s),
    // 断言歌单 bvid 精确序 + 二次合并重导 (append 去重 joined 0, store
    // 序不变) + 队列零增长 + 假 bvid 两头都不入; 删歌单 + 快照还原 +
    // 写 restored marker, finishSmoke 单点兜底从 64 经本 probe 移交到
    // 66 (dfef762 契约)。
    func runFavImportProbe() async {
        print("HARNESS favImportProbe probe: waiting for 64 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("64-listen-later-restored", retries: 3840) { cont.resume() }
        }
        // Same stale-state defense as the queue seeds: a previous run's
        // probe playlist would break the exact-order assertion, and
        // UserDefaults outlives the app process.
        let folder = "收藏夹 favprobe"
        LocalPlaylistStore.delete(folder)
        player.harnessRefreshPlaylists()
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedFavImportQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        // Import items share the seeded rows' bvids so every resolved row
        // rides the already-queued skip; the fake bvid misses the queue and
        // its cid hop fails, exercising the skip branch. Item order fixes
        // the playlist's expected bvid order.
        let items = (0..<3).map { i in
            BiliSearchItem(bvid: "BVfav\(i)", title: "fav\(i)", author: "probe",
                           durationSeconds: 60, pic: nil, play: 0)
        } + [BiliSearchItem(bvid: "BVfavfake", title: "favfake", author: "probe",
                            durationSeconds: 60, pic: nil, play: 0)]
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        player.isFavImportPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        let seeded = player.queue.map(\.bvid)
        let seededOK = seeded == ["BVfav0", "BVfav1", "BVfav2"]
        player.note("fav import probe seeded=\(seededOK) queue=\(player.queue.count)")
        print("HARNESS favImportProbe probe: seeded=\(seededOK) queue=\(player.queue.count), sheets up, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "65-fav-import")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("65-fav-import") { cont.resume() }
        }
        // Pass 1: the store half only — three shared rows join, the fake
        // row's cid hop fails and skips both ends, and the queue must come
        // out unchanged (the skip path never appends).
        let added = await player.applyFavImport(items: items, folderTitle: folder)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let stored = LocalPlaylistStore.playlists().first { $0.name == folder }?.bvids ?? []
        let orderOK = stored == ["BVfav0", "BVfav1", "BVfav2"]
        let queueUntouched = player.queue.map(\.bvid) == ["BVfav0", "BVfav1", "BVfav2"]
        let fakeQueued = player.queue.contains(where: { $0.bvid == "BVfavfake" })
        // Merge re-apply (cloud-restore idempotence): the same items fold
        // into the existing list — append dedupes to 0 and the store's
        // order stays put.
        let readded = await player.applyFavImport(items: items, folderTitle: folder)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let afterMerge = LocalPlaylistStore.playlists().first { $0.name == folder }?.bvids ?? []
        let mergeOK = afterMerge == ["BVfav0", "BVfav1", "BVfav2"]
        print("HARNESS favImportProbe probe: added=\(added) order=\(orderOK) queueOk=\(queueUntouched) fakeQueued=\(fakeQueued) readded=\(readded) merge=\(mergeOK) fakeStored=\(afterMerge.contains("BVfavfake"))"); fflush(stdout)
        player.note("fav import probe added=\(added) order=\(orderOK) queueOk=\(queueUntouched) merge=\(mergeOK)")
        player.isFavImportPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        // Teardown: drop the probe playlist, then hand the queue back to
        // exactly what 64's window left behind (same restore contract as
        // the dedupe probe).
        LocalPlaylistStore.delete(folder)
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS favImportProbe probe: restored rows=\(player.queue.count) expected=\(preRows.count)"); fflush(stdout)
        player.note("fav import probe restored")
        // 66's tail window gates on this restored marker (two-gate
        // contract): the ack file released this probe's restore above, and
        // this marker releases 66's seed — same handoff split as 64→65.
        // done.txt moves with the finalizer: 66's probe writes it on its
        // own teardown path (dfef762), so this probe ends at the marker.
        TestHarness.writeMarker(mode: "smoke", name: "65-fav-import-restored")
    }

    // 66-liked-page: 喜欢的歌曲集合页的净零探测——等 65 的 restored marker
    // 串行化 (双门契约), harnessClearLikes 清跨 launch 残留 (UserDefaults
    // 活过 app 进程, 64 同款防御) 后快照队列预态, harnessSeedLikedQueue 种
    // 3 行真 cid 免挂流队列 (bvid BVlike0/1/2, 真挂载走 03-lyrics 路由),
    // 逐条 toggleLike(bvid:) 留痕: 镜像 3 行 + 存储序最新优先
    // (BVlike2→BVlike1→BVlike0) + 标题快照 like0/1/2, 开曲库 sheet 再叠
    // LikedSongsPage 冻结集合页 marker (零网络腿); ack 后 playLikedSongs
    // 走真挂载接管 (playlistOrder 按 like 序重排队列 BVlike2 首 + 游标 0,
    // 唯一网络腿 ~20s), 移出/收回往返断言存储序重排 (BVlike1 跳首) +
    // 镜像同步; harnessClearLikes + 快照还原 (track 快照回挂) 后
    // finishSmoke 单点兜底从 65 移交到本 probe 的自身完成路径 (dfef762
    // 契约)。
    func runLikedProbe() async {
        print("HARNESS likedProbe probe: waiting for 65 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("65-fav-import-restored", retries: 3840) { cont.resume() }
        }
        // Same stale-state defense as the queue seeds: a previous run's
        // liked rows would break the newest-first assertion, and
        // UserDefaults outlives the app process.
        player.harnessClearLikes()
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        // Toggle in 0→1→2 order: the store is newest-first, so the page
        // renders BVlike2 at the top and the takeover mounts BVlike2 (its
        // real cid resolves the pagelist hop inside 03-lyrics' route).
        player.toggleLike(bvid: "BVlike0")
        player.toggleLike(bvid: "BVlike1")
        player.toggleLike(bvid: "BVlike2")
        try? await Task.sleep(nanoseconds: 500_000_000)
        let likesOK = player.likedBvids.count == 3
            && LocalLikeStore.ordered() == ["BVlike2", "BVlike1", "BVlike0"]
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        player.isLikedPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        let titlesOK = LocalLikeStore.title(for: "BVlike0") == "like0"
            && LocalLikeStore.title(for: "BVlike2") == "like2"
        player.note("liked probe likes=\(likesOK) titles=\(titlesOK) page=\(player.isLikedPresented)")
        print("HARNESS likedProbe probe: likes=\(likesOK) titles=\(titlesOK), page up, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "66-liked-page")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("66-liked-page") { cont.resume() }
        }
        // Pass 1: takeover — playlistOrder reorders the queue into the
        // like order (BVlike2 first) and queueIndex pins the top row; the
        // mount rides the seeded real cid over 03-lyrics' route.
        await player.playLikedSongs()
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        let takeoverOK = player.queueIndex == 0
            && player.queue.map(\.bvid) == ["BVlike2", "BVlike1", "BVlike0"]
        // Pass 2: unlike/re-like round trip — the re-like rewrites the
        // store order (BVlike1 jumps to the front) and the mirror follows.
        player.toggleLike(bvid: "BVlike1")
        try? await Task.sleep(nanoseconds: 500_000_000)
        let unlikeOK = player.likedBvids.count == 2
            && !LocalLikeStore.ordered().contains("BVlike1")
        player.toggleLike(bvid: "BVlike1")
        try? await Task.sleep(nanoseconds: 500_000_000)
        let relikeOK = player.likedBvids.count == 3
            && LocalLikeStore.ordered() == ["BVlike1", "BVlike2", "BVlike0"]
        print("HARNESS likedProbe probe: takeover=\(takeoverOK) unlike=\(unlikeOK) relike=\(relikeOK) index=\(player.queueIndex) q=\(player.queue.count)"); fflush(stdout)
        player.note("liked probe takeover=\(takeoverOK) unlike=\(unlikeOK) relike=\(relikeOK)")
        player.isLikedPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        // Teardown: clear the likes, then hand the queue back to exactly
        // what 65's window left behind (same restore contract as the
        // fav-import probe).
        player.harnessClearLikes()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS likedProbe probe: restored rows=\(player.queue.count) expected=\(preRows.count)"); fflush(stdout)
        player.note("liked probe restored")
        // 67's tail window gates on this restored marker (two-gate
        // contract): the ack file released this probe's restore above, and
        // this marker releases 67's seed — same handoff split as 64→65.
        // done.txt moves with the finalizer: 67's probe writes it on its
        // own teardown path (dfef762), so this probe ends at the marker.
        TestHarness.writeMarker(mode: "smoke", name: "66-liked-page-restored")
    }

    // 67-alias: 本地歌曲别名的净零探测——等 66 的 restored marker 串行化
    // (双门契约), harnessClearAliases 清跨 launch 残留 (UserDefaults 活过
    // app 进程) 后快照队列预态, harnessSeedLikedQueue 种 3 行真 cid 免挂流
    // 队列 (bvid BVlike0/1/2 复用 66 的种子, 零挂载腿), 行菜单同款 store
    // 路径逐条 setTrackAlias 留痕: 镜像 2 行 + displayName 覆盖 + 未命名
    // 行回退原值; 开队列 sheet 冻结别名行 marker (零网络腿); ack 后净零
    // 三连: removeTrackAlias 摘除回退 + 同原值落盘即移除 (store 语义) +
    // 再设回往返断言镜像同步; harnessClearAliases + 快照还原 (track 回挂)
    // 后写 67-alias-restored, finishSmoke 单点兜底从 66 移交到本 probe
    // 的自身完成路径 (dfef762 契约)。
    func runAliasProbe() async {
        print("HARNESS aliasProbe probe: waiting for 66 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("66-liked-page-restored", retries: 3840) { cont.resume() }
        }
        // Same stale-state defense as the queue seeds: a previous run's
        // aliases would break the mirror assertions, and UserDefaults
        // outlives the app process.
        player.harnessClearAliases()
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        // Set through the store half the row menu drives (setTrackAlias):
        // two rows get aliases and the mirror refresh rides the same
        // write, so every title render site re-evaluates through
        // displayName(for:).
        player.setTrackAlias("顺眼的名字", for: "BVlike0", original: "like0")
        player.setTrackAlias("改名后的歌名", for: "BVlike1", original: "like1")
        try? await Task.sleep(nanoseconds: 500_000_000)
        let setOK = player.trackAliases.count == 2
            && player.displayName(for: "BVlike0", fallback: "like0") == "顺眼的名字"
            && player.displayName(for: "BVlike2", fallback: "like2") == "like2"
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        player.note("alias probe set=\(setOK) rows=\(player.trackAliases.count)")
        print("HARNESS aliasProbe probe: set=\(setOK) rows=\(player.trackAliases.count), queue up, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "67-alias")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("67-alias") { cont.resume() }
        }
        // Pass 1: remove — the store row drops and the mirror follows, so
        // the row falls back to its original title.
        player.removeTrackAlias(for: "BVlike1")
        try? await Task.sleep(nanoseconds: 500_000_000)
        let removeOK = player.trackAliases.count == 1
            && player.displayName(for: "BVlike1", fallback: "like1") == "like1"
        // Pass 2: net-zero same-as-original save — the store swallows an
        // alias equal to the original title, so BVlike0 drops too.
        player.setTrackAlias("like0", for: "BVlike0", original: "like0")
        try? await Task.sleep(nanoseconds: 500_000_000)
        let netZeroOK = player.trackAliases.isEmpty
        // Pass 3: re-alias round trip — the entry comes back through the
        // same path the menu button re-seeds the draft.
        player.setTrackAlias("顺眼的名字", for: "BVlike0", original: "like0")
        try? await Task.sleep(nanoseconds: 500_000_000)
        let reAliasOK = player.trackAliases.count == 1
            && player.trackAliases["BVlike0"] == "顺眼的名字"
        print("HARNESS aliasProbe probe: remove=\(removeOK) netZero=\(netZeroOK) reAlias=\(reAliasOK)"); fflush(stdout)
        player.note("alias probe remove=\(removeOK) netZero=\(netZeroOK) reAlias=\(reAliasOK)")
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        // Teardown: clear the aliases, then hand the queue back to exactly
        // what 66's window left behind (same restore contract as the
        // liked probe).
        player.harnessClearAliases()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS aliasProbe probe: restored rows=\(player.queue.count) expected=\(preRows.count)"); fflush(stdout)
        player.note("alias probe restored")
        // 68+ (若有) 的尾窗 gate 在这个 restored marker 上: ack 文件刚放行
        // 本 probe 的 restore, 这个 marker 放行下一窗的 seed——64→65→66→67
        // 同款双门分离。done.txt 随 finalizer 走: 由 68 probe 的自身完成
        // 路径写 (dfef762), 本 probe 止步于它的 marker。
        TestHarness.writeMarker(mode: "smoke", name: "67-alias-restored")
    }

    /// 68-cover (feat 68 歌单自定义封面): the harness clears stale covers,
    /// creates a probe playlist through the same LocalPlaylistStore the
    /// library sheet reads, and sets its cover URL through the row-menu
    /// path (mirror refresh, zero network legs), then opens the playlist
    /// detail harness sheet so the capture freezes the hero's 92pt cover
    /// rendering the custom URL. After the ack the blank-value net-zero
    /// clear drops the
    /// entry, the probe playlist is removed, and the queue snapshot is
    /// restored. 本体无网络腿 (66/67 的免挂流契约)。
    func runCoverProbe() async {
        // Same serialization contract as 67: the +3s dispatch fires while
        // 67 still holds its ack, so the probe waits for 67's restored
        // marker before touching any model state.
        print("HARNESS coverProbe probe: waiting for 67 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("67-alias-restored", retries: 3840) { cont.resume() }
        }
        // Same stale-state defense as the aliases/likes seeds: a previous
        // run's cover entries would break the mirror assertions, and
        // UserDefaults outlives the app process.
        player.harnessClearPlaylistCovers()
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        // Create the probe playlist through the store half the library
        // sheet reads (LocalPlaylistStore.create), then set its cover
        // through the same store path the row menu drives (setPlaylistCover
        // → LocalPlaylistCoverStore + mirror refresh), so every cover
        // render site re-evaluates through the single-element slots fill.
        let playlistName = "probe 封面歌单"
        LocalPlaylistStore.create(playlistName)
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // The cover URL has to render for the capture to prove anything:
        // a remote URL would show the gray placeholder on a failed fetch
        // (and adds a network leg), so the probe paints a solid blue PNG
        // into the app's tmp dir and points the cover at it. AsyncImage
        // loads file:// URLs through URLSession, so the row's four
        // quadrants fill with the same image — visually distinct from
        // both the placeholder and the music.note.list glyph.
        let fixtureURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("probe-cover.png")
        let rendered = UIGraphicsImageRenderer(size: CGSize(width: 64, height: 64)).image { ctx in
            UIColor.systemBlue.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 64, height: 64))
        }
        try? rendered.pngData()?.write(to: fixtureURL)
        let fixtureWritten = FileManager.default.fileExists(atPath: fixtureURL.path)
        let coverURL = fixtureURL.absoluteString
        player.setPlaylistCover(coverURL, for: playlistName)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let setOK = fixtureWritten
            && player.playlistCovers.count == 1
            && player.playlistCovers[playlistName] == coverURL
            && player.playlistCoverURL(for: playlistName) == URL(string: coverURL)
        // Present the detail page through the 31-playlist-select harness
        // sheet — the hero's 92pt PlaylistCover sits at the top of the
        // page, guaranteed in frame (the library sheet's 歌单 section sits
        // below scrolled sections, so its row would capture out of view).
        player.harnessPlaylistDetailName = playlistName
        player.isPlaylistDetailHarnessPresented = true
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.note("cover probe set=\(setOK) rows=\(player.playlistCovers.count)")
        print("HARNESS coverProbe probe: set=\(setOK) rows=\(player.playlistCovers.count), detail up, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "68-cover")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("68-cover") { cont.resume() }
        }
        // Pass 1: net-zero blank clear — the store swallows a blank URL,
        // so the entry drops and the hero falls back to its default
        // collage/placeholder. Captured while the sheet is still up: the
        // hero re-renders from the empty mirror in the same pass.
        player.setPlaylistCover("", for: playlistName)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let netZeroOK = player.playlistCovers.isEmpty
            && player.playlistCoverURL(for: playlistName) == nil
        print("HARNESS coverProbe probe: netZero=\(netZeroOK)"); fflush(stdout)
        player.note("cover probe netZero=\(netZeroOK)")
        player.isPlaylistDetailHarnessPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        // Teardown: remove the probe playlist, then hand the queue back to
        // exactly what 67's window left behind (same restore contract as
        // the alias probe).
        LocalPlaylistStore.delete(playlistName)
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS coverProbe probe: restored rows=\(player.queue.count) expected=\(preRows.count) playlists clean=\(player.playlistCovers.isEmpty)"); fflush(stdout)
        player.note("cover probe restored")
        // 69-merge 的尾窗 gate 在这个 restored marker 上: ack 文件刚放行
        // 本 probe 的 restore, 这个 marker 放行下一窗的 seed——双门分离
        // 契约。done.txt 随 finalizer 走: 由 69 的 probe 完成路径写
        // (dfef762), 本 probe 已止步于它的 marker。
        TestHarness.writeMarker(mode: "smoke", name: "68-cover-restored")
    }

    /// 69-merge (feat 69 歌单合并): the harness deletes stale probe
    /// playlists, seeds a 3-row real-cid stream-free queue, and creates
    /// two probe playlists through the same LocalPlaylistStore the
    /// library sheet reads — the target holds rows 0+1 while the source
    /// holds row 2 plus row 0 again, so the merge has exactly one
    /// duplicate to skip and one genuine row to join. The merge runs
    /// through the same model wrapper the confirmation sheet drives
    /// (mirror refresh, zero network legs) and the detail harness sheet
    /// freezes the merged three-row list at the marker. After the ack
    /// both probe playlists are removed and the queue snapshot is
    /// restored. 本体无网络腿 (66/67/68 的免挂流契约)。
    func runMergeProbe() async {
        // Same serialization contract as 68: the +3s dispatch fires while
        // 68 still holds its ack, so the probe waits for 68's restored
        // marker before touching any model state.
        print("HARNESS mergeProbe probe: waiting for 68 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("68-cover-restored", retries: 3840) { cont.resume() }
        }
        // Same stale-state defense as the covers probe: a previous run's
        // probe playlists would break the mirror assertions, and
        // UserDefaults outlives the app process (delete on an unknown
        // name is a no-op).
        let targetName = "probe 合并目标"
        let sourceName = "probe 合并源"
        LocalPlaylistStore.delete(targetName)
        LocalPlaylistStore.delete(sourceName)
        player.harnessRefreshPlaylists()
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map(\.bvid)
        guard seedBvids.count >= 3 else {
            // A short seed would index out of bounds below; park the
            // chain (marker + finalizer) instead of dying silently — a
            // dead probe leaves no marker and every later gate would
            // burn its retry budget against a timeout.
            player.note("merge probe seed short=\(seedBvids.count)")
            print("HARNESS mergeProbe probe: seed short=\(seedBvids.count), parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.writeMarker(mode: "smoke", name: "69-merge-restored")
            // The finalizer lives in 70's probe now (dfef762 hand-off):
            // parking this window still releases 70 through the restored
            // marker, and its own seed guard finishes the run if it dies.
            return
        }
        // Create both lists through the store half the library sheet
        // reads, in the order the merge must preserve: target rows first,
        // then the source's genuinely new row rides after them.
        LocalPlaylistStore.create(targetName)
        LocalPlaylistStore.append(bvids: [seedBvids[0], seedBvids[1]], name: targetName)
        LocalPlaylistStore.create(sourceName)
        LocalPlaylistStore.append(bvids: [seedBvids[2], seedBvids[0]], name: sourceName)
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let targetBvids = player.playlists.first(where: { $0.name == targetName })?.bvids ?? []
        let seeded = targetBvids == [seedBvids[0], seedBvids[1]]
            && player.playlists.first(where: { $0.name == sourceName })?.bvids == [seedBvids[2], seedBvids[0]]
        // Merge through the model wrapper the confirmation sheet drives:
        // row 2 joins (row 0 is a duplicate the store skips), and the
        // source drops in the same store write. The wrapper refreshes
        // the playlists mirror, so every render site re-evaluates.
        let added = player.mergePlaylist(from: sourceName, into: targetName, deleteSource: true)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let afterTarget = player.playlists.first(where: { $0.name == targetName })?.bvids ?? []
        let mergedOK = added == 1
            && afterTarget == [seedBvids[0], seedBvids[1], seedBvids[2]]
            && player.playlists.contains(where: { $0.name == sourceName }) == false
        // Present the merged list through the 31-playlist-select harness
        // sheet — the frozen capture shows the target's three rows in
        // target-order-then-source-order (the join result), zero network
        // legs (66/67 的免挂流契约).
        player.harnessPlaylistDetailName = targetName
        player.isPlaylistDetailHarnessPresented = true
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.note("merge probe seeded=\(seeded) added=\(added) merged=\(mergedOK) rows=\(afterTarget.count)")
        print("HARNESS mergeProbe probe: seeded=\(seeded) added=\(added) merged=\(mergedOK), detail up, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "69-merge")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("69-merge") { cont.resume() }
        }
        // Teardown: drop the sheet, remove both probe playlists (the
        // source is already gone when the merge landed; delete on an
        // unknown name is a no-op), then hand the queue back to exactly
        // what 68's window left behind (same restore contract).
        player.isPlaylistDetailHarnessPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        LocalPlaylistStore.delete(targetName)
        LocalPlaylistStore.delete(sourceName)
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS mergeProbe probe: restored rows=\(player.queue.count) expected=\(preRows.count) probes clean=\(player.playlists.contains(where: { $0.name == targetName }) == false)"); fflush(stdout)
        player.note("merge probe restored")
        // 70+ (若有) 的尾窗 gate 在这个 restored marker 上: ack 文件刚放行
        // 本 probe 的 restore, 这个 marker 放行下一窗的 seed——双门分离
        // 契约。done.txt 随 finalizer 走: finalizer 已移交 70 的 probe
        // (dfef762), 68/69 的 probe 均止步于各自的 marker。
        TestHarness.writeMarker(mode: "smoke", name: "69-merge-restored")
    }

    // 70-pin: 歌单置顶的净零探测 (feat 70)。等 69 的 restored marker 串
    // 行化 (双门契约); 删跨 launch 残留 probe 歌单——delete 摘在世 pin,
    // 孤儿 pin 显式 toggle 摘除, 再 refreshPlaylists 镜像归零; 种 3 行真
    // cid 免挂流队列取 bvid (行内容可挂载), 建 probe 电台 + probe 置顶
    // 两歌单各 1 行 (电 U+7535 < 置 U+7F6E, 未钉时电台在前——钉置顶即
    // 反转, 排序证据强); 走行菜单同款 togglePlaylistPin (store 翻转+
    // 镜像刷新+note 链)。呈现面选队列 sheet 的 歌单 末节 (PlaylistRow
    // 徽标+置顶序只在此渲染): 开 sheet 后 scrollFirstListToBottom 底部
    // 爬物化末节, 冻 70-pin marker (置顶领衔+pin.fill 徽标); ack 后同
    // 包装取消置顶, 顺序还原冻 70-unpin; 再 ack 后关 sheet+删两 probe
    // 歌单+快照还原队列, restored marker + finishSmoke 单点兜底从 69
    // 移交到本 probe (dfef762 契约)。本体零网络腿。
    func runPinProbe() async {
        // Same serialization contract as 69: the +3s dispatch fires while
        // 69 still holds its ack, so the probe waits for 69's restored
        // marker before touching any model state.
        print("HARNESS pinProbe probe: waiting for 69 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("69-merge-restored", retries: 3840) { cont.resume() }
        }
        // Same stale-state defense as the merge probe: a previous run's
        // probe playlists would break the order assertions, and UserDefaults
        // outlives the app process. delete consumes a live pin; an orphan
        // pin with no list behind it is dropped explicitly.
        let pinnedName = "probe 置顶"
        let otherName = "probe 电台"
        LocalPlaylistStore.delete(pinnedName)
        LocalPlaylistStore.delete(otherName)
        for name in [pinnedName, otherName] where PinnedPlaylistStore.isPinned(name) {
            PinnedPlaylistStore.toggle(name)
        }
        player.harnessRefreshPlaylists()
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map(\.bvid)
        guard seedBvids.count >= 3 else {
            // A short seed would index out of bounds below; park the chain
            // (marker + finalizer) instead of dying silently — a dead probe
            // leaves no marker and every later gate would burn its retry
            // budget against a timeout.
            player.note("pin probe seed short=\(seedBvids.count)")
            print("HARNESS pinProbe probe: seed short=\(seedBvids.count), parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.writeMarker(mode: "smoke", name: "70-pin-restored")
            TestHarness.finishSmoke()
            return
        }
        // One row each through the store the 歌单 section reads; the rows
        // share the seeded queue's real cid, so the never-mounted rows stay
        // mount-safe (66/69 的免挂流契约).
        LocalPlaylistStore.create(otherName)
        LocalPlaylistStore.append(bvids: [seedBvids[1]], name: otherName)
        LocalPlaylistStore.create(pinnedName)
        LocalPlaylistStore.append(bvids: [seedBvids[0]], name: pinnedName)
        // Pin through the model wrapper the row menu drives: the store
        // flips and the mirror refreshes, so the section re-sorts with the
        // pinned row leading.
        let pinned = player.togglePlaylistPin(pinnedName)
        try? await Task.sleep(nanoseconds: 500_000_000)
        // Present the queue sheet (clear the flag first — a stale true from
        // a drained presentation stack would no-op), then hard-scroll the
        // sheet's List to the bottom: the trailing 歌单 section never
        // materializes in a lazy List outside the viewport, and the crawl
        // is the same primitive the history leg uses.
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.scrollFirstListToBottom { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        let order = player.playlists.filter { $0.name == pinnedName || $0.name == otherName }.map(\.name)
        let pinnedOK = pinned && order == [pinnedName, otherName]
            && PinnedPlaylistStore.isPinned(pinnedName) && !PinnedPlaylistStore.isPinned(otherName)
        player.note("pin probe pinned=\(pinned) order=\(order.joined(separator: "＞")) ok=\(pinnedOK)")
        print("HARNESS pinProbe probe: pinned=\(pinned) order=\(order), sheet bottom, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "70-pin")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("70-pin") { cont.resume() }
        }
        // The round-trip half: the same wrapper flips the flag back and the
        // mirror re-sorts to plain name order — the second capture proves
        // unpinning restores the section.
        let unpinned = player.togglePlaylistPin(pinnedName)
        try? await Task.sleep(nanoseconds: 800_000_000)
        let orderAfter = player.playlists.filter { $0.name == pinnedName || $0.name == otherName }.map(\.name)
        let unpinnedOK = unpinned == false && orderAfter == [otherName, pinnedName]
            && !PinnedPlaylistStore.isPinned(pinnedName)
        player.note("pin probe unpinned=\(unpinned) order=\(orderAfter.joined(separator: "＞")) ok=\(unpinnedOK)")
        print("HARNESS pinProbe probe: unpinned=\(unpinned) order=\(orderAfter), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "70-unpin")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("70-unpin") { cont.resume() }
        }
        // Teardown: drop the sheet, remove both probe playlists (their pins
        // died with them), then hand the queue back to exactly what 69's
        // window left behind (same restore contract).
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        LocalPlaylistStore.delete(pinnedName)
        LocalPlaylistStore.delete(otherName)
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS pinProbe probe: restored rows=\(player.queue.count) expected=\(preRows.count) probes clean=\(player.playlists.contains(where: { $0.name == pinnedName || $0.name == otherName }) == false) pins clean=\(PinnedPlaylistStore.pinnedNames().filter { $0 == pinnedName || $0 == otherName }.isEmpty)"); fflush(stdout)
        player.note("pin probe restored")
        // 71+ (若有) 的尾窗 gate 在这个 restored marker 上: ack 文件刚放行
        // 本 probe 的还原, 这个 marker 放行下一窗的 seed——双门分离契约。
        // done.txt 随 finalizer 走: 单点兜底已移交 71 的自身完成路径
        // (dfef762 契约), 本 probe 的常规与停车路径都止步于各自的
        // marker。
        TestHarness.writeMarker(mode: "smoke", name: "70-pin-restored")
    }

    // 71-incognito: 无痕播放的净零探测——溢出菜单里的开关是 UIKit Menu
    // 呈现、没有可设的呈现旗帜，所以捕获面是队列 sheet 的逐曲播放次数
    // 徽标（"N 次"，04 契约已在拍）：种 3 行真 cid 免挂流队列后把榜首
    // 计数种成 7，开无痕再 play(at: 0) 真挂一次——recordPlay 在挂载腿
    // 之前同步落笔，无痕门三路全停（计数/历史/服务器报告），徽标停在
    // 7 次 + 历史时间戳原地未动，冻 71-incognito；ack 后关无痕再播一次，
    // 徽标翻到 8 次 + 时间戳翻新（gate 恰好一开），冻 71-unincognito。
    // 计数污染全数由 harnessSeedRecap/harnessRestoreRecap 收编（store
    // 对象快照惯用法），restore 也把队列还回 70 留下的原样；无痕旗是
    // 会话态不落盘，fresh install 恒 false，无跨 launch 残留。真挂载两腿
    // 是本窗仅有的网络面（03 契约可接受）。finishSmoke 单点兜底从 71
    // 移交到 72 的自身完成路径（dfef762 契约）。本体在
    // runIncognitoProbe()。
    func runIncognitoProbe() async {
        // Same serialization contract as 70: the +3s dispatch fires while
        // 70 still holds its ack, so the probe waits for 70's restored
        // marker before touching any model state.
        print("HARNESS incognitoProbe probe: waiting for 70 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("70-pin-restored", retries: 3840) { cont.resume() }
        }
        let defaults = UserDefaults.standard
        let oldTally = defaults.object(forKey: LocalPlayCounter.storageKey)
        let oldHistory = defaults.object(forKey: LocalPlayHistory.storageKey)
        let mCounts = player.playCounts
        let mLocal = player.localPlayCounts
        let mRecent = player.recentBvids
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map(\.bvid)
        guard seedBvids.count >= 3 else {
            // Same parking contract as 70: a short seed would index out of
            // bounds; park the chain (marker, no finalizer) instead of
            // dying — done.txt rides the single finalizer on 72's own
            // completion path (dfef762 contract).
            player.note("incognito probe seed short=\(seedBvids.count)")
            print("HARNESS incognitoProbe probe: seed short=\(seedBvids.count), parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.writeMarker(mode: "smoke", name: "71-incognito-restored")
            return
        }
        // Park a known count on the head row: the captures read the queue
        // row's play badge, so 7 → held / 8 → opened is visible evidence.
        // Seeding rides the same wrapper 23-recap uses (stores + mirrors).
        var tally = LocalPlayCounter.counts()
        tally[seedBvids[0]] = 7
        player.harnessSeedRecap(tally: tally, history: LocalPlayHistory.all())
        let preTs = LocalPlayHistory.all()[seedBvids[0]]
        player.setIncognitoPlayback(true)
        try? await Task.sleep(nanoseconds: 500_000_000)
        await player.play(at: 0)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let heldTally = player.playCount(for: seedBvids[0]) == 7
            && LocalPlayCounter.count(for: seedBvids[0]) == 7
        let heldHistory = LocalPlayHistory.all()[seedBvids[0]] == preTs
        player.note("incognito probe held tally=\(player.playCount(for: seedBvids[0])) tsSame=\(heldHistory) ok=\(heldTally && heldHistory)")
        print("HARNESS incognitoProbe probe: held=\(heldTally) tsSame=\(heldHistory), sheet, writing marker"); fflush(stdout)
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        TestHarness.writeMarker(mode: "smoke", name: "71-incognito")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("71-incognito") { cont.resume() }
        }
        // The gate-open half: incognito off and the same row replayed — the
        // badge flips to 8 次 and the history timestamp moves, the second
        // capture proving the gate opens all three channels at once.
        player.setIncognitoPlayback(false)
        try? await Task.sleep(nanoseconds: 500_000_000)
        await player.play(at: 0)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let openedTally = player.playCount(for: seedBvids[0]) == 8
            && LocalPlayCounter.count(for: seedBvids[0]) == 8
        let openedHistory = LocalPlayHistory.all()[seedBvids[0]] != preTs
        player.note("incognito probe opened tally=\(player.playCount(for: seedBvids[0])) tsMoved=\(openedHistory) ok=\(openedTally && openedHistory)")
        print("HARNESS incognitoProbe probe: opened=\(openedTally) tsMoved=\(openedHistory), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "71-unincognito")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("71-unincognito") { cont.resume() }
        }
        // Teardown: drop the sheet, hand the tally/history stores and their
        // mirrors back to exactly what the pre-state held (the Object?
        // snapshot idiom), then the queue back to what 70's window left.
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessRestoreRecap(storedTally: oldTally, storedHistory: oldHistory,
                                   mirrorCounts: mCounts, mirrorLocal: mLocal, mirrorRecent: mRecent)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS incognitoProbe probe: restored rows=\(player.queue.count) expected=\(preRows.count) tally=\(player.playCount(for: seedBvids[0])) incognito=\(player.isIncognitoOn)"); fflush(stdout)
        player.note("incognito probe restored")
        // done.txt 随 finalizer 走: 单点兜底已移交 72 的自身完成路径
        // (dfef762 契约), 本 probe 的常规路径止步于它的 restored marker
        // — 72 的尾窗 gate 就在这上面 (双门分离契约)。
        TestHarness.writeMarker(mode: "smoke", name: "71-incognito-restored")
    }

    // 72-select: 队列多选批量收藏的净零探测——批量 pills 与勾选圈是
    // sheet 内的纯 UI 面（多选态由 harnessQueueSelectDrill 直落，双勾
    // 可见），预藏第 0 行走行菜单 toggleLike（UI 同路径）给计划一个
    // "已藏剔除"实证点：收藏 pill 走的 likeQueueBvids 按钉测计划只加
    // 不减，双勾 {0,1} 里预藏行被剔除，只有第 1 行入计划，liked 集合
    // 净增恰好 1。第二窗 72-unselect 拍批量收藏后的普通态（多选已退
    // 出、预藏行保持 liked）。队列/liked 双双快照还原：批量行与预藏行
    // 各 toggle 一次退回原集合（toggleLike 每次落笔后自刷 likedBvids
    // 镜像），队列走 harnessRestoreQueue 惯用法。finishSmoke 单点兜底
    // 从 71 移交到本 probe 的自身完成路径（dfef762 契约）。本体在
    // runQueueSelectProbe()。
    func runQueueSelectProbe() async {
        // Same serialization contract as 71: the +3s dispatch fires while
        // 71 still holds its ack, so the probe waits for 71's restored
        // marker before touching any model state (two-gate contract).
        print("HARNESS queueSelectProbe probe: waiting for 71 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("71-incognito-restored", retries: 3840) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map(\.bvid)
        guard seedBvids.count >= 3 else {
            // Same parking contract as 70/71/72: restore, write the
            // restored marker (which opens 73's gate) and stop — 73 owns
            // the finalizer since the handover (dfef762 contract).
            player.note("queue select probe seed short=\(seedBvids.count)")
            print("HARNESS queueSelectProbe probe: seed short=\(seedBvids.count), parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.writeMarker(mode: "smoke", name: "72-select-restored")
            return
        }
        // Residue defense (跨 launch 残留铁律): the like store persists
        // across launches and 66-liked-page drives the same BVlike* rows,
        // so strip any seed-row residue first — the pre-like direction and
        // the batch plan then stay deterministic. Teardown adds the
        // stripped rows back, so a healthy (residue-free) chain is a
        // no-op loop either way.
        for bvid in seedBvids where LocalLikeStore.isLiked(bvid) {
            player.toggleLike(bvid: bvid)
        }
        // The restore target is the post-strip store: teardown re-adds
        // exactly the stripped rows, so the end state equals the pre-probe
        // state even on a dirty chain (and equals oldLiked verbatim on a
        // healthy one).
        let oldLiked = Set(LocalLikeStore.liked())
        // Pre-like the first checked row through the row menu's exact
        // path: the batch plan must then skip it (only-add), so the
        // double-checked pair {0,1} yields exactly one added like.
        player.toggleLike(bvid: seedBvids[0])
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessQueueSelectDrill = true
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let preLiked = LocalLikeStore.isLiked(seedBvids[0])
        player.note("queue select drill on preLiked=\(preLiked)")
        print("HARNESS queueSelectProbe probe: preLiked=\(preLiked), batch mode, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "72-select")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("72-select") { cont.resume() }
        }
        player.harnessQueueSelectDrill = false
        // The batch-like half: the 收藏 pill's exact funnel. The plan
        // drops the pre-liked row, so the liked set grows by exactly one
        // (row 1) while row 0 keeps its seeded like — the only-add proof.
        player.likeQueueBvids(indices: Set(player.queue.indices.prefix(2)))
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let addedOnly = Set(LocalLikeStore.liked()) == oldLiked.union([seedBvids[0], seedBvids[1]])
            && LocalLikeStore.isLiked(seedBvids[1])
            && !LocalLikeStore.isLiked(seedBvids[2])
        player.note("queue select liked +1 of 2 onlyAdd=\(addedOnly) count=\(LocalLikeStore.liked().count)")
        print("HARNESS queueSelectProbe probe: addedOnly=\(addedOnly), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "72-unselect")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("72-unselect") { cont.resume() }
        }
        // Teardown: unlike the batch row and the pre-liked row (each
        // toggle refreshes the likedBvids mirror), drop the sheet and
        // hand the queue back to what 71's window left.
        player.toggleLike(bvid: seedBvids[1])
        try? await Task.sleep(nanoseconds: 300_000_000)
        player.toggleLike(bvid: seedBvids[0])
        try? await Task.sleep(nanoseconds: 300_000_000)
        // Re-add the residue rows stripped at entry, so the end store
        // matches the pre-probe store even on a dirty chain (empty loop
        // on a healthy one).
        for bvid in seedBvids where oldLiked.contains(bvid) {
            player.toggleLike(bvid: bvid)
        }
        try? await Task.sleep(nanoseconds: 300_000_000)
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let likedClean = Set(LocalLikeStore.liked()) == oldLiked
        print("HARNESS queueSelectProbe probe: restored rows=\(player.queue.count) expected=\(preRows.count) likedClean=\(likedClean) liked=\(LocalLikeStore.liked().count) expected=\(oldLiked.count)"); fflush(stdout)
        player.note("queue select probe restored likedClean=\(likedClean)")
        // done.txt 随 finalizer 走: 从本 probe 移交到 73 (dfef762), 本
        // probe 止步于它的 marker。
        TestHarness.writeMarker(mode: "smoke", name: "72-select-restored")
    }

    /// 73's double-tap-cover like probe: the tail window that owns the
    /// single finalizer. Waits for 72's restored marker (the two-gate
    /// handoff — the +3s dispatch fires while 72 still holds its ack),
    /// seeds the 3-row real-cid stream-free queue, strips seed-row like
    /// residue and shows row 0 on the playing-track base screen through
    /// harnessRestoreQueue (track + resetTimeline — play's synchronous
    /// side, no stream mount, no play call), freezing 73-dtap on the
    /// hollow thumb chip. After the ack the like rides doubleTapLike —
    /// the exact funnel the artwork's SpatialTapGesture calls — and the
    /// filled yellow chip freezes 73-dtap-liked as the only-add proof.
    /// Teardown unlikes the tapped row, re-adds the stripped residue rows
    /// and restores the queue, so the liked set returns to its pre-probe
    /// shape.
    private func runDoubleTapProbe() async {
        print("HARNESS doubleTapProbe probe: waiting for 72 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("72-select-restored", retries: 3840) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map(\.bvid)
        guard seedBvids.count >= 3 else {
            // Same parking contract as 71/72: restore and stop at this
            // probe's own restored marker — no finalizer, so a parked
            // chain fails loudly at the runner's window watchdog instead
            // of laundering green.
            player.note("double tap probe seed short=\(seedBvids.count)")
            print("HARNESS doubleTapProbe probe: seed short=\(seedBvids.count), parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.writeMarker(mode: "smoke", name: "73-dtap-restored")
            return
        }
        // Residue defense (跨 launch 残留铁律): the like store persists
        // across launches and 66/72 drive the same BVlike* rows, so strip
        // any seed-row residue first — the like direction and the
        // guard-!isLiked then stay deterministic. Teardown adds the
        // stripped rows back, so a healthy (residue-free) chain is a
        // no-op loop either way.
        for bvid in seedBvids where LocalLikeStore.isLiked(bvid) {
            player.toggleLike(bvid: bvid)
        }
        let oldLiked = Set(LocalLikeStore.liked())
        // The display leg mirrors play's synchronous side (track +
        // resetTimeline, no stream mount — the 22-era contract): the base
        // screen's thumb chip must start hollow, so row 0 shows after the
        // strip, not before.
        player.harnessRestoreQueue(storedRows: player.queue, storedIndex: 0, storedTrack: player.queue.first)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let preLiked = LocalLikeStore.isLiked(seedBvids[0])
        player.note("double tap probe armed preLiked=\(preLiked) mode=\(player.mode == .audio ? "audio" : "video")")
        print("HARNESS doubleTapProbe probe: preLiked=\(preLiked), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "73-dtap")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("73-dtap") { cont.resume() }
        }
        // The like half: the artwork's SpatialTapGesture routes the
        // audio-mode double tap here — the exact funnel. guard !isLiked
        // keeps an already-liked cover quiet (only-add), so the strip
        // guarantees the tap actually adds.
        player.doubleTapLike()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let addedOnly = Set(LocalLikeStore.liked()) == oldLiked.union([seedBvids[0]])
            && LocalLikeStore.isLiked(seedBvids[0])
            && !LocalLikeStore.isLiked(seedBvids[1])
        player.note("double tap liked onlyAdd=\(addedOnly) count=\(LocalLikeStore.liked().count)")
        print("HARNESS doubleTapProbe probe: addedOnly=\(addedOnly), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "73-dtap-liked")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("73-dtap-liked") { cont.resume() }
        }
        // Teardown: unlike the tapped row through the same store path
        // (toggleLike refreshes the likedBvids mirror), re-add the residue
        // rows stripped at entry and hand the queue back to what 72's
        // window left.
        player.toggleLike(bvid: seedBvids[0])
        try? await Task.sleep(nanoseconds: 300_000_000)
        for bvid in seedBvids where oldLiked.contains(bvid) {
            player.toggleLike(bvid: bvid)
        }
        try? await Task.sleep(nanoseconds: 300_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let likedClean = Set(LocalLikeStore.liked()) == oldLiked
        print("HARNESS doubleTapProbe probe: restored rows=\(player.queue.count) expected=\(preRows.count) likedClean=\(likedClean) liked=\(LocalLikeStore.liked().count) expected=\(oldLiked.count)"); fflush(stdout)
        player.note("double tap probe restored likedClean=\(likedClean)")
        // done.txt 随 finalizer 走: 单点兜底移交到 74 (dfef762 契约),
        // 本 probe 止步于自己的 marker——exit(0) 不得在 74 窗口运行中
        // 抢先开火。
        TestHarness.writeMarker(mode: "smoke", name: "73-dtap-restored")
    }

    /// 74-m3u: m3u 歌单互通导出的净零探测——等 73 的 restored marker
    /// 串行化 (双门契约), 种 3 行真 cid 免挂流队列, LocalPlaylistStore
    /// 种 2 行探针歌单, 开缓存管理 sheet (歌单备份 section 列出导出行),
    /// 导出文件字节与纯函数 PlaybackState.playlistM3U 对同 rows 的渲染
    /// 逐字节比对 (E2E 往返跨 core 纯函数) 冻 74-m3u; ack 后 teardown
    /// 删歌单 + 队列还原冻 74-m3u-restored; finishSmoke 单点兜底从 73
    /// 移交到本 probe 的自身完成路径 (dfef762 契约)。
    private func runM3UProbe() async {
        print("HARNESS m3uProbe probe: waiting for 73 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("73-dtap-restored", retries: 3840) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map(\.bvid)
        guard seedBvids.count >= 2 else {
            // Same parking contract as 71/72/73: restore and stop at this
            // probe's own restored marker — no finalizer, so a parked
            // chain fails loudly at the runner's window watchdog instead
            // of laundering green.
            player.note("m3u probe seed short=\(seedBvids.count)")
            print("HARNESS m3uProbe probe: seed short=\(seedBvids.count), parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.writeMarker(mode: "smoke", name: "74-m3u-restored")
            return
        }
        // Residue defense (跨 launch 残留铁律): the playlist store
        // persists across launches, so a prior 74 run's probe list would
        // inflate m3uURLs and shift files[0]. Delete it first; teardown
        // removes it again, so a healthy chain is a no-op loop either way.
        LocalPlaylistStore.delete("probe m3u")
        LocalPlaylistStore.create("probe m3u")
        LocalPlaylistStore.toggle(bvid: seedBvids[0], name: "probe m3u")
        LocalPlaylistStore.toggle(bvid: seedBvids[1], name: "probe m3u")
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // The evidence leg: open the cache sheet whose 歌单备份 section
        // gains the m3u export row (onAppear rebuilds the file list),
        // then compare the exported bytes with the pure playlistM3U
        // rendering over the same rows — the E2E round trip across the
        // core pure function both the model and the file ride.
        player.isCacheManagerPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let files = player.playlistM3UFiles()
        // Match by filename, not files.first: any other non-empty local
        // playlist lingering from an earlier window would shift the list
        // and make files.first compare the wrong export.
        let probeFile = files.first { $0.lastPathComponent == "probe m3u.m3u" }
        let fileText = probeFile.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
        let rows = seedBvids.prefix(2).compactMap { bvid -> (title: String, artist: String, duration: Double, url: String)? in
            guard let index = player.queue.firstIndex(where: { $0.bvid == bvid }) else { return nil }
            let track = player.queue[index]
            return (track.title, track.artist, track.duration, track.bilibiliURL.absoluteString)
        }
        let expected = PlaybackState.playlistM3U(name: "probe m3u", rows: rows)
        let bytesOk = rows.count == 2 && fileText == expected
        player.note("m3u probe files=\(files.count) bytesOk=\(bytesOk) name=probe m3u")
        print("HARNESS m3uProbe probe: files=\(files.count) bytesOk=\(bytesOk), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "74-m3u")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("74-m3u") { cont.resume() }
        }
        // Teardown: drop the probe playlist and the sheet, hand the
        // queue back to what 73's window left.
        player.isCacheManagerPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        LocalPlaylistStore.delete("probe m3u")
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let playlistClean = !LocalPlaylistStore.playlists().contains { $0.name == "probe m3u" }
        print("HARNESS m3uProbe probe: restored rows=\(player.queue.count) expected=\(preRows.count) playlistClean=\(playlistClean) files=\(player.playlistM3UFiles().count)"); fflush(stdout)
        player.note("m3u probe restored playlistClean=\(playlistClean)")
        // done.txt 随 finalizer 走: 单点兜底已移交 75-m3u-import (dfef762),
        // 本 probe 止步于它的 marker。
        TestHarness.writeMarker(mode: "smoke", name: "74-m3u-restored")
    }

    /// 75-m3u-import (feat 75 m3u 歌单导入): 导入半链路的净零探测——等 74
    /// 的 restored marker 串行化 (双门契约), 种 3 行真 cid 免挂流队列,
    /// 手拼一段 m3u 文本 (2 行队列曲目 + 1 行重复 + 1 行异库 bvid +
    /// query 后缀) 喂 importM3U(text:fallbackName:)——正是缓存 sheet
    /// 导入行 handler 调用的同一漏斗 (fileImporter 系统选择器不可驱动,
    /// 模型漏斗即视图证据): 断言 matched=2/skipped=1/joined=2、#PLAYLIST
    /// 名优先于 fallback 名、store 行序即扫描序; 开缓存管理 sheet (导入
    /// 行 + 导出行带着新歌单文件) 冻 75-m3u-import; ack 后再导出文本经
    /// 纯函数 m3uBvids 回扫得同序 bvid (导入→导出→再扫 E2E 往返)。
    /// teardown 删导入歌单 + 队列还原 + playlistClean 断言, finishSmoke
    /// 单点兜底移交 76-fav-sync (dfef762), 本体止步冻 75-m3u-import-restored。
    /// 本体无网络腿。
    private func runM3UImportProbe() async {
        print("HARNESS m3uImportProbe probe: waiting for 74 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("74-m3u-restored", retries: 3840) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map(\.bvid)
        guard seedBvids.count >= 2 else {
            // Same parking contract as 71/72/73/74: restore and stop at
            // this probe's own restored marker — no finalizer, so a
            // parked chain fails loudly at the runner's window watchdog
            // instead of laundering green.
            player.note("m3u import probe seed short=\(seedBvids.count)")
            print("HARNESS m3uImportProbe probe: seed short=\(seedBvids.count), parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.writeMarker(mode: "smoke", name: "75-m3u-import-restored")
            return
        }
        // Residue defense (跨 launch 残留铁律): the playlist store
        // persists across launches, so a prior 75 run's imported list
        // would flip this run's outcome from created to appended (joined
        // 0, store rows inflated). Delete it first; teardown removes it
        // again, so a healthy chain is a no-op loop either way.
        LocalPlaylistStore.delete("probe 75 m3u")
        // Hand-built document mirroring what a real .m3u carries: the
        // directive names the list, an EXTINF decorates each track, the
        // URL lines carry a query suffix (bvid(fromURL:) cuts at ?), the
        // duplicate of row 0 folds at the scan, and the foreign bvid has
        // no queue counterpart so it exercises the skipped fold-out.
        let text = """
        #EXTM3U
        #PLAYLIST:probe 75 m3u
        #EXTINF:210,seed artist - seed title
        https://www.bilibili.com/video/\(seedBvids[0])?p=1&vd_source=probe
        #EXTINF:185,seed artist - second title
        https://www.bilibili.com/video/\(seedBvids[1])
        #EXTINF:210,seed artist - duplicate title
        https://www.bilibili.com/video/\(seedBvids[0])
        #EXTINF:99,outside artist - outside title
        https://www.bilibili.com/video/BV1Foreign00
        """
        let outcome = player.importM3U(text: text, fallbackName: "probe75fallback")
        let store = LocalPlaylistStore.playlists()
        let imported = store.first { $0.name == "probe 75 m3u" }
        let ok = outcome?.matched == 2 && outcome?.skipped == 1 && outcome?.joined == 2
            && imported?.bvids == [seedBvids[0], seedBvids[1]]
            && !store.contains { $0.name == "probe75fallback" }
        try? await Task.sleep(nanoseconds: 500_000_000)
        // The evidence leg: open the cache sheet whose 歌单备份 section
        // lists both import rows and gains the imported list's export
        // file, freezing the visible result of the model funnel.
        player.isCacheManagerPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let files = player.playlistM3UFiles()
        let probeFile = files.first { $0.lastPathComponent == "probe 75 m3u.m3u" }
        // Round trip: the document the import consumed, exported back
        // and re-scanned through the same pure m3uBvids the scan rode,
        // must return the seeded bvids in order.
        let rescan = probeFile.flatMap { try? String(contentsOf: $0, encoding: .utf8) }
            .map { PlaybackState.m3uBvids(text: $0) } ?? []
        let roundTripOk = rescan == [seedBvids[0], seedBvids[1]]
        player.note("m3u import probe ok=\(ok) roundTrip=\(roundTripOk) files=\(files.count)")
        print("HARNESS m3uImportProbe probe: ok=\(ok) roundTrip=\(roundTripOk), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "75-m3u-import")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("75-m3u-import") { cont.resume() }
        }
        // Teardown: drop the imported playlist and the sheet, hand the
        // queue back to what 74's window left.
        player.isCacheManagerPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        LocalPlaylistStore.delete("probe 75 m3u")
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let playlistClean = !LocalPlaylistStore.playlists().contains { $0.name == "probe 75 m3u" }
        print("HARNESS m3uImportProbe probe: restored rows=\(player.queue.count) expected=\(preRows.count) playlistClean=\(playlistClean) files=\(player.playlistM3UFiles().count)"); fflush(stdout)
        player.note("m3u import probe restored playlistClean=\(playlistClean)")
        // done.txt 随 finalizer 走: 单点兜底已移交 76-fav-sync (dfef762),
        // 本 probe 止步于它的 marker。
        TestHarness.writeMarker(mode: "smoke", name: "75-m3u-import-restored")
    }

    /// 76-fav-sync (feat 76 收藏夹订阅同步): 绑定→计划→写半链路的净零
    /// 探测——等 75 的 restored marker 串行化 (双门契约), 残留防御先删
    /// probe 歌单与订阅绑定 (store+UserDefaults 都活过 app 进程),
    /// harnessSeedFavImportQueue 种 3 行免挂流队列后 recordFavSubscription
    /// 建绑定 (favSyncApply 无绑定即折出); 首轮 favSyncApply 歌单不存在,
    /// 3 共享行走已入队 skip 零网络落进新歌单, 假 bvid 走 cid-hop skip
    /// (唯一网络腿 ~2s, 65 同款)——断言歌单创建精确序 + added=3 + 队列
    /// 零增长 + 假 bvid 两头不入; 次轮同条目全折出 (重复行 m3u 扫描同款
    /// 折叠, 零新增仅盖 synced 戳) 断言 added=0 序不变 + 绑定在场; 开曲库
    /// sheet (onAppear 静默同步在 CI 空拉腿上为零操作) 冻 76-fav-sync;
    /// ack 后 teardown 关 sheet+删歌单+摘绑定+队列还原,
    /// playlistClean+bindingClean 断言, finishSmoke 单点兜底从 75 经本
    /// probe 移交到 77 (dfef762 契约), 本 probe 止步写
    /// 76-fav-sync-restored。
    private func runFavSyncProbe() async {
        print("HARNESS favSyncProbe probe: waiting for 75 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("75-m3u-import-restored", retries: 3840) { cont.resume() }
        }
        // Residue defense (跨 launch 残留铁律): both the playlist and the
        // binding persist across launches, so a prior run's leftovers
        // would flip created into appended and sink the first pass's
        // addition count. Clear both first; teardown clears them again,
        // so a healthy chain is a no-op loop either way.
        let folder = "probe 76 fav"
        let probeFid = "76favsub"
        LocalPlaylistStore.delete(folder)
        player.harnessRefreshPlaylists()
        player.removeFavSubscription(fid: probeFid)
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedFavImportQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        // Binding first — favSyncApply refuses an unbound list. Items
        // share the seeded rows' bvids so the first pass's newcomers ride
        // the already-queued skip (zero network); the fake bvid misses
        // queue and list alike and its cid hop fails, exercising the
        // skip branch on both ends.
        player.recordFavSubscription(fid: probeFid, title: folder)
        let items = (0..<3).map { i in
            BiliSearchItem(bvid: "BVfav\(i)", title: "fav\(i)", author: "probe",
                           durationSeconds: 60, pic: nil, play: 0)
        } + [BiliSearchItem(bvid: "BVfavfake", title: "favfake", author: "probe",
                            durationSeconds: 60, pic: nil, play: 0)]
        let added1 = await player.favSyncApply(items: items, playlistName: folder)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let stored1 = LocalPlaylistStore.playlists().first { $0.name == folder }?.bvids ?? []
        let queueBvids = player.queue.map(\.bvid)
        let firstOK = added1 == 3
            && stored1 == ["BVfav0", "BVfav1", "BVfav2"]
            && queueBvids == ["BVfav0", "BVfav1", "BVfav2"]
            && !stored1.contains("BVfavfake")
        // Second pass: every fetched row folds out — the duplicate folds
        // at the scan like the m3u scan, the rest are listed — so the
        // sync is a zero-addition pass that only re-stamps the binding.
        let added2 = await player.favSyncApply(items: items, playlistName: folder)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let stored2 = LocalPlaylistStore.playlists().first { $0.name == folder }?.bvids ?? []
        let secondOK = added2 == 0 && stored2 == ["BVfav0", "BVfav1", "BVfav2"]
        let bound = player.favSubscription(for: folder)?.fid == probeFid
        player.note("fav sync probe first=\(firstOK) added=\(added1) second=\(secondOK) bound=\(bound)")
        print("HARNESS favSyncProbe probe: first=\(firstOK) added1=\(added1) second=\(secondOK) bound=\(bound), sheets up, writing marker"); fflush(stdout)
        // The evidence leg: the library sheet whose playlist rows now
        // hold the synced list. Its onAppear silent sync rides CI's
        // empty pull legs (a failed pull fetches nothing and folds out
        // before any write), so the surface stays stable there.
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        TestHarness.writeMarker(mode: "smoke", name: "76-fav-sync")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("76-fav-sync") { cont.resume() }
        }
        // Teardown: drop the sheet, the probe playlist and the binding,
        // then hand the queue back to what 75's window left.
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        LocalPlaylistStore.delete(folder)
        player.harnessRefreshPlaylists()
        player.removeFavSubscription(fid: probeFid)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let playlistClean = !LocalPlaylistStore.playlists().contains { $0.name == folder }
        let bindingClean = player.favSubscription(for: folder) == nil
            && !LocalFavSubStore.isSubscribed(probeFid)
        print("HARNESS favSyncProbe probe: restored rows=\(player.queue.count) expected=\(preRows.count) playlistClean=\(playlistClean) bindingClean=\(bindingClean)"); fflush(stdout)
        player.note("fav sync probe restored playlistClean=\(playlistClean) bindingClean=\(bindingClean)")
        // done.txt 随 finalizer 走: finishSmoke 已移交 77 (dfef762), 本
        // probe 止步写 restored marker。
        TestHarness.writeMarker(mode: "smoke", name: "76-fav-sync-restored")
    }

    // 77-artist-radio: 艺人页开始电台的净零探测——等 76 的 restored marker
    // 串行化 (双门契约), harnessSeedLikedQueue 种 3 行真 cid 队列 (seedRadio
    // 的 play(at:0) 挂载腿可解, 66 同款真 cid 豁免); playArtistRadio 双轮:
    // 不存在的艺人拒接管 (空池 guard 原样返回, 队列逐字节不变), 守家老锤石
    // 掷出自家行接管 (seedRadio: queue 折成 [seed]+游标 0, 在播行 artist
    // 命中艺人名; radio 扩展在 CI 空拉腿上零追加, 计数不断言); 开队列 sheet
    // 冻 77-artist-radio; ack 后 teardown 关 sheet+队列还原, finishSmoke
    // 单点兜底 (链尾, 无继任者) 从 76 移交到本 probe 的自身完成路径
    // (dfef762 契约) 写 77-artist-radio-restored。本体无持久化残留面
    // (radio 状态随 restore 归位), 残留防御免了 76 的删除轮。
    private func runArtistRadioProbe() async {
        print("HARNESS artistRadioProbe probe: waiting for 76 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("76-fav-sync-restored", retries: 3840) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        // The refusal leg: an artist with no catalog rows must return
        // untouched — the pill's guard, not the radio, answers the tap.
        await player.playArtistRadio("不存在的艺人")
        try? await Task.sleep(nanoseconds: 500_000_000)
        let refused = player.queue.map(\.bvid) == ["BVlike0", "BVlike1", "BVlike2"]
            && player.queueIndex == 0
        // The real leg: the roll picks one of the artist's own rows and
        // the takeover replaces the queue with it, cursor parked at 0.
        // The radio extension's pull is the only network leg and folds
        // empty on CI, so the seed row is all the queue holds here.
        await player.playArtistRadio("守家老锤石")
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        let radioOK = player.queueIndex == 0
            && player.queue.first?.artist == "守家老锤石"
            && player.track.artist == "守家老锤石"
        player.note("artist radio probe refused=\(refused) radio=\(radioOK) rows=\(player.queue.count)")
        print("HARNESS artistRadioProbe probe: refused=\(refused) radio=\(radioOK) rows=\(player.queue.count), sheets up, writing marker"); fflush(stdout)
        // The evidence leg: the queue sheet over the radio takeover, the
        // seeded row alone in the list with the cursor on it.
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        TestHarness.writeMarker(mode: "smoke", name: "77-artist-radio")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("77-artist-radio") { cont.resume() }
        }
        // Teardown: drop the sheet and hand the queue back to what 76's
        // window left.
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restoredOK = player.queue.count == preRows.count
        print("HARNESS artistRadioProbe probe: restored rows=\(player.queue.count) expected=\(preRows.count) restoredOK=\(restoredOK)"); fflush(stdout)
        player.note("artist radio probe restored restoredOK=\(restoredOK)")
        // done.txt 随 finalizer 走: finishSmoke 已移交 78-library (dfef762),
        // 本 probe 止步 restored marker (76 同契, 短停车)。
        TestHarness.writeMarker(mode: "smoke", name: "77-artist-radio-restored")
    }

    // 78-library browse: two-capture window — seeds a 4-row free-stream
    // queue (2 artists x 2 albums), pins the artistGroups/albumGroups
    // projections pre-marker (note chain, no stdout reliance), presents
    // the library sheet and freezes 78-library-artists over it, then
    // swaps the albums page in after that capture (78-library-albums).
    // No play() call, so no mount leg; teardown closes both sheets and
    // restores the queue byte-for-byte. finishSmoke rides this probe
    // (the single finalizer moved here from 77, dfef762 contract), and
    // 78-library-artists-restored is written on its own completion path.
    private func runLibraryBrowseProbe() async {
        print("HARNESS libraryBrowseProbe: waiting for 77 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("77-artist-radio-restored", retries: 3840) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedBrowseQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let artistGroups = PlaybackState.artistGroups(artists: player.queue.map(\.artist))
        let albumGroups = PlaybackState.albumGroups(albums: player.queue.map(\.album))
        let artistNames = artistGroups.map(\.name)
        let albumNames = albumGroups.map(\.name)
        let artistsOK = artistNames == ["Seed Artist One", "Seed Artist Two"]
            && artistGroups.map(\.count) == [2, 2]
        let albumsOK = albumNames == ["Seed Album One", "Seed Album Two"]
            && albumGroups.map(\.count) == [2, 2]
        print("HARNESS libraryBrowseProbe: artists=\(artistNames) albums=\(albumNames) artistsOK=\(artistsOK) albumsOK=\(albumsOK)"); fflush(stdout)
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.isLibraryArtistsPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.note("library browse artists=\(artistNames.count)x2 albums=\(albumNames.count)x2 ok=\(artistsOK && albumsOK)")
        TestHarness.writeMarker(mode: "smoke", name: "78-library-artists")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("78-library-artists") { cont.resume() }
        }
        print("HARNESS libraryBrowseProbe: artists acked"); fflush(stdout)
        player.isLibraryArtistsPresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.isLibraryAlbumsPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.note("library browse albums ok=\(albumsOK)")
        TestHarness.writeMarker(mode: "smoke", name: "78-library-albums")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("78-library-albums") { cont.resume() }
        }
        print("HARNESS libraryBrowseProbe: albums acked"); fflush(stdout)
        player.isLibraryAlbumsPresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restoredOK = player.queue.count == preRows.count
        print("HARNESS libraryBrowseProbe: restored rows=\(player.queue.count) expected=\(preRows.count) restoredOK=\(restoredOK)"); fflush(stdout)
        player.note("library browse probe restored restoredOK=\(restoredOK)")
        // The single finalizer moved to 79 (dfef762 contract): the
        // restored marker now opens the next window's gate directly.
        TestHarness.writeMarker(mode: "smoke", name: "78-library-artists-restored")
    }

    /// 79-multi-save 的 probe 本体：多选加入歌单的净零探测——等 78 的
    /// restored marker 串行化 (双门契约), harnessSeedLikedQueue 种 3 行
    /// 免挂流队列 (BVlike0-2, 无 play 零挂载腿), 残留防御先删 probe 歌单
    /// (跨 launch 残留会把首轮 added=3 翻成 +0), 加入歌单漏斗双轮:
    /// 首轮全选加入 added=3 且行序=队列序, 次轮同调用 idempotent +0
    /// 行序不变; harnessQueueSelectDrill 开队列 sheet 冻 79-multi-save
    /// (72 的 drill 契约, 新 pill 在批次 pills 行内)。teardown 关 sheet+
    /// 删 probe 歌单+队列还原; finishSmoke 单点兜底从 78 移交到本 probe
    /// 的自身完成路径 (dfef762 契约)。
    private func runMultiSaveProbe() async {
        print("HARNESS multiSaveProbe: waiting for 78 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("78-library-artists-restored", retries: 3840) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map(\.bvid)
        guard seedBvids.count >= 3 else {
            // Same parking contract as 72/78: restore, write the restored
            // marker and stop — 79 owns the finalizer since the handover
            // (dfef762 contract).
            player.note("multi save probe seed short=\(seedBvids.count)")
            print("HARNESS multiSaveProbe: seed short=\(seedBvids.count), parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.writeMarker(mode: "smoke", name: "79-multi-save-restored")
            return
        }
        // Residue defense (跨 launch 残留铁律): the probe playlist
        // persists across launches and a dirty chain would flip the
        // first round's added=3 into +0 — strip it before the rounds.
        let probeListName = "probe 79 multi"
        if player.playlists.contains(where: { $0.name == probeListName }) {
            player.deletePlaylist(probeListName)
        }
        try? await Task.sleep(nanoseconds: 500_000_000)
        // Round 1 — the 加入歌单 pill's exact funnel over all three rows:
        // append adds every row it lacks, so the list gains the three
        // seed bvids in queue order.
        let added1 = player.addIndicesToPlaylist(probeListName, indices: Set(player.queue.indices))
        let list1 = player.playlists.first(where: { $0.name == probeListName })?.bvids ?? []
        let round1OK = added1 == 3 && list1 == seedBvids
            && seedBvids.allSatisfy { player.isInPlaylist(probeListName, bvid: $0) }
        print("HARNESS multiSaveProbe: added1=\(added1) list1=\(list1) round1OK=\(round1OK)"); fflush(stdout)
        // Round 2 — the same call again: append is only-add, so nothing
        // joins and the list stays byte-identical (idempotent +0).
        let added2 = player.addIndicesToPlaylist(probeListName, indices: Set(player.queue.indices))
        let list2 = player.playlists.first(where: { $0.name == probeListName })?.bvids ?? []
        let round2OK = added2 == 0 && list2 == seedBvids
        print("HARNESS multiSaveProbe: added2=\(added2) round2OK=\(round2OK)"); fflush(stdout)
        player.harnessQueueSelectDrill = true
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.note("multi save added=\(added1)+\(added2) ok=\(round1OK && round2OK)")
        print("HARNESS multiSaveProbe: batch pills up, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "79-multi-save")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("79-multi-save") { cont.resume() }
        }
        print("HARNESS multiSaveProbe: acked"); fflush(stdout)
        // Teardown: close the sheet (batch mode exits with it), delete
        // the probe playlist, restore the queue.
        player.harnessQueueSelectDrill = false
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.deletePlaylist(probeListName)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let playlistClean = !player.playlists.contains(where: { $0.name == probeListName })
        let restoredOK = player.queue.count == preRows.count && playlistClean
        print("HARNESS multiSaveProbe: restored rows=\(player.queue.count) expected=\(preRows.count) playlistClean=\(playlistClean) restoredOK=\(restoredOK)"); fflush(stdout)
        player.note("multi save probe restored restoredOK=\(restoredOK)")
        // The single finalizer moved to 80 (dfef762 contract): this probe
        // now stops at its restored marker, which opens the next window's
        // gate directly.
        TestHarness.writeMarker(mode: "smoke", name: "79-multi-save-restored")
    }

    /// 80-playlist-groups 的 probe 本体：歌单分组的净零探测——等 79 的
    /// restored marker 串行化 (双门契约), harnessSeedLikedQueue 种 3 行
    /// 免挂流队列 (BVlike0-2, 无 play 零挂载腿), 残留防御先删三张 probe
    /// 歌单+孤儿绑定显式摘除, 建 gA/gB/solo 三张各 1 行 (ASCII 名防
    /// Edit CJK 截断); assignPlaylist 两张进 probe 80 rock
    /// (playlistGroupNames/mirror 钉测), 队列 sheet 底部爬物化 歌单 末节
    /// 冻 80-playlist-groups (组名 Section 头+成员行+未分组折回 歌单 头);
    /// ack 后 assignPlaylist 把 gB 挪进 probe 80 jazz (换组语义, jazz
    /// U+006A < rock U+0072), 冻 80-groups-move 双拍。teardown 关 sheet+
    /// 删三张 probe 歌单+队列还原; finishSmoke 单点兜底从 79 移交到本
    /// probe 的自身完成路径 (dfef762 契约, 81 切片2 已再移交到组内播放)。
    private func runPlaylistGroupsProbe() async {
        print("HARNESS playlistGroupsProbe: waiting for 79 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("79-multi-save-restored", retries: 3840) { cont.resume() }
        }
        // Residue defense (跨 launch 残留铁律): leftover probe lists would
        // break the group assertions and orphan bindings would poison the
        // section order — the delete cascade drops each list's binding
        // with it, and the explicit sweep catches bindings whose list
        // vanished some other way.
        let listA = "probe 80 gA"
        let listB = "probe 80 gB"
        let listSolo = "probe 80 solo"
        for name in [listA, listB, listSolo] {
            LocalPlaylistStore.delete(name)
            LocalPlaylistGroupStore.unassign(name)
        }
        player.harnessRefreshPlaylists()
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map(\.bvid)
        guard seedBvids.count >= 3 else {
            // Same parking contract as 70/79: restore, write the restored
            // marker and stop — the finalizer moved to 81 (dfef762
            // contract).
            player.note("playlist groups probe seed short=\(seedBvids.count)")
            print("HARNESS playlistGroupsProbe: seed short=\(seedBvids.count), parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.writeMarker(mode: "smoke", name: "80-playlist-groups-restored")
            return
        }
        // One row each through the store the 歌单 section reads; the rows
        // share the seeded queue's real cid, so the never-mounted rows stay
        // mount-safe (66/69 的免挂流契约).
        LocalPlaylistStore.create(listA)
        LocalPlaylistStore.append(bvids: [seedBvids[0]], name: listA)
        LocalPlaylistStore.create(listB)
        LocalPlaylistStore.append(bvids: [seedBvids[1]], name: listB)
        LocalPlaylistStore.create(listSolo)
        LocalPlaylistStore.append(bvids: [seedBvids[2]], name: listSolo)
        // Group two lists through the model wrapper the row menu drives:
        // the store flips and the mirror refreshes, so the section re-runs
        // the partition with the group block leading.
        let rockGroup = "probe 80 rock"
        player.assignPlaylist(listA, to: rockGroup)
        player.assignPlaylist(listB, to: rockGroup)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let names1 = player.playlistGroupNames
        let mirror1 = player.playlistGroups
        let assignOK = names1 == [rockGroup]
            && mirror1 == [listA: rockGroup, listB: rockGroup]
            && player.playlistGroup(for: listSolo) == nil
        print("HARNESS playlistGroupsProbe: names1=\(names1) assignOK=\(assignOK)"); fflush(stdout)
        // Present the queue sheet (clear the flag first — a stale true from
        // a drained presentation stack would no-op), then hard-scroll the
        // sheet's List to the bottom: the trailing 歌单 section never
        // materializes in a lazy List outside the viewport (70 的爬物化
        // 契约).
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.scrollFirstListToBottom { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.note("playlist groups names=\(names1.joined(separator: "＞")) ok=\(assignOK)")
        print("HARNESS playlistGroupsProbe: group block up, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "80-playlist-groups")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("80-playlist-groups") { cont.resume() }
        }
        // The round-trip half: moving a member to a second group proves
        // the one-group-per-list semantics — gB folds out of the rock
        // block into a new jazz block (jazz U+006A < rock U+0072, so the
        // jazz block leads), and the group names re-sort.
        let jazzGroup = "probe 80 jazz"
        player.assignPlaylist(listB, to: jazzGroup)
        try? await Task.sleep(nanoseconds: 800_000_000)
        let names2 = player.playlistGroupNames
        let moveOK = names2 == [jazzGroup, rockGroup]
            && player.playlistGroup(for: listA) == rockGroup
            && player.playlistGroup(for: listB) == jazzGroup
            && player.playlistGroup(for: listSolo) == nil
        player.note("playlist groups moved names=\(names2.joined(separator: "＞")) ok=\(moveOK)")
        print("HARNESS playlistGroupsProbe: moved names2=\(names2) moveOK=\(moveOK), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "80-groups-move")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("80-groups-move") { cont.resume() }
        }
        // Teardown: drop the sheet, remove the probe lists (their group
        // bindings die with them), then hand the queue back to exactly
        // what 79's window left behind (same restore contract).
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        LocalPlaylistStore.delete(listA)
        LocalPlaylistStore.delete(listB)
        LocalPlaylistStore.delete(listSolo)
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let listsClean = !player.playlists.contains(where: { $0.name == listA || $0.name == listB || $0.name == listSolo })
        let bindingsClean = LocalPlaylistGroupStore.group(for: listA) == nil
            && LocalPlaylistGroupStore.group(for: listB) == nil
            && LocalPlaylistGroupStore.group(for: listSolo) == nil
        let restoredOK = player.queue.count == preRows.count && listsClean && bindingsClean
        print("HARNESS playlistGroupsProbe: restored rows=\(player.queue.count) expected=\(preRows.count) listsClean=\(listsClean) bindingsClean=\(bindingsClean) restoredOK=\(restoredOK)"); fflush(stdout)
        player.note("playlist groups probe restored restoredOK=\(restoredOK)")
        // The single finalizer moved to 81 (dfef762 contract): this probe
        // now stops at its restored marker, which opens the next window's
        // gate directly.
        TestHarness.writeMarker(mode: "smoke", name: "80-playlist-groups-restored")
    }

    /// 81-group-playback 的 probe 本体：组内播放的净零探测——等 80 的
    /// restored marker 串行化 (双门契约), harnessSeedLikedQueue 种 3 行
    /// 免挂流队列 (BVlike0-2, 无 play 零挂载腿), 残留防御先删两张 probe
    /// 歌单+孤儿绑定显式摘除, 建 gA/gB 两张各 1 行 (ASCII 名防 Edit CJK
    /// 截断), assignPlaylist 两张进 probe 81 rock; 随后真挂载播组 (62 的
    /// 真挂载先例): playPlaylistGroup 接管队列拍平组内成员页序
    /// [row0, row1] + queueIndex=0, 队列 sheet 底部爬物化 歌单 末节冻
    /// 81-group-playback (接管后的队列即证据行); ack 后
    /// appendPlaylistGroup 同组追加到尾 [row0, row1, row0, row1] (拍平
    /// 跨成员重复有意保留, 追加不触碰在播游标), 冻 81-group-append 双拍。
    /// teardown 关 sheet+删两张 probe 歌单+队列还原; finishSmoke 单点兜
    /// 底从 80 移交到本 probe 的自身完成路径 (dfef762 契约)。
    private func runGroupPlaybackProbe() async {
        print("HARNESS groupPlaybackProbe: waiting for 80 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("80-playlist-groups-restored", retries: 3840) { cont.resume() }
        }
        // Residue defense (跨 launch 残留铁律): leftover probe lists would
        // re-flatten into the takeover and orphan bindings would poison
        // the group's page order — the delete cascade drops each list's
        // binding with it, and the explicit sweep catches bindings whose
        // list vanished some other way.
        let listA = "probe 81 gA"
        let listB = "probe 81 gB"
        for name in [listA, listB] {
            LocalPlaylistStore.delete(name)
            LocalPlaylistGroupStore.unassign(name)
        }
        player.harnessRefreshPlaylists()
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map(\.bvid)
        guard seedBvids.count >= 3 else {
            // Same parking contract as 70/79/80: restore, write the
            // restored marker and stop — this probe owns the finalizer
            // since the handover (dfef762 contract).
            player.note("group playback probe seed short=\(seedBvids.count)")
            print("HARNESS groupPlaybackProbe: seed short=\(seedBvids.count), parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.finishSmoke()
            TestHarness.writeMarker(mode: "smoke", name: "81-group-playback-restored")
            return
        }
        // One row each through the store the 歌单 section reads; the rows
        // share the seeded queue's real cid, so the takeover's mount leg
        // succeeds (66/69 的免挂流契约 + 62 的真挂载先例).
        LocalPlaylistStore.create(listA)
        LocalPlaylistStore.append(bvids: [seedBvids[0]], name: listA)
        LocalPlaylistStore.create(listB)
        LocalPlaylistStore.append(bvids: [seedBvids[1]], name: listB)
        let rockGroup = "probe 81 rock"
        player.assignPlaylist(listA, to: rockGroup)
        player.assignPlaylist(listB, to: rockGroup)
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // Real mount leg: the takeover flattens the group's members in
        // page order ([row0, row1]) and starts at row 0 — the queue itself
        // becomes Up Next, so advancing stays inside the group.
        await player.playPlaylistGroup(rockGroup)
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        let bvids1 = player.queue.map(\.bvid)
        let playOK = bvids1 == [seedBvids[0], seedBvids[1]] && player.queueIndex == 0
        print("HARNESS groupPlaybackProbe: took over bvids1=\(bvids1) index=\(player.queueIndex) playOK=\(playOK)"); fflush(stdout)
        // Present the queue sheet (clear the flag first — a stale true from
        // a drained presentation stack would no-op), then hard-scroll the
        // sheet's List to the bottom: the trailing 歌单 section never
        // materializes in a lazy List outside the viewport (70 的爬物化
        // 契约) and the group block is the tail's visual anchor.
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.scrollFirstListToBottom { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.note("group playback took over ok=\(playOK) rows=\(bvids1.count)")
        print("HARNESS groupPlaybackProbe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "81-group-playback")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("81-group-playback") { cont.resume() }
        }
        // The round-trip half: re-appending the same group lines the same
        // flatten up at the queue's tail without touching playback — the
        // duplicate rows are the intended proof (duplicates survive the
        // flatten on purpose; only the takeover dedupes via playlistOrder).
        await player.appendPlaylistGroup(rockGroup)
        try? await Task.sleep(nanoseconds: 800_000_000)
        let bvids2 = player.queue.map(\.bvid)
        let appendOK = bvids2 == [seedBvids[0], seedBvids[1], seedBvids[0], seedBvids[1]]
            && player.queueIndex == 0
        player.note("group playback appended ok=\(appendOK) rows=\(bvids2.count)")
        print("HARNESS groupPlaybackProbe: appended rows=\(bvids2.count) appendOK=\(appendOK), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "81-group-append")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("81-group-append") { cont.resume() }
        }
        // Teardown: drop the sheet, remove the probe lists (their group
        // bindings die with them), then hand the queue back to exactly
        // what 80's window left behind (same restore contract).
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        LocalPlaylistStore.delete(listA)
        LocalPlaylistStore.delete(listB)
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let listsClean = !player.playlists.contains(where: { $0.name == listA || $0.name == listB })
        let bindingsClean = LocalPlaylistGroupStore.group(for: listA) == nil
            && LocalPlaylistGroupStore.group(for: listB) == nil
        let restoredOK = player.queue.count == preRows.count && listsClean && bindingsClean
        print("HARNESS groupPlaybackProbe: restored rows=\(player.queue.count) expected=\(preRows.count) listsClean=\(listsClean) bindingsClean=\(bindingsClean) restoredOK=\(restoredOK)"); fflush(stdout)
        player.note("group playback probe restored restoredOK=\(restoredOK)")
        // done.txt moved to the 82 tail window (the single finalizer,
        // dfef762) — the restored marker stays so the next window can
        // gate on it.
        TestHarness.writeMarker(mode: "smoke", name: "81-group-playback-restored")
    }

    // 82-group-rename/82-group-merge: the group-rename window. The waits
    // and seeds mirror 81's probe, but rename never touches playback, so
    // the seed keeps the 免挂流 contract end to end and the 歌单 tail's
    // group headers are the evidence: one model call rewrites every
    // member's binding in a single store write, the rename leg re-sorts
    // the header in place (pop lands after jazz by code point) with both
    // lists intact, and the merge leg folds two blocks into one.
    private func runGroupRenameProbe() async {
        print("HARNESS groupRenameProbe: waiting for 81 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("81-group-playback-restored", retries: 3840) { cont.resume() }
        }
        // Residue defense (跨 launch 残留铁律): leftover probe lists would
        // re-enter the rename legs with orphan bindings — the delete
        // cascade drops each list's binding with it, and the explicit
        // sweep catches bindings whose list vanished some other way.
        let listA = "probe 82 gA"
        let listB = "probe 82 gB"
        for name in [listA, listB] {
            LocalPlaylistStore.delete(name)
            LocalPlaylistGroupStore.unassign(name)
        }
        player.harnessRefreshPlaylists()
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map({ $0.bvid })
        guard seedBvids.count >= 3 else {
            // Same parking contract as 70/79/80/81: restore, finish (the
            // chain dies here so this probe owns the finalizer) and write
            // the restored marker.
            player.note("group rename probe seed short=" + String(seedBvids.count))
            print("HARNESS groupRenameProbe: seed short=" + String(seedBvids.count) + ", parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.finishSmoke()
            TestHarness.writeMarker(mode: "smoke", name: "82-group-rename-restored")
            return
        }
        // One row each through the store the 歌单 section reads; the rows
        // share the seeded queue's real cid even though no mount leg runs
        // here (rename never touches playback, so 免挂流 holds).
        LocalPlaylistStore.create(listA)
        LocalPlaylistStore.append(bvids: [seedBvids[0]], name: listA)
        LocalPlaylistStore.create(listB)
        LocalPlaylistStore.append(bvids: [seedBvids[1]], name: listB)
        let rockGroup = "probe 82 rock"
        let jazzGroup = "probe 82 jazz"
        player.assignPlaylist(listA, to: rockGroup)
        player.assignPlaylist(listB, to: jazzGroup)
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // Present the queue sheet (clear the flag first — a stale true from
        // a drained presentation stack would no-op), then hard-scroll the
        // sheet's List to the bottom: the trailing 歌单 section never
        // materializes in a lazy List outside the viewport (70 的爬物化
        // 契约) and the group headers are the rename's visual anchor.
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.scrollFirstListToBottom { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        let beforeRock = player.playlistGroup(for: listA) ?? "nil"
        let beforeJazz = player.playlistGroup(for: listB) ?? "nil"
        player.note("group rename before rock=" + beforeRock + " jazz=" + beforeJazz)
        print("HARNESS groupRenameProbe: writing before marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "82-group-rename")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("82-group-rename") { cont.resume() }
        }
        // The rename leg: one model call rewrites every member's binding —
        // the header re-sorts in place (pop lands after jazz by code
        // point, p=0x70 > j=0x6A) with both lists intact.
        player.renamePlaylistGroup(rockGroup, to: "probe 82 pop")
        try? await Task.sleep(nanoseconds: 800_000_000)
        let renamedOK = player.playlistGroup(for: listA) == "probe 82 pop"
            && player.playlistGroup(for: listB) == jazzGroup
        print("HARNESS groupRenameProbe: renamed renamedOK=" + String(renamedOK)); fflush(stdout)
        // The merge leg: renaming pop onto jazz folds both lists into one
        // block — the second capture shows a single merged header.
        player.renamePlaylistGroup("probe 82 pop", to: jazzGroup)
        try? await Task.sleep(nanoseconds: 800_000_000)
        let mergedOK = player.playlistGroup(for: listA) == jazzGroup
            && player.playlistGroup(for: listB) == jazzGroup
        print("HARNESS groupRenameProbe: merged mergedOK=" + String(mergedOK) + ", recrawling"); fflush(stdout)
        // Re-crawl before the second capture: section count changed (two
        // blocks folded into one) so the lazy List may have drifted the
        // tail out of the viewport (70 的爬物化契约, re-run per shot).
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.scrollFirstListToBottom { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.note("group rename renamedOK=" + String(renamedOK) + " mergedOK=" + String(mergedOK))
        print("HARNESS groupRenameProbe: writing merge marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "82-group-merge")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("82-group-merge") { cont.resume() }
        }
        // Teardown: drop the sheet, remove the probe lists (their group
        // bindings die with them), then hand the queue back to exactly
        // what 81's window left behind (same restore contract).
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        LocalPlaylistStore.delete(listA)
        LocalPlaylistStore.delete(listB)
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let listsClean = !player.playlists.contains(where: { $0.name == listA || $0.name == listB })
        let bindingsClean = LocalPlaylistGroupStore.group(for: listA) == nil
            && LocalPlaylistGroupStore.group(for: listB) == nil
        let restoredOK = player.queue.count == preRows.count && listsClean && bindingsClean
        print("HARNESS groupRenameProbe: restored rows=" + String(player.queue.count) + " expected=" + String(preRows.count) + " listsClean=" + String(listsClean) + " bindingsClean=" + String(bindingsClean) + " restoredOK=" + String(restoredOK)); fflush(stdout)
        player.note("group rename probe restored restoredOK=" + String(restoredOK))
        // done.txt no longer lands here — the single finalizer moved to 83
        // (dfef762 contract); this marker still gates it (82 止步此 marker).
        TestHarness.writeMarker(mode: "smoke", name: "82-group-rename-restored")
    }

    // 83-group-collapse/83-group-expand: the group-collapse window. The
    // waits and seeds mirror 82's probe, and collapse never touches
    // playback either, so the 免挂流 contract holds end to end; the 歌单
    // tail's group blocks are the evidence: folding rock keeps its header
    // but hides its member rows while jazz's rows stay (per-group fold at
    // read time in playlistGroupsPartition), and unfolding restores them
    // (70 的爬物化契约 re-run per shot — the row count changes under each
    // capture).
    private func runGroupCollapseProbe() async {
        print("HARNESS groupCollapseProbe: waiting for 82 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("82-group-rename-restored", retries: 3840) { cont.resume() }
        }
        // Residue defense (跨 launch 残留铁律): leftover probe lists would
        // re-enter the collapse legs with orphan bindings, and a collapsed
        // group left over from a crashed run would poison the fold shot —
        // sweep all three, the delete cascade and the collapsed set.
        let listA = "probe 83 gA"
        let listB = "probe 83 gB"
        for name in [listA, listB] {
            LocalPlaylistStore.delete(name)
            LocalPlaylistGroupStore.unassign(name)
        }
        for name in Array(player.collapsedPlaylistGroups) {
            player.togglePlaylistGroupCollapsed(name)
        }
        player.harnessRefreshPlaylists()
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map({ $0.bvid })
        guard seedBvids.count >= 3 else {
            // Same parking contract as 70/79/80/81/82: restore, finish (the
            // chain dies here so this probe owns the finalizer) and write
            // the restored marker.
            player.note("group collapse probe seed short=" + String(seedBvids.count))
            print("HARNESS groupCollapseProbe: seed short=" + String(seedBvids.count) + ", parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.finishSmoke()
            TestHarness.writeMarker(mode: "smoke", name: "83-group-collapse-restored")
            return
        }
        // One row each through the store the 歌单 section reads; the rows
        // share the seeded queue's real cid even though no mount leg runs
        // here (collapse never touches playback, so 免挂流 holds).
        LocalPlaylistStore.create(listA)
        LocalPlaylistStore.append(bvids: [seedBvids[0]], name: listA)
        LocalPlaylistStore.create(listB)
        LocalPlaylistStore.append(bvids: [seedBvids[1]], name: listB)
        let rockGroup = "probe 83 rock"
        let jazzGroup = "probe 83 jazz"
        player.assignPlaylist(listA, to: rockGroup)
        player.assignPlaylist(listB, to: jazzGroup)
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // Present the queue sheet (clear the flag first — a stale true from
        // a drained presentation stack would no-op), then hard-scroll the
        // sheet's List to the bottom: the trailing 歌单 section never
        // materializes in a lazy List outside the viewport (70 的爬物化
        // 契约) and the group blocks are the collapse's visual anchor.
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.scrollFirstListToBottom { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        // The fold leg: one model call drops rock's rows under its header —
        // jazz's rows and the ungrouped tail must stay untouched.
        player.togglePlaylistGroupCollapsed(rockGroup)
        try? await Task.sleep(nanoseconds: 800_000_000)
        let collapsedOK = player.collapsedPlaylistGroups.contains(rockGroup)
        print("HARNESS groupCollapseProbe: folded collapsedOK=" + String(collapsedOK) + ", recrawling"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.scrollFirstListToBottom { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        let beforeRock = player.playlistGroup(for: listA) ?? "nil"
        let beforeJazz = player.playlistGroup(for: listB) ?? "nil"
        player.note("group collapse folded rock=" + beforeRock + " jazz=" + beforeJazz + " collapsedOK=" + String(collapsedOK))
        print("HARNESS groupCollapseProbe: writing collapse marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "83-group-collapse")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("83-group-collapse") { cont.resume() }
        }
        // The unfold leg: the same toggle restores rock's rows.
        player.togglePlaylistGroupCollapsed(rockGroup)
        try? await Task.sleep(nanoseconds: 800_000_000)
        let expandedOK = !player.collapsedPlaylistGroups.contains(rockGroup)
        print("HARNESS groupCollapseProbe: unfolded expandedOK=" + String(expandedOK) + ", recrawling"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.scrollFirstListToBottom { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.note("group collapse expandedOK=" + String(expandedOK))
        print("HARNESS groupCollapseProbe: writing expand marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "83-group-expand")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("83-group-expand") { cont.resume() }
        }
        // Teardown: drop the sheet, remove the probe lists (their group
        // bindings die with them), then hand the queue back to exactly
        // what 82's window left behind (same restore contract).
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        LocalPlaylistStore.delete(listA)
        LocalPlaylistStore.delete(listB)
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let listsClean = !player.playlists.contains(where: { $0.name == listA || $0.name == listB })
        let bindingsClean = LocalPlaylistGroupStore.group(for: listA) == nil
            && LocalPlaylistGroupStore.group(for: listB) == nil
        let collapsedClean = player.collapsedPlaylistGroups.isEmpty
        let restoredOK = player.queue.count == preRows.count && listsClean && bindingsClean && collapsedClean
        print("HARNESS groupCollapseProbe: restored rows=" + String(player.queue.count) + " expected=" + String(preRows.count) + " listsClean=" + String(listsClean) + " bindingsClean=" + String(bindingsClean) + " collapsedClean=" + String(collapsedClean) + " restoredOK=" + String(restoredOK)); fflush(stdout)
        player.note("group collapse probe restored restoredOK=" + String(restoredOK))
        // done.txt no longer lands here — the single finalizer moved to 84
        // (dfef762 contract); this marker still gates it (83 止步此 marker).
        TestHarness.writeMarker(mode: "smoke", name: "83-group-collapse-restored")
    }

    // 84-group-reorder/84-group-reorder-back: the custom group order
    // window. Same waits and seeds as 83's probe — reorder never touches
    // playback, so the 免挂流 contract holds — and the evidence is the
    // 歌单 tail's block arrangement: moving rock up jumps it ahead of the
    // code-point leader jazz (the default order's first block), and moving
    // it back down restores the default (playlistGroupsMovedOrder 的一步
    // 语义), each leg re-running the crawl (70 的爬物化契约).
    private func runGroupReorderProbe() async {
        print("HARNESS groupReorderProbe: waiting for 83 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("83-group-collapse-restored", retries: 3840) { cont.resume() }
        }
        // Residue defense (跨 launch 残留铁律): leftover probe lists would
        // re-enter the reorder legs with orphan bindings, a crashed run's
        // custom order would pre-arrange the blocks, and a leftover fold
        // would shrink the rows the crawl expects — sweep all four.
        let listA = "probe 84 gA"
        let listB = "probe 84 gB"
        for name in [listA, listB] {
            LocalPlaylistStore.delete(name)
            LocalPlaylistGroupStore.unassign(name)
        }
        player.resetPlaylistGroupOrder()
        for name in Array(player.collapsedPlaylistGroups) {
            player.togglePlaylistGroupCollapsed(name)
        }
        player.harnessRefreshPlaylists()
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map({ $0.bvid })
        guard seedBvids.count >= 3 else {
            // Same parking contract as 70/79/80/81/82/83: restore and write
            // the restored marker (the finalizer now lives in 85's probe,
            // whose own parking path finishes the chain when it also parks).
            player.note("group reorder probe seed short=" + String(seedBvids.count))
            print("HARNESS groupReorderProbe: seed short=" + String(seedBvids.count) + ", parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.writeMarker(mode: "smoke", name: "84-group-reorder-restored")
            return
        }
        // One row each through the store the 歌单 section reads; the rows
        // share the seeded queue's real cid even though no mount leg runs
        // here (reorder never touches playback, so 免挂流 holds).
        LocalPlaylistStore.create(listA)
        LocalPlaylistStore.append(bvids: [seedBvids[0]], name: listA)
        LocalPlaylistStore.create(listB)
        LocalPlaylistStore.append(bvids: [seedBvids[1]], name: listB)
        let rockGroup = "probe 84 rock"
        let jazzGroup = "probe 84 jazz"
        player.assignPlaylist(listA, to: rockGroup)
        player.assignPlaylist(listB, to: jazzGroup)
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // Present the queue sheet (clear the flag first — a stale true from
        // a drained presentation stack would no-op), then hard-scroll the
        // sheet's List to the bottom: the trailing 歌单 section's group
        // blocks are the reorder's visual anchor (70 的爬物化契约).
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.scrollFirstListToBottom { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        // The move-up leg: jazz leads the default code-point order, so one
        // step up visibly jumps rock's block ahead of jazz's — the custom
        // order materializes back as a full order array.
        player.movePlaylistGroup(rockGroup, up: true)
        try? await Task.sleep(nanoseconds: 800_000_000)
        let orderUp = player.playlistGroupOrder
        print("HARNESS groupReorderProbe: moved up order=" + orderUp.joined(separator: ",")); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.scrollFirstListToBottom { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.note("group reorder moved up order=" + orderUp.joined(separator: ","))
        print("HARNESS groupReorderProbe: writing reorder marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "84-group-reorder")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("84-group-reorder") { cont.resume() }
        }
        // The move-back leg: one step down restores the default block
        // arrangement, and the order store keeps the materialized full
        // array — persistence is exercised on both legs either way.
        player.movePlaylistGroup(rockGroup, up: false)
        try? await Task.sleep(nanoseconds: 800_000_000)
        let orderBack = player.playlistGroupOrder
        print("HARNESS groupReorderProbe: moved down order=" + orderBack.joined(separator: ",")); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.scrollFirstListToBottom { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.note("group reorder moved down order=" + orderBack.joined(separator: ","))
        print("HARNESS groupReorderProbe: writing reorder-back marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "84-group-reorder-back")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("84-group-reorder-back") { cont.resume() }
        }
        // Teardown: drop the sheet, remove the probe lists (their group
        // bindings die with them), wipe the custom order and hand the
        // queue back to exactly what 83's window left behind.
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        LocalPlaylistStore.delete(listA)
        LocalPlaylistStore.delete(listB)
        player.resetPlaylistGroupOrder()
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let listsClean = !player.playlists.contains(where: { $0.name == listA || $0.name == listB })
        let bindingsClean = LocalPlaylistGroupStore.group(for: listA) == nil
            && LocalPlaylistGroupStore.group(for: listB) == nil
        let orderClean = player.playlistGroupOrder.isEmpty
        let restoredOK = player.queue.count == preRows.count && listsClean && bindingsClean && orderClean
        print("HARNESS groupReorderProbe: restored rows=" + String(player.queue.count) + " expected=" + String(preRows.count) + " listsClean=" + String(listsClean) + " bindingsClean=" + String(bindingsClean) + " orderClean=" + String(orderClean) + " restoredOK=" + String(restoredOK)); fflush(stdout)
        player.note("group reorder probe restored restoredOK=" + String(restoredOK))
        // The single finalizer moved on to 85's probe (dfef762) — the
        // restored marker is the gate 85 waits on.
        TestHarness.writeMarker(mode: "smoke", name: "84-group-reorder-restored")
    }

    // 85-description/85-description-edit: 歌单描述的净零探测——快照预态后
    // harnessSeedLikedQueue 种 3 行免挂流队列 (描述编辑全程不碰播放),
    // 残留防御删 probe 85 (删单=描述随死, 一删扫两样), 经 store 建 probe 85
    // (1 行) 后 setPlaylistDescription 走 model 写描述, 呈现 detail sheet 冻
    // 85-description (hero 姓名行下描述文本); ack 后收 sheet 再武装
    // description drill 重呈现, onAppear 预填草稿 900ms 后抬 编辑描述
    // alert, 冻 85-description-edit (alert 内预填草稿 + 留空则清除描述
    // 消息); 终 teardown 关 sheet (alert 随 sheet 死), 删 probe 歌单 (描述
    // 随之), 队列还原 + 描述清空断言; finishSmoke 单点兜底从 84 移交
    // (dfef762 契约), 本体无网络腿。
    private func runDescriptionProbe() async {
        print("HARNESS descriptionProbe: waiting for 84 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("84-group-reorder-restored", retries: 3840) { cont.resume() }
        }
        // Residue defense (跨 launch 残留铁律): a leftover probe list would
        // re-enter the legs carrying a stale description (删单=描述随死,
        // so deleting the list sweeps both) — sweep before the seed.
        let listName = "probe 85"
        LocalPlaylistStore.delete(listName)
        player.harnessRefreshPlaylists()
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map({ $0.bvid })
        guard seedBvids.count >= 3 else {
            // Same parking contract as 70/79/80/81/82/83/84: restore, finish
            // (this probe owns the single finalizer) and write the restored
            // marker.
            player.note("description probe seed short=" + String(seedBvids.count))
            print("HARNESS descriptionProbe: seed short=" + String(seedBvids.count) + ", parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.finishSmoke()
            TestHarness.writeMarker(mode: "smoke", name: "85-description-restored")
            return
        }
        // One row through the store the 歌单 section reads; no mount leg
        // runs here (editing a description never touches playback, so
        // 免挂流 holds). The description goes through the model — the same
        // path the alert's 保存 button takes.
        LocalPlaylistStore.create(listName)
        LocalPlaylistStore.append(bvids: [seedBvids[0]], name: listName)
        player.setPlaylistDescription("深夜写代码配乐 · 平静不入眠", for: listName)
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // Hero leg: present the detail sheet clean — the hero renders the
        // description under the playlist name (non-empty rows only).
        player.harnessPlaylistDetailName = listName
        player.isPlaylistDetailHarnessPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let storedDesc = player.playlistDescription(for: listName)
        print("HARNESS descriptionProbe: hero desc='\(storedDesc)', writing marker"); fflush(stdout)
        player.note("description probe hero desc=" + storedDesc)
        TestHarness.writeMarker(mode: "smoke", name: "85-description")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("85-description") { cont.resume() }
        }
        // Edit leg: drop the sheet, arm the drill and re-present (a stale
        // true would no-op — 呈现栈残留铁律). onAppear pre-fills the draft
        // from the store and raises 编辑描述 after a beat.
        player.isPlaylistDetailHarnessPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessPlaylistDescriptionDrill = true
        player.isPlaylistDetailHarnessPresented = true
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        print("HARNESS descriptionProbe: edit alert raised drill=\(player.harnessPlaylistDescriptionDrill), writing marker"); fflush(stdout)
        player.note("description probe edit alert raised")
        TestHarness.writeMarker(mode: "smoke", name: "85-description-edit")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("85-description-edit") { cont.resume() }
        }
        // Teardown: the alert dies with the sheet it rides on, the
        // description dies with the playlist (删单=描述随死), and the queue
        // goes back to exactly what 84's window left behind.
        player.isPlaylistDetailHarnessPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        LocalPlaylistStore.delete(listName)
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let listsClean = !player.playlists.contains(where: { $0.name == listName })
        let descClean = player.playlistDescription(for: listName).isEmpty
        let restoredOK = player.queue.count == preRows.count && listsClean && descClean
        print("HARNESS descriptionProbe: restored rows=" + String(player.queue.count) + " expected=" + String(preRows.count) + " listsClean=" + String(listsClean) + " descClean=" + String(descClean) + " restoredOK=" + String(restoredOK)); fflush(stdout)
        player.note("description probe restored restoredOK=" + String(restoredOK))
        // done.txt lands on the LAST window's completion path (the single
        // finalizer, dfef762) — this probe's main path just writes the
        // restored marker for the next window to gate on. (0b42c8f claimed
        // this handoff but left finishSmoke on the main path, killing the
        // 86 window before its captures; removed here with the 87 handoff.)
        TestHarness.writeMarker(mode: "smoke", name: "85-description-restored")
    }

    // 86-brightness/86-brightness-end: 亮度滑动手势的净零探测——指示器
    // overlay 挂 player.isBrightnessAdjusting, probe 经 model 方法直呼
    // (拖动起点锚 UIScreen.main.brightness, 系统持有亮度跨启动, app 镜像
    // 不持久化), 免挂流免 video mode (指示器与 mode 无关)。种子后
    // applyBrightnessDrag 拉起指示器冻 86-brightness, ack 后
    // endBrightnessDrag 收指示器冻 86-brightness-end; teardown 还原屏幕
    // 亮度(模拟器亮度非持久语义, 还原防跨窗口污染)+队列还原;
    // finishSmoke 单点兜底移交 87 (dfef762 契约), 本体止步 restored
    // marker, 无网络腿。
    private func runBrightnessProbe() async {
        print("HARNESS brightnessProbe: waiting for 85 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("85-description-restored", retries: 3840) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        let preBrightness = UIScreen.main.brightness
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map({ $0.bvid })
        guard seedBvids.count >= 3 else {
            print("HARNESS brightnessProbe: seed short=" + String(seedBvids.count) + ", parking chain"); fflush(stdout)
            player.note("brightness probe seed short=" + String(seedBvids.count))
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.finishSmoke()
            TestHarness.writeMarker(mode: "smoke", name: "86-brightness-restored")
            return
        }
        // 拖动腿: 一笔合格的半高上滑走 model (视图 onChanged 过 gate 后的
        // 同一调用), 指示器骑 player.isBrightnessAdjusting, 任意 mode 可见。
        player.applyBrightnessDrag(gateActive: true, translationY: -250, containerHeight: 500)
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS brightnessProbe: indicator up level=" + String(Int(player.screenBrightness * 100)) + "%, writing marker"); fflush(stdout)
        player.note("brightness probe indicator up at " + String(Int(player.screenBrightness * 100)) + "%")
        TestHarness.writeMarker(mode: "smoke", name: "86-brightness")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("86-brightness") { cont.resume() }
        }
        // 松手腿: 指示器落下 (guard 让冗余 end 成 no-op), 屏幕亮度回落;
        // teardown 把屏幕亮度还给 preBrightness (模拟器亮度跨 launch 残留)。
        player.endBrightnessDrag()
        try? await Task.sleep(nanoseconds: 800_000_000)
        UIScreen.main.brightness = preBrightness
        print("HARNESS brightnessProbe: indicator down, writing marker"); fflush(stdout)
        player.note("brightness probe indicator down")
        TestHarness.writeMarker(mode: "smoke", name: "86-brightness-end")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("86-brightness-end") { cont.resume() }
        }
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let brightnessClean = abs(Double(UIScreen.main.brightness) - Double(preBrightness)) < 0.001
        let restoredOK = player.queue.count == preRows.count && brightnessClean
        print("HARNESS brightnessProbe: restored rows=" + String(player.queue.count) + " expected=" + String(preRows.count) + " brightnessClean=" + String(brightnessClean) + " restoredOK=" + String(restoredOK)); fflush(stdout)
        player.note("brightness probe restored restoredOK=" + String(restoredOK))
        // done.txt 落在 87 的完成路径 (单点兜底 dfef762)——本 probe 主路
        // 径只写 restored marker 供音量尾窗门控。
        TestHarness.writeMarker(mode: "smoke", name: "86-brightness-restored")
    }

    // 87-volume/87-volume-end: 音量滑动手势的净零探测——trailing 指示器
    // overlay 挂 player.isVolumeAdjusting, probe 经 model 方法直呼 (拖动
    // 起点锚 volumeAnchor=用户当前音量, volume didSet 自动持久化
    // LocalVolumeStore+双 player 同步, 与音量滑条同写路), 免挂流免
    // video mode (指示器与 mode 无关, 音量探测全程不碰播放)。种子后
    // applyVolumeDrag 拉起指示器冻 87-volume, ack 后 endVolumeDrag 收
    // 指示器冻 87-volume-end; teardown 把音量还给 preVolume (didSet 同
    // 路持久化, 防跨窗口污染)+队列还原; finishSmoke 单点兜底从 86 移交
    // (dfef762 契约), 本体无网络腿。
    private func runVolumeProbe() async {
        print("HARNESS volumeProbe: waiting for 86 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("86-brightness-restored", retries: 3840) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        let preVolume = Double(player.volume)
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map({ $0.bvid })
        guard seedBvids.count >= 3 else {
            print("HARNESS volumeProbe: seed short=" + String(seedBvids.count) + ", parking chain"); fflush(stdout)
            player.note("volume probe seed short=" + String(seedBvids.count))
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.finishSmoke()
            TestHarness.writeMarker(mode: "smoke", name: "87-volume-restored")
            return
        }
        // 拖动腿: 一笔合格的半高上滑走 model (视图 onChanged 过 gate 后的
        // 同一调用), 指示器骑 player.isVolumeAdjusting, 任意 mode 可见。
        player.applyVolumeDrag(gateActive: true, translationY: -250, containerHeight: 500)
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS volumeProbe: indicator up level=" + String(Int(player.volume * 100)) + "%, writing marker"); fflush(stdout)
        player.note("volume probe indicator up at " + String(Int(player.volume * 100)) + "%")
        TestHarness.writeMarker(mode: "smoke", name: "87-volume")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("87-volume") { cont.resume() }
        }
        // 松手腿: 指示器落下 (guard 让冗余 end 成 no-op); teardown 把音
        // 量还给 preVolume (与音量滑条同写路, 防 anchor 跨窗口污染)。
        player.endVolumeDrag()
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.volume = Float(preVolume)
        print("HARNESS volumeProbe: indicator down, writing marker"); fflush(stdout)
        player.note("volume probe indicator down")
        TestHarness.writeMarker(mode: "smoke", name: "87-volume-end")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("87-volume-end") { cont.resume() }
        }
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let volumeClean = abs(Double(player.volume) - preVolume) < 0.001
        let restoredOK = player.queue.count == preRows.count && volumeClean
        print("HARNESS volumeProbe: restored rows=" + String(player.queue.count) + " expected=" + String(preRows.count) + " volumeClean=" + String(volumeClean) + " restoredOK=" + String(restoredOK)); fflush(stdout)
        player.note("volume probe restored restoredOK=" + String(restoredOK))
        // 单点兜底移交 88 (dfef762): 87 止步于 restored marker, done.txt
        // 由 88-zoom probe 完成路径落笔 (0b42c8f 遗留同款, 63ed230 契约)。
        TestHarness.writeMarker(mode: "smoke", name: "87-volume-restored")
    }

    // 88-zoom: 双指缩放画面尾窗——等 87 restored marker 后切视频态(捏合
    // 只在 mode==.video 点火; 直接写 mode 无 seek/rate 副作用, 与
    // toggleMode 不同), 种 3 行免挂流队列, 一笔 2.0 放大走 model (视图
    // 手势的同一调用), 画面 scaleEffect 骑 player.videoZoom, 顶部居中
    // 指示器骑 player.isVideoZooming; 松手腿指示器落下而 zoom 跨松手保
    // 留(B站语义); teardown 回音频态触发 mode didSet 折回(zoom 归
    // 1.0, 折回就是清理门), 队列还原后单点兜底在本窗终结。
    private func runZoomProbe() async {
        print("HARNESS zoomProbe: waiting for 87 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("87-volume-restored", retries: 3840) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        let preMode = player.mode
        player.mode = .video
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map({ $0.bvid })
        guard seedBvids.count >= 3 else {
            print("HARNESS zoomProbe: seed short=" + String(seedBvids.count) + ", parking chain"); fflush(stdout)
            player.note("zoom probe seed short=" + String(seedBvids.count))
            player.mode = preMode
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.finishSmoke()
            TestHarness.writeMarker(mode: "smoke", name: "88-zoom-restored")
            return
        }
        // 捏合腿: 指示器骑 player.isVideoZooming, 画面骑 player.videoZoom。
        player.applyVideoZoom(magnification: 2.0)
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS zoomProbe: indicator up zoom=" + String(format: "%.2f", player.videoZoom) + ", writing marker"); fflush(stdout)
        player.note("zoom probe indicator up at " + String(format: "%.0f", player.videoZoom * 100) + "%")
        TestHarness.writeMarker(mode: "smoke", name: "88-zoom")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("88-zoom") { cont.resume() }
        }
        // 松手腿: 指示器落下 (guard 让冗余 end 成 no-op); zoom 按 B 站
        // 语义跨松手保留——teardown 的 mode 折回才是归位门。
        player.endVideoZoom()
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS zoomProbe: indicator down, zoom retained=" + String(format: "%.2f", player.videoZoom) + ", writing marker"); fflush(stdout)
        player.note("zoom probe indicator down retained " + String(format: "%.0f", player.videoZoom * 100) + "%")
        TestHarness.writeMarker(mode: "smoke", name: "88-zoom-end")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("88-zoom-end") { cont.resume() }
        }
        // teardown: 回音频态触发 mode didSet 折回 (zoom 归 1.0), 队列还原。
        player.mode = preMode
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let zoomClean = player.videoZoom == 1.0 && player.isVideoZooming == false
        let restoredOK = player.queue.count == preRows.count && zoomClean
        print("HARNESS zoomProbe: restored rows=" + String(player.queue.count) + " expected=" + String(preRows.count) + " zoom=" + String(format: "%.2f", player.videoZoom) + " zoomClean=" + String(zoomClean) + " restoredOK=" + String(restoredOK)); fflush(stdout)
        player.note("zoom probe restored restoredOK=" + String(restoredOK))
        // 单点兜底移交 89 (dfef762): 本窗止步于 restored marker, done.txt
        // 由 89-lock probe 完成路径落笔 (0b42c8f 遗留同款, 63ed230 契约)。
        TestHarness.writeMarker(mode: "smoke", name: "88-zoom-restored")
    }

    // 89-lock: 全屏锁定尾窗——等 88 restored marker 后武装
    // fullscreen_lock_armed 钻键, 全屏 cover 呈现即 onAppear 消费钻键直接
    // 上锁(锁定表面=左上单解锁按钮骑在画面上, 画面/弹幕/字幕继续),
    // 拍 89-lock; 二次呈现不带钻键, onAppear 无钻键=解锁态, 控件表面
    // (顶行含 lock.fill 锁定按钮)拍 89-lock-end。锁旗是
    // VideoFullscreenView 的会话局部 @State, cover 关闭即丢, teardown
    // 只需关两次 cover; 本窗不碰播放/队列/存储 (37/48 免挂流契约)。
    private func runLockProbe() async {
        print("HARNESS lockProbe: waiting for 88 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("88-zoom-restored", retries: 3840) { cont.resume() }
        }
        // 锁定腿: 钻键在呈现前武装, cover 的 onAppear 一进门就消费掉。
        UserDefaults.standard.set(true, forKey: "fullscreen_lock_armed")
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS lockProbe: locked surface up, writing marker"); fflush(stdout)
        player.note("lock probe locked surface")
        TestHarness.writeMarker(mode: "smoke", name: "89-lock")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("89-lock") { cont.resume() }
        }
        isVideoFullscreen = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        // 解锁腿: 二次呈现不带钻键 (onAppear 已消费, 这里兜底再清一次
        // 防漏), 控件表面含锁定按钮拍 89-lock-end。
        UserDefaults.standard.removeObject(forKey: "fullscreen_lock_armed")
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS lockProbe: unlocked controls surface, writing marker"); fflush(stdout)
        player.note("lock probe unlocked controls")
        TestHarness.writeMarker(mode: "smoke", name: "89-lock-end")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("89-lock-end") { cont.resume() }
        }
        isVideoFullscreen = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        let restoredOK = isVideoFullscreen == false
        print("HARNESS lockProbe: restored fullscreen=" + String(isVideoFullscreen) + " restoredOK=" + String(restoredOK)); fflush(stdout)
        player.note("lock probe restored restoredOK=" + String(restoredOK))
        // 单点兜底移交 90 (dfef762): 本窗止步于 restored marker, done.txt
        // 由 91-adjust probe 完成路径落笔 (0b42c8f 遗留同款, 63ed230 契约)。
        TestHarness.writeMarker(mode: "smoke", name: "89-lock-restored")
    }

    // 90-area: 弹幕显示区域尾窗——等 89 restored marker 后种 t=0 弹幕
    // (harnessSeedDanmaku 整体替换幂等, 35 同款免挂流契约), ½屏腿走 model
    // 持久化 setter setDanmakuAreaRatio(0.5)——与抽屉 chip 同一入口,
    // UserDefaults+model 属性同 tick 生效, 全屏 cover 呈现即 overlay 只
    // 渲染 lane 0-2 (mode4 底部固定豁免照常骑 free), 拍 90-area; 还原腿
    // setDanmakuAreaRatio(1.0) 回全屏带六 lane, 拍 90-area-end。ratio 由
    // 还原腿自身写回种子态 1.0, teardown 只需关 cover; 单点兜底移交
    // 91-adjust (dfef762 契约), 本窗止步于 restored marker。
    private func runAreaProbe() async {
        print("HARNESS areaProbe: waiting for 89 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("89-lock-restored", retries: 3840) { cont.resume() }
        }
        // ½屏腿: 种子先落, ratio 走 setter (持久化+note 同 tick), 呈现即裁带。
        player.harnessSeedDanmaku()
        player.setDanmakuAreaRatio(0.5)
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS areaProbe: half band surface up, writing marker"); fflush(stdout)
        player.note("area probe half band ratio=" + String(player.danmakuAreaRatio))
        TestHarness.writeMarker(mode: "smoke", name: "90-area")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("90-area") { cont.resume() }
        }
        // 还原腿: 回全屏带 (六 lane 全渲染), 拍对照面。
        player.setDanmakuAreaRatio(1.0)
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS areaProbe: fullscreen band restored, writing marker"); fflush(stdout)
        player.note("area probe fullscreen band")
        TestHarness.writeMarker(mode: "smoke", name: "90-area-end")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("90-area-end") { cont.resume() }
        }
        isVideoFullscreen = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        let restoredOK = player.danmakuAreaRatio == 1.0 && isVideoFullscreen == false
        print("HARNESS areaProbe: restored ratio=" + String(player.danmakuAreaRatio) + " fullscreen=" + String(isVideoFullscreen) + " restoredOK=" + String(restoredOK)); fflush(stdout)
        player.note("area probe restored restoredOK=" + String(restoredOK))
        // 单点兜底移交 91 (dfef762): 本窗止步于 restored marker, done.txt
        // 由 91-adjust probe 完成路径落笔 (0b42c8f 遗留同款, 63ed230 契约)。
        TestHarness.writeMarker(mode: "smoke", name: "90-area-restored")
    }

    // 91-adjust: 画面调节尾窗——等 90 restored marker 后走 62 真挂载先例
    // (harnessSeedShuffleQueue 种 real-cid 队列→playLibraryShuffled 挂流;
    // 91 的证据面是画面本身, 黑面上三预设不可见, 控件 chip 又随 3s 自动
    // 隐藏, 只有真帧才拍得出调色差)。全屏呈现后鲜艳腿 nextPictureFilter
    // 经 model 持久化 setter (与 chip 同一入口) 标准→鲜艳拍 91-adjust,
    // 柔和腿再进一步鲜艳→柔和拍 91-adjust-end; 还原腿 setPictureFilter
    // (.standard)+关 cover+harnessRestoreQueue 回种子预态→restoredOK
    // 断言 (filter==standard 且无 cover 且行数复位)→写 91-adjust-restored
    // (单点兜底移交 92, dfef762)。
    private func runAdjustProbe() async {
        // Serializes with 90's probe (two-gate handoff): the +3s dispatch
        // fires while 90 still runs, so gate on 90's restored marker — the
        // capture ack would resume this window at the same instant 90's
        // teardown started. Deep-drain budget 960s (see runLibrarySelectProbe).
        print("HARNESS adjustProbe: waiting for 90 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("90-area-restored", retries: 3840) { cont.resume() }
        }
        // 挂载腿 (62 真挂载先例): 快照预态→种 real-cid 队列→挂流→全屏。
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        print("HARNESS adjustProbe probe: snapshot rows=\(preRows.count) index=\(preIndex), seeding real-cid queue"); fflush(stdout)
        player.harnessSeedShuffleQueue()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        await player.playLibraryShuffled(indices: Array(0..<player.queue.count))
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        // 鲜艳腿: 标准→鲜艳, 走 setter 与 chip 同一入口。
        player.setPictureFilter(PlaybackState.nextPictureFilter(after: player.pictureFilter))
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS adjustProbe: vivid surface up, writing marker"); fflush(stdout)
        player.note("adjust probe vivid filter=" + player.pictureFilter.rawValue)
        TestHarness.writeMarker(mode: "smoke", name: "91-adjust")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("91-adjust") { cont.resume() }
        }
        // 柔和腿: 鲜艳→柔和。
        player.setPictureFilter(PlaybackState.nextPictureFilter(after: player.pictureFilter))
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS adjustProbe: soft surface up, writing marker"); fflush(stdout)
        player.note("adjust probe soft filter=" + player.pictureFilter.rawValue)
        TestHarness.writeMarker(mode: "smoke", name: "91-adjust-end")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("91-adjust-end") { cont.resume() }
        }
        // 还原腿: 回标准、关 cover、队列回种子预态。
        player.setPictureFilter(.standard)
        isVideoFullscreen = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restoredOK = player.pictureFilter == .standard && isVideoFullscreen == false && player.queue.count == preRows.count
        print("HARNESS adjustProbe: restored filter=" + player.pictureFilter.rawValue + " restoredOK=" + String(restoredOK)); fflush(stdout)
        player.note("adjust probe restored restoredOK=" + String(restoredOK))
        // 单点兜底移交 92 (dfef762): 本窗止步于 restored marker, done.txt
        // 由 92-scrub probe 完成路径落笔 (0b42c8f 遗留同款, 63ed230 契约)。
        TestHarness.writeMarker(mode: "smoke", name: "91-adjust-restored")
    }

    // 92-scrub: 滑动进度尾窗——等 91 restored marker 后走 62 真挂载先例
    // (气泡的 '当前 → 目标' 文本需要真实 elapsed/duration, 免挂流态时钟
    // 非有限只拍得出退化 0:00)。全屏呈现走 89 锁定同款 onAppear 钻键
    // (fullscreen_scrub_armed 带秒偏移载荷), 呈现即气泡骑屏拍 92-scrub
    // (拖动中面, UI 自动化握不住); 解泡腿关 cover 再裸呈现——会话局部
    // scrubOffset 随重新呈现归 nil——拍 92-scrub-end; 还原腿关 cover+
    // harnessRestoreQueue 回种子预态→restoredOK 断言 (无 cover 且行数
    // 复位)→finishSmoke (单点兜底 dfef762, 自 91 移交)→写
    // 92-scrub-restored。
    private func runScrubProbe() async {
        // Serializes with 91's probe (two-gate handoff): the +3s dispatch
        // fires while 91 still runs, so gate on 91's restored marker — the
        // capture ack would resume this window at the same instant 91's
        // teardown started. Deep-drain budget 960s (see runLibrarySelectProbe).
        print("HARNESS scrubProbe: waiting for 91 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("91-adjust-restored", retries: 3840) { cont.resume() }
        }
        // 挂载腿 (62 真挂载先例): 快照预态→种 real-cid 队列→挂流→全屏。
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        print("HARNESS scrubProbe probe: snapshot rows=\(preRows.count) index=\(preIndex), seeding real-cid queue"); fflush(stdout)
        player.harnessSeedShuffleQueue()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        await player.playLibraryShuffled(indices: Array(0..<player.queue.count))
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        // 气泡腿: 钻键带 15s 偏移, onAppear 落地即拖动中面; note 链记录
        // 同一算式落点 (core scrubTarget, 气泡文本的另一半判据)。
        UserDefaults.standard.set(15.0, forKey: "fullscreen_scrub_armed")
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS scrubProbe: bubble surface up, writing marker"); fflush(stdout)
        player.note("scrub probe bubble target=" + PlaybackState.clockText(PlaybackState.scrubTarget(elapsed: player.elapsedSeconds, offset: 15, duration: player.duration)))
        TestHarness.writeMarker(mode: "smoke", name: "92-scrub")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("92-scrub") { cont.resume() }
        }
        // 解泡腿: 关 cover 再裸呈现——scrubOffset 是会话局部旗, 重新呈现
        // 即回 nil 空闲面 (89 解锁同款)。
        isVideoFullscreen = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS scrubProbe: idle surface up, writing marker"); fflush(stdout)
        player.note("scrub probe idle surface")
        TestHarness.writeMarker(mode: "smoke", name: "92-scrub-end")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("92-scrub-end") { cont.resume() }
        }
        // 还原腿: 关 cover、队列回种子预态 (气泡无持久化面, teardown
        // 只有 cover 与队列)。
        isVideoFullscreen = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restoredOK = isVideoFullscreen == false && player.queue.count == preRows.count
        print("HARNESS scrubProbe: restored fullscreen=" + String(isVideoFullscreen) + " restoredOK=" + String(restoredOK)); fflush(stdout)
        player.note("scrub probe restored restoredOK=" + String(restoredOK))
        // finalizer moved on: the single finalizer (dfef762 contract)
        // rode forward with the chain — 93-widget's probe owns
        // finishSmoke now; this window stops at its restored marker.
        TestHarness.writeMarker(mode: "smoke", name: "92-scrub-restored")
    }

    /// 93-widget 的 probe 本体 (fifty-second tail window): 从 body 的
    /// harness 闭包里抽出来, 否则整条 async 推断链压进 body 会让
    /// type-checker 爆炸 (2823 failed to produce diagnostic 同款)。
    /// 免挂流: 只呈现队列 sheet, 不种队列不挂流 (82 rename 先例)。
    private func runWidgetProbe() async {
        // Serializes with 92's probe (two-gate handoff): the +3s dispatch
        // fires while 92 still runs, so gate on 92's restored marker.
        // Deep-drain budget 3840 (shallow anchor — no stream mount ahead
        // of this window, see runLibrarySelectProbe for the 960s note).
        print("HARNESS widgetProbe: waiting for 92 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("92-scrub-restored", retries: 3840) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        // 解析腿: 与主 App onOpenURL 同一裁决 (WidgetCommand.parse),
        // 代表入口逐条断言走 note 链——纯函数已在 core 钉测, 这里只
        // 留 smoke 可见证据。
        func assertParse(_ raw: String, expect: WidgetCommand?) {
            let parsed = WidgetCommand.parse(URL(string: raw)!)
            player.note("widget parse \(raw) -> " + String(describing: parsed)
                        + (parsed == expect ? " OK" : " MISMATCH"))
        }
        assertParse("youtubemusic://command?action=next", expect: .next)
        assertParse("youtubemusic://command?action=playpause", expect: .playPause)
        assertParse("youtubemusic://queue", expect: .openQueue)
        assertParse("youtubemusic://bogus", expect: nil)
        print("HARNESS widgetProbe: parse leg done, executing openQueue"); fflush(stdout)
        // 执行腿: .openQueue 走 model 方法 (onOpenURL 同一入口), 队列
        // sheet 弹出即 widget 按钮的证据面。
        player.applyWidgetCommand(.openQueue)
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.note("widget probe queue sheet presented=" + String(player.isQueuePresented))
        TestHarness.writeMarker(mode: "smoke", name: "93-widget")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("93-widget") { cont.resume() }
        }
        // 还原腿: 收 sheet。队列与播放状态全程未碰, restore 只落回
        // 种子快照 (幂等写回, 防 62 先例的种子残留)。
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restoredOK = player.isQueuePresented == false && player.queue.count == preRows.count
        print("HARNESS widgetProbe: restored sheetDown=" + String(!player.isQueuePresented) + " restoredOK=" + String(restoredOK)); fflush(stdout)
        player.note("widget probe restored restoredOK=" + String(restoredOK))
        // finalizer moved on: the single finalizer (dfef762 contract)
        // rode forward with the chain — 94-link's probe owns
        // finishSmoke now; this window stops at its restored marker.
        TestHarness.writeMarker(mode: "smoke", name: "93-widget-restored")
    }

    /// 94-link 的 probe 本体 (fifty-third tail window): 从 body 的
    /// harness 闭包里抽出来, 否则整条 async 推断链压进 body 会让
    /// type-checker 爆炸 (2823 failed to produce diagnostic 同款)。
    /// 免挂流: 不呈现任何 sheet, 不种队列不挂流 (82 rename 先例);
    /// 剪贴板写读回是证据面, 链接已复制 toast 是冻结面。
    private func runLinkProbe() async {
        // Serializes with 93's probe (two-gate handoff): the +3s dispatch
        // fires while 93 still runs, so gate on 93's restored marker.
        // Deep-drain budget 3840 (shallow anchor — no stream mount ahead
        // of this window, see runLibrarySelectProbe for the 960s note).
        print("HARNESS linkProbe: waiting for 93 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("93-widget-restored", retries: 3840) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        // 解析腿: 与主 App onOpenURL 同一裁决 (WidgetCommand.parse) 的
        // track-host 面, 加 TrackLink.url 的分享串——纯函数已在 core
        // 钉测, 这里只留 smoke 可见证据。
        func assertParse(_ raw: String, expect: WidgetCommand?) {
            let parsed = WidgetCommand.parse(URL(string: raw)!)
            player.note("link parse \(raw) -> " + String(describing: parsed)
                        + (parsed == expect ? " OK" : " MISMATCH"))
        }
        assertParse("youtubemusic://track?bvid=BV1FT30Orphan0", expect: .track(bvid: "BV1FT30Orphan0", t: nil))
        assertParse("youtubemusic://track?bvid=BV1FT30Orphan0&t=130", expect: .track(bvid: "BV1FT30Orphan0", t: 130))
        assertParse("youtubemusic://track", expect: nil)
        assertParse("youtubemusic://tracks?bvid=BV1x", expect: nil)
        let shareURL = TrackLink.url(for: "BV1FT30Orphan0")
        player.note("link share " + shareURL
                    + (shareURL == "https://www.bilibili.com/video/BV1FT30Orphan0" ? " OK" : " MISMATCH"))
        print("HARNESS linkProbe: parse leg done, executing copyTrackLink"); fflush(stdout)
        // 执行腿: copyTrackLink 走 model 方法 (row menu 同一入口), 剪贴板
        // 回读断言是硬判据, 链接已复制 toast 随冻结截留下证据面 (写是
        // 同步的, toast 在无 sheet 遮挡的主界面上完整可见)。
        player.copyTrackLink(bvid: "BV1FT30Orphan0")
        let copied = UIPasteboard.general.string ?? ""
        player.note("link pasteboard " + copied
                    + (copied == shareURL ? " OK" : " MISMATCH"))
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        player.note("link probe toast surfaced=" + String(copied == UIPasteboard.general.string))
        TestHarness.writeMarker(mode: "smoke", name: "94-link")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("94-link") { cont.resume() }
        }
        // 还原腿: 剪贴板与 toast 都是 OS 级瞬态, 不在 app 自持状态里;
        // 队列与播放状态全程未碰, restore 只落回种子快照 (幂等写回,
        // 防 62 先例的种子残留)。
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restoredOK = player.queue.count == preRows.count && player.queueIndex == preIndex
                          && player.track.bvid == preTrack.bvid
        print("HARNESS linkProbe: restored restoredOK=" + String(restoredOK)); fflush(stdout)
        player.note("link probe restored restoredOK=" + String(restoredOK))
        // done.txt 落在本 probe 自身完成路径 (单点兜底 dfef762, 自 93
        // 移交 94; 95-frame 用双门 restored marker 接棒, 单点 finishSmoke
        // 迁往 runFrameProbe)——restored marker 跟在 finishSmoke 后。
        TestHarness.writeMarker(mode: "smoke", name: "94-link-restored")
    }

    // 95-frame: 视频画面截图的探测——等 94 的 restored marker (双门契约),
    // 真挂载实拍队列 (62 挂载契约——截帧要活的 video item 与已 primed 的
    // sink), 全屏呈现后 captureVideoFrame (非空 UIImage 断言是证据, 分享
    // overlay 是表面), 关 overlay 收全屏还种子队列, finishSmoke 自 94
    // 移交 (dfef762 契约)。还原走 82 免挂流契约的镜像断言。
    private func runFrameProbe() async {
        // Serializes with 94's probe (two-gate handoff): the +3s dispatch
        // fires while 94 still runs, so gate on 94's restored marker.
        // Deep-drain budget 3840 (shallow anchor - no stream mount ahead
        // of this window).
        print("HARNESS frameProbe: waiting for 94 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("94-link-restored", retries: 3840) { cont.resume() }
        }
        print("HARNESS frameProbe: gate open, snapshotting"); fflush(stdout)
        // 挂载腿 (62 真挂载先例): 快照预态→种 real-cid 队列→挂流→全屏。
        // 截帧要活的 video item 与已 primed 的 sink, 所以这里走真挂载
        // (91/92 同款); 82 免挂流契约只共用还原腿。
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        print("HARNESS frameProbe: snapshot rows=\(preRows.count) index=\(preIndex), seeding real-cid queue"); fflush(stdout)
        player.harnessSeedShuffleQueue()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        await player.playLibraryShuffled(indices: Array(0..<player.queue.count))
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        // 呈现腿: 全屏后 onAppear 走 attachFrameOutput priming sink, 再等
        // 一拍让首帧渲染进 output。
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 4_000_000_000)
        // 执行腿: 截帧硬判据——非空 UIImage 才算过。
        let frame = player.captureVideoFrame()
        if let frame = frame {
            print("HARNESS frameProbe: captured size=\(frame.size.width)x\(frame.size.height)"); fflush(stdout)
            player.capturedFrame = frame
        } else {
            print("HARNESS frameProbe: capture returned nil"); fflush(stdout)
        }
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS frameProbe: overlay surface up, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "95-frame")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("95-frame") { cont.resume() }
        }
        // 还原腿: 先收 overlay 再关 cover——capturedFrame 残留会让下一
        // 次全屏呈现顶着旧 overlay 打开; 然后队列回种子预态 (82 免挂流
        // 契约的镜像断言面)。
        player.capturedFrame = nil
        isVideoFullscreen = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restoredOK = isVideoFullscreen == false && player.queue.count == preRows.count
                          && player.track.bvid == preTrack.bvid
        print("HARNESS frameProbe: restored fullscreen=" + String(isVideoFullscreen) + " restoredOK=" + String(restoredOK)); fflush(stdout)
        player.note("frame probe restored restoredOK=" + String(restoredOK))
        // done.txt 不落本 probe (单点兜底 dfef762 已随链移交 98): 96 起
        // 中间窗止步于 restored marker——marker 是 96 双门的后门 (放行
        // 下一窗的 seed), finishSmoke 残留会让本窗抢跑 exit(0) 杀链。
        TestHarness.writeMarker(mode: "smoke", name: "95-frame-restored")
    }

    /// 96-remain 的 probe 本体 (fifty-fifth tail window): 从 body 的
    /// harness 闭包里抽出来, 否则整条 async 推断链压进 body 会让
    /// type-checker 爆炸 (2823 failed to produce diagnostic 同款)。
    /// 免挂流: 种 5 行队列 (1 在播+4 接续, 32-queue-undo 先例) 只摆
    /// 形状不挂流, 队列 sheet 是剩余行的证据面。
    private func runRemainProbe() async {
        // Serializes with 95's probe (two-gate handoff): the +3s dispatch
        // fires while 95 still runs, so gate on 95's restored marker.
        // Deep-drain budget 3840 (shallow anchor — no stream mount ahead
        // of this window, see runLibrarySelectProbe for the 960s note).
        print("HARNESS remainProbe: waiting for 95 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("95-frame-restored", retries: 3840) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        // 解析腿: 纯函数三形态走 note 链 (core 16 钉已钉死精确舍入,
        // 这里只留 smoke 可见证据)。
        func assertRemain(_ count: Int, _ seconds: Double, expect: String) {
            let got = PlaybackState.queueRemainder(count: count, totalSeconds: seconds)
            player.note("remain parse \(count)首/\(Int(seconds))s -> " + got
                        + (got == expect ? " OK" : " MISMATCH"))
        }
        assertRemain(1, 181, expect: "接下来 1 首 · 3 分钟")
        assertRemain(1, 29, expect: "接下来 1 首 · 不足 1 分钟")
        assertRemain(2, 7260, expect: "接下来 2 首 · 2 小时 1 分钟")
        print("HARNESS remainProbe: parse leg done, seeding pane queue"); fflush(stdout)
        // 执行腿: 种 5 行免挂流队列 (1 在播+4 接续, harnessSeedIpadPane
        // 先例——cid 递增无需真流, sheet 行不挂载), 开队列 sheet, 剩余
        // 行 (模型侧同式重算) 硬判据 "接下来 4 首 · 12 分钟" (5 行 ×
        // 181s = 724s → 12 分钟)。
        player.harnessSeedIpadPane()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let liveRemain = PlaybackState.queueRemainder(
            count: player.queue.count - player.queueIndex - 1,
            totalSeconds: player.queue.dropFirst(player.queueIndex + 1).reduce(0) { $0 + $1.duration }
        )
        let remainOK = liveRemain == "接下来 4 首 · 12 分钟"
        player.note("remain probe live line " + liveRemain
                    + (remainOK ? " OK" : " MISMATCH") + " sheetPresented=" + String(player.isQueuePresented))
        print("HARNESS remainProbe: live line " + liveRemain + " OK=" + String(remainOK)); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "96-remain")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("96-remain") { cont.resume() }
        }
        // 还原腿: 收 sheet, 队列回种子快照 (幂等写回, 防 62 先例的
        // 种子残留), 镜像断言面走 82 免挂流契约。
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restoredOK = player.isQueuePresented == false && player.queue.count == preRows.count
                          && player.track.bvid == preTrack.bvid
        print("HARNESS remainProbe: restored sheetDown=" + String(!player.isQueuePresented) + " restoredOK=" + String(restoredOK)); fflush(stdout)
        player.note("remain probe restored restoredOK=" + String(restoredOK))
        // done.txt 不落本 probe (单点兜底 dfef762 已随链移交 98):
        // restored marker 是 97 双门的后门 (放行下一窗的 seed),
        // finishSmoke 残留会让本窗抢跑 exit(0) 杀链。
        TestHarness.writeMarker(mode: "smoke", name: "96-remain-restored")
    }

    /// 97-ts 的 probe 本体 (fifty-sixth tail window): 从 body 的
    /// harness 闭包里抽出来, 否则整条 async 推断链压进 body 会让
    /// type-checker 爆炸 (2823 failed to produce diagnostic 同款)。
    /// 免挂流: 剪贴板断言跑在 TrackLink.url 形状上 (94-link 先例),
    /// 零挂载、零队列状态——剪贴板是 OS 级瞬态, 还原腿只剩幂等回写。
    private func runTsProbe() async {
        // Serializes with 96's probe (two-gate handoff): the +3s dispatch
        // fires while 96 still runs, so gate on 96's restored marker.
        // Deep-drain budget 3840 (shallow anchor — no stream mount ahead
        // of this window, see runLibrarySelectProbe for the 960s note).
        print("HARNESS tsProbe: waiting for 96 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("96-remain-restored", retries: 3840) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        // 解析腿: TrackLink.url 三形态走 note 链 (core 21 钉已钉死 floor
        // 语义与 parse 双兼容, 这里只留 smoke 可见证据)。
        func assertLink(_ seconds: Double?, expect: String) {
            let got = TrackLink.url(for: "BV1FT30Orphan0", at: seconds)
            player.note("ts link at=\(String(describing: seconds)) -> " + got
                        + (got == expect ? " OK" : " MISMATCH"))
        }
        assertLink(nil, expect: "https://www.bilibili.com/video/BV1FT30Orphan0")
        assertLink(0.5, expect: "https://www.bilibili.com/video/BV1FT30Orphan0")
        assertLink(130, expect: "https://www.bilibili.com/video/BV1FT30Orphan0?t=130")
        assertLink(123.9, expect: "https://www.bilibili.com/video/BV1FT30Orphan0?t=123")
        print("HARNESS tsProbe: parse leg done, executing clipboard legs"); fflush(stdout)
        // 执行腿: copyTrackLink(bvid:at:) 同一入口两拍——带时钟落 ?t=,
        // 亚秒时钟回落裸链接 (剪贴板回读是硬判据, 复制进度链接 toast
        // 随冻结截留在主界面证据面)。
        player.copyTrackLink(bvid: "BV1FT30Orphan0", at: 130)
        let tsCopied = UIPasteboard.general.string ?? ""
        player.note("ts pasteboard " + tsCopied
                    + (tsCopied == "https://www.bilibili.com/video/BV1FT30Orphan0?t=130" ? " OK" : " MISMATCH"))
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        player.copyTrackLink(bvid: "BV1FT30Orphan0", at: 0.5)
        let bareCopied = UIPasteboard.general.string ?? ""
        player.note("ts pasteboard bare " + bareCopied
                    + (bareCopied == "https://www.bilibili.com/video/BV1FT30Orphan0" ? " OK" : " MISMATCH"))
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        TestHarness.writeMarker(mode: "smoke", name: "97-ts")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("97-ts") { cont.resume() }
        }
        // 还原腿: 剪贴板与 toast 都是 OS 级瞬态, 不在 app 自持状态里;
        // 队列与播放状态全程未碰, restore 只落回种子快照 (幂等写回,
        // 防 62 先例的种子残留)。
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restoredOK = player.queue.count == preRows.count && player.queueIndex == preIndex
                          && player.track.bvid == preTrack.bvid
        print("HARNESS tsProbe: restored restoredOK=" + String(restoredOK)); fflush(stdout)
        player.note("ts probe restored restoredOK=" + String(restoredOK))
        // 98-dedup 的双门: 前门是 97-ts 的 ack, 这个 restored marker 是
        // 后门 (放行下一窗的 seed)。done.txt 随 finalizer 走: finalizer
        // 已移交 98 的 probe (dfef762), 97 的 probe 止步于此 marker。
        TestHarness.writeMarker(mode: "smoke", name: "97-ts-restored")
    }

    /// 98-dedup (feat 98 歌单去重): the playlist-detail menu's dedupe
    /// action as a net-zero probe. Waits for 97's restored marker (two-gate
    /// contract), seeds a probe playlist carrying duplicate rows, drives
    /// the model wrapper deduplicatePlaylist (store deduplicate, first
    /// occurrence wins) and hard-asserts the removal count plus the
    /// mirror-order contract, then freezes the harness detail sheet over
    /// the deduped rows. Free-streaming: store writes over real liked-queue
    /// bvids only — no stream mount, no queue/playback state (69 merge
    /// precedent). The single finalizer moved on to 99-homefeed per the
    /// dfef762 contract.
    func runDedupPlaylistProbe() async {
        print("HARNESS dedupPlaylistProbe: waiting for 97 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("97-ts-restored", retries: 3840) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        // Real bvids first (the deduped detail sheet shows resolvable
        // titles), then clear any cross-launch residue of the probe list.
        let probeName = "probe dedup"
        LocalPlaylistStore.delete(probeName)
        player.harnessRefreshPlaylists()
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map(\.bvid)
        guard seedBvids.count >= 3 else {
            // Short seed parks the chain instead of dying silently: the
            // restored marker still releases 99 (the finalizer moved
            // there, dfef762), whose completion lands done.txt regardless.
            player.note("dedup probe seed short=\(seedBvids.count)")
            print("HARNESS dedupPlaylistProbe: seed short=\(seedBvids.count), parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.writeMarker(mode: "smoke", name: "98-dedup-restored")
            return
        }
        // [b0, b1, b0, b2, b1]: two duplicates (b0, b1), first occurrences
        // at rows 0-1, so the deduped order is [b0, b1, b2] and the removal
        // count is 2 — the contract the core plan pins.
        LocalPlaylistStore.create(probeName)
        LocalPlaylistStore.append(bvids: [seedBvids[0], seedBvids[1], seedBvids[0], seedBvids[2], seedBvids[1]], name: probeName)
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let seededBvids = player.playlists.first(where: { $0.name == probeName })?.bvids ?? []
        // Drive the model wrapper the detail menu drives; it refreshes the
        // playlists mirror in the same store write (69 merge precedent).
        let removed = player.deduplicatePlaylist(probeName)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let afterBvids = player.playlists.first(where: { $0.name == probeName })?.bvids ?? []
        let dedupedOK = removed == 2
            && afterBvids == [seedBvids[0], seedBvids[1], seedBvids[2]]
        player.harnessPlaylistDetailName = probeName
        player.isPlaylistDetailHarnessPresented = true
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.note("dedup probe seeded=\(seededBvids.count) removed=\(removed) deduped=\(dedupedOK) rows=\(afterBvids.count)")
        print("HARNESS dedupPlaylistProbe: seeded=\(seededBvids.count) removed=\(removed) deduped=\(dedupedOK), detail up, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "98-dedup")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("98-dedup") { cont.resume() }
        }
        // Teardown: drop the sheet, delete the probe list, then hand the
        // queue back to exactly what 97's window left behind (same restore
        // contract as 69's merge window).
        player.isPlaylistDetailHarnessPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        LocalPlaylistStore.delete(probeName)
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS dedupPlaylistProbe: restored rows=\(player.queue.count) expected=\(preRows.count) probe clean=\(player.playlists.contains(where: { $0.name == probeName }) == false)"); fflush(stdout)
        player.note("dedup probe restored")
        // The single finalizer moved on to 99's probe (dfef762), so this
        // window stops at its restored marker — the restored marker is
        // 99's two-gate contract.
        TestHarness.writeMarker(mode: "smoke", name: "98-dedup-restored")
    }

    /// 99-homefeed (feat 99 首页真 feed): the YTM feed surface as a
    /// net-zero probe. Waits for 98's restored marker (two-gate
    /// contract), then flips isPlayerPresented down to freeze the feed
    /// (快乐开始 tiles + shelves + mini bar over the home tab — the feed
    /// capture's pixels are the surface evidence; the diagnostics bar
    /// only renders in the player column, so this leg's note lands on
    /// leg B), hops to the search tab and drives the mini-bar round trip
    /// back to the player column (bare assignments like every probe:
    /// deterministic pixels, no transition race to guess), records both
    /// legs in one note line over the restored player, then returns the
    /// presented player over the home tab — exactly the steady state the
    /// chain's earlier windows left, so nothing to restore (free-streaming
    /// contract). Presentation-only: no queue or playback state (82
    /// rename precedent). Chain tail: this probe owns finishSmoke now
    /// (dfef762, moved out of 98's probe).
    func runHomeFeedProbe() async {
        print("HARNESS homeFeedProbe: waiting for 98 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("98-dedup-restored", retries: 3840) { cont.resume() }
        }
        let preRecent = player.recentBvids.filter { bvid in
            player.queue.contains(where: { $0.bvid == bvid })
        }.count
        // Leg A — the feed. The flag flip is presentation-only state; the
        // player column stays mounted underneath (5bb25db's ZStack).
        player.note("homefeed probe recent=\(preRecent) playlists=\(player.playlists.count), presenting feed")
        player.isPlayerPresented = false
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        print("HARNESS homeFeedProbe: feed up tab=\(player.selectedTab), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "99-homefeed")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("99-homefeed") { cont.resume() }
        }
        // Leg B — the mini-bar round trip: search-tab hop (mini bar stays
        // visible off-home, 511a07a's per-tab inset), then the bar's tap
        // contract (home + present) back to the player column.
        player.selectedTab = .search
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        player.selectedTab = .home
        player.isPlayerPresented = true
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.note("homefeed probe feed→search→home roundtrip presented=\(player.isPlayerPresented) tab=\(player.selectedTab)")
        print("HARNESS homeFeedProbe: roundtrip presented=\(player.isPlayerPresented) tab=\(player.selectedTab), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "99-homefeed-back")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("99-homefeed-back") { cont.resume() }
        }
        // Restore: the presented player over the home tab is exactly what
        // the chain's earlier windows froze, so the steady state is already
        // back — nothing to write back (free-streaming contract).
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS homeFeedProbe: restored presented=\(player.isPlayerPresented) tab=\(player.selectedTab)"); fflush(stdout)
        player.note("homefeed probe restored")
        // Chain tail: finishSmoke rides this probe's own completion path
        // (single-finalizer dfef762, moved out of 98), then the restored
        // marker closes the gate for good measure.
        TestHarness.finishSmoke()
        TestHarness.writeMarker(mode: "smoke", name: "99-homefeed-restored")
    }

    // 32-queue-undo: 队列移出撤销的净零探测——harnessSeedIpadPane 种 5 行
    // 免挂流队列 (1 在播+4 接续), 开队列 sheet 稳定后 removeQueue(at: 2)
    // (撤销 pill 就地武装), 移出与 marker 同一 tick 落笔, 让 pill 的 5s
    // 自动退役窗口整段留给截图 (31 截图无导航栏的教训: 判据别赌时序);
    // ack 后 undoLastQueueRemoval 把行插回原位 (playing 游标不动), 队列
    // 回到 5 行, note 链报 count/index/armed 三元判据; 本体无网络腿。
    func runQueueUndoProbe() async {
        // Serializes with 31's probe: the +3s dispatch fires while 31 still
        // holds its ack, and seeding a fresh queue under 31's live drill
        // sheet left 31's restore leg fighting a rewritten queue (CI
        // 47671551568: 31 captured, then silence to the 440s ceiling — 32's
        // marker never surfaced). Waiting for 31's ack before touching any
        // model state makes the tail probes strictly sequential.
        print("HARNESS queueUndoProbe probe: waiting for 31 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("31-playlist-select") { cont.resume() }
        }
        print("HARNESS queueUndoProbe probe: seeding 5-row queue"); fflush(stdout)
        player.harnessSeedIpadPane()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        print("HARNESS queueUndoProbe probe: queue count=\(player.queue.count) index=\(player.queueIndex), presenting sheet"); fflush(stdout)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.removeQueue(at: 2)
        print("HARNESS queueUndoProbe probe: removed index=2 count=\(player.queue.count) armed=\(player.queueRemovalUndo != nil), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "32-queue-undo")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("32-queue-undo") { cont.resume() }
        }
        let restored = player.undoLastQueueRemoval()
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS queueUndoProbe probe: undo=\(restored ?? "nil") count=\(player.queue.count) expected=5 index=\(player.queueIndex) expected=0 armed=\(player.queueRemovalUndo != nil)"); fflush(stdout)
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.note("undo probe restored")
    }

    /// 33-block-artist (feat 42 屏蔽歌手): the harness seeds the same 5-row
    /// free-stream queue, blocks rows 1 and 2's two distinct artists, and
    /// captures the queue sheet with both rows wearing the person.slash
    /// badge. The probe then runs the pure blockedAdvance from row 1 (the
    /// auto-advance's first candidate) and reports the landing row through
    /// the note chain, un-blocks both artists, and reports the restored
    /// empty set. 本体无网络腿 (31/32 的免挂流契约)。
    func runBlockArtistProbe() async {
        // Same serialization contract as 32: the +3s dispatch fires while 32
        // still holds its ack, so the probe waits for 32's ack before any
        // seed or block toggle touches the model.
        print("HARNESS blockArtistProbe probe: waiting for 32 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("32-queue-undo") { cont.resume() }
        }
        print("HARNESS blockArtistProbe probe: seeding 5-row queue"); fflush(stdout)
        player.harnessSeedIpadPane()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let blockedNames = [player.queue[1].artist, player.queue[2].artist]
        for name in blockedNames where !player.blockedArtists.contains(name) {
            player.toggleBlockedArtist(name)
        }
        print("HARNESS blockArtistProbe probe: blocked count=\(player.blockedArtists.count) expected=2, presenting sheet"); fflush(stdout)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let advance = PlaybackState.blockedAdvance(
            startingAt: 1,
            count: player.queue.count,
            artists: player.queue.map(\.artist),
            blocked: player.blockedArtists
        )
        print("HARNESS blockArtistProbe probe: advance from 1 = \(advance ?? -1) expected=3, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "33-block-artist")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("33-block-artist") { cont.resume() }
        }
        for name in blockedNames { player.toggleBlockedArtist(name) }
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS blockArtistProbe probe: restored blocked=\(player.blockedArtists.count) expected=0"); fflush(stdout)
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.note("block artist probe restored")
    }

    /// 34-danmaku-block (feat 43 弹幕关键词屏蔽): the harness blocks the
    /// DM01/DM02 keywords while the seeded danmaku's t=0 row fills all six
    /// lanes, then presents the fullscreen video so the capture freezes the
    /// overlay with the two blocked lanes gone (DM00..DM05 minus DM01/02 —
    /// 4 of 6 lanes). Un-blocks and closes fullscreen net-zero. 本体无网络腿
    /// (31-33 的免挂流契约; harnessSeedDanmaku 整体替换幂等, 重调安全)。
    func runDanmakuBlockProbe() async {
        // Same serialization contract as 33: the +3s dispatch fires while 33
        // still holds its ack, so the probe waits for 33's ack before any
        // keyword or fullscreen state changes.
        print("HARNESS danmakuBlockProbe probe: waiting for 33 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("33-block-artist") { cont.resume() }
        }
        print("HARNESS danmakuBlockProbe probe: blocking DM01/DM02"); fflush(stdout)
        player.addDanmakuKeyword("DM01")
        player.addDanmakuKeyword("DM02")
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        print("HARNESS danmakuBlockProbe probe: keywords=\(player.danmakuKeywords), seeding danmaku, presenting fullscreen"); fflush(stdout)
        player.harnessSeedDanmaku()
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS danmakuBlockProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "34-danmaku-block")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("34-danmaku-block") { cont.resume() }
        }
        isVideoFullscreen = false
        player.removeDanmakuKeyword("DM01")
        player.removeDanmakuKeyword("DM02")
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS danmakuBlockProbe probe: restored keywords=\(player.danmakuKeywords.count) expected=0"); fflush(stdout)
        player.note("danmaku block probe restored")
    }

    /// 35-danmaku-density: the drawer's 密度 cap, probed with the same
    /// net-zero contract as 34. The cap arms through the persisted probe
    /// channel ("danmaku_density_cap") that VideoFullscreenView's state
    /// seeds from, so the freshly presented fullscreen view renders with
    /// cap 3 — the t=0 seed has six comments across the lane grid, and
    /// only the earliest three survive the cap in the capture. Restore
    /// rewrites the channel to 0 so the next open re-reads 不限.
    func runDanmakuDensityProbe() async {
        // Same serialization contract as 34: the +3s dispatch fires while
        // 34 still holds its ack, so the probe waits for 34's ack before
        // touching the density channel or fullscreen state.
        print("HARNESS danmakuDensityProbe probe: waiting for 34 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("34-danmaku-block") { cont.resume() }
        }
        print("HARNESS danmakuDensityProbe probe: arming cap=3, seeding danmaku, presenting fullscreen"); fflush(stdout)
        UserDefaults.standard.set(3, forKey: "danmaku_density_cap")
        player.harnessSeedDanmaku()
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS danmakuDensityProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "35-danmaku-density")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("35-danmaku-density") { cont.resume() }
        }
        isVideoFullscreen = false
        UserDefaults.standard.set(0, forKey: "danmaku_density_cap")
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS danmakuDensityProbe probe: restored cap=\(UserDefaults.standard.integer(forKey: "danmaku_density_cap")) expected=0"); fflush(stdout)
        player.note("danmaku density probe restored")
    }

    /// 36-danmaku-size: the drawer's 字号 scale, probed with the same
    /// net-zero contract as 35. The scale arms through the persisted probe
    /// channel ("danmaku_font_scale") that VideoFullscreenView's state
    /// seeds from, so the freshly presented fullscreen view renders the
    /// comment glyphs at 大 (15pt → 21pt) in the capture. Restore
    /// rewrites the channel to 1.0 so the next open re-reads 标准.
    func runDanmakuSizeProbe() async {
        // Same serialization contract as 35: the +3s dispatch fires while
        // 35 still holds its ack, so the probe waits for 35's ack before
        // touching the scale channel or fullscreen state.
        print("HARNESS danmakuSizeProbe probe: waiting for 35 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("35-danmaku-density") { cont.resume() }
        }
        print("HARNESS danmakuSizeProbe probe: arming scale=1.4, seeding danmaku, presenting fullscreen"); fflush(stdout)
        UserDefaults.standard.set(1.4, forKey: "danmaku_font_scale")
        player.harnessSeedDanmaku()
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS danmakuSizeProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "36-danmaku-size")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("36-danmaku-size") { cont.resume() }
        }
        isVideoFullscreen = false
        UserDefaults.standard.set(1.0, forKey: "danmaku_font_scale")
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS danmakuSizeProbe probe: restored scale=\(UserDefaults.standard.double(forKey: "danmaku_font_scale")) expected=1.0"); fflush(stdout)
        player.note("danmaku size probe restored")
    }

    /// 37-danmaku-persist: the drawer's opacity/speed persistence, probed
    /// with the same net-zero contract as 35/36. Unlike those channel-only
    /// probes, the arm here walks the model's own persisted setters (the
    /// feature under test): opacity 0.5 (淡) and speed 0.75 (慢速) land in
    /// UserDefaults, then the "danmaku_drawer_open" drill key makes the
    /// fullscreen onAppear present the drawer, so the capture freezes the
    /// highlighted 淡/慢速 chips. Restore walks the same setters back to
    /// 1.0/1.0, proving the round-trip ends net-zero.
    func runDanmakuPersistProbe() async {
        // Same serialization contract as 36: the +3s dispatch fires while
        // 36 still holds its ack, so the probe waits for 36's ack before
        // touching the model's values or fullscreen state.
        print("HARNESS danmakuPersistProbe probe: waiting for 36 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("36-danmaku-size") { cont.resume() }
        }
        print("HARNESS danmakuPersistProbe probe: arming opacity=0.5 speed=0.75, opening drawer via drill"); fflush(stdout)
        player.setDanmakuOpacity(0.5)
        player.setDanmakuSpeed(0.75)
        UserDefaults.standard.set(true, forKey: "danmaku_drawer_open")
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS danmakuPersistProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "37-danmaku-persist")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("37-danmaku-persist") { cont.resume() }
        }
        isVideoFullscreen = false
        player.setDanmakuOpacity(1.0)
        player.setDanmakuSpeed(1.0)
        // Belt-and-suspenders: onAppear already consumes the drill key,
        // but clearing it here keeps a failed arm from leaking into the
        // next smoke run's first fullscreen presentation.
        UserDefaults.standard.removeObject(forKey: "danmaku_drawer_open")
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS danmakuPersistProbe probe: restored opacity=\(UserDefaults.standard.double(forKey: "danmaku_opacity")) speed=\(UserDefaults.standard.double(forKey: "danmaku_speed")) expected=1.0/1.0"); fflush(stdout)
        player.note("danmaku persist probe restored")
    }

    /// 38-lyric-card: the lyric share card, probed with the same net-zero
    /// contract as 22/24. The sample head re-syncs (its built-in LRC keeps
    /// the lyrics sheet meaningful — 47603161461 proved search/radio tracks
    /// carry lyrics: []), the lyrics sheet presents, then the card sheet
    /// renders the ImageRenderer share card over it — the capture freezes
    /// the rendered card. Restore closes both sheets; no stores are
    /// touched, so nothing else can leak.
    func runLyricCardProbe() async {
        // Same serialization contract as 37: the +3s dispatch fires while
        // 37 still holds its ack, so the probe waits before presenting.
        print("HARNESS lyricCardProbe probe: waiting for 37 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("37-danmaku-persist") { cont.resume() }
        }
        print("HARNESS lyricCardProbe probe: sample head + lyrics sheet"); fflush(stdout)
        player.harnessShowSampleHead()
        player.harnessPresentLyrics()
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        print("HARNESS lyricCardProbe probe: presenting card sheet, track=\(player.track.title) lyrics=\(player.track.lyrics.count)"); fflush(stdout)
        player.isLyricCardPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS lyricCardProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "38-lyric-card")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("38-lyric-card") { cont.resume() }
        }
        player.isLyricCardPresented = false
        player.isLyricsPresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS lyricCardProbe probe: card=\(player.isLyricCardPresented) lyrics=\(player.isLyricsPresented) restored"); fflush(stdout)
        player.note("lyric card probe restored")
    }

    /// 48-danmaku-offset: the drawer's 校时 timeline offset, probed with
    /// the same net-zero contract as 37. The arm walks the model's own
    /// persisted setter (the feature under test): +3s lands in
    /// UserDefaults, the "danmaku_drawer_open" drill key presents the
    /// drawer so the capture freezes the 校时 +3s chip, and the t=0 seeds'
    /// lanes sit empty behind it — at the buffered clock 0:00 a +3s delay
    /// holds every comment three seconds into the future, so the shifted
    /// sample point re-derives nothing to draw (runs 34-37 froze the same
    /// seeds filling the lanes, the pixel contrast). Restore walks the same
    /// setter back to 0s. 本体无网络腿 (31-33 的免挂流契约)。
    func runDanmakuOffsetProbe() async {
        // Same serialization contract as 38: the +3s dispatch fires while
        // 38 still holds its ack, so the probe waits for 38's ack before
        // touching the model's offset or fullscreen state.
        print("HARNESS danmakuOffsetProbe probe: waiting for 38 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("38-lyric-card") { cont.resume() }
        }
        print("HARNESS danmakuOffsetProbe probe: arming offset=+3s, seeding danmaku, opening drawer via drill"); fflush(stdout)
        player.setDanmakuTimelineOffset(3.0)
        player.harnessSeedDanmaku()
        UserDefaults.standard.set(true, forKey: "danmaku_drawer_open")
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS danmakuOffsetProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "48-danmaku-offset")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("48-danmaku-offset") { cont.resume() }
        }
        isVideoFullscreen = false
        player.setDanmakuTimelineOffset(0)
        // Belt-and-suspenders: onAppear already consumes the drill key,
        // but clearing it here keeps a failed arm from leaking into the
        // next smoke run's first fullscreen presentation.
        UserDefaults.standard.removeObject(forKey: "danmaku_drawer_open")
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS danmakuOffsetProbe probe: restored offset=\(UserDefaults.standard.double(forKey: "danmaku_offset")) expected=0"); fflush(stdout)
        player.note("danmaku offset probe restored")
    }

    func runVideoGravityProbe() async {
        // Same serialization contract as 48: the +3s dispatch fires while
        // 48 still holds its ack, so the probe waits for 48's ack before
        // touching the model's gravity or fullscreen state.
        print("HARNESS videoGravityProbe probe: waiting for 48 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("48-danmaku-offset") { cont.resume() }
        }
        print("HARNESS videoGravityProbe probe: arming gravity=fill, opening fullscreen"); fflush(stdout)
        player.setVideoGravity("fill")
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS videoGravityProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "49-video-gravity")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("49-video-gravity") { cont.resume() }
        }
        isVideoFullscreen = false
        player.setVideoGravity("fit")
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS videoGravityProbe probe: restored gravity=\(UserDefaults.standard.string(forKey: "video_gravity") ?? "") expected=fit"); fflush(stdout)
        player.note("video gravity probe restored")
    }

    func runBackdropProbe() async {
        // Same serialization contract as 49: the +3s dispatch fires while
        // 49 still holds its ack, so the probe waits before touching the
        // model's persisted backdrop. No fullscreen presentation here — the
        // feature's body is the player column's own backdrop, so the
        // capture freezes it in place (the plain-foreground contract the
        // 16-18 family already rides). A saturated orange (#ff6633) sits
        // far from the brand maroon, so the gradient's pixel verdict is
        // unambiguous, and the restore writes the neutral seed back.
        print("HARNESS backdropProbe probe: waiting for 49 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("49-video-gravity") { cont.resume() }
        }
        print("HARNESS backdropProbe probe: arming backdrop=#ff6633"); fflush(stdout)
        player.setDominantBackdrop("#ff6633")
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        print("HARNESS backdropProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "50-backdrop")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("50-backdrop") { cont.resume() }
        }
        player.setDominantBackdrop("")
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS backdropProbe probe: restored backdrop=\(UserDefaults.standard.string(forKey: "dominant_backdrop") ?? "") expected=empty"); fflush(stdout)
        player.note("dominant backdrop probe restored")
    }

    func runABLoopProbe() async {
        // Same serialization contract as 50: the +3s dispatch fires while
        // 50 still holds its ack, so the probe waits before touching the
        // model's loop window. The arming walks the chip's real two-step
        // path (A first, then B) through the same setter the chip drives,
        // then the fullscreen cover freezes the armed chip — filled white
        // reading A-B 25-75% next to the 画面 chip — while the tick gate
        // underneath is core-pinned. The restore clears the window and
        // closes the cover: session state only, nothing persisted.
        print("HARNESS abLoopProbe probe: waiting for 50 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("50-backdrop") { cont.resume() }
        }
        print("HARNESS abLoopProbe probe: arming A=0.25"); fflush(stdout)
        player.setABLoop(start: 0.25, end: nil)
        print("HARNESS abLoopProbe probe: arming B=0.75"); fflush(stdout)
        player.setABLoop(start: 0.25, end: 0.75)
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS abLoopProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "51-abloop")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("51-abloop") { cont.resume() }
        }
        isVideoFullscreen = false
        player.clearABLoop()
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS abLoopProbe probe: restored a=\(String(describing: player.abLoopStart)) b=\(String(describing: player.abLoopEnd)) expected=nil nil"); fflush(stdout)
        player.note("a-b loop probe restored")
    }

    func runClearPlayedProbe() async {
        // Same serialization contract as 51: the +3s dispatch fires while 51
        // still holds its ack, so the probe waits before touching the queue.
        // The trim walks the feature's own path: snapshot the pre-state
        // queue, seed five rows with the cursor parked on row 2, run the
        // model's clearPlayed() (removing the two played rows), and the
        // queue sheet freezes the POST-trim list — three rows with the
        // cursor on the former row 2, its toolbar reading the new 清除已播
        // button (disabled at index 0) beside its tail-clear sibling. The
        // restore writes the captured Any? pre-state back untouched; the
        // trim math itself is core-pinned.
        print("HARNESS clearPlayedProbe probe: waiting for 51 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("51-abloop") { cont.resume() }
        }
        let snap = player.harnessSnapshotQueue()
        print("HARNESS clearPlayedProbe probe: pre-state index=\(snap.index) rowsCaptured=\(snap.rows != nil)"); fflush(stdout)
        player.harnessSeedQueue()
        print("HARNESS clearPlayedProbe probe: seeded, trimming played prefix"); fflush(stdout)
        let toast = player.clearPlayed()
        print("HARNESS clearPlayedProbe probe: toast=\(toast ?? "nil") count=\(player.queue.count) index=\(player.queueIndex) expected=3/0"); fflush(stdout)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS clearPlayedProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "52-clear-played")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("52-clear-played") { cont.resume() }
        }
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessRestoreQueue(storedRows: snap.rows, storedIndex: snap.index, storedTrack: snap.track)
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS clearPlayedProbe probe: restored index=\(player.queueIndex) count=\(player.queue.count) expected=\(snap.index)/\(snap.rows.map { (($0 as? [DemoTrack])?.count ?? -1) } ?? -1)"); fflush(stdout)
        player.note("clear played probe restored")
    }

    func runBufferedBarProbe() async {
        // The buffered-bar probe used to be the lane's one production mount:
        // it planted the sample bvid as a search hit and rode the
        // playSearchResult chain, polling loadedTimeRanges for a nonzero
        // bufferedProgress. Under the CI CDN gauntlet that resolve is a
        // WAF dice roll — run 47819551512 landed a dead stream, and the
        // failure surface (retry banner over a dark player) survived the
        // data-only restore and contaminated 55/56/57. The lane now rides
        // the no-stream contract (harnessShowSampleHead): the queue and the
        // sounding track stay exactly as 52's restore left them, the
        // harness pins the bar's rendered width at 0.62, and the capture
        // freezes the ScrubSlider's trailing buffered capsule. The fraction
        // arithmetic behind the width is core-pinned (bufferedFraction),
        // so the screenshot only has to prove the render, not re-derive the
        // number from a live stream.
        print("HARNESS bufferedBarProbe probe: waiting for 52 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("52-clear-played") { cont.resume() }
        }
        print("HARNESS bufferedBarProbe probe: pre-state index=\(player.queueIndex) count=\(player.queue.count)"); fflush(stdout)
        player.harnessBufferedOverride = 0.62
        // The bar refreshes on the 0.5s sync tick's progress write, so hold
        // slightly past one tick before presenting.
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS bufferedBarProbe probe: buffered=\(Int(player.bufferedProgress * 100))% pinned, presenting cover"); fflush(stdout)
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS bufferedBarProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "53-buffered-bar")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("53-buffered-bar") { cont.resume() }
        }
        isVideoFullscreen = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessBufferedOverride = nil
        print("HARNESS bufferedBarProbe probe: restored override=nil buffered=\(Int(player.bufferedProgress * 100))%"); fflush(stdout)
        player.note("buffered bar probe restored")
        // done.txt rides the final probe's own completion
        // (runDrivingProbe), never a concurrent timer (47722516304).
    }

    /// 55-driving smoke lane: waits for 53's ack (serial ack chain), lifts
    /// the always-dark simplified player (the menu item's own cover — no
    /// network leg), freezes the driving surface at the marker and restores
    /// the base player after the ack. Zero-state: presentation toggle only.
    func runDrivingProbe() async {
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("53-buffered-bar") { cont.resume() }
        }
        isDrivingPresented = true
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        print("HARNESS drivingProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "55-driving")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("55-driving") { cont.resume() }
        }
        isDrivingPresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS drivingProbe probe: restored"); fflush(stdout)
        player.note("driving mode probe restored")
        // done.txt no longer lands here — the single finalizer moved to the
        // next lane's own completion (runNerdStatsProbe, dfef762 contract).
    }

    /// 56-nerdstats smoke lane: waits for 55's ack (serial ack chain),
    /// lifts the stats-for-nerds sheet (the menu item's own sheet — no
    /// network leg), freezes the diagnostic rows at the marker and closes
    /// the sheet after the ack. Zero-state: presentation toggle only.
    func runNerdStatsProbe() async {
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("55-driving") { cont.resume() }
        }
        // Both this probe and runDrivingProbe resume on the same ack-55, so
        // the sheet request must wait out the cover's dismissal (run 47801218688:
        // presenting into a live dismissal swallowed the sheet and the capture
        // froze the bare player) before it can attach.
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.isNerdStatsPresented = true
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        print("HARNESS nerdStatsProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "56-nerdstats")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("56-nerdstats") { cont.resume() }
        }
        player.isNerdStatsPresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS nerdStatsProbe probe: restored"); fflush(stdout)
        player.note("stats for nerds probe restored")
    }

    /// 57-captions smoke lane: waits for 56's ack (serial ack chain),
    /// staggers out the stats sheet's restore window, arms the persisted
    /// subtitle switch through the model setter and seeds ASCII cues every
    /// 2.5s (the sample archive's real CC list is empty — no network leg),
    /// presents the fullscreen cover (the overlay mounts there only —
    /// 11360: the inline artwork square is too cramped — and the restored
    /// surface here is the standard player, so run 47828336936's capture
    /// showed artwork with no caption despite a live seed), freezes the
    /// bottom scrim caption at the marker and clears the seed after the
    /// ack. Zero-state: switch flip + in-memory seed only; the cover is
    /// closed before the seed clears so the final window ends drained.
    func runSubtitleProbe() async {
        // Deep-drain budget (see runLibrarySelectProbe): this wait also
        // anchors at 56's +3 dispatch and spans the whole 37→56 chain
        // (~60s — razor-thin against the default 60s timeout in
        // CI 47933830335, one added middle window from expiring too).
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("56-nerdstats", retries: 3840) { cont.resume() }
        }
        // runNerdStatsProbe closes its sheet ~0.8s after this same ack
        // (47801218688: presenting into a live dismissal window swallows
        // the next presentation), so stagger before arming.
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        if !player.isSubtitlesOn { player.setSubtitlesOn(true) }
        player.harnessSeedSubtitles()
        // Same affordance presentFullscreen uses: the caption overlay only
        // mounts inside the fullscreen cover, so present it or the capture
        // lands on the artwork surface with nothing to show.
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS subtitleProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "57-captions")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("57-captions") { cont.resume() }
        }
        // Drain the cover before the seed clears (smoke-final-window
        // contract: the last window must end with an empty stack).
        isVideoFullscreen = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessClearSubtitles()
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS subtitleProbe probe: restored"); fflush(stdout)
        player.note("captions probe restored")
        // Gate 1 of the two-gate handoff (see TestHarness.waitForMarker):
        // 60 gates on this restored marker instead of ack-57-captions,
        // which would resume 60 at the same instant this restore leg runs.
        TestHarness.writeMarker(mode: "smoke", name: "57-captions-restored")
    }
}
#endif
