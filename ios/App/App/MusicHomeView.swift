import SwiftUI
import UIKit
import AVKit

struct MusicHomeView: View {
    private enum PlayerCover: String, Identifiable {
        case video

        var id: String { rawValue }
    }

    @Environment(MusicPlayerModel.self) var player
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsTrackDetails = false
    @State private var playerCover: PlayerCover?
    @State private var isInlineVideoDetached = false

    private enum PanelDrag {
        case ignored
        case vertical(CGFloat)
    }

    @GestureState(resetTransaction: Transaction(animation: .snappy))
    private var panelDrag: PanelDrag? = nil

    private var usesSidebar: Bool {
        horizontalSizeClass == .regular && verticalSizeClass != .compact
    }

    private var miniPlayer: some View {
        MiniPlayerBar(openPlayer: openPlayer)
            .simultaneousGesture(panelSwipe(expanding: true))
    }

    func openPlayer() { setPlayerExpanded(true) }
    func closePlayer() { setPlayerExpanded(false) }

    private func setPlayerExpanded(_ expanded: Bool) {
        guard player.isPlayerPresented != expanded else { return }
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .snappy) {
            player.isPlayerPresented = expanded
        }
    }

    /// Only the mini bar and player header own this gesture. A global
    /// coordinate space keeps the moving header from chasing its own offset.
    private func panelSwipe(expanding: Bool) -> some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .global)
            .updating($panelDrag) { value, drag, transaction in
                if case .ignored = drag { return }
                let delta = value.translation
                if drag == nil && (abs(delta.width) >= abs(delta.height) || (delta.height < 0) != expanding) {
                    drag = .ignored
                    return
                }
                transaction.animation = nil
                drag = .vertical(expanding ? min(0, delta.height) : max(0, delta.height))
            }
            .onEnded { value in
                guard case .vertical = panelDrag, player.isPlayerPresented != expanding else { return }
                let direction: CGFloat = expanding ? -1 : 1
                let distance = direction * value.translation.height
                let speed = direction * value.velocity.height
                guard distance > abs(value.translation.width), speed > -250,
                      distance >= 60 || (distance >= 16 && speed > 250) else { return }
                setPlayerExpanded(expanding)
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
        .safeAreaInset(edge: .bottom) { miniPlayer }
    }

    var body: some View {
        @Bindable var player = player
        ZStack {
            if usesSidebar {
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
                        .safeAreaInset(edge: .bottom) { miniPlayer }
                        .tag(MusicTab.home)
                        .tabItem { Label("首页", systemImage: "house.fill") }

                    MusicSearchView()
                        .safeAreaInset(edge: .bottom) { miniPlayer }
                        .tag(MusicTab.search)
                        .tabItem { Label("搜索", systemImage: "magnifyingglass") }

                    LibraryView()
                        .safeAreaInset(edge: .bottom) { miniPlayer }
                        .tag(MusicTab.library)
                        .tabItem { Label("曲库", systemImage: "bookmark") }
                }
                .allowsHitTesting(!player.isPlayerPresented)
                .accessibilityHidden(player.isPlayerPresented)
            }

            playerSurface
                .allowsHitTesting(player.isPlayerPresented)
                .accessibilityHidden(!player.isPlayerPresented)
                .zIndex(1)
        }
        // feat 115 键盘快捷键: 硬件键盘的隐藏代理挂根层——按键在窗口
        // 任何位置生效,与页面无关,零像素零可达性干扰。
        .overlay { KeyboardProxy(player: player) }
        .overlay(alignment: .bottom) {
            if player.presentedSheet == nil { PlayerToast().padding(.bottom, 90) }
        }
        .sheet(item: $player.presentedSheet) { sheet in
            sheetContent(sheet)
                .overlay(alignment: .bottom) {
                    if sheet.id != PlayerSheet.queue.id || player.queueUndoOffer == nil {
                        PlayerToast().padding(.bottom, 12)
                    }
                }
                .environment(player)
        }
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
        .sheet(isPresented: $player.isFavTargetPickerPresented) {
            BiliFavTargetSheet()
        }
        .fullScreenCover(item: $playerCover, onDismiss: { isInlineVideoDetached = false }) { cover in
            switch cover {
            case .video:
                VideoFullscreenView(model: player, onClose: { playerCover = nil })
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
        .modifier(SmokeFireGates(player: player, onStart: { startSmokeHarness(model: player) }))
        #endif
    }

    @ViewBuilder
    private func sheetContent(_ sheet: PlayerSheet) -> some View {
        switch sheet {
        case .queue: QueueView()
        case .lyrics: LyricsView()
        case .related: RelatedSongsView()
        case .cache: CacheView()
        case .recap: RecapSheet()
        case .diagnostics: NerdStatsSheet()
        case .preferences: PlayerPreferencesView()
        case .account: AccountView()
        case .about: AboutSheet()
        case .history: HistoryPage()
        case .liked: SavedTracksPage()
        case .favoritesImport: FavImportPage()
        case .artists: LibraryArtistsPage()
        case .albums: LibraryAlbumsPage()
        case .stats: LibraryStatsPage()
        case .followings: FollowedArtistsPage()
        case .blockedArtists: BlockedArtistsPage()
        case .aliases: AliasesPage()
        case .favSyncs: FavSyncsPage()
        #if DEBUG
        case .fixturePlaylist:
            NavigationStack {
                PlaylistDetailView(name: player.harnessPlaylistDetailName)
            }
        case .playlistsPage:
            NavigationStack {
                PlaylistsView()
            }
        #endif
        case let .artist(name): ArtistDetailView(name: name)
        case let .album(name): AlbumDetailView(name: name)
        case let .playlist(name): playerDetailSheet { PlaylistDetailView(name: name) }
        case let .spaceVideos(name, mid): playerDetailSheet {
            // feat 200 详情卡 UP 主直达路由(feat 106 smoke 面共用):
            // knownMID 非零免 resolve 网络腿, nil 走名字解析兜底。
            SpaceVideosView(artistName: name, knownMID: mid)
        }
        case let .season(season): playerDetailSheet { SeasonDetailView(season: season) }
        case let .pages(data): playerDetailSheet { PagesDetailView(sheet: data) }
        case let .comments(bvid): CommentsView(bvid: bvid, onSeekStamp: { seconds in
            // feat 187 评论区时间戳跳转:点戳收 sheet 后跳到该秒。
            player.seek(to: Double(seconds))
        }, initialFavoritesMode: player.harnessCommentsFavoritesMode, favorites: player.favoriteComments, onToggleFavorite: { comment in
            // feat 192 收藏评论:行级长按走 model 的快照 toggle,书签态
            // 与收藏页签同读一份 mirror。
            player.toggleFavoriteComment(comment, bvid: bvid)
        }, onReport: { comment, reason in
            // feat 193 举报评论:挑理由上抛 model 转接 BiliDirect,三态
            // 人话文案回 sheet 级回执行。
            await player.reportComment(comment, bvid: bvid, reason: reason)
        })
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
            let expanded = player.isPlayerPresented
            let offset = panelOffset(height: proxy.size.height + proxy.safeAreaInsets.bottom)
            if expanded || offset < 0 {
                Group {
                    if usesSidebar && proxy.size.width >= 720 {
                        HStack(spacing: 0) {
                            GeometryReader { column in playerColumn(proxy: column, showsQueuePane: true) }
                            PlayerQueuePane()
                                .frame(width: 340)
                        }
                    } else {
                        playerColumn(proxy: proxy, showsQueuePane: false)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(PlayerStyle.background.ignoresSafeArea())
                .offset(y: expanded ? max(0, offset) : proxy.size.height + proxy.safeAreaInsets.bottom + offset)
                .transition(reduceMotion ? .opacity : .move(edge: .bottom))
            }
        }
    }

    private func panelOffset(height: CGFloat) -> CGFloat {
        guard !reduceMotion, case .vertical(let distance) = panelDrag else { return 0 }
        return min(max(distance, -height), height)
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
        .contentShape(Rectangle())
        .simultaneousGesture(panelSwipe(expanding: false))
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
                Menu {
                    ForEach(PlaybackSpeedPlan.tiers, id: \.self) { tier in
                        Button {
                            player.setUserSpeedTier(tier)
                        } label: {
                            if tier == player.userSpeedTier {
                                Label(PlaybackSpeedPlan.tierLabel(tier), systemImage: "checkmark")
                            } else {
                                Text(PlaybackSpeedPlan.tierLabel(tier))
                            }
                        }
                    }
                } label: {
                    Label("播放速度", systemImage: "speedometer")
                }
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
            // feat 265 静音 toggle: 左图标从被动指示升级为音量钮 (YouTube
            // Music 音量钮对应物)——字形走 volumeGlyph 纯函数 (slash 优
            // 先), 点击 toggleMute 真路径; 时态图标无色彩逻辑, 不落 tint
            // 解析陷阱 (264 shuffle 同款)。
            Button {
                player.toggleMute()
            } label: {
                Image(systemName: PlaybackState.volumeGlyph(volume: player.volume, isMuted: player.isMuted))
                    .font(.footnote)
                    .foregroundStyle(PlayerStyle.muted)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(player.isMuted ? "取消静音" : "静音")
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

    private func artwork(size: CGSize) -> some View {
        Group {
            if player.mode == .video {
                RemoteVideoView(player: isInlineVideoDetached ? nil : player.videoPlayer)
            } else {
                // Audio mode shows the video's own cover (the payload's
                // cover_url is the Bilibili archive thumbnail; hdslb serves it
                // without a Referer). A placeholder covers the load window.
                CachedArtwork(url: player.track.artworkURL) { image in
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
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay {
            ArtworkGestures(size: size, mode: player.mode)
                .id(player.trackSelection)
                .id(player.mode)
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
                    // feat 265: 字形真源迁纯函数——静音中 slash 优先于
                    // 音量相位 (87 既有 0 音量 slash 语义并入)。
                    Image(systemName: PlaybackState.volumeGlyph(volume: player.volume, isMuted: player.isMuted))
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

    private var titleBlock: some View {
        let track = player.track
        return VStack(alignment: .leading, spacing: 4) {
            // Title row carries YouTube Music's navigable chevron: the
            // arrow marks the song's album page one tap away.
            Button {
                player.presentedSheet = .album(player.track.album)
            } label: {
                HStack(spacing: 6) {
                    Text(player.displayName(for: player.track))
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

    /// feat 261 smoke 窗出入口：radio 行住在折叠态 DisclosureGroup 里，
    /// 尾窗截图前要把详情面展开。showsTrackDetails 是本文件 @State，
    /// smoke 扩展（另一文件）够不着 private——此 internal 方法是唯一
    /// 出入口（同族先例：model 侧 harnessShowSampleHead）。
    func harnessExpandTrackDetails(_ expanded: Bool) {
        showsTrackDetails = expanded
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
            // 接续播放运行态（YTM "Playing from" 的对应物）：radio on 时多
            // 一行来源指示，右侧 xmark 一键关接续——setRadio(on: false)
            // 状态层早就在（1810 行），此前 UI 零显示、开关无处可按。
            if player.isRadioOn {
                HStack(spacing: 4) {
                    Image(systemName: "dot.radiowaves.left.and.right")
                        .font(.caption2)
                        .foregroundStyle(PlayerStyle.muted)
                    // feat 261: the row names its source once a seed was
                    // recorded; nil keeps the pre-261 bare caption.
                    Text(PlaybackState.radioSourceCaption(seedTitle: player.radioSeedTitle) ?? "接续播放中")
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
                            Text("关闭")
                                .font(.caption)
                        }
                        .foregroundStyle(PlayerStyle.muted)
                    }
                }
            }
            // feat 262: 队列来源行——非电台态时点名队列来源 (YTM "Playing
            // from" 的第二张脸); origin nil/空白整行不渲染, 不编造。
            else if let caption = PlaybackState.queueOriginCaption(origin: player.queueOrigin) {
                HStack(spacing: 4) {
                    Image(systemName: "music.note.list")
                        .font(.caption2)
                        .foregroundStyle(PlayerStyle.muted)
                    Text(caption)
                        .font(.caption)
                        .foregroundStyle(PlayerStyle.muted)
                        .lineLimit(1)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, PlayerStyle.sidePadding)
    }

    // Landscape keeps the media outside the scroll view, so its vertical
    // brightness and volume gestures never compete with scrolling details.
    private func playerControls(artworkSize: CGSize?) -> some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 14) {
                    if let artworkSize { artwork(size: artworkSize) }
                    titleBlock
                    DisclosureGroup("曲目信息与播放设置", isExpanded: $showsTrackDetails) {
                        trackDetails
                    }
                    .font(.subheadline)
                    .tint(PlayerStyle.muted)
                    .foregroundStyle(PlayerStyle.muted)
                    .padding(.horizontal, PlayerStyle.sidePadding)
                    #if DEBUG
                    .onAppear { TestHarness.detailOwnerTrigger = { openOwnerSpace() } }
                        .onDisappear { TestHarness.detailOwnerTrigger = nil }
                    #endif
                    #if DEBUG
                    Text(player.diagnostics)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.45))
                        .padding(.horizontal, PlayerStyle.sidePadding)
                    #endif
                }
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
                .padding(.vertical, artworkSize == nil ? 6 : 12)
            }
            .scrollIndicators(.hidden)
            .scrollDisabled(artworkSize != nil && (player.isBrightnessAdjusting || player.isVolumeAdjusting))
            if player.isResolveFailed {
                Text(player.track.isLocal ? "无法打开本地音频文件" : "无法连接播放源")
                    .font(.footnote)
                    .foregroundStyle(PlayerStyle.muted)
            }
            actionRow
                .fixedSize(horizontal: false, vertical: true)
            playbackControls(compact: artworkSize == nil)
        }
    }

    private func playerColumn(proxy: GeometryProxy, showsQueuePane: Bool) -> some View {
        let bvid = player.track.bvid
        return VStack(spacing: 0) {
            topBar
            if verticalSizeClass == .compact && proxy.size.width >= 560 {
                HStack(spacing: 0) {
                    VStack(spacing: 0) {
                        GeometryReader { stage in
                            let ratio: CGFloat = player.mode == .video ? 16.0 / 9.0 : 1
                            let width = min(stage.size.width, stage.size.height * ratio)
                            artwork(size: CGSize(width: width, height: width / ratio))
                                .position(x: stage.size.width / 2, y: stage.size.height / 2)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        playerBottomActions(showsQueuePeek: true)
                    }
                    .frame(width: proxy.size.width / 2)
                    playerControls(artworkSize: nil)
                }
            } else {
                let side = max(1, min(proxy.size.width - 48, proxy.size.height - 278, 420))
                playerControls(artworkSize: CGSize(width: side, height: side))
                playerBottomActions(showsQueuePeek: !showsQueuePane)
            }
        }
        .task(id: player.isPlayerPresented ? bvid : nil) {
            guard player.isPlayerPresented else { return }
            await player.loadPlayingArchive(bvid: bvid)
        }
        .background { trackBackdrop }
    }

    // feat 200 单一真源:详情卡 UP 主名按钮与 harness 触发器共用。mid 已知
    // 直入 .spaceVideos 免解析免网络腿;detail 未到(解码前)静默不动。
    private func openOwnerSpace() {
        if let d = player.playingArchive?.detail {
            player.presentedSheet = .spaceVideos(d.ownerName, d.ownerMid)
        }
    }

    // feat 208 贡献者行直开:mid 已在行里,免查详情;行门卫侧已保证
    // 名字非空、mid 非零。
    private func openOwnerSpace(mid: UInt64, name: String) {
        player.presentedSheet = .spaceVideos(name, mid)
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
                    // 171 蜂窝独立音质档 (YTM's "Audio quality on mobile
                    // networks"): a cellular tier only bites on expensive
                    // links; unset follows the Wi-Fi pick above.
                    Section("蜂窝网络音质") {
                        ForEach(player.audioTiers, id: \.id) { tier in
                            Button {
                                player.setCellularQuality(tier.id)
                            } label: {
                                let name = BilibiliStreamResolver.audioLabel(for: tier.id) ?? "\(tier.id)"
                                if tier.id == player.preferredCellularQuality {
                                    Label(name, systemImage: "checkmark")
                                } else {
                                    Text(name)
                                }
                            }
                        }
                        Button {
                            player.setCellularQuality(nil)
                        } label: {
                            if player.preferredCellularQuality == nil {
                                Label("跟随 Wi-Fi 档", systemImage: "checkmark")
                            } else {
                                Text("跟随 Wi-Fi 档")
                            }
                        }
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
            Button {
                player.presentedSheet = .related
            } label: {
                Label("相关", systemImage: "sparkles.rectangle.stack")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .frame(minWidth: 70, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("相关歌曲")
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
                        Text(player.displayName(for: item))
                            .lineLimit(1)
                    }
                    if player.isSleepTimerArmed {
                        TimelineView(.periodic(from: .now, by: 1)) { context in
                            let caption = PlaybackState.sleepArmedCaption(
                                deadline: player.sleepDeadline,
                                stopAfterTrack: player.isStopAfterTrackArmed,
                                now: context.date)
                            HStack(spacing: 4) {
                                Image(systemName: "moon.zzz")
                                    .accessibilityLabel("睡眠定时器已开启" + (caption.map { " " + $0 } ?? ""))
                                Text(caption ?? "")
                            }
                        }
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
                            CachedArtwork(url: pic) { image in
                                image.resizable().scaledToFill()
                            } placeholder: {
                                Rectangle().fill(Color.white.opacity(0.12))
                            }
                            .frame(width: 48, height: 48)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            // feat 200 UP 主直达:名字本身可点,直开该 UP
                            // 的空间页 sheet(播放器 overlay 无导航栈,sheet
                            // 是本上下文的空间页路由);mid 已知直入免解析。
                            Button {
                                openOwnerSpace()
                            } label: {
                                Text(detail.ownerName)
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .underline()
                                    .lineLimit(1)
                            }
                            .buttonStyle(.plain)
                            .disabled(detail.ownerName.isEmpty)
                            .accessibilityLabel("打开 UP 主 \(detail.ownerName) 的空间")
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
                    // feat 208 联合投稿贡献者：对齐 YouTube Music 播放页的
                    // credits 区。联合视频列 staff（每行标角色），单主视频
                    // 回退 owner 一行「UP主」；行可点直开对应 UP 主的空间
                    // 页 sheet，无 owner mid 的降级腿净零不显示。
                    let credits = BiliVideoDetail.creditsRows(detail: detail)
                    if !credits.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("贡献者")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(PlayerStyle.muted)
                            ForEach(credits, id: \.mid) { row in
                                Button {
                                    openOwnerSpace(mid: row.mid, name: row.name)
                                } label: {
                                    HStack(spacing: 8) {
                                        Text(row.name)
                                            .font(.footnote.weight(.semibold))
                                            .foregroundStyle(.white)
                                            .underline()
                                        Text(row.role)
                                            .font(.caption2)
                                            .foregroundStyle(PlayerStyle.muted)
                                    }
                                    .lineLimit(1)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("打开 UP 主 \(row.name) 的空间")
                            }
                        }
                        .onAppear {
                            // feat 208 harness 武装：贡献者区在详情卡上常驻，
                            // 触发器挂区块自身，闭包直进首行同一真源
                            // openOwnerSpace(mid:name:)（200 同构）。
                            if let first = credits.first {
                                TestHarness.staffCreditsTrigger = {
                                    openOwnerSpace(mid: first.mid, name: first.name)
                                }
                            }
                        }
                        .onDisappear { TestHarness.staffCreditsTrigger = nil }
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

    #endif

    private var actionRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                // Like chip, YouTube Music's thumb: toggles and persists
                // locally.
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
                }
            .background(PlayerStyle.surface, in: Capsule())
            if !player.track.isLocal {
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
                Button {
                    Haptics.tap()
                    player.favToBilibili(bvid: player.track.bvid)
                } label: {
                    Image(systemName: "star.fill")
                        .foregroundStyle(player.isFavToBilibili ? Color.yellow : Color.white)
                        .padding(.horizontal, 14)
                        .frame(minWidth: 44, minHeight: 44)
                        .background(PlayerStyle.surface, in: Capsule())
                }
                .accessibilityLabel(player.isFavToBilibili ? "已收进 B 站收藏夹" : "收进 B 站收藏夹")
            }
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
                if !player.track.isLocal {
                    Button("收进指定收藏夹…") {
                        player.loadFavFolders()
                        player.pendingFavTargetBvid = player.track.bvid
                        player.isFavTargetPickerPresented = true
                    }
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
            if !player.track.isLocal {
                TrackShareLink()
            }
            }
            .padding(.horizontal, PlayerStyle.sidePadding)
        }
        .font(.callout.weight(.semibold))
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func playbackControls(compact: Bool) -> some View {
        VStack(spacing: 2) {
            // feat 258 可见跳秒 (YTM 的 on-screen skip face): 夹持进度条
            // 两侧, 接线既有 seekRelative——锁屏/耳机 skip command、视频
            // 封面双击、iPad 键盘、滑杆 accessibility 四条不可见面同源。
            // 无时长面置灰, seekRelative 内部 duration guard 同门。
            HStack(spacing: 4) {
                controlButton("gobackward.10", label: "快退 10 秒", active: player.duration > 0, iconSize: 18) { player.seekRelative(-10) }
                    .disabled(player.duration == 0)
                ScrubSlider(model: player)
                controlButton("goforward.10", label: "快进 10 秒", active: player.duration > 0, iconSize: 18) { player.seekRelative(10) }
                    .disabled(player.duration == 0)
            }
            .padding(.horizontal, PlayerStyle.sidePadding)
            HStack(spacing: 0) {
                controlButton("shuffle", label: "随机播放", active: player.isShuffle) { player.toggleShuffle() }
                    .accessibilityValue(player.isShuffle ? "开启" : "关闭")
                controlButton("backward.end.fill", label: "上一首") { Task { await player.skipBackward() } }
                Spacer(minLength: 4)
                PlaybackToggleButton(model: player, size: compact ? 56 : 76, iconSize: compact ? 24 : 32,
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

    private func controlButton(_ symbol: String, label: String, active: Bool = true, iconSize: CGFloat = 22, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: iconSize, weight: .medium))
                .foregroundStyle(active ? Color.white : Color.white.opacity(0.42))
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel(label)
    }
}

/// The song card, the bare bilibili link and the timestamped share were
/// removed with the share-card chain; only the in-app deep link remains.
private struct TrackShareLink: View {
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        ShareLink(item: AppDeepLink.track(player.track.bvid)) {
            Image(systemName: "arrowshape.turn.up.right.fill")
                .padding(.horizontal, 14)
                .frame(minWidth: 44, minHeight: 44)
                .background(PlayerStyle.surface, in: Capsule())
        }
        .accessibilityLabel("分享")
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

/// Smoke 火种消费门 (211/221/222/224/226-236 同门): 根层 onChange
/// 链抽进独立 modifier——root body 的 postfix 链到 236 已 15+ 级,
/// 编译器整链联合类型检查超时 (a64bb0e 红链 97:25), 抽出后链长
/// 归位、门语义不变。DEBUG 限定。
#if DEBUG
struct SmokeFireGates: ViewModifier {
    let player: MusicPlayerModel
    let onStart: () -> Void

    func body(content: Content) -> some View {
        lateGates(earlyGates(content))
            .task { onStart() }
    }

    /// 前 8 门 (歌词显隐 + 221 智能下载/222 通知/224 孤儿/226 CSV/227
    /// 热力/228 趋势/229 周几)——237 红链 49735600696: 16 门仍挤一个
    /// body 整链联合检查超时 (a64bb0e 抽 modifier 只是挪悬崖, 门数照
    /// 涨), 拆两函数让编译器逐函数各自出预算。
    private func earlyGates<V: View>(_ content: V) -> some View {
        content
            .onChange(of: player.isLyricsPresented) { _, up in
                print("HARNESS onChange lyrics: \(up)"); fflush(stdout)
            }
            .onChange(of: player.harnessSmartFire) { _, fire in
                // 221 火种同门:「like:bvid」消费走 toggleLike 真路径 (曲库行
                // 点赞同门, 智能下载腿由 toggleLike 内部点亮→Out 回写计划行
                // 数), 「toggle」消费走开关绑定同门 (didSet 持久化→Out 回写
                // on/off)。挂根层——两腿真路径分属曲库行与设置开关, 探针不
                // 开页也能命中。Fired 回显后同刻清空防重复。
                guard !fire.isEmpty else { return }
                player.harnessSmartFired = fire
                if fire == "toggle" {
                    player.isSmartDownloadsOn.toggle()
                } else if fire.hasPrefix("like:") {
                    player.toggleLike(bvid: String(fire.dropFirst("like:".count)))
                }
                player.harnessSmartFire = ""
            }
            .onChange(of: player.harnessNotifyFire) { _, fire in
                // 222 火种同门:「finished:total[:title]」消费走 notifyDownload 真
                // 路径 (批下载收尾同门: downloadNotifyBody 纯函数出文案→Out 回写
                // posted:body→DownloadNotifier post)。挂根层——通知面无页可开,
                // 探针不开页也能命中。Fired 回显后同刻清空。
                guard !fire.isEmpty else { return }
                player.harnessNotifyFired = fire
                player.consumeHarnessNotifyFire(fire)
                player.harnessNotifyFire = ""
            }
            .onChange(of: player.harnessOrphanFire) { _, fire in
                // 224 火种同门:「orphans」→ refresh 后按 cacheOrphanBvids 计数
                // 写 Out=orphans:N (检测真源),「clean」走 cleanOrphanCache 真路
                // 径 (CacheView 菜单清理项同门) 写 Out=cleaned:N。挂根层——清理
                // 面无页可开, 探针不开页也能命中。Fired 回显后同刻清空。
                guard !fire.isEmpty else { return }
                player.harnessOrphanFired = fire
                player.refreshCacheStats()
                if fire == "clean" {
                    player.harnessOrphanOut = "cleaned:\(player.cleanOrphanCache())"
                } else {
                    player.harnessOrphanOut = "orphans:\(player.cacheOrphanBvids.count)"
                }
                player.harnessOrphanFire = ""
            }
            .onChange(of: player.harnessCSVFire) { _, fire in
                // 226 火种同门:「csvplain」/「csvesc」对 statsCSVText 真源
                // 逐字 contains 写 Out=plain:N/esc:N。挂根层——统计页导出面
                // 无页可开, 探针不开页也能命中。Fired 回显后同刻清空防重复。
                guard !fire.isEmpty else { return }
                player.harnessCSVFired = fire
                player.harnessCSVOut = player.harnessCSVOutcome(fire)
                player.harnessCSVFire = ""
            }
            .onChange(of: player.harnessHeatmapFire) { _, fire in
                // 227 火种同门:「heathot」/「heatone」对 listenStatsHourBins
                // 真源判非零格数与计数, 写 Out=hh:格:枚。挂根层——统计页面
                // 无页可开, 探针不开页也能命中 (226 同门)。Fired 回显后同刻
                // 清空防重复 (211 火种同门)。
                guard !fire.isEmpty else { return }
                player.harnessHeatmapFired = fire
                player.harnessHeatmapOut = player.harnessHeatmapOutcome(fire)
                player.harnessHeatmapFire = ""
            }
            .onChange(of: player.harnessTrendFire) { _, fire in
                // 228 火种同门:「trendhot」/「trendone」对 listenStatsDayTrend
                // 与 listenStatsStreakDays 真源判形状, 写 Out=dd:格:枚:连。
                // 挂根层——统计页面无页可开, 探针不开页也能命中 (226/227
                // 同门)。Fired 回显后同刻清空防重复 (211 火种同门)。
                guard !fire.isEmpty else { return }
                player.harnessTrendFired = fire
                player.harnessTrendOut = player.harnessTrendOutcome(fire)
                player.harnessTrendFire = ""
            }
            .onChange(of: player.harnessWeekdayFire) { _, fire in
                // 229 火种同门:「weekdayhot」/「weekdayone」对
                // listenStatsWeekdayBins 真源判形状, 写 Out=wd:格:枚。
                // 挂根层——统计页面无页可开, 探针不开页也能命中 (226/227/
                // 228 同门)。Fired 回显后同刻清空防重复 (211 火种同门)。
                guard !fire.isEmpty else { return }
                player.harnessWeekdayFired = fire
                player.harnessWeekdayOut = player.harnessWeekdayOutcome(fire)
                player.harnessWeekdayFire = ""
            }
    }

    /// 后 9 门 (230 月份 + 231-238 纪录/概览/首听/专辑/计数/末听/空窗/
    /// 连听)——与 earlyGates 同拆同据 (237 红链整链超时)。入参泛型
    /// V: View 而非 Content: 二段链 lateGates(earlyGates(content)) 里
    /// earlyGates 已返回 some View, Content 型只会拒收 (49738554807)。
    private func lateGates<V: View>(_ content: V) -> some View {
        content
            .onChange(of: player.harnessMonthFire) { _, fire in
                // 230 火种同门:「monthhot」/「monthone」对
                // listenStatsMonthBins 真源判形状, 写 Out=mm:格:枚。
                // 挂根层——统计页面无页可开, 探针不开页也能命中 (226/227/
                // 228/229 同门)。Fired 回显后同刻清空防重复 (211 火种同门)。
                guard !fire.isEmpty else { return }
                player.harnessMonthFired = fire
                player.harnessMonthOut = player.harnessMonthOutcome(fire)
                player.harnessMonthFire = ""
            }
            .onChange(of: player.harnessRecordsFire) { _, fire in
                // 231 火种同门:「recordshot」/「recordone」对
                // listenStatsBusiestDay/BusiestMonth 双真源判形状, 写
                // Out=rr:日枚:月枚。挂根层——探针不开页也能命中 (211/226/
                // 227/228/229/230 同门)。Fired 回显后同刻清空防重复。
                guard !fire.isEmpty else { return }
                player.harnessRecordsFired = fire
                player.harnessRecordsOut = player.harnessRecordsOutcome(fire)
                player.harnessRecordsFire = ""
            }
            .onChange(of: player.harnessOverviewFire) { _, fire in
                // 232 火种同门:「ovshot」/「ovone」对 listenStatsListeningDays/
                // UniqueTracks/DailyAverage 三真源判形状, 写 Out=ov:跨:种:均。
                // 挂根层——探针不开页也能命中 (211/226/227/228/229/230/231
                // 同门)。Fired 回显后同刻清空防重复。
                guard !fire.isEmpty else { return }
                player.harnessOverviewFired = fire
                player.harnessOverviewOut = player.harnessOverviewOutcome(fire)
                player.harnessOverviewFire = ""
            }
            .onChange(of: player.harnessFirstListenFire) { _, fire in
                // 233 火种同门:「flshot」/「flone」对 listenStatsFirstListen
                // 真源判形状, 写 Out=fl:跨天数。挂根层——探针不开页也能命中
                // (211/226/227/228/229/230/231/232 同门)。Fired 回显后同刻清
                // 空防重复。
                guard !fire.isEmpty else { return }
                player.harnessFirstListenFired = fire
                player.harnessFirstListenOut = player.harnessFirstListenOutcome(fire)
                player.harnessFirstListenFire = ""
            }
            .onChange(of: player.harnessAlbumsFire) { _, fire in
                // 234 火种同门:「abshot」/「abone」对 listenStatsAlbums 真源
                // 判形状, 写 Out=ab:张:顶。挂根层——探针不开页也能命中
                // (211/226/227/228/229/230/231/232/233 同门)。Fired 回显后同
                // 刻清空防重复。
                guard !fire.isEmpty else { return }
                player.harnessAlbumsFired = fire
                player.harnessAlbumsOut = player.harnessAlbumsOutcome(fire)
                player.harnessAlbumsFire = ""
            }
            .onChange(of: player.harnessCountFire) { _, fire in
                // 235 火种同门:「cbshot」/「cbone」对 listenStatsCountBuckets
                // 真源判四格形状, 写 Out=cb:1次:2次:3-5:6+。挂根层——探针不开
                // 页也能命中 (211/226/…/234 同门)。Fired 回显后同刻清空防重复。
                guard !fire.isEmpty else { return }
                player.harnessCountFired = fire
                player.harnessCountOut = player.harnessCountOutcome(fire)
                player.harnessCountFire = ""
            }
            .onChange(of: player.harnessLastListenFire) { _, fire in
                // 236 火种同门:「llshot」/「llone」对 listenStatsLastListen
                // 真源判跨天数, 写 Out=ll:跨天数。挂根层——探针不开页也能命中
                // (211/226/…/235 同门)。Fired 回显后同刻清空防重复。
                guard !fire.isEmpty else { return }
                player.harnessLastListenFired = fire
                player.harnessLastListenOut = player.harnessLastListenOutcome(fire)
                player.harnessLastListenFire = ""
            }
            .onChange(of: player.harnessGapFire) { _, fire in
                // 237 火种同门:「gpshot」/「gpone」对 listenStatsLongestGap
                // 真源判空窗天数, 写 Out=gap:天数。挂 SmokeFireGates (89d819e
                // 教训: 新火种门一律落 modifier 不再挂 root body)。Fired 回
                // 显后同刻清空防重复。
                guard !fire.isEmpty else { return }
                player.harnessGapFired = fire
                player.harnessGapOut = player.harnessGapOutcome(fire)
                player.harnessGapFire = ""
            }
            .onChange(of: player.harnessStreakFire) { _, fire in
                // 238 火种同门:「stshot」/「stone」对 listenStatsLongestStreak
                // 真源判连听天数, 写 Out=streak:N。挂 SmokeFireGates lateGates
                // (89d819e 教训 + 49735600696: 门落 modifier 且拆半链)。
                // Fired 回显后同刻清空防重复。
                guard !fire.isEmpty else { return }
                player.harnessStreakFired = fire
                player.harnessStreakOut = player.harnessStreakOutcome(fire)
                player.harnessStreakFire = ""
            }
    }
}
#endif
