import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
    @Environment(MusicPlayerModel.self) private var player
    @State private var query = ""
    @State private var likedOnly = false
    @State private var followedOnly = false
    @State private var downloadedOnly = false
    @State private var sort: PlaybackState.LibrarySort = .title
    @State private var isSelecting = false
    @State private var isImporting = false
    @State private var selection: Set<DemoTrack.MediaID> = []

    var body: some View {
        let visible = player.visibleLibraryIndices(query: query, likedOnly: likedOnly,
                                                   followedOnly: followedOnly,
                                                   downloadedOnly: downloadedOnly, sort: sort)
        let tracks = visible.map { player.libraryTracks[$0] }
        let displayTitles = tracks.map { player.displayName(for: $0) }
        // feat 211 曲库字母索引条: only in the title sort with no filters
        // and enough rows to scroll — recency/plays sorts order by other
        // keys, and a filtered or tiny list has nowhere to jump to.
        let letters = (sort == .title && query.isEmpty && !isSelecting && displayTitles.count > 1)
            ? PlaybackState.libraryIndexLetters(for: displayTitles)
            : []
        let visibleIDs = isSelecting ? Set(tracks.map(\.mediaID)) : []
        let checked = selection.intersection(visibleIDs)
        NavigationStack {
            ScrollViewReader { proxy in
            List {
                if !isSelecting && query.isEmpty {
                    collectionLinks
                }
                Section {
                    if tracks.isEmpty {
                        ContentUnavailableView("没有符合条件的歌曲", systemImage: "music.note")
                    }
                    ForEach(tracks, id: \.mediaID) { track in
                        LibraryRowButton(
                            track: track,
                            isSelecting: isSelecting,
                            isChecked: checked.contains(track.mediaID),
                            onToggle: {
                                if selection.remove(track.mediaID) == nil { selection.insert(track.mediaID) }
                            },
                            onPlay: {
                                if player.track.mediaID == track.mediaID && !player.queue.isEmpty {
                                    player.togglePlayback()
                                } else if let start = tracks.firstIndex(where: { $0.mediaID == track.mediaID }) {
                                    Task { await player.playTracks(tracks, startingAt: start) }
                                }
                            },
                            onEnterSelection: {
                                selection = [track.mediaID]
                                isSelecting = true
                            }
                        )
                    }
                } header: {
                    // feat 256: multiselect controls left the section
                    // header for the bottom action bar, so the normal
                    // face keeps this header to itself.
                    if !isSelecting {
                        songControls(visible: visible)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .searchable(text: $query, prompt: "搜索曲库")
            // feat 256: the multiselect bottom action bar (HistoryPage's
            // bar) — batch controls stay pinned while the list scrolls.
            .safeAreaInset(edge: .bottom) {
                if isSelecting {
                    selectionBar(visibleIDs: visibleIDs, checked: checked)
                }
            }
            .navigationTitle(isSelecting ? "已选 \(checked.count) 首" : "曲库")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if isSelecting {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("完成") { exitSelection() }
                    }
                } else {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            isImporting = true
                        } label: {
                            Label("导入本地音乐", systemImage: "square.and.arrow.down")
                        }
                    }
                }
            }
            .fileImporter(isPresented: $isImporting, allowedContentTypes: [.audio],
                          allowsMultipleSelection: true) { result in
                if case let .success(urls) = result {
                    player.importFiles(at: urls)
                }
            }
            .onChange(of: visibleIDs) { _, ids in
                if isSelecting { selection.formIntersection(ids) }
            }
            .onAppear {
                #if DEBUG
                if player.harnessLibrarySelectDrill && !isSelecting {
                    selection = Set(tracks.prefix(2).map(\.mediaID))
                    isSelecting = true
                }
                player.harnessLibraryIndexLettersOut = letters.joined()
                #endif
                Task { _ = await player.syncFavSubscriptions() }
            }
            // feat 211: the trailing letter rail. Letters are ASCII-only
            // (bucket function guarantees it), colors absolute — the
            // sheet-chrome lesson keeps the rail readable in dark mode.
            .overlay(alignment: .trailing) {
                if !letters.isEmpty {
                    LibraryIndexBar(letters: letters) { letter in
                        jumpWith(proxy: proxy, letter: letter, titles: displayTitles, tracks: tracks)
                    }
                }
            }
            #if DEBUG
            // Smoke 211-library-index: the probe can't tap the rail, so it
            // fires a jump letter through the model (201 move-fire 同构);
            // the view consumes it through the same jump path a real tap
            // takes and reports the landed title back.
            .onChange(of: player.harnessLibraryIndexFire) { _, letter in
                guard !letter.isEmpty else { return }
                player.harnessLibraryIndexFire = ""
                jumpWith(proxy: proxy, letter: letter, titles: displayTitles, tracks: tracks)
            }
            .onChange(of: letters) { _, current in
                player.harnessLibraryIndexLettersOut = current.joined()
            }
            // feat 255 fire pair: the harness can't force a Menu open, so
            // the probe arms the flag on the 60 drill's frozen selection
            // and this consumer runs the batch like through the same
            // only-add path the 点赞 button takes (245 同门).
            .onChange(of: player.harnessLibraryLikeFire) { _, fire in
                if fire, isSelecting {
                    player.likeTrackRows(selectedTracks(in: visibleIDs))
                    player.harnessLibraryLikeFire = false
                }
            }
            .onChange(of: player.harnessLibDlFire) { _, fire in
                // 223 火种同门: 「on」/「off」置 downloadedOnly 本地旗(曲库
                // 菜单「已下载」Toggle 同一状态位),再按当前筛选重算可见行数
                // 写 Out=行数。Fired 回显后同刻清空防重复。
                guard fire == "on" || fire == "off" else { return }
                downloadedOnly = fire == "on"
                let count = player.visibleLibraryIndices(query: query, likedOnly: likedOnly,
                                                         followedOnly: followedOnly,
                                                         downloadedOnly: downloadedOnly, sort: sort).count
                player.harnessLibDlOut = String(count)
                player.harnessLibDlFired = fire
                player.harnessLibDlFire = ""
            }
            #endif
            }
        }
    }

    /// feat 211: scrolls the list to `letter`'s first row and reports the
    /// landed title back to the smoke harness (the probe can't observe the
    /// scroll offset, so the landed row title is the jump's evidence).
    private func jumpWith(proxy: ScrollViewProxy, letter: String,
                          titles: [String], tracks: [DemoTrack]) {
        guard let anchor = PlaybackState.libraryIndexAnchor(for: letter, titles: titles),
              tracks.indices.contains(anchor) else { return }
        #if DEBUG
        player.harnessLibraryIndexJumpedTo = titles[anchor]
        #endif
        withAnimation { proxy.scrollTo(tracks[anchor].mediaID, anchor: .top) }
    }

    private var collectionLinks: some View {
        Section {
            HStack {
                Button { player.presentedSheet = .cache } label: { Label("缓存", systemImage: "arrow.down.circle") }
                Spacer()
                Button { player.presentedSheet = .albums } label: { Label("专辑", systemImage: "square.stack") }
                Spacer()
                Button { player.presentedSheet = .artists } label: { Label("艺人", systemImage: "person.3") }
                Spacer()
                Button { player.presentedSheet = .stats } label: { Label("统计", systemImage: "chart.bar") }
            }
            .labelStyle(.titleOnly)
            .buttonStyle(.borderless)
            .frame(minHeight: 44)

            NavigationLink {
                PlaylistsView()
            } label: {
                Label("歌单", systemImage: "music.note.list")
            }
            Button {
                player.presentedSheet = .history
            } label: {
                Label("播放历史", systemImage: "clock.arrow.circlepath")
            }
            Button {
                player.presentedSheet = .liked
            } label: {
                Label(player.likedBvids.isEmpty ? "喜欢的歌曲" : "喜欢的歌曲 · \(player.likedBvids.count)",
                      systemImage: "heart")
            }
            Button {
                player.presentedSheet = .favoritesImport
            } label: {
                Label("绑定收藏夹", systemImage: "square.and.arrow.down")
            }
            // feat 214 我的关注列表页: 54 关注集合的列举面,标题与页头同
            // 源(空裸题/有数带计数,喜欢歌曲行同形)。
            Button {
                player.presentedSheet = .followings
            } label: {
                Label(PlaybackState.followedArtistsTitle(count: player.followedArtists.count),
                      systemImage: "person.badge.checkmark")
            }
            // feat 215 屏蔽歌手管理页: 屏蔽集的列举+反悔面,标题同源
            // (空裸题/有数带计数)。此前解除屏蔽只能等队列再出现该歌手。
            Button {
                player.presentedSheet = .blockedArtists
            } label: {
                Label(PlaybackState.blockedArtistsTitle(count: player.blockedArtists.count),
                      systemImage: "person.badge.minus")
            }
            // feat 216 单曲别名管理页: 别名 store 的列举面,标题同源
            // (空裸题/有数带计数)。此前改名只能等队列再出现该曲目。
            Button {
                player.presentedSheet = .aliases
            } label: {
                Label(PlaybackState.aliasesTitle(count: player.trackAliases.count),
                      systemImage: "character.textbox")
            }
            // feat 218 收藏夹订阅同步管理页: 绑定 store 的列举面,标题同
            // 源。绑定无模型镜像(菜单行直读 store,行轻)。
            Button {
                player.presentedSheet = .favSyncs
            } label: {
                Label(PlaybackState.favSyncsTitle(count: LocalFavSubStore.all().count),
                      systemImage: "arrow.triangle.2.circlepath")
            }
        }
        .foregroundStyle(Color.primary)
    }

    private func songControls(visible: [Int]) -> some View {
        HStack {
            Menu {
                Picker("排序", selection: $sort) {
                    ForEach(PlaybackState.LibrarySort.allCases, id: \.self) { candidate in
                        Text(candidate.label).tag(candidate)
                    }
                }
                Toggle("仅点赞", isOn: $likedOnly)
                Toggle("我的关注", isOn: $followedOnly)
                Toggle("已下载", isOn: $downloadedOnly)
            } label: {
                Label(sort.label, systemImage: likedOnly || followedOnly || downloadedOnly
                      ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                    .frame(minHeight: 44)
            }
            .accessibilityLabel("排序和筛选，\(sort.label)")
            Spacer()
            Button {
                Task { await player.playLibraryShuffled(indices: visible) }
            } label: {
                Label("随机播放", systemImage: "shuffle")
                    .labelStyle(.iconOnly)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("随机播放当前列表")
            .disabled(visible.isEmpty)
        }
        .buttonStyle(.borderless)
    }

    // feat 256: the multiselect actions ride a bottom action bar in the
    // HistoryPage shape — count on the left, 全选 and the batch menu on
    // the right, pinned over the tab bar while the list scrolls.
    private func selectionBar(visibleIDs: Set<DemoTrack.MediaID>, checked: Set<DemoTrack.MediaID>) -> some View {
        let allSelected = !visibleIDs.isEmpty && checked == visibleIDs
        return HStack {
            Text("已选 \(checked.count)")
                .font(.subheadline.weight(.medium))
                .monospacedDigit()
            Spacer()
            Button(allSelected ? "取消全选" : "全选") { selection = allSelected ? [] : visibleIDs }
                .disabled(visibleIDs.isEmpty)
            Menu {
                // feat 254: the multiselect's 播放选中 — YTM's batch Play,
                // the first action in its multiselect menu. The checked rows
                // take over the queue through the same playTracks entry the
                // row taps use, so playback never forks into a derived
                // queue; the display-order projection comes from
                // selectedTracks (filter-hidden rows can't slip in).
                Button {
                    let tracks = selectedTracks(in: visibleIDs)
                    Task { await player.playTracks(tracks) }
                    exitSelection()
                } label: {
                    Label("播放选中", systemImage: "play.circle")
                }
                Button {
                    let tracks = selectedTracks(in: visibleIDs)
                    player.appendToQueue(tracks)
                    exitSelection()
                } label: {
                    Label("加入队列", systemImage: "text.badge.plus")
                }
                // feat 207: the library multiselect's 下一首播放 — the
                // selected rows slot right after the playing row (YTM's
                // batch Play next); the queue menu's batch pill (206) is a
                // reorder, this one inserts from the catalog.
                Button {
                    let tracks = selectedTracks(in: visibleIDs)
                    player.appendToQueue(tracks, next: true)
                    exitSelection()
                } label: {
                    Label("下一首播放", systemImage: "text.line.first.and.arrowtriangle.forward")
                }
                // feat 255: the library multiselect joins the batch-like
                // family (72 single / 205 history / 245 playlist) — the
                // same only-add pipeline, already-liked rows are skipped.
                Button {
                    let tracks = selectedTracks(in: visibleIDs)
                    player.likeTrackRows(tracks)
                    exitSelection()
                } label: {
                    Label("点赞", systemImage: "hand.thumbsup")
                }
                Button {
                    player.downloadTracks(selectedTracks(in: visibleIDs))
                } label: {
                    Label("下载", systemImage: "arrow.down.circle")
                }
                Menu("加入歌单") {
                    ForEach(player.playlists, id: \.name) { playlist in
                        Button(playlist.name) {
                            let added = player.addTracksToPlaylist(playlist.name, tracks: selectedTracks(in: visibleIDs))
                            if added > 0 {
                                player.showAppendToast("已加入 \(added) 首到「\(playlist.name)」")
                            }
                            exitSelection()
                        }
                    }
                }
                .disabled(player.playlists.isEmpty)
                Button(role: .destructive) {
                    player.removeLibraryTracksFromQueue(selectedTracks(in: visibleIDs))
                    exitSelection()
                } label: {
                    Label("移出队列", systemImage: "trash")
                }
            } label: {
                Label("批量操作", systemImage: "ellipsis.circle")
            }
            .disabled(checked.isEmpty)
        }
        .buttonStyle(.bordered)
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private func selectedTracks(in visibleIDs: Set<DemoTrack.MediaID>) -> [DemoTrack] {
        let checked = selection.intersection(visibleIDs)
        return player.libraryTracks.filter { checked.contains($0.mediaID) }
    }

    private func exitSelection() {
        isSelecting = false
        selection.removeAll()
    }
}

private struct LibraryRowButton: View {
    @Environment(MusicPlayerModel.self) private var player
    let track: DemoTrack
    let isSelecting: Bool
    let isChecked: Bool
    let onToggle: () -> Void
    let onPlay: () -> Void
    let onEnterSelection: () -> Void

    var body: some View {
        let isCurrent = player.track.mediaID == track.mediaID
        Button(action: isSelecting ? onToggle : onPlay) {
            HStack(spacing: 10) {
                if isSelecting {
                    Image(systemName: isChecked ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isChecked ? Color.primary : Color.secondary)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(player.displayName(for: track))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    Text("\(track.artist) · \(PlaybackState.clockText(track.duration)) · \(player.playCount(for: track.bvid)) 次")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if !isSelecting && isCurrent { CurrentTrackIndicator() }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits((isSelecting ? isChecked : isCurrent) ? [.isSelected] : [])
        .contextMenu {
            if !isSelecting {
                Button(action: onEnterSelection) {
                    Label("多选", systemImage: "checkmark.circle")
                }
                if !track.isLocal {
                    Button {
                        player.copyTrackLink(track.bilibiliURL)
                    } label: {
                        Label("复制链接", systemImage: "link")
                    }
                }
            }
        }
    }
}

/// The artist page (YTM's artist page): a big icon hero beside the name
/// and track count, the 播放全部/随机播放/加入队列 pills, then every catalog
/// track by that artist in catalog order. QueueRow keeps the generic row menu.
struct ArtistDetailView: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    let name: String
    /// 专辑 section's tap-through (YTM's artist-page albums): a row opens
    /// the album page as a sheet over this one.
    @State private var isAlbumDetailPresented = false
    @State private var albumDetailName = ""
    /// 相似歌手 shelf's tap-through (YTM's "Fans might also like"): a row
    /// opens that artist's page as a sheet over this one — the album
    /// page's artist-link idiom, one host deeper.
    @State private var isSimilarArtistPresented = false
    @State private var similarArtistName = ""
    /// UP主投稿入口（B站空间页的对应物）：sheet 自解析 UP主 mid 并拉
    /// 投稿（同 CommentsView 自取分页）。四门禁客户端早已备好，失败
    /// 整页降级——详情是增强不是依赖。
    @State private var isSpaceVideosPresented = false

    /// 220 烟窗观察面: 相似行清单「名字|证据|分」分号连接 (与 body 同
    /// 一真源重算)。
    private var similarRowsOut: String {
        player.similarArtistRows(for: name)
            .map { "\($0.name)|\($0.viaText)|\($0.score)" }
            .joined(separator: ";")
    }

    var body: some View {
        let indices = player.artistSongIndices(name)
        let albumGroups = PlaybackState.albumGroups(albums: indices.map { player.libraryTracks[$0].album })
        let popular = PlaybackState.popularTracks(indices.map { index in
            (index: index, plays: player.playCount(for: player.libraryTracks[index].bvid))
        }, limit: 5)
        let similarArtistRows = player.similarArtistRows(for: name)
        List {
            Section {
                HStack(spacing: 16) {
                    Image(systemName: "music.person")
                        .font(.system(size: 44))
                        .foregroundStyle(Color.primary)
                        .frame(width: 92, height: 92)
                        .background(.quaternary, in: RoundedRectangle(cornerRadius: 16))
                    VStack(alignment: .leading, spacing: 6) {
                        Text("艺人")
                            .font(.caption)
                            .foregroundStyle(Color.secondary)
                        Text(name)
                            .font(.title3.bold())
                            .foregroundStyle(Color.primary)
                            .lineLimit(3)
                        Text(player.runtimeSummary(indices))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(Color.secondary)
                    }
                    Spacer()
                }
                .padding(.vertical, 4)
            }
            Section {
                // Same sideways pills as the playlist page; the takeover
                // plays this artist's rows only.
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        Button {
                            Task { await player.playArtist(name) }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "play.fill")
                                Text("播放全部")
                            }
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(.quaternary, in: Capsule())
                        }
                        .disabled(indices.isEmpty)
                        Button {
                            Task { await player.playArtistShuffled(name) }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "shuffle")
                                Text("随机播放")
                            }
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(.quaternary, in: Capsule())
                        }
                        .disabled(indices.isEmpty)
                        Button {
                            Task { await player.appendArtist(name) }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "text.badge.plus")
                                Text("加入队列")
                            }
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(.quaternary, in: Capsule())
                        }
                        .disabled(indices.isEmpty)
                        // feat 54 关注 (YTM's artist-page subscribe): the
                        // third pill marks the follow state in place.
                        Button {
                            player.toggleFollowedArtist(name)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: player.followedArtists.contains(name) ? "person.checkmark" : "person.badge.plus")
                                Text(player.followedArtists.contains(name) ? "已关注" : "关注")
                            }
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(.quaternary, in: Capsule())
                        }
                    }
                }
            }
            if popular.count >= 2 {
                // 热门 (YTM's artist-page popular tracks): the artist's most
                // played rows up front, place numbers via the chart row.
                Section("热门") {
                    ForEach(Array(popular.enumerated()), id: \.offset) { place, index in
                        HotChartRow(rank: place + 1, index: index)
                    }
                }
            }
            Section {
                // feat 247 排序 pills (YTM's artist-page sort): 默认=目录
                // 序, 三维与曲库页同真源 artistSongRows。会话态, 探针走同一
                // setArtistSongSort 真路径。
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(PlaybackState.LibrarySort.pillCandidates, id: \.self) { candidate in
                            Button {
                                player.setArtistSongSort(candidate)
                            } label: {
                                Text(candidate.map { $0.label } ?? "默认")
                                    .font(.callout.weight(player.artistSongSort == candidate ? .semibold : .regular))
                                    .foregroundStyle(Color.primary)
                                    .padding(.horizontal, 14)
                                    .frame(height: 34)
                                    .background(
                                        player.artistSongSort == candidate
                                            ? AnyShapeStyle(Color.accentColor.opacity(0.22))
                                            : AnyShapeStyle(.quaternary),
                                        in: Capsule())
                            }
                        }
                    }
                }
                ForEach(Array(indices.enumerated()), id: \.offset) { _, index in
                    QueueRow(index: index, icon: "music.person", highlightsPlaying: true, isLibraryTrack: true)
                }
            } header: {
                Text("\(indices.count) 首")
            }
            if albumGroups.count > 1 {
                // 专辑 (YTM's artist-page albums): this artist's own
                // releases, same group rows as the library's 专辑 section.
                Section("专辑") {
                    ForEach(albumGroups, id: \.name) { group in
                        LibraryGroupRow(icon: "music.note.list", name: group.name, count: group.count) {
                            albumDetailName = group.name
                            isAlbumDetailPresented = true
                        }
                    }
                }
            }
            if !similarArtistRows.isEmpty {
                // 相似歌手 (YTM's "Fans might also like"): playlist
                // co-membership and same-day co-listening around this
                // artist, each row opening that artist's own page.
                Section("相似歌手") {
                    ForEach(similarArtistRows, id: \.name) { row in
                        Button {
                            similarArtistName = row.name
                            isSimilarArtistPresented = true
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "person.2")
                                    .foregroundStyle(Color.primary)
                                    .frame(width: 40, height: 40)
                                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(row.name)
                                        .font(.callout.weight(.semibold))
                                        .foregroundStyle(Color.primary)
                                        .lineLimit(1)
                                    Text(row.viaIsPlaylist ? "歌单《\(row.viaText)》" : row.viaText)
                                        .font(.caption)
                                        .foregroundStyle(Color.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundStyle(Color.secondary)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
            // UP主投稿（B站空间页的对应物）：sheet 自解析 UP主 mid 再拉
            // 投稿列表（x/space/wbi/arc/search 四门禁客户端已备好）。
            // 失败整页降级文案——详情是增强不是依赖。
            Section {
                Button {
                    isSpaceVideosPresented = true
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "person.crop.square")
                            .foregroundStyle(Color.primary)
                            .frame(width: 44, height: 44)
                            .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
                        Text("UP主投稿")
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .lineLimit(1)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(Color.secondary)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                // The page-owned stack's one way out: every presentation
                // site is a sheet, so the environment dismiss closes it
                // from inside — the album page's 完成 by another door.
                Button("完成") { dismiss() }
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                // feat 158 the artist page's action menu, the album
                // page's overflow menu one host over: the plain-text
                // export under an 艺人 header, then the app's own deep
                // link (youtubemusic://artist?name=) for recipients who
                // have the app installed.
                Menu {
                    ShareLink(item: player.artistShareText(name)) {
                        Label("分享", systemImage: "square.and.arrow.up")
                    }
                    ShareLink(item: AppDeepLink.artist(name)) {
                        Label("App 内链接", systemImage: "app")
                    }
                    Button {
                        player.copyArtistLink(name)
                    } label: {
                        Label("复制链接", systemImage: "link")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("分享艺人")
                .disabled(indices.isEmpty)
            }
        }
        .sheet(isPresented: $isAlbumDetailPresented) {
            AlbumDetailView(name: albumDetailName)
        }
        .sheet(isPresented: $isSpaceVideosPresented) {
            NavigationStack {
                SpaceVideosView(artistName: name, dismissAfterPlay: true)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("完成") { isSpaceVideosPresented = false }
                        }
                    }
            }
        }
        .sheet(isPresented: $isSimilarArtistPresented) {
            // The row's own page, one host deeper (ArtistDetailView brings
            // its own NavigationStack, so a bare sheet still shows its bar).
            ArtistDetailView(name: similarArtistName)
        }
        .onAppear {
            // 220 Out 回写: 本页相似行清单进 note 链观察面——无条件写,
            // 因为拍2 的 sheet 深页是全新实例, 它的 onAppear 是唯一
            // 能把行面翻到深页歌手的机会 (isEmpty 守卫会让 Out 永远
            // 停在宿主页)。
            player.harnessSimilarOut = similarRowsOut
        }
        .onChange(of: player.harnessSimilarFire) { fire in
            // 211/216 火种同门: 消费走真路径 (相似行点击的两行呈现态
            // 赋值, sheet-over-sheet 打开该歌手页), Fired 回显后同刻
            // 清空防重复。行面不在此改写——深页 onAppear 自己写。
            guard !fire.isEmpty else { return }
            similarArtistName = fire
            isSimilarArtistPresented = true
            player.harnessSimilarFired = fire
            player.harnessSimilarFire = ""
        }
        .appColorScheme()
    }
}

/// The album page (YTM's album page): the same shape as the artist page —
/// a big icon hero beside the name and track count, the 播放全部/随机播放/
/// 加入队列 pills, then every catalog track from that album in catalog order,
/// and the hero artist's other albums as sibling rows. QueueRow keeps the
/// generic row menu.
struct AlbumDetailView: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    let name: String
    /// Artist-link tap-through (YTM's album page): the artist line under
    /// the runtime opens the artist page as a sheet over this one.
    @State private var isArtistDetailPresented = false
    @State private var artistDetailName = ""
    /// Sibling tap-through (YTM's "more from the artist"): a row opens
    /// that album's page as a sheet over this one.
    @State private var isSiblingAlbumPresented = false
    @State private var siblingAlbumName = ""

    var body: some View {
        // feat 248 type-check cliff: 248 排序 pills 加入后 body 单表达
        // 式推断预算炸裂, let 显式注解断开 RHS 与视图树的联合推断
        // (49823316320), 再配 albumSortPills 抽片。
        let indices: [Int] = player.albumSongIndices(name)
        let albumArtist: String? = indices.first.map { player.libraryTracks[$0].artist }
        // feat 157 the page hosts its own NavigationStack (feat 148's
        // lesson: all three presentation sites present this page as a
        // bare sheet, so a page-owned stack is the only host that keeps
        // the toolbar's overflow menu alive at every call site with zero
        // call-site changes).
        NavigationStack {
        List {
            Section {
                HStack(spacing: 16) {
                    Image(systemName: "music.note.list")
                        .font(.system(size: 40))
                        .foregroundStyle(Color.primary)
                        .frame(width: 92, height: 92)
                        .background(.quaternary, in: RoundedRectangle(cornerRadius: 16))
                    VStack(alignment: .leading, spacing: 6) {
                        Text("专辑")
                            .font(.caption)
                            .foregroundStyle(Color.secondary)
                        Text(name)
                            .font(.title3.bold())
                            .foregroundStyle(Color.primary)
                            .lineLimit(3)
                        Text(player.runtimeSummary(indices))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(Color.secondary)
                        if let artist = albumArtist {
                            // YTM's album-page artist link: the page's one
                            // way out to the artist side.
                            Button {
                                artistDetailName = artist
                                isArtistDetailPresented = true
                            } label: {
                                Text(artist)
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(Color.secondary)
                            }
                        }
                    }
                    Spacer()
                }
                .padding(.vertical, 4)
            }
            Section {
                // Same sideways pills as the artist page; the takeover
                // plays this album's rows only.
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        Button {
                            Task { await player.playAlbum(name) }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "play.fill")
                                Text("播放全部")
                            }
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(.quaternary, in: Capsule())
                        }
                        .disabled(indices.isEmpty)
                        Button {
                            Task { await player.playAlbumShuffled(name) }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "shuffle")
                                Text("随机播放")
                            }
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(.quaternary, in: Capsule())
                        }
                        .disabled(indices.isEmpty)
                        Button {
                            Task { await player.appendAlbum(name) }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "text.badge.plus")
                                Text("加入队列")
                            }
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(.quaternary, in: Capsule())
                        }
                        .disabled(indices.isEmpty)
                        // feat 241 专辑收藏: the album heart (YTM's album-page
                        // like). Never disabled on an empty album — liking is a
                        // durable preference that survives the album leaving
                        // the library, so the pill stays live here.
                        Button {
                            player.toggleLikedAlbum(name)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: player.likedAlbumNames.contains(name) ? "heart.fill" : "heart")
                                Text(player.likedAlbumNames.contains(name) ? "已收藏" : "收藏")
                            }
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(.quaternary, in: Capsule())
                        }
                    }
                }
                albumSortPills
                ForEach(Array(indices.enumerated()), id: \.offset) { _, index in
                    QueueRow(index: index, icon: "music.note.list", highlightsPlaying: true, isLibraryTrack: true)
                }
            } header: {
                Text("\(indices.count) 首")
            }
            // 更多来自 the artist (YTM's album-page siblings): the hero
            // artist's other releases, each opening its own album page.
            if let artist = albumArtist {
                let siblings = player.albumSiblings(name, artist: artist)
                if !siblings.isEmpty {
                    Section("更多来自 \(artist)") {
                        ForEach(siblings, id: \.name) { group in
                            LibraryGroupRow(icon: "music.note.list", name: group.name, count: group.count) {
                                siblingAlbumName = group.name
                                isSiblingAlbumPresented = true
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                // The page-owned stack's one way out: every presentation
                // site is a sheet, so the environment dismiss closes it
                // from inside — the playlist detail's 完成 by another door.
                Button("完成") { dismiss() }
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                // feat 157 the album page's action menu, the playlist
                // detail's overflow menu reaching this page: the plain-text
                // export under an 专辑 header, then the app's own deep link
                // (youtubemusic://album?name=) for recipients who have the
                // app installed.
                Menu {
                    ShareLink(item: player.albumShareText(name)) {
                        Label("分享", systemImage: "square.and.arrow.up")
                    }
                    ShareLink(item: AppDeepLink.album(name)) {
                        Label("App 内链接", systemImage: "app")
                    }
                    Button {
                        player.copyAlbumLink(name)
                    } label: {
                        Label("复制链接", systemImage: "link")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("分享专辑")
                .disabled(indices.isEmpty)
            }
        }
        .sheet(isPresented: $isArtistDetailPresented) {
            ArtistDetailView(name: artistDetailName)
        }
        .sheet(isPresented: $isSiblingAlbumPresented) {
            AlbumDetailView(name: siblingAlbumName)
        }
        .appColorScheme()
        }
    }

    /// feat 248 专辑页歌曲排序 pills: 与 247 艺人页同族 — nil=「默认」
    /// 目录原序, 选中态 accent 胶囊, 同真源 albumSongIndices。独立
    /// var 拆片防 body 单表达式推断超预算。
    @ViewBuilder
    private var albumSortPills: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(PlaybackState.LibrarySort.pillCandidates, id: \.self) { candidate in
                    LibrarySortPill(candidate: candidate,
                                    isSelected: player.albumSongSort == candidate,
                                    action: { player.setAlbumSongSort(candidate) })
                }
            }
        }
    }
}

