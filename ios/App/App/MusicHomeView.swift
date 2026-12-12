import SwiftUI
import UIKit
import AVKit

struct MusicHomeView: View {
    private enum PlayerCover: String, Identifiable {
        case video, driving

        var id: String { rawValue }
    }

    @Environment(MusicPlayerModel.self) var player
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsTrackDetails = false
    @State private var playerCover: PlayerCover?
    @State private var isInlineVideoDetached = false
    @State private var artworkDragIsHorizontal: Bool?
    @GestureState private var isArtworkDragging = false
    @GestureState private var isHoldingSpeed = false

    /// Stage size for the video/cover square. Portrait keeps the Apple
    /// Music capped square; landscape video (the rotation round's payoff)
    /// widens to a full-width 16:9 stage bounded by the height left under
    /// the chrome, so the sideways screen becomes the player instead of a
    /// letterboxed square with dead space. iPad stays regular-sized in
    /// both orientations and keeps the cap.
    private func stageSize(_ proxy: GeometryProxy) -> CGSize {
        guard verticalSizeClass == .compact else {
            let side = max(1, min(proxy.size.width - 48, proxy.size.height - 278, 420))
            return CGSize(width: side, height: side)
        }
        let width = max(1, min(proxy.size.width - 48, (proxy.size.height - 215) * 16 / 9))
        return CGSize(width: width, height: width * 9 / 16)
    }

