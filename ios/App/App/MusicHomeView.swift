import SwiftUI
import UIKit
import AVKit

struct MusicHomeView: View {
    enum PlayerCover: Identifiable {
        case video, artwork
        var id: Self { self }
    }

    @Environment(MusicPlayerModel.self) var player
    #if DEBUG
    @Environment(SearchHistory.self) var searchHistory
    @State var mainPicker = PlaylistPicker()
    @State var sheetPicker = PlaylistPicker()
    #endif
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State var playerCover: PlayerCover?
    struct FavoriteTarget: Identifiable {
        let id: String
    }
    @State var favoriteTarget: FavoriteTarget?
    @State private var isInlineVideoDetached = false
    @State private var searchFocused = false

    private enum PanelDrag {
        case ignored
        case vertical(CGFloat)
    }

    @GestureState(resetTransaction: Transaction(animation: .snappy))
    private var panelDrag: PanelDrag? = nil

    @GestureState(resetTransaction: Transaction(animation: .snappy(duration: 0.28)))
    private var queueDrag: PanelDrag? = nil

    var showsPlayerQueue: Bool {
        player.presentedSheet?.id == PlayerSheet.queue.id
    }

    private var panelIsOpen: Bool { showsPlayerQueue || player.isLyricsPresented }

    // The queue and lyrics share one surface, independent of modal presentation.
    private var modalSheet: Binding<PlayerSheet?> {
        Binding(get: { panelIsOpen ? nil : player.presentedSheet }, set: { sheet in
            if !panelIsOpen { player.presentedSheet = sheet }
        })
    }

    private var usesSidebar: Bool {
        horizontalSizeClass == .regular && verticalSizeClass != .compact
    }

    private var miniPlayer: some View {
        CompactPlayerBar(panel: false, openPlayer: openPlayer)
            .simultaneousGesture(panelSwipe(expanding: true))
    }

    func openPlayer() { setPlayerExpanded(true) }
    func closePlayer() { setPlayerExpanded(false) }