/// 排序 pills 的单颗胶囊 (feat 248/249 两页同型): nil 候选显示「默认」,
/// 选中态 accent 实底白字。抽 struct 把 label 修饰链整体移出使用点 body
/// 的推断预算——49830373977 两处残崖 (拆 var+锚点常量仍超) 的终局解。
struct LibrarySortPill: View {
    let candidate: PlaybackState.LibrarySort?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(candidate.map { $0.label } ?? "默认")
                .font(.caption.weight(.semibold))
                .foregroundStyle(isSelected ? Color.white : Color.primary)
                .padding(.horizontal, 12)
                .frame(height: 28)
                .background(isSelected
                                ? AnyShapeStyle(Color.accentColor)
                                : AnyShapeStyle(.quaternary),
                            in: Capsule())
        }
    }
}

/// One row of the 歌单 detail: tap plays that track, long-press folds it
/// out of the list (YTM's remove from playlist).
// MARK: - feat 78 library browse (YTM's Library → Artists/Albums tabs)

/// The library artists browse page (YTM's Library → Artists tab): the
/// artistGroups rows over the queue in first-seen catalog order, each
/// tapping through to the same artist page the home/queue rows open.
/// Sheets over the library; the detail resolves the player from the
/// environment chain like its siblings.
struct LibraryArtistsPage: View {
    @Environment(MusicPlayerModel.self) private var player
    @State private var artistDetailName = ""
    @State private var isArtistDetailPresented = false

