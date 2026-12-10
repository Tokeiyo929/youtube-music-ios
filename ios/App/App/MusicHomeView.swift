import SwiftUI
import UIKit
import AVKit

struct MusicHomeView: View {
    @Environment(MusicPlayerModel.self) var player
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var playerReturnTab: MusicTab = .home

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

    func openPlayer() {
        playerReturnTab = player.selectedTab
        withAnimation {
            player.selectedTab = .home
            player.isPlayerPresented = true
        }
    }

    func closePlayer() {
        withAnimation {
            player.isPlayerPresented = false
            player.selectedTab = playerReturnTab
        }
    }

    var body: some View {
        @Bindable var player = player
        TabView(selection: $player.selectedTab) {
            Group {
                if player.isPlayerPresented {
                    playerSurface
                } else {
                    HomeFeedView()
                        .safeAreaInset(edge: .bottom) { MiniPlayerBar(openPlayer: openPlayer) }
                }
            }
            .tag(MusicTab.home)
            .tabItem { Label("首页", systemImage: "house.fill") }

            MusicSearchView()
                .safeAreaInset(edge: .bottom) { MiniPlayerBar(openPlayer: openPlayer) }
                .tag(MusicTab.search)
                .tabItem { Label("搜索", systemImage: "magnifyingglass") }

            LibraryView()
                .safeAreaInset(edge: .bottom) { MiniPlayerBar(openPlayer: openPlayer) }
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
                closePlayer()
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
                .disabled(mode == .video && !player.canSelectVideo)
                .accessibilityLabel(mode == .audio ? "音频模式" : "视频模式")
                .accessibilityAddTraits(player.mode == mode ? .isSelected : [])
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
                    #if DEBUG
                    Text(player.diagnostics)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.45))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, PlayerStyle.sidePadding)
                        .padding(.top, 12)
                    #endif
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
        archiveDetail = nil
        if let detail = try? await BiliDirectClient.shared.view(bvid: bvid) {
            guard !Task.isCancelled, player.track.bvid == bvid else { return }
            archiveDetail = detail
            print("VIEW detail ok \(bvid) owner=\(detail.ownerName) view=\(detail.view)"); fflush(stdout)
            return
        }
        guard !Task.isCancelled, player.track.bvid == bvid else { return }
        if let stats = try? await BiliDirectClient.shared.archiveStat(bvid: bvid),
           !Task.isCancelled, player.track.bvid == bvid {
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
    @State var isVideoFullscreen = false
    /// Driving mode (YTM's simplified in-car playback): an always-dark,
    /// oversize-control layer over the regular player, opened from the
    /// overflow menu and closed from its own exit button.
    @State var isDrivingPresented = false
    /// Comment sheet (YTM's comment page), opened from the action row's
    /// comment chip; the view fetches its own pages.
    @State var isCommentsPresented = false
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
                    Label("从当前进度分享", systemImage: "clock")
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
                .accessibilityLabel(player.isPlaying ? "暂停" : "播放")
                .accessibilityValue(player.isBuffering ? "缓冲中" : "")
                controlButton("forward.fill", label: "下一首") { Task { await player.skipForward() } }
                controlButton(player.repeatMode == .one ? "repeat.1" : "repeat", label: "循环播放", active: player.repeatMode != .off) { player.cycleRepeatMode() }
            }
        }
    }

    private func controlButton(_ symbol: String, label: String, active: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: action) {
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