    func openPlayer() {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
            player.isPlayerPresented = true
        }
    }

    func closePlayer() {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
            player.isPlayerPresented = false
        }
    }

    /// feat 117 分栏详情列: the selected tab's content view, reused
    /// verbatim from the TabView legs — the mini player rides this column
    /// only, so the sidebar stays full height.
    private var detailPane: some View {
        Group {
            switch player.selectedTab {
            case .home: HomeFeedView()
            case .search: MusicSearchView()
            case .library: LibraryView()
            }
        }
        .safeAreaInset(edge: .bottom) { MiniPlayerBar(openPlayer: openPlayer) }
    }

    var body: some View {
        @Bindable var player = player
        ZStack {
            if horizontalSizeClass == .regular {
                // feat 117 iPad 分栏壳: regular 横向宽度把底部 tab 栏换成
                // 左侧侧栏——行清单与底部 tab 栏同序同源 (SplitSidebar.items),
                // 选中态走同一 selectedTab 绑定; 详情列就是原 tab 的内容
                // 视图原样复用, MiniPlayerBar 只挂详情列 (YTM web: 侧栏
                // 通高, 播放条只压内容)。irregular (iPhone) 原样走底部 tab
                // 栏, 零变化。
                HStack(spacing: 0) {
                    SplitSidebarColumn(player: player)
                    detailPane
                }
                .allowsHitTesting(!player.isPlayerPresented)
                .accessibilityHidden(player.isPlayerPresented)
            } else {
                TabView(selection: $player.selectedTab) {
                    HomeFeedView()
                        .safeAreaInset(edge: .bottom) { MiniPlayerBar(openPlayer: openPlayer) }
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
                .allowsHitTesting(!player.isPlayerPresented)
                .accessibilityHidden(player.isPlayerPresented)
            }

            if player.isPlayerPresented {
                playerSurface
                    .background(PlayerStyle.background.ignoresSafeArea())
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom))
                    .zIndex(1)
            }
        }
        // feat 115 键盘快捷键: 硬件键盘的隐藏代理挂根层——按键在窗口
        // 任何位置生效,与页面无关,零像素零可达性干扰。
        .overlay { KeyboardProxy(player: player) }
        .sheet(item: $player.presentedSheet) { sheet in
            sheetContent(sheet).environment(player)
        }
        .fullScreenCover(item: $playerCover, onDismiss: { isInlineVideoDetached = false }) { cover in
            switch cover {
            case .video:
                VideoFullscreenView(model: player, onClose: { playerCover = nil })
            case .driving:
                DrivingModeView(model: player, onClose: { playerCover = nil })
            }
        }
        .onChange(of: player.mode) { _, mode in
            if mode == .audio && playerCover == .video { playerCover = nil }
        }
        // 片5 (封面放大): cover-over-cover viewer, raised by the audio
        // cover's single tap and by the smoke probe via the same model flag
        // — dismissal also folds it from the viewer's tap.
        .fullScreenCover(isPresented: Binding(
            get: { player.isCoverZoomPresented },
            set: { player.isCoverZoomPresented = $0 }
        )) {
            CoverZoomViewer()
        }
        #if DEBUG
        .onChange(of: player.isLyricsPresented) { _, up in
            print("HARNESS onChange lyrics: \(up)"); fflush(stdout)
        }
        .task { startSmokeHarness(model: player) }
        #endif
    }

    @ViewBuilder
    private func sheetContent(_ sheet: PlayerSheet) -> some View {
        switch sheet {
        case .queue: QueueView()
        case .lyrics: LyricsView()
        case .cache: CacheView()
        case .shareCard: ShareCardSheet(player: player)
        case .recap: RecapSheet()
        case .diagnostics: NerdStatsSheet()
        case .preferences: PlayerPreferencesView()
        case .account: AccountView()
        case .about: AboutSheet()
        case .history: HistoryPage()
        case .listenLater: SavedTracksPage(kind: .listenLater)
        case .liked: SavedTracksPage(kind: .liked)
        case .favoritesImport: FavImportPage()
        case .artists: LibraryArtistsPage()
        case .albums: LibraryAlbumsPage()
        case .stats: LibraryStatsPage()
        #if DEBUG
        case .fixturePlaylist:
            NavigationStack {
                PlaylistDetailView(name: player.harnessPlaylistDetailName)
            }
        #endif
        case let .artist(name): ArtistDetailView(name: name)
        case let .album(name): AlbumDetailView(name: name)
        case let .playlist(name): playerDetailSheet { PlaylistDetailView(name: name) }
        #if DEBUG
        case let .spaceVideos(name): playerDetailSheet {
            // feat 106 smoke 面直呈现投稿页:knownMID 非零免 resolve 网络腿,
            // 关注行照常注册 trigger(未登录分支是 CI 的确定表面)。
            SpaceVideosView(artistName: name,
                            knownMID: player.harnessSpaceVideosMID == 0 ? nil : player.harnessSpaceVideosMID)
        }
        #endif
        case let .season(season): playerDetailSheet { SeasonDetailView(season: season) }
        case let .pages(data): playerDetailSheet { PagesDetailView(sheet: data) }
        case let .comments(bvid): CommentsView(bvid: bvid)
        case let .coin(bvid): CoinSheetView(bvid: bvid)
        case let .related(bvid): playerDetailSheet { RelatedVideosView(bvid: bvid) }
        }
    }

    private func playerDetailSheet<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        NavigationStack {
            content()
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("完成") { player.presentedSheet = nil }
                    }
                }
        }
    }

    private var playerSurface: some View {
        GeometryReader { proxy in
            if horizontalSizeClass == .regular && proxy.size.width >= 720 {
                HStack(spacing: 0) {
                    GeometryReader { column in playerColumn(proxy: column, showsQueuePane: true) }
                    PlayerQueuePane()
                        .frame(width: 340)
                }
            } else {
                playerColumn(proxy: proxy, showsQueuePane: false)
            }
        }
    }

    private var topBar: some View {
        HStack {
            Button(action: closePlayer) {
                Image(systemName: "chevron.down")
                    .font(.title3.weight(.medium))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("收起播放器")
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
            playerMenu
            .accessibilityLabel("更多操作")
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 24).onEnded { value in
                guard value.translation.height > 44,
                      value.translation.height > abs(value.translation.width) else { return }
                closePlayer()
            }
        )
        .foregroundStyle(.white)
        .padding(.horizontal, PlayerStyle.sidePadding)
        .padding(.top, 10)
    }

    private var playerMenu: some View {
        Menu {
            Section {
                Button("搜索", systemImage: "magnifyingglass") { player.showTab(.search) }
                Button("曲库", systemImage: "books.vertical") { player.showTab(.library) }
            }
            Section {
                Menu {
                    ForEach(SleepTimer.choices, id: \.self) { minutes in
                        Button("\(Int(minutes)) 分钟") { player.setSleepTimer(minutes: minutes) }
                    }
                    Button("播完本曲停止", systemImage: player.isStopAfterTrackArmed ? "checkmark" : "stop.circle") {
                        player.setStopAfterTrack(!player.isStopAfterTrackArmed)
                    }
                    if player.isSleepTimerArmed {
                        Button("关闭定时器") {
                            player.setSleepTimer(minutes: nil)
                            player.setStopAfterTrack(false)
                        }
                    }
                } label: {
                    Label("睡眠定时器", systemImage: player.isSleepTimerArmed ? "moon.zzz.fill" : "moon.zzz")
                }
                // 跳过片头 (YTM's podcast skip intro): a global preference —
                // every mount whose start position has no surviving resume
                // point starts at the chosen offset. Applies from the next
                // mount on; writing here never re-seeks the sounding track.
                Menu {
                    ForEach(LocalIntroSkip.allowedChoices, id: \.self) { seconds in
                        Button {
                            LocalIntroSkip.set(seconds: seconds)
                        } label: {
                            let title = seconds == 0 ? "关闭" : "\(seconds) 秒"
                            if LocalIntroSkip.seconds() == seconds {
                                Label(title, systemImage: "checkmark")
                            } else {
                                Text(title)
                            }
                        }
                    }
                } label: {
                    Label("跳过片头", systemImage: LocalIntroSkip.seconds() > 0 ? "forward.end.fill" : "forward.end")
                }
                // 跳过片尾 (the intro skip's tail mirror): the playing tick
                // ends the track early once it crosses duration - outro,
                // riding the same end-of-track semantics as a natural end.
                // A preference only — writing here never ends the sounding
                // track early; the gate reads it from the next tick on.
                Menu {
                    ForEach(LocalOutroSkip.allowedChoices, id: \.self) { seconds in
                        Button {
                            LocalOutroSkip.set(seconds: seconds)
                        } label: {
                            let title = seconds == 0 ? "关闭" : "\(seconds) 秒"
                            if LocalOutroSkip.seconds() == seconds {
                                Label(title, systemImage: "checkmark")
                            } else {
                                Text(title)
                            }
                        }
                    }
                } label: {
                    Label("跳过片尾", systemImage: "scissors")
                }
                // 开始电台 (YTM's Start radio in the player overflow): the
                // now-playing track takes the queue over with its related
                // songs queued behind; playback keeps its position.
                Button {
                    Task { await player.startPlayerRadio() }
                } label: {
                    Label("开始电台", systemImage: "dot.radiowaves.left.and.right")
                }
                Button("驾驶模式", systemImage: "car.fill") { playerCover = .driving }
                Button("分享歌曲卡片", systemImage: "square.and.arrow.up") { player.presentedSheet = .shareCard }
            }
            Section {
                Button("播放设置", systemImage: "gearshape") { player.presentedSheet = .preferences }
                Button("播放诊断", systemImage: "stethoscope") { player.presentedSheet = .diagnostics }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.body.weight(.bold))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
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
                Button { player.setPlaybackMode(mode) } label: {
                    Image(systemName: mode == .audio ? "headphones" : "video")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(player.mode == mode ? .white : .white.opacity(0.42))
                        .frame(width: 48, height: 44)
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
                RemoteVideoView(player: isInlineVideoDetached ? nil : player.videoPlayer)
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
                case .like:
                    let wasLiked = player.isLiked
                    player.doubleTapLike()
                    if wasLiked { Haptics.tap() } else { Haptics.success() }
                case .seekBack: player.seekRelative(-10)
                case .seekForward: player.seekRelative(10)
                }
            }
        )
        // 片5 (cover zoom): a single tap on the audio cover opens the
        // fullscreen artwork viewer, YTM's cover affordance — video mode
        // keeps its own gestures (double-tap seek, pinch zoom). SwiftUI
        // disambiguates count:1 vs count:2 by the double-tap window, so
        // both share the stage without stealing each other.
        .onTapGesture {
            if player.mode == .audio { player.isCoverZoomPresented = true }
        }
        // Horizontal swipe to skip, YouTube Music's track gesture: left
        // advances, right goes back. Horizontal must win over vertical or a
        // lazy vertical drag half-triggers a skip on release.
        .simultaneousGesture(
            DragGesture(minimumDistance: 24)
                .updating($isArtworkDragging) { _, dragging, _ in dragging = true }
                .onChanged { value in
                    let dx = value.translation.width
                    let dy = value.translation.height
                    if artworkDragIsHorizontal == nil { artworkDragIsHorizontal = abs(dx) > abs(dy) }
                    guard player.mode == .video, artworkDragIsHorizontal == false else { return }
                    let stage = stageSize(proxy)
                    let leftHalf = value.startLocation.x < stage.width / 2
                    if leftHalf {
                        player.applyBrightnessDrag(gateActive: true, translationY: Double(dy), containerHeight: Double(stage.height))
                    } else {
                        player.applyVolumeDrag(gateActive: true, translationY: Double(dy), containerHeight: Double(stage.height))
                    }
                }
                .onEnded { value in
                    let dx = value.translation.width
                    if artworkDragIsHorizontal == true, abs(dx) > 42 {
                        Task { dx < 0 ? await player.skipForward() : await player.skipBackward() }
                    }
                    endArtworkDrag()
                }
        )
        .onChange(of: isArtworkDragging) { _, dragging in
            if !dragging { endArtworkDrag() }
        }
        .onDisappear {
            endArtworkDrag()
            player.setHoldSpeed(on: false)
        }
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
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.35, maximumDistance: 20)
                .sequenced(before: DragGesture(minimumDistance: 0))
                .updating($isHoldingSpeed) { phase, holding, _ in
                    if case .second(true, _) = phase { holding = true }
                }
        )
        .onChange(of: isHoldingSpeed) { _, holding in
            player.setHoldSpeed(on: holding)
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
            if player.mode == .video {
                Button(action: openFullscreenVideo) {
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
    }

    private func openFullscreenVideo() {
        isInlineVideoDetached = true
        playerCover = .video
    }

    private func endArtworkDrag() {
        artworkDragIsHorizontal = nil
        player.endBrightnessDrag()
        player.endVolumeDrag()
    }

    private var titleBlock: some View {
        let track = player.track
        return VStack(alignment: .leading, spacing: 4) {
            // Title row carries YouTube Music's navigable chevron: the
            // arrow marks the song's album page one tap away.
            Button {
                player.presentedSheet = .album(player.track.album)
            } label: {
                HStack(spacing: 6) {
                    Text(player.displayName(for: player.track.bvid, fallback: player.track.title))
                        .font(.title2.bold())
                        .lineLimit(2)
                    if !player.track.album.isEmpty {
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(PlayerStyle.muted)
                    }
                }
                .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .disabled(player.track.album.isEmpty)
            .accessibilityHint(player.track.album.isEmpty ? "" : "打开专辑")
            // The artist name is a tappable link (YTM's artist page): one
            // tap opens the artist's own page.
            Button {
                player.presentedSheet = .artist(player.track.artist)
            } label: {
                Text(player.track.artist)
                    .font(.subheadline)
                    .foregroundStyle(PlayerStyle.muted)
            }
            if let archive = player.playingArchive, archive.pages.count > 1 {
                Button {
                    let detail = archive.detail
                    let title: String = detail.flatMap { $0.title.isEmpty ? nil : $0.title } ?? track.title
                    let author: String = detail.flatMap { $0.ownerName.isEmpty ? nil : $0.ownerName } ?? track.artist
                    player.presentedSheet = .pages(PagesSheetData(
                        bvid: track.bvid,
                        title: title,
                        author: author,
                        pic: detail?.pic ?? track.artworkURL,
                        pages: archive.pages
                    ))
                } label: {
                    Label("分 P 播放列表 · \(archive.pages.count) 首", systemImage: "music.note.list")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(PlayerStyle.muted)
                        .frame(minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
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
            // 合集入口（YTM 专辑页的对应物）：视频归属 ugc_season 时
            // 才出现，一行打开整季列表。
            if let current = archiveDetail?.season {
                Button {
                    player.presentedSheet = .season(current)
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
            // 相关推荐入口（YTM Radio 的对应物）：archive/related 游客
            // 可达，行自带 cid 入队零请求。不依赖 archiveDetail——所有
            // 歌都出。tap 时从正播 track 拷 bvid 快照，切歌不惊扰已打开
            // 的列表（同分P快照语义）。
            Button {
                player.presentedSheet = .related(player.track.bvid)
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

    private func playerColumn(proxy: GeometryProxy, showsQueuePane: Bool) -> some View {
        let bvid = player.track.bvid
        return VStack(spacing: 0) {
            topBar
            ScrollView {
                VStack(spacing: 14) {
                    artwork(proxy: proxy)
                    titleBlock
                    DisclosureGroup("曲目信息与播放设置", isExpanded: $showsTrackDetails) {
                        trackDetails
                    }
                    .font(.subheadline)
                    .tint(PlayerStyle.muted)
                    .foregroundStyle(PlayerStyle.muted)
                    .padding(.horizontal, PlayerStyle.sidePadding)
                    #if DEBUG
                    Text(player.diagnostics)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.45))
                        .padding(.horizontal, PlayerStyle.sidePadding)
                    #endif
                }
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            }
            .scrollIndicators(.hidden)
            .scrollDisabled(player.isBrightnessAdjusting || player.isVolumeAdjusting)
            if player.isResolveFailed {
                Text("无法连接播放源")
                    .font(.footnote)
                    .foregroundStyle(PlayerStyle.muted)
            }
            actionRow
            playbackControls
            playerBottomActions(showsQueuePeek: !showsQueuePane)
        }
        .task(id: bvid) { await player.loadPlayingArchive(bvid: bvid) }
        .background { trackBackdrop }
    }

    private var trackDetails: some View {
        VStack(spacing: 8) {
            videoDetailCard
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
        }
    }

    private var trackBackdrop: some View {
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

    private func playerBottomActions(showsQueuePeek: Bool) -> some View {
        HStack(spacing: 8) {
            if showsQueuePeek {
                upNextStrip
            } else {
                Spacer(minLength: 0)
            }
            Button {
                player.presentedSheet = .lyrics
            } label: {
                Label("歌词", systemImage: "text.quote")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .frame(minWidth: 70, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if !showsQueuePeek { Spacer(minLength: 0) }
        }
        .padding(.horizontal, PlayerStyle.sidePadding)
    }

    private var upNextStrip: some View {
        Button {
            player.presentedSheet = .queue
        } label: {
            VStack(spacing: 5) {
                Capsule()
                    .fill(PlayerStyle.muted.opacity(0.5))
                    .frame(width: 34, height: 4)
                HStack(spacing: 6) {
                    Text("播放队列").fontWeight(.semibold)
                    if let next = player.upcomingIndex, next != player.queueIndex,
                       player.queue.indices.contains(next) {
                        let item = player.queue[next]
                        Text("·")
                        Text(player.displayName(for: item.bvid, fallback: item.title))
                            .lineLimit(1)
                    }
                    if player.isSleepTimerArmed {
                        Image(systemName: "moon.zzz")
                            .accessibilityLabel("睡眠定时器已开启")
                    }
                }
                .font(.footnote)
                .foregroundStyle(PlayerStyle.muted)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            DragGesture(minimumDistance: 24).onEnded { value in
                guard -value.translation.height > abs(value.translation.width),
                      value.translation.height < -36 else { return }
                player.presentedSheet = .queue
            }
        )
    }

    private var videoDetailCard: some View {
        Group {
            if let detail = archiveDetail {
                VStack(alignment: .leading, spacing: 8) {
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
                    // feat 143 话题 chips：view 响应的 data.tags[]，点击
                    // 带词跳搜索 tab。CJK 走自然宽度，不碰
                    // minimumScaleFactor（窄 chip 里中文字形会直接消失）。
                    if !detail.tags.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(detail.tags, id: \.tagId) { tag in
                                    Button {
                                        player.pendingSearchSeed = tag.tagName
                                        player.showTab(.search)
                                    } label: {
                                        HStack(spacing: 4) {
                                            Image(systemName: "tag")
                                            Text(tag.tagName)
                                        }
                                        .font(.caption)
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(Color.white.opacity(0.08), in: Capsule())
                                    }
                                }
                            }
                            .padding(.horizontal, 2)
                        }
                    }
                    // feat 145 简介时间戳：desc 里的 h:mm:ss / m:ss 染色
                    // 可点，点击 seek 到那一秒。逐行渲染保序；含时间戳的
                    // 行拆片段——正文 Text + 时间戳 Button 顺序排列。
                    if !detail.desc.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(
                                Array(detail.desc.split(separator: "\n", omittingEmptySubsequences: true).enumerated()),
                                id: \.offset
                            ) { _, line in
                                descLineView(String(line))
                            }
                        }
                    }
                }
            }
        }
        .padding(.horizontal, PlayerStyle.sidePadding)
        .padding(.top, 14)
    }

    private var archiveDetail: BiliVideoDetail? { player.playingArchive?.detail }

    /// 简介单行渲染（feat 145）：descSegments 拆好的片段直渲——正文
    /// Text、时间戳染色 Button，点击 seek 到该秒。渲染零逻辑。
    private func descLineView(_ line: String) -> some View {
        let segments = BiliVideoDetail.descSegments(line)
        return HStack(spacing: 0) {
            ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                if segment.isStamp {
                    Button {
                        player.seek(to: Double(segment.seconds))
                    } label: {
                        Text(segment.text)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Color.cyan)
                    }
                } else {
                    Text(segment.text)
                        .font(.caption)
                        .foregroundStyle(PlayerStyle.muted)
                }
            }
        }
    }

    private var trackShareURL: URL {
        let track = player.track
        guard let pages = player.playingArchive?.pages, pages.count > 1,
              let page = pages.first(where: { $0.cid == track.cid && $0.page > 0 }) else { return track.bilibiliURL }
        return TrackLink.url(for: track.bvid, page: page.page)
    }

    @State private var isPlaylistPromptPresented = false
    @State private var newPlaylistName = ""
    @State private var playlistTrack: DemoTrack?
    #if DEBUG
    var isVideoFullscreen: Bool {
        get { playerCover == .video }
        nonmutating set {
            if newValue { openFullscreenVideo() }
            else if playerCover == .video { playerCover = nil }
        }
    }

    var isDrivingPresented: Bool {
        get { playerCover == .driving }
        nonmutating set {
            if newValue { playerCover = .driving }
            else if playerCover == .driving { playerCover = nil }
        }
    }
    #endif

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
                Button {
                    let wasLiked = player.isLiked
                    player.toggleLike()
                    if wasLiked { Haptics.tap() } else { Haptics.success() }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: player.isLiked ? "hand.thumbsup.fill" : "hand.thumbsup")
                            .foregroundStyle(player.isLiked ? Color.yellow : Color.white)
                        if let likes = archiveDetail?.like {
                            Text(BiliVideoDetail.countText(likes))
                        }
                    }
                    .padding(.leading, 12)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(player.isLiked ? "取消点赞" : "点赞")
                Divider().frame(height: 20)
                Button {
                    Haptics.tap()
                    player.toggleDislike()
                } label: {
                    Image(systemName: player.isDisliked ? "hand.thumbsdown.fill" : "hand.thumbsdown")
                        .foregroundStyle(player.isDisliked ? Color.yellow : Color.white)
                        .padding(.horizontal, 12)
                        .frame(height: 40)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(player.isDisliked ? "取消踩" : "踩")
            }
            .background(PlayerStyle.surface, in: Capsule())
            // Comments chip, YouTube Music's comment entry: opens the
            // comment sheet fetched from reply/main. The count is the real
            // archive reply total (raw digits — countText's 万/亿 are CJK
            // and CJK glyphs vanish under minimumScaleFactor chips, CI
            // 46895213889); without a detail card the chip is icon-only.
            Button {
                player.presentedSheet = .comments(player.track.bvid)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "bubble.left.fill")
                    if let reply = archiveDetail?.reply {
                        Text(String(reply))
                    }
                }
                .padding(.horizontal, 14)
                .frame(minWidth: 44, minHeight: 44)
                .background(PlayerStyle.surface, in: Capsule())
                .lineLimit(1)
            }
            .accessibilityLabel("评论")
            // feat 141 Coin chip, bilibili's coin entry: opens the coin
            // sheet (archive/coins preflight + coin/add POST). Icon-only —
            // CJK glyphs vanish under minimumScaleFactor chips (CI
            // 46895213889), same reason the comments count is raw digits.
            Button {
                Haptics.tap()
                player.presentedSheet = .coin(player.track.bvid)
            } label: {
                Image(systemName: "bitcoinsign.circle.fill")
                    .padding(.horizontal, 14)
                    .frame(minWidth: 44, minHeight: 44)
                    .background(PlayerStyle.surface, in: Capsule())
                    .lineLimit(1)
            }
            .accessibilityLabel("投币")
            // Save chip, YouTube Music's save-to-playlist menu: every local
            // list toggles the playing track's membership; 新建歌单 creates
            // a list with the track already in it.
            Menu {
                ForEach(player.playlists, id: \.name) { playlist in
                    Button(player.isInPlaylist(playlist.name) ? "\(playlist.name) ✓" : playlist.name) {
                        player.togglePlaylist(playlist.name)
                    }
                }
                Button("新建歌单…") {
                    playlistTrack = player.track
                    isPlaylistPromptPresented = true
                }
            } label: {
                HStack(spacing: 6) { Image(systemName: "plus"); Text("保存") }
                    .padding(.horizontal, 14)
                    .frame(minWidth: 44, minHeight: 44)
                    .background(PlayerStyle.surface, in: Capsule())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .accessibilityLabel("保存到歌单")
            // Share chip, YouTube Music's share menu: plain link, or one
            // stamped with ?t=<seconds> so Bilibili's web player opens the
            // recipient straight at this moment.
            Menu {
                let url = trackShareURL
                ShareLink(item: url) {
                    Label("分享", systemImage: "arrowshape.turn.up.right.fill")
                }
                ShareLink(item: TrackLink.timeStamped(url, at: player.elapsedSeconds)) {
                    Label("从当前进度分享", systemImage: "clock")
                }
                // feat 132 outbound deep link: recipients with the app
                // installed open the track in-app directly.
                ShareLink(item: AppDeepLink.track(player.track.bvid)) {
                    Label("App 内链接", systemImage: "app")
                }
            } label: {
                // Icon only, YouTube Music's share chip: the share count is
                // not public there, and the row's five chips overflowed the
                // screen edge with the padded count (CI 02 captures showed
                // the chip's right edge clipped since it landed).
                Image(systemName: "arrowshape.turn.up.right.fill")
                    .padding(.horizontal, 14)
                    .frame(minWidth: 44, minHeight: 44)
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
                let name = newPlaylistName.trimmingCharacters(in: .whitespacesAndNewlines)
                if let playlistTrack, !name.isEmpty {
                    player.createPlaylist(named: name, item: playlistTrack)
                }
                newPlaylistName = ""
                playlistTrack = nil
            }
            Button("取消", role: .cancel) {
                newPlaylistName = ""
                playlistTrack = nil
            }
        } message: {
            Text("将当前曲目加入新歌单")
        }
    }

    private var playbackControls: some View {
        VStack(spacing: 2) {
            ScrubSlider(model: player, showsTimeLabels: true)
                .padding(.horizontal, PlayerStyle.sidePadding)
            // feat 107 弹幕高能条: B站 progress bar's density miniature,
            // gated on the persisted toggle — the bucket computation only
            // runs when the archive is non-empty and the duration is
            // finite, so tracks without danmaku never pay for it.
            if player.danmakuHeatOn {
                DanmakuHeatStrip(buckets: DanmakuHeat.buckets(danmaku: player.danmaku,
                                                              duration: player.duration))
                    .padding(.horizontal, PlayerStyle.sidePadding)
            }
            HStack(spacing: 0) {
                controlButton("shuffle", label: "随机播放", active: player.isShuffle) { player.toggleShuffle() }
                    .accessibilityValue(player.isShuffle ? "开启" : "关闭")
                controlButton("backward.end.fill", label: "上一首") { Task { await player.skipBackward() } }
                Spacer(minLength: 4)
                PlaybackToggleButton(model: player, size: 76, iconSize: 32,
                                     tint: PlayerStyle.background, background: .white)
                Spacer(minLength: 4)
                controlButton("forward.end.fill", label: "下一首", active: player.canSkipForward) {
                    Task { await player.skipForward() }
                }
                .disabled(!player.canSkipForward)
                controlButton(player.repeatMode == .one ? "repeat.1" : "repeat", label: "循环播放", active: player.repeatMode != .off) { player.cycleRepeatMode() }
                    .accessibilityValue(player.repeatMode == .one ? "单曲循环" : (player.repeatMode == .all ? "列表循环" : "关闭"))
            }
            .frame(maxWidth: 400)
            .padding(.horizontal, 12)
        }
    }

    private func controlButton(_ symbol: String, label: String, active: Bool = true, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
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

/// feat 115 键盘快捷键: the hidden key-forwarding proxy for the iPad
/// hardware keyboard (YTM web's shortcut row). Every action is one
/// zero-size button carrying a keyboardShortcut — the keys fire from
/// anywhere in the window while the buttons themselves render nothing
/// and stay out of accessibility. Resolution is core's (KeyboardRoute),
/// the model routes; this proxy only translates key presses.
private struct KeyboardProxy: View {
    let player: MusicPlayerModel

    var body: some View {
        Group {
            proxy(" ", action: .playPause)
            proxy("k", action: .playPause)
            proxy("j", action: .seekBack)
            proxy("l", action: .seekForward)
            proxy("j", modifiers: .shift, action: .skipPrevious)
            proxy("l", modifiers: .shift, action: .skipNext)
            proxy("r", action: .toggleRepeat)
            proxy("s", action: .toggleShuffle)
            proxy("q", action: .toggleQueue)
        }
        .accessibilityHidden(true)
    }

    private func proxy(_ key: Character, modifiers: EventModifiers = [], action: KeyboardAction) -> some View {
        Button {
            player.handleKeyboard(action)
        } label: { EmptyView() }
        .keyboardShortcut(KeyEquivalent(key), modifiers: modifiers)
        .opacity(0)
        .frame(width: 0, height: 0)
        .allowsHitTesting(false)
    }
}

/// feat 117 分栏侧栏: the regular-width navigation column (YTM web's
/// left sidebar). Rows are the same tab list the bottom bar shows
/// (SplitSidebar.items) in the same order; selection writes the same
/// selectedTab the tab bar's binding writes, so the smoke harness and
/// quick actions keep driving identical state. Chrome colors are
/// absolute (PlayerStyle parity) — no tint-relative styles inside a
/// Button (hierarchy-foreground lesson).
private struct SplitSidebarColumn: View {
    let player: MusicPlayerModel

    private let accent = Color(red: 0.80, green: 0.11, blue: 0.15)

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(SplitSidebar.items, id: \.tab) { item in
                let isSelected = player.selectedTab == item.tab
                Button {
                    player.selectedTab = item.tab
                } label: {
                    Label(item.title, systemImage: item.icon)
                        .font(.system(size: 16, weight: isSelected ? .semibold : .regular))
                        .foregroundStyle(isSelected ? accent : Color(uiColor: .label))
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .padding(.horizontal, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(isSelected ? accent.opacity(0.12) : Color.clear)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title)
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 16)
        .padding(.horizontal, 10)
        .frame(width: 220, alignment: .topLeading)
    }
}