    private var groups: [(name: String, count: Int)] {
        PlaybackState.artistGroups(artists: player.libraryTracks.map(\.artist))
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(groups, id: \.name) { group in
                    LibraryGroupRow(icon: "person.3", name: group.name, count: group.count) {
                        artistDetailName = group.name
                        isArtistDetailPresented = true
                    }
                }
            }
            .overlay {
                if groups.isEmpty {
                    ContentUnavailableView("暂无艺人", systemImage: "person.3",
                                           description: Text("播放中的曲目会按艺人归到这里"))
                }
            }
            .navigationTitle("艺人")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $isArtistDetailPresented) {
                ArtistDetailView(name: artistDetailName)
            }
            .appColorScheme()
        }
    }
}

/// feat 214 我的关注列表页 (YTM's Library → 关注 section): 54's local
/// follow set finally gets its listing surface — one row per followed
/// artist with the cached-track count, tapping through to the same artist
/// page, and the row swipe unfollowing via the real toggleFollowedArtist
/// path the artist-page chip uses. The merge is
/// PlaybackState.followedArtistRows; the smoke harness keys live in the
/// model and ride the page itself (212 收夹 sheet 同门: Out 行清单、
/// Fire 火种走真回调、Fired 回显后同刻清空).
struct FollowedArtistsPage: View {
    @Environment(MusicPlayerModel.self) private var player
    @State private var artistDetailName = ""
    @State private var isArtistDetailPresented = false