    private func setPlayerExpanded(_ expanded: Bool) {
        guard player.isPlayerPresented != expanded else { return }
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .snappy) {
            if !expanded && panelIsOpen { player.presentedSheet = nil }
            player.isPlayerPresented = expanded
        }
    }

    /// Global coordinates keep the moving surface from chasing its own offset.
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

    @ViewBuilder
    private func tabContent(_ tab: MusicTab) -> some View {
        switch tab {
        case .library: LibraryView()
        case .search: MusicSearchView(searchFocused: $searchFocused)
        }
    }

    var body: some View {
        @Bindable var player = player
        ZStack {
            if usesSidebar {
                HStack(spacing: 0) {
                    LibraryNavigation(player: player, rail: true)
                    tabContent(player.selectedTab)
                        .safeAreaInset(edge: .bottom, spacing: 0) { miniPlayer }
                }
                .allowsHitTesting(!player.isPlayerPresented && !panelIsOpen)
                .accessibilityHidden(player.isPlayerPresented || panelIsOpen)
            } else {
                TabView(selection: $player.selectedTab) {
                    ForEach(SplitSidebar.items, id: \.tab) { item in
                        tabContent(item.tab)
                            .tag(item.tab)
                            .tabItem { Label(item.title, systemImage: item.icon) }
                            .toolbar(.hidden, for: .tabBar)
                    }
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if player.selectedTab != .search || !searchFocused {
                        VStack(spacing: 0) {
                            miniPlayer
                            LibraryNavigation(player: player, rail: false)
                        }
                        .frame(maxWidth: 540)
                    }
                }
                .allowsHitTesting(!player.isPlayerPresented && !panelIsOpen)
                .accessibilityHidden(player.isPlayerPresented || panelIsOpen)
            }

            playerSurface
                .allowsHitTesting(player.isPlayerPresented || panelIsOpen)
                .accessibilityHidden(!player.isPlayerPresented && !panelIsOpen)
                .zIndex(1)
        }
        // feat 115 键盘快捷键: 硬件键盘的隐藏代理挂根层——按键在窗口
        // 任何位置生效,与页面无关,零像素零可达性干扰。
        .overlay { KeyboardProxy(player: player) }
        .overlay(alignment: .bottom) {
            if player.presentedSheet == nil { PlayerToast().padding(.bottom, player.isPlayerPresented || usesSidebar ? 90 : 138) }
        }
        #if DEBUG
        .playlistPickerHost(mainPicker)
        #endif
        .sheet(item: modalSheet, onDismiss: {
            #if DEBUG
            sheetPicker.request = nil
            #endif
        }) { sheet in
            sheetContent(sheet)
                #if DEBUG
                .playlistPickerHost(sheetPicker)
                #endif
                .overlay(alignment: .bottom) {
                    PlayerToast().padding(.bottom, 12)
                }
                .environment(player)
        }
        .sheet(item: $favoriteTarget) { target in
            FavFoldersPage(title: "收进指定收藏夹") { folder in
                player.favToBilibili(bvid: target.id, folderID: folder.id, folderTitle: folder.title)
                #if DEBUG
                if player.harnessFavTargetFolders != nil {
                    player.harnessFavTargetFired = "\(folder.id)|\(folder.title)|\(target.id)"
                }
                #endif
            }
        }
        .fullScreenCover(item: $playerCover, onDismiss: { isInlineVideoDetached = false }) { cover in
            switch cover {
            case .video:
                VideoFullscreenView(model: player)
            case .artwork:
                CoverZoomViewer()
            }
        }
        .onChange(of: player.mode) { _, _ in playerCover = nil }
        .task(id: scenePhase == .active ? player.videoPreloadID : nil) {
            await player.updateVideoPreload(scenePhase == .active ? player.videoPreloadID : nil)
        }
        #if DEBUG
        .modifier(SmokeFireGates(player: player, onStart: { startSmokeHarness(model: player) }))
        #endif
    }

    @ViewBuilder
    private func sheetContent(_ sheet: PlayerSheet) -> some View {
        switch sheet {
        case .queue, .lyrics: EmptyView() // Handled in playerSurface.
        case .trackInfo: trackInfoSheet
        case .cache: CacheView()
        case .diagnostics: NerdStatsSheet()
        case .preferences: PlayerPreferencesView()
        case .account: AccountView()
        case .history: HistoryPage()
        case .liked: SavedTracksPage()
        case .favorites: FavFoldersPage(title: "收藏")
        case .stats: LibraryStatsPage()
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
        case let .playlist(name): playerDetailSheet { PlaylistDetailView(name: name) }
        case let .season(season): NavigationStack { SeasonDetailView(season: season) }
        case let .pages(data): playerDetailSheet { PagesDetailView(sheet: data) }
        case let .comments(bvid): CommentsView(bvid: bvid, onSeekStamp: { seconds in
            // feat 187 评论区时间戳跳转:点戳收 sheet 后跳到该秒。
            player.seek(to: Double(seconds))
        }, onReport: { comment, reason in
            // feat 193 举报评论:挑理由上抛 model 转接 BiliDirect,三态
            // 人话文案回 sheet 级回执行。
            await player.reportComment(comment, bvid: bvid, reason: reason)
        }, onLoadLoginMid: {
            // feat 333 删除自己的评论:登录 mid 走 client 会话缓存(命中
            // 零网络),取不到(未登录/风控)回 nil=不做自评判定。
            await BiliDirectClient.shared.accountMidCached().map(UInt64.init)
        }, onDelete: { comment in
            // feat 333 自评删除:成功空串=CommentsView 本地摘行即回执,
            // 拒单人话落 sheet 级回执行。
            await player.deleteComment(comment, bvid: bvid)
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
            let expanded = player.isPlayerPresented || panelIsOpen
            let offset = panelOffset(height: proxy.size.height + proxy.safeAreaInsets.bottom)
            let travel = proxy.size.height + proxy.safeAreaInsets.bottom
            let layout = PlayerPageLayout(width: proxy.size.width, height: travel,
                                          allowsSidebar: usesSidebar && player.isPlayerPresented,
                                          panelOpen: panelIsOpen, drag: queueDragDistance)
            let docked = layout.docked
            if expanded || offset < 0 {
                ZStack(alignment: .trailing) {
                    GeometryReader { column in playerColumn(proxy: column, docked: docked) }
                        .padding(.trailing, docked ? 350 : 0)
                        .offset(y: layout.artworkOffset)
                        .accessibilityHidden(panelIsOpen && !docked)
                        .allowsHitTesting(!panelIsOpen || docked)
                    if docked || panelIsOpen || layout.panelOffset < travel {
                        playerPanel(docked: docked)
                            .frame(width: docked ? 350 : proxy.size.width)
                            .offset(y: layout.panelOffset)
                            .allowsHitTesting(panelIsOpen || docked)
                            .accessibilityHidden(!panelIsOpen && !docked)
                            .transition(reduceMotion ? .opacity : .move(edge: .bottom))
                    }
                }
                .environment(\.colorScheme, .dark)
                .background { trackBackdrop }
                .offset(y: expanded ? max(0, offset) : travel + offset)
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
                Image(systemName: "chevron.down").font(.headline)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("收起播放器")
            Spacer()
            modePicker
            Spacer()
            Menu {
                Section {
                    Button("曲目信息", systemImage: "info.circle") { player.presentedSheet = .trackInfo }
                    TrackFeedbackActions(bvid: player.track.bvid, track: player.track)
                    TrackDownloadButton(track: player.track) { player.downloadTracks([player.track]) }
                }
                Section {
                    SleepTimerMenu()
                    Button("播放设置", systemImage: "gearshape") { player.presentedSheet = .preferences }
                    Button("播放诊断", systemImage: "waveform") { player.presentedSheet = .diagnostics }
                }
                Section {
                    Button("曲库", systemImage: "books.vertical") { player.showTab(.library) }
                    Button("搜索", systemImage: "magnifyingglass") { player.showTab(.search) }
                }
            } label: {
                Image(systemName: "ellipsis").font(.headline)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("更多操作")
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
        .contentShape(Rectangle())
        .simultaneousGesture(panelSwipe(expanding: false))
        .buttonStyle(.plain)
        .foregroundStyle(.white)
    }

    private var trackInfoSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text(player.track.title).font(.title2.bold())
                    Text(player.track.artist).foregroundStyle(.secondary)
                    multipartLink
                    trackDetails
                }
                .padding(20)
            }
            .navigationTitle("曲目信息")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { player.presentedSheet = nil }
                }
            }
        }
        .preferredColorScheme(.dark)
        .presentationDragIndicator(.visible)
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
                    .frame(width: 44, height: 44)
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

    /// The tier chip above the track info line. With several DASH tiers offered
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
        HStack(spacing: 0) {
            ForEach(MusicPlayerModel.PlaybackMode.allCases) { mode in
                let pending = mode == .video && player.isPreparingVideo
                let selected = player.mode == mode
                Button { player.setPlaybackMode(mode) } label: {
                    ZStack {
                        if pending {
                            ProgressView().controlSize(.small).tint(.white)
                        } else {
                            Image(systemName: mode == .audio ? "headphones" : "play.rectangle")
                                .font(.system(size: 16, weight: .medium))
                        }
                    }
                    .frame(width: 48, height: 32)
                    .foregroundStyle(.white.opacity(selected ? 1 : 0.64))
                    .background(selected ? Color.white.opacity(0.16) : Color.clear, in: Capsule())
                    .frame(height: 44).contentShape(Rectangle())
                }
                .accessibilityLabel(pending ? "正在加载视频" : (mode == .audio ? "音频模式" : "视频模式"))
                .accessibilityHint(player.isPreparingVideo && mode == .audio ? "取消视频加载" : "")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .background(Color.white.opacity(0.08).frame(height: 34).clipShape(Capsule()))
        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: player.mode)
    }

    private func artwork(size: CGSize) -> some View {
        ZStack {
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
            .frame(width: size.width, height: size.height)
            .clipped()
            if player.mode == .video || player.isPreloadingVideo || player.isPreparingVideo {
                RemoteVideoView(player: isInlineVideoDetached ? nil : player.videoPlayer,
                                showsPicture: player.mode == .video)
                    .allowsHitTesting(player.mode == .video)
                    .accessibilityHidden(player.mode != .video)
            }
            if player.mode == .video && player.isBuffering {
                ProgressView("正在加载视频")
                    .tint(.white)
                    .allowsHitTesting(false)
            }
        }
        // 88's pinch zoom: the zoomed picture draws inside the clip so the
        // rounded frame keeps its size while the picture blows up within
        // it — Bilibili zooms the frame, not the card. Audio mode always
        // renders the natural size (the zoom folds away on leaving video).
        .scaleEffect(player.mode == .video ? player.videoZoom : 1.0)
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: player.mode == .video ? 4 : 10, style: .continuous))
        .overlay {
            ArtworkGestures(size: size, mode: player.mode) { playerCover = .artwork }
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

    private func titleBlock(compact: Bool) -> some View {
        HStack(spacing: 0) {
            Button { player.presentedSheet = .trackInfo } label: {
                VStack(alignment: .leading, spacing: compact ? 2 : 4) {
                    Text(player.track.title)
                        .font(compact ? .headline : .title2.bold())
                    Text(player.track.artist)
                        .font(compact ? .footnote : .body)
                        .foregroundStyle(PlayerStyle.muted)
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .accessibilityHint("查看曲目信息和播放选项")
            Button {
                let wasLiked = player.isLiked
                player.toggleLike()
                if wasLiked { Haptics.tap() } else { Haptics.success() }
            } label: {
                optionIcon(player.isLiked ? "hand.thumbsup.fill" : "hand.thumbsup")
            }
            .accessibilityLabel(player.isLiked ? "取消点赞" : "点赞")
            Button {
                Haptics.tap()
                player.favToBilibili(bvid: player.track.bvid)
            } label: {
                optionIcon(player.isFavToBilibili ? "star.fill" : "star")
            }
            .accessibilityLabel(player.isFavToBilibili ? "已收进 B 站收藏夹" : "收进 B 站收藏夹")
            .accessibilityHint("长按选择收藏夹")
            .contextMenu {
                Button("收进指定收藏夹…", systemImage: "folder.badge.plus") {
                    favoriteTarget = FavoriteTarget(id: player.track.bvid)
                }
            }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 24)
    }

    @ViewBuilder
    private var multipartLink: some View {
        let track = player.track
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

    #if DEBUG
    func harnessExpandTrackDetails(_ expanded: Bool) {
        player.presentedSheet = expanded ? .trackInfo : nil
    }
    #endif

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
            if player.relatedSeed != nil, let source = PlaybackState.radioSourceCaption(seedTitle: player.radioSeedTitle) {
                HStack(spacing: 4) {
                    Image(systemName: "dot.radiowaves.left.and.right")
                        .font(.caption2)
                        .foregroundStyle(PlayerStyle.muted)
                    Text(source)
                        .font(.caption)
                        .foregroundStyle(PlayerStyle.muted)
                        .lineLimit(1)
                }
            }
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

    private func stage(compact: Bool, docked: Bool) -> some View {
        GeometryReader { space in
            let video = player.mode == .video
            let ratio: CGFloat = video ? 16.0 / 9.0 : 1
            let limit: CGFloat = video ? 900 : 500
            let width = max(1, min(space.size.width, space.size.height * ratio, limit))
            artwork(size: CGSize(width: width, height: width / ratio))
                .position(x: space.size.width / 2, y: space.size.height / 2)
        }
        .contentShape(Rectangle())
        .simultaneousGesture(queueSwipe(opening: true), including: !docked && player.mode == .audio ? .all : .subviews)
        .padding(.horizontal, player.mode == .video ? 0 : (compact ? 12 : 24))
        .padding(.vertical, compact ? 4 : 12)
    }

    private func playerControls(compact: Bool, docked: Bool) -> some View {
        VStack(spacing: 0) {
            titleBlock(compact: compact)
            if player.isResolveFailed {
                Text("无法连接播放源").font(.caption).foregroundStyle(PlayerStyle.muted)
            }
            playbackControls(compact: compact)
                .padding(.top, compact ? 0 : 10)
            if !compact { volumeRow }
            playerOptions(docked: docked)
        }
        .frame(maxWidth: 540)
        .padding(.bottom, compact ? 2 : 8)
        .foregroundStyle(.white)
    }

    private func playerColumn(proxy: GeometryProxy, docked: Bool) -> some View {
        let bvid = player.track.bvid
        let landscape = proxy.size.width > proxy.size.height && proxy.size.width >= 550
        let compact = proxy.size.height < 600
        return VStack(spacing: 0) {
            topBar
            if landscape {
                HStack(spacing: 0) {
                    stage(compact: true, docked: docked).frame(width: max(0, min(proxy.size.width * 0.47, proxy.size.width - 296)))
                    ViewThatFits(in: .vertical) {
                        playerControls(compact: true, docked: docked).fixedSize(horizontal: false, vertical: true)
                        ScrollView { playerControls(compact: true, docked: docked) }.scrollIndicators(.hidden)
                    }
                }
            } else {
                stage(compact: compact, docked: docked)
                    .simultaneousGesture(panelSwipe(expanding: false), including: player.mode == .audio ? .all : .subviews)
                playerControls(compact: compact, docked: docked)
                    .layoutPriority(1)
                    .padding(.top, compact ? 2 : 12)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: player.isPlayerPresented ? bvid : nil) {
            guard player.isPlayerPresented else { return }
            await player.loadPlayingArchive(bvid: bvid)
        }
    }

    private var trackDetails: some View {
        VStack(spacing: 8) {
            videoDetailCard
            playerLinkRows
                .padding(.top, 10)
            volumeRow.padding(.top, 18)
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
        LinearGradient(colors: [player.themeColor.opacity(0.26), .black, .black],
                       startPoint: .top, endPoint: .bottom)
            .background(.black)
            .ignoresSafeArea()
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: player.artworkColor)
    }

    private func playerPanel(docked: Bool) -> some View {
        VStack(spacing: 0) {
            if !docked {
                VStack(spacing: 0) {
                    CompactPlayerBar(panel: true) { setPlayerPanel(nil) }
                    panelTabs(docked: false)
                }
                .contentShape(Rectangle())
                .simultaneousGesture(queueSwipe(opening: false))
            }
            if player.isLyricsPresented {
                LyricsView(docked: docked)
            } else {
                QueueView()
            }
            if docked { panelTabs(docked: true) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            LinearGradient(colors: [player.themeColor, PlayerStyle.background],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        }
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
        .overlay(alignment: .bottom) {
            if panelIsOpen && player.queueUndoOffer == nil { PlayerToast().padding(.bottom, 12) }
        }
        .accessibilityAction(.escape) { if panelIsOpen { setPlayerPanel(nil) } }
    }

    private func panelTabs(docked: Bool) -> some View {
        let lyrics = player.isLyricsPresented
        return HStack(spacing: 8) {
            HStack(spacing: 4) {
                panelTab("播放队列", selected: !lyrics) { setPlayerPanel(docked ? nil : .queue) }
                panelTab("歌词", selected: lyrics) { setPlayerPanel(.lyrics) }
            }
            .padding(3)
            .background(PlayerStyle.surface, in: Capsule())
            Spacer(minLength: 0)
            if lyrics { LyricsTranslationButton() }
            if !docked {
                Button { setPlayerPanel(nil) } label: { optionIcon("xmark") }
                    .accessibilityLabel("返回播放页")
            }
        }
        .buttonStyle(.plain)
        .frame(height: 52)
        .padding(.horizontal, PlayerStyle.margin)
    }

    private func panelTab(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.subheadline.weight(.semibold))
                .foregroundStyle(selected ? Color.black : Color.white)
                .padding(.horizontal, 14).frame(height: 34)
                .background(selected ? Color.white : .clear, in: Capsule())
                .contentShape(Rectangle())
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func setPlayerPanel(_ panel: PlayerSheet?) {
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .snappy(duration: 0.28)) {
            player.presentedSheet = panel
        }
    }

    private func setQueueOpen(_ open: Bool) {
        guard open ? player.presentedSheet == nil : panelIsOpen else { return }
        setPlayerPanel(open ? .queue : nil)
    }

    private func queueSwipe(opening: Bool) -> some Gesture {
        DragGesture(minimumDistance: 10, coordinateSpace: .global)
            .updating($queueDrag) { value, drag, transaction in
                if case .ignored = drag { return }
                let delta = value.translation
                if drag == nil && (abs(delta.width) >= abs(delta.height) || (delta.height < 0) != opening) {
                    drag = .ignored
                    return
                }
                transaction.animation = nil
                drag = .vertical(opening ? min(0, delta.height) : max(0, delta.height))
            }
            .onEnded { value in
                guard case .vertical = queueDrag,
                      PlaybackState.queueSwipeCommits(opening: opening,
                          x: value.translation.width, y: value.translation.height,
                          velocityY: value.velocity.height) else { return }
                setQueueOpen(opening)
            }
    }

    private var queueDragDistance: CGFloat {
        guard !reduceMotion, case .vertical(let distance) = queueDrag else { return 0 }
        return distance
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
                    let credits = BiliVideoDetail.creditsRows(detail: detail)
                    if !credits.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("贡献者")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(PlayerStyle.muted)
                            ForEach(credits, id: \.mid) { row in
                                HStack(spacing: 8) {
                                    Text(row.name)
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(.white)
                                    Text(row.role)
                                        .font(.caption2)
                                        .foregroundStyle(PlayerStyle.muted)
                                }
                                .lineLimit(1)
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

    #if DEBUG
    var isVideoFullscreen: Bool {
        get { playerCover == .video }
        nonmutating set {
            if newValue { openFullscreenVideo() }
            else if playerCover == .video { playerCover = nil }
        }
    }

    #endif

    private func optionIcon(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 19, weight: .medium))
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }

    private func playerOptions(docked: Bool) -> some View {
        HStack(spacing: 0) {
            Button { player.presentedSheet = .diagnostics } label: {
                Text(player.qualityLabel ?? (player.mode == .video ? "视频" : "音频"))
                    .font(.caption.bold()).lineLimit(1)
                    .padding(.horizontal, 9).padding(.vertical, 5)
                    .background(PlayerStyle.surface, in: Capsule())
                    .frame(minHeight: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("播放诊断")
            Spacer(minLength: 4)
            RoutePicker().frame(width: 44, height: 44).accessibilityLabel("隔空播放")
            Button { player.presentedSheet = .comments(player.track.bvid) } label: { optionIcon("bubble.left") }
                .accessibilityLabel("评论")
            if !docked {
                Button { setPlayerPanel(.lyrics) } label: { optionIcon("text.quote") }
                    .accessibilityLabel("歌词")
                Button { setPlayerPanel(.queue) } label: { optionIcon("list.bullet") }
                    .accessibilityLabel("播放队列")
                    .accessibilityHint("点按或向上滑动展开播放队列")
            }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 24)
        .contentShape(Rectangle())
        .simultaneousGesture(queueSwipe(opening: true), including: docked ? .subviews : .all)
    }

    private func playbackControls(compact: Bool) -> some View {
        VStack(spacing: 0) {
            ScrubSlider(model: player)
                .padding(.horizontal, 24)
            HStack(spacing: 0) {
                controlButton("shuffle", label: "随机播放", active: player.isShuffle, iconSize: 19) {
                    player.toggleShuffle()
                }
                .accessibilityValue(player.isShuffle ? "开启" : "关闭")
                Spacer(minLength: 0)
                controlButton("backward.end.fill", label: "上一首", iconSize: compact ? 22 : 26) {
                    player.skipBackward()
                }
                Spacer(minLength: 0)
                PlaybackToggleButton(model: player, size: compact ? 56 : 68, iconSize: compact ? 22 : 28,
                                     tint: .black, background: .white)
                Spacer(minLength: 0)
                controlButton("forward.end.fill", label: "下一首", active: player.canSkipForward,
                              iconSize: compact ? 22 : 26) { player.skipForward() }
                    .disabled(!player.canSkipForward)
                Spacer(minLength: 0)
                controlButton(player.repeatMode == .one ? "repeat.1" : "repeat", label: "循环播放",
                              active: player.repeatMode != .off, iconSize: 19) { player.cycleRepeatMode() }
                    .accessibilityValue(player.repeatMode == .one ? "单曲循环" : (player.repeatMode == .all ? "列表循环" : "自动续播相关歌曲"))
            }
            .frame(maxWidth: 450)
            .padding(.vertical, compact ? 2 : 8)
            .padding(.horizontal, 24)
        }
        .buttonStyle(.plain)
    }

    private func controlButton(_ symbol: String, label: String, active: Bool = true, iconSize: CGFloat = 22, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: iconSize, weight: .medium))
                .foregroundStyle(active ? Color.white : Color.white.opacity(0.65))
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

/// The phone bar and tablet rail share selection, order and accessibility.
private struct LibraryNavigation: View {
    let player: MusicPlayerModel
    let rail: Bool

    var body: some View {
        let layout = rail ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(spacing: 10))
        layout {
            ForEach(SplitSidebar.items, id: \.tab) { item in
                let selected = player.selectedTab == item.tab
                let iconOnly = !rail && item.tab == .search
                Button {
                    player.selectedTab = item.tab
                } label: {
                    let label = rail ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 8))
                    label {
                        Image(systemName: item.icon).font(.title3)
                        if !iconOnly { Text(item.title).font(rail ? .caption : .body.weight(.medium)) }
                    }
                    .frame(width: rail ? 68 : (iconOnly ? 52 : 144), height: rail ? 60 : 52)
                    .foregroundStyle(selected ? Color.primary : Color.secondary)
                    .background(selected ? Color.primary.opacity(0.12) : Color.clear, in: Capsule())
                    .background(.regularMaterial, in: Capsule())
                    .contentShape(Capsule())
                }
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .buttonStyle(.plain)
        .padding(.vertical, rail ? 12 : 4)
        .frame(width: rail ? 88 : nil)
        .frame(maxHeight: rail ? .infinity : nil, alignment: .top)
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
            .onChange(of: player.harnessHistoryCSVFire) { _, fire in
                // 276 火种同门:「historycsvplain」/「historycsvesc」对
                // historyCSV 真源逐字 contains 写 Out=plain:N/esc:N。挂
                // 根层——历史页导出面无页可开, 探针不开页也能命中 (226
                // 同门)。Fired 回显后同刻清空防重复。
                guard !fire.isEmpty else { return }
                player.harnessHistoryCSVFired = fire
                player.harnessHistoryCSVOut = player.harnessHistoryCSVOutcome(fire)
                player.harnessHistoryCSVFire = ""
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