    private var rows: [PlaybackState.FollowedArtistRow] {
        PlaybackState.followedArtistRows(followed: player.followedArtists,
                                         libraryArtists: player.libraryTracks.map(\.artist))
    }

    private var rowsOut: String {
        rows.map { "\($0.name):\($0.trackCount)" }.joined(separator: "|")
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(rows, id: \.name) { row in
                    LibraryGroupRow(icon: "person.badge.checkmark", name: row.name, count: row.trackCount) {
                        artistDetailName = row.name
                        isArtistDetailPresented = true
                    }
                    .swipeActions {
                        Button(role: .destructive) {
                            player.toggleFollowedArtist(row.name)
                        } label: {
                            Label("取消关注", systemImage: "person.badge.minus")
                        }
                    }
                }
            }
            .overlay {
                if rows.isEmpty {
                    ContentUnavailableView("还没有关注", systemImage: "person.badge.checkmark",
                                           description: Text("在艺人页点亮关注，名单会出现在这里"))
                }
            }
            .navigationTitle("我的关注")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $isArtistDetailPresented) {
                ArtistDetailView(name: artistDetailName)
            }
            #if DEBUG
            .onAppear {
                // 214 Out 回写: 行清单进 note 链的观察面(烟窗拍1判据)。
                if player.harnessFollowingsOut.isEmpty {
                    player.harnessFollowingsOut = rowsOut
                }
            }
            .onChange(of: player.harnessFollowingsFire) { fire in
                // 211/212 火种同门: 视图消费火种走真回调路径,回报后同刻清空。
                guard !fire.isEmpty else { return }
                player.toggleFollowedArtist(fire)
                player.harnessFollowingsFired = fire
                player.harnessFollowingsOut = rowsOut
                player.harnessFollowingsFire = ""
            }
            #endif
            .appColorScheme()
        }
    }
}

/// feat 215 屏蔽歌手管理页：屏蔽集的列举+反悔面。此前屏蔽唯一出口
/// 在队列行菜单，一旦屏蔽、想反悔只能等该歌手的曲目再进队列——本页
/// 把解除屏蔽变成随时可及的动作（行侧滑走 toggleBlockedArtist 真路径，
/// 与队列菜单同门）。
struct BlockedArtistsPage: View {
    @Environment(MusicPlayerModel.self) private var player

    private var rows: [PlaybackState.FollowedArtistRow] {
        PlaybackState.blockedArtistRows(blocked: player.blockedArtists,
                                        libraryArtists: player.libraryTracks.map(\.artist))
    }

    private var rowsOut: String {
        rows.map { "\($0.name):\($0.trackCount)" }.joined(separator: "|")
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(rows, id: \.name) { row in
                    HStack {
                        Image(systemName: "person.badge.minus")
                            .foregroundStyle(.secondary)
                        Text(row.name)
                        Spacer()
                        if row.trackCount > 0 {
                            Text("\(row.trackCount)")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .swipeActions {
                        Button(role: .destructive) {
                            player.toggleBlockedArtist(row.name)
                        } label: {
                            Label("取消屏蔽", systemImage: "person.badge.checkmark")
                        }
                    }
                }
            }
            .overlay {
                if rows.isEmpty {
                    ContentUnavailableView("没有屏蔽的歌手", systemImage: "person.badge.minus",
                                           description: Text("在队列行菜单屏蔽的歌手会出现在这里"))
                }
            }
            .navigationTitle("屏蔽的歌手")
            .navigationBarTitleDisplayMode(.inline)
            #if DEBUG
            .onAppear {
                // 215 Out 回写: 行清单进 note 链的观察面(烟窗拍1判据)。
                if player.harnessBlockedOut.isEmpty {
                    player.harnessBlockedOut = rowsOut
                }
            }
            .onChange(of: player.harnessBlockedFire) { fire in
                // 211/212 火种同门: 视图消费火种走真回调路径,回报后同刻清空。
                guard !fire.isEmpty else { return }
                player.toggleBlockedArtist(fire)
                player.harnessBlockedFired = fire
                player.harnessBlockedOut = rowsOut
                player.harnessBlockedFire = ""
            }
            #endif
            .appColorScheme()
        }
    }
}

/// feat 216 单曲别名管理页：别名 store 的列举面。此前别名唯一出口
/// 在队列行菜单（改名 prompt / 恢复原名），一旦改名、别名对应的曲目
/// 没进队列就看不到也改不回——本页把列举、改名（行点击）与恢复原
/// 名（行侧滑）变成随时可及的动作，全部走 setTrackAlias 真路径。
struct AliasesPage: View {
    @Environment(MusicPlayerModel.self) private var player
    @State private var renameTarget: PlaybackState.AliasRow?
    @State private var renameDraft = ""

    private var rows: [PlaybackState.AliasRow] {
        let titles = Dictionary(player.libraryTracks.map { ($0.bvid, $0.title) }, uniquingKeysWith: { first, _ in first })
        return PlaybackState.aliasRows(aliases: player.trackAliases, libraryTitles: titles)
    }

    private var rowsOut: String {
        rows.map(\.alias).joined(separator: "|")
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(rows, id: \.bvid) { row in
                    HStack {
                        Image(systemName: "character.textbox")
                            .foregroundStyle(.secondary)
                        Button {
                            renameTarget = row
                            renameDraft = row.alias
                        } label: {
                            VStack(alignment: .leading) {
                                Text(row.alias)
                                if !row.originalTitle.isEmpty {
                                    Text(row.originalTitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        Spacer()
                    }
                    .swipeActions {
                        Button(role: .destructive) {
                            player.removeTrackAlias(for: row.bvid)
                        } label: {
                            Label("恢复原名", systemImage: "arrow.uturn.backward")
                        }
                    }
                }
            }
            .alert("重命名", isPresented: Binding(
                get: { renameTarget != nil },
                set: { if !$0 { renameTarget = nil } })) {
                TextField("别名", text: $renameDraft)
                Button("保存") {
                    if let target = renameTarget {
                        // 真路径: trim 后为空或等于原名 → 净零移除(store 语义)。
                        player.setTrackAlias(renameDraft, for: target.bvid, original: target.originalTitle)
                    }
                    renameTarget = nil
                }
                Button("取消", role: .cancel) { renameTarget = nil }
            }
            .overlay {
                if rows.isEmpty {
                    ContentUnavailableView("没有别名", systemImage: "character.textbox",
                                           description: Text("在队列行菜单改名的单曲会出现在这里"))
                }
            }
            .navigationTitle("单曲别名")
            .navigationBarTitleDisplayMode(.inline)
            #if DEBUG
            .onAppear {
                // 216 Out 回写: 行清单进 note 链的观察面(烟窗拍1判据)。
                if player.harnessAliasOut.isEmpty {
                    player.harnessAliasOut = rowsOut
                }
            }
            .onChange(of: player.harnessAliasFire) { fire in
                // 211/212 火种同门: 视图消费火种走真回调路径,回报后同刻清空。
                guard !fire.isEmpty else { return }
                let parts = fire.split(separator: "|", maxSplits: 1).map(String.init)
                if let target = rows.first(where: { $0.bvid == parts[0] }) {
                    let newName = parts.count > 1 ? parts[1] : target.alias
                    player.setTrackAlias(newName, for: target.bvid, original: target.originalTitle)
                }
                player.harnessAliasFired = fire
                player.harnessAliasOut = rowsOut
                player.harnessAliasFire = ""
            }
            #endif
            .appColorScheme()
        }
    }
}

/// feat 218 收藏夹订阅同步管理页：绑定 store 的列举面。此前订阅绑定
/// 唯一出口在歌单菜单（取消订阅行），绑定本身（哪个 fid、多久没同步）
/// 没有列举面——本页把列举与取消订阅（行侧滑，走 removeFavSubscription
/// 真路径）变成随时可及的动作。行面 = 歌单名 + 相对同步时间小字，消失
/// 的歌单仍列出（flag 提示）。
struct FavSyncsPage: View {
    @Environment(MusicPlayerModel.self) private var player

    private var rows: [PlaybackState.FavSyncRow] {
        PlaybackState.favSyncRows(bindings: LocalFavSubStore.all().map { ($0.fid, $0.playlistName, $0.syncedAt) },
                                  playlistNames: player.playlists.map(\.name),
                                  now: Date())
    }

    private var rowsOut: String {
        rows.map { "\($0.playlistName):\($0.syncedText):\($0.listExists ? 1 : 0)" }.joined(separator: "|")
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(rows, id: \.fid) { row in
                    HStack {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .foregroundStyle(.secondary)
                        VStack(alignment: .leading) {
                            Text(row.playlistName)
                            Text(row.listExists ? row.syncedText : "\(row.syncedText) · 歌单已消失")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .swipeActions {
                        Button(role: .destructive) {
                            // 真路径: 歌单菜单取消订阅行同门。
                            player.removeFavSubscription(fid: row.fid)
                        } label: {
                            Label("取消订阅", systemImage: "xmark.circle")
                        }
                    }
                }
            }
            .overlay {
                if rows.isEmpty {
                    ContentUnavailableView("没有订阅", systemImage: "arrow.triangle.2.circlepath",
                                           description: Text("从收藏夹导入的歌单会自动出现在这里"))
                }
            }
            .navigationTitle("收藏夹订阅")
            .navigationBarTitleDisplayMode(.inline)
            #if DEBUG
            .onAppear {
                // 218 Out 回写: 行清单进 note 链的观察面(烟窗拍1判据)。
                if player.harnessFavSyncOut.isEmpty {
                    player.harnessFavSyncOut = rowsOut
                }
            }
            .onChange(of: player.harnessFavSyncFire) { fire in
                // 211/212 火种同门: 视图消费火种走真回调路径,回报后同刻清空。
                guard !fire.isEmpty else { return }
                if let target = rows.first(where: { $0.fid == fire }) {
                    player.removeFavSubscription(fid: target.fid)
                }
                player.harnessFavSyncFired = fire
                player.harnessFavSyncOut = rowsOut
                player.harnessFavSyncFire = ""
            }
            #endif
            .appColorScheme()
        }
    }
}

/// The library albums browse page (YTM's Library → Albums tab): the
/// albums sibling of the 艺人 page above, tapping through to the album
/// page with its pills and 更多来自 siblings.
struct LibraryAlbumsPage: View {
    @Environment(MusicPlayerModel.self) private var player
    @State private var albumDetailName = ""
    @State private var isAlbumDetailPresented = false

    private var groups: [(name: String, count: Int)] {
        PlaybackState.albumGroups(albums: player.libraryTracks.map(\.album))
    }

    /// feat 241 已收藏专辑的曲数速查：albumGroups 保证组名唯一，字典
    /// 安全；收藏的专辑后来从曲库消失时计数落 0，行仍保留（孤儿容忍
    /// 与点赞页同门）。
    private var counts: [String: Int] {
        Dictionary(uniqueKeysWithValues: groups.map { ($0.name, $0.count) })
    }

    var body: some View {
        NavigationStack {
            List {
                if !player.likedAlbumNames.isEmpty {
                    Section("已收藏") {
                        ForEach(player.likedAlbumNames, id: \.self) { liked in
                            LibraryGroupRow(icon: "heart.fill", name: liked, count: counts[liked] ?? 0) {
                                albumDetailName = liked
                                isAlbumDetailPresented = true
                            }
                        }
                    }
                }
                Section {
                    ForEach(groups, id: \.name) { group in
                        LibraryGroupRow(icon: "square.stack", name: group.name, count: group.count) {
                            albumDetailName = group.name
                            isAlbumDetailPresented = true
                        }
                    }
                }
            }
            .overlay {
                if groups.isEmpty && player.likedAlbumNames.isEmpty {
                    ContentUnavailableView("暂无专辑", systemImage: "square.stack",
                                           description: Text("播放中的曲目会按专辑归到这里"))
                }
            }
            .navigationTitle("专辑")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $isAlbumDetailPresented) {
                AlbumDetailView(name: albumDetailName)
            }
            .appColorScheme()
        }
    }
}

/// feat 211 曲库字母索引条: a trailing A–Z jump rail over the library list
/// (YTM's section-index bar). A tap or drag highlights the letter under the
/// finger and jumps the list to that letter's first row as it scrubs. Every
/// letter is ASCII (the bucket function guarantees it) and colors are
/// absolute system colors — the sheet-chrome lesson keeps the rail's look
/// independent of any tint environment.
struct LibraryIndexBar: View {
    let letters: [String]
    let onJump: (String) -> Void

    @State private var active: String?

    private var barHeight: Double { Double(letters.count) * 16 }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(letters, id: \.self) { letter in
                Text(letter)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(active == letter
                        ? Color(uiColor: .label)
                        : Color(uiColor: .secondaryLabel))
                    .frame(width: 22, height: 16)
                    .background(
                        Capsule()
                            .fill(active == letter ? Color(uiColor: .secondarySystemFill) : .clear)
                    )
            }
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .gesture(drag)
        .padding(.trailing, 2)
    }

    /// Live scrub: each new letter under the finger jumps immediately
    /// (minimumDistance 0 makes a plain tap work through the same path).
    /// Row frames are fixed-height, so the bar's rendered height is exactly
    /// count * 16 and the pure y-mapping stays honest.
    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let letter = PlaybackState.libraryIndexLetter(
                    atY: value.location.y, height: barHeight, letters: letters)
                if letter != active {
                    active = letter
                    if let letter { onJump(letter) }
                }
            }
            .onEnded { _ in active = nil }
    }
}
