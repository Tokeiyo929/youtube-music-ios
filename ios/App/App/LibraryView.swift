import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
    @Environment(MusicPlayerModel.self) private var player
    @State private var query = ""
    @State private var likedOnly = false
    @State private var followedOnly = false
    @State private var sort: PlaybackState.LibrarySort = .title
    @State private var isSelecting = false
    @State private var isImporting = false
    @State private var selection: Set<DemoTrack.MediaID> = []

    var body: some View {
        let visible = player.visibleLibraryIndices(query: query, likedOnly: likedOnly,
                                                   followedOnly: followedOnly, sort: sort)
        let tracks = visible.map { player.libraryTracks[$0] }
        let visibleIDs = isSelecting ? Set(tracks.map(\.mediaID)) : []
        let checked = selection.intersection(visibleIDs)
        NavigationStack {
            List {
                if !isSelecting && query.isEmpty {
                    collectionLinks
                    radioSection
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
                    if isSelecting {
                        selectionControls(visibleIDs: visibleIDs, checked: checked)
                    } else {
                        songControls(visible: visible)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .searchable(text: $query, prompt: "搜索曲库")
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
                if player.harnessLibrarySelectDrill && !isSelecting {
                    selection = Set(tracks.prefix(2).map(\.mediaID))
                    isSelecting = true
                }
                Task { _ = await player.syncFavSubscriptions() }
            }
        }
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
                player.presentedSheet = .listenLater
            } label: {
                Label(player.listenLaterBvids.isEmpty ? "稍后听" : "稍后听 · \(player.listenLaterBvids.count)",
                      systemImage: "bookmark")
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
                Label("导入收藏夹", systemImage: "square.and.arrow.down")
            }
        }
        .foregroundStyle(Color.primary)
    }

    @ViewBuilder
    private var radioSection: some View {
        if !player.radioSeedBvids.isEmpty {
            Section("电台 · \(player.radioSeedBvids.count)") {
                ForEach(player.radioSeedBvids, id: \.self) { bvid in
                    if let seed = player.radioSeeds[bvid] {
                        Button {
                            Task {
                                await player.playSearchResult(
                                    BiliSearchItem(bvid: bvid, title: seed.title, author: "",
                                                   durationSeconds: 0, pic: nil, play: 0),
                                    album: "电台")
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(player.displayName(for: bvid, fallback: seed.title))
                                    .font(.body)
                                    .foregroundStyle(Color.primary)
                                    .lineLimit(1)
                                Text(Date(timeIntervalSince1970: seed.at), style: .relative)
                                    .font(.footnote)
                                    .foregroundStyle(Color.secondary)
                                    .lineLimit(1)
                                if player.isRadioOn && player.queue.first?.bvid == bvid {
                                    HStack(spacing: 4) {
                                        Image(systemName: "dot.radiowaves.left.and.right")
                                            .font(.caption2)
                                            .foregroundStyle(Color.secondary)
                                        Text("播放中")
                                            .font(.footnote)
                                            .foregroundStyle(Color.secondary)
                                    }
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button {
                                Task {
                                    await player.startSearchResultRadio(
                                        BiliSearchItem(bvid: bvid, title: seed.title, author: "",
                                                       durationSeconds: 0, pic: nil, play: 0),
                                        album: "电台")
                                }
                            } label: {
                                Label("开始电台", systemImage: "dot.radiowaves.left.and.right")
                            }
                            Button {
                                player.removeRadioSeed(bvid: bvid)
                            } label: {
                                Label("从电台移出", systemImage: "dot.radiowaves.left.and.right.slash")
                            }
                            Button {
                                player.copyTrackLink(TrackLink.url(for: bvid))
                            } label: {
                                Label("复制链接", systemImage: "link")
                            }
                        }
                    }
                }
            }
        }
    }

    private func songControls(visible: [Int]) -> some View {
        HStack {
            Menu {
                Picker("排序", selection: $sort) {
                    ForEach(PlaybackState.LibrarySort.allCases, id: \.self) { candidate in
                        Text(candidate.label).tag(candidate)
                    }
                }
                Toggle("仅收藏", isOn: $likedOnly)
                Toggle("我的关注", isOn: $followedOnly)
            } label: {
                Label(sort.label, systemImage: likedOnly || followedOnly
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

    private func selectionControls(visibleIDs: Set<DemoTrack.MediaID>, checked: Set<DemoTrack.MediaID>) -> some View {
        let allSelected = !visibleIDs.isEmpty && checked == visibleIDs
        return HStack {
            Button(allSelected ? "取消全选" : "全选") { selection = allSelected ? [] : visibleIDs }
                .disabled(visibleIDs.isEmpty)
                .frame(minHeight: 44)
            Spacer()
            Menu {
                Button {
                    let tracks = selectedTracks(in: visibleIDs)
                    Task { await player.appendToQueue(tracks) }
                    exitSelection()
                } label: {
                    Label("加入队列", systemImage: "text.badge.plus")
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
                                Task { await player.showAppendToast("已加入 \(added) 首到「\(playlist.name)」") }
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
                    .frame(minHeight: 44)
            }
            .disabled(checked.isEmpty)
        }
        .buttonStyle(.borderless)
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
                    Text(player.displayName(for: track.bvid, fallback: track.title))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    Text("\(track.artist) · \(PlaybackState.clockText(track.duration)) · \(player.playCount(for: track.bvid)) 次")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if !isSelecting && isCurrent && player.isPlaying {
                    PlayingBarsIndicator()
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelecting && isChecked ? [.isSelected] : [])
        .contextMenu {
            if !isSelecting {
                Button(action: onEnterSelection) {
                    Label("多选", systemImage: "checkmark.circle")
                }
                Button {
                    player.toggleRadioSeed(bvid: track.bvid, title: track.title)
                } label: {
                    Label(player.isSeededRadio(track.bvid) ? "从电台移出" : "加入电台",
                          systemImage: player.isSeededRadio(track.bvid) ? "dot.radiowaves.left.and.right.slash" : "dot.radiowaves.left.and.right")
                }
                Button {
                    player.toggleListenLater(track: track)
                } label: {
                    Label(player.isInListenLater(track.bvid) ? "从稍后听移出" : "加入稍后听",
                          systemImage: player.isInListenLater(track.bvid) ? "bookmark.slash" : "bookmark")
                }
                Button {
                    player.copyTrackLink(track.bilibiliURL)
                } label: {
                    Label("复制链接", systemImage: "link")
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
    /// UP主投稿入口（B站空间页的对应物）：sheet 自解析 UP主 mid 并拉
    /// 投稿（同 CommentsView 自取分页）。四门禁客户端早已备好，失败
    /// 整页降级——详情是增强不是依赖。
    @State private var isSpaceVideosPresented = false

    var body: some View {
        let indices = player.artistIndices(name)
        let albumGroups = PlaybackState.albumGroups(albums: indices.map { player.libraryTracks[$0].album })
        let popular = PlaybackState.popularTracks(indices.map { index in
            (index: index, plays: player.playCount(for: player.libraryTracks[index].bvid))
        }, limit: 5)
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
                        // feat 77 开始电台 (YTM's artist-page Radio pill):
                        // a seeded die roll picks one of the artist's own
                        // rows as the start track, then the radio's related
                        // material rolls on beyond the catalog.
                        Button {
                            Task { await player.playArtistRadio(name) }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "dot.radiowaves.left.and.right")
                                Text("开始电台")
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
        let indices = player.albumIndices(name)
        let albumArtist = indices.first.map { player.libraryTracks[$0].artist }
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
                        // feat 157 开始电台 (YTM's album-page Radio pill):
                        // the artist page's radio pill reaching this page —
                        // one seeded die roll picks one of the album's own
                        // rows as the start track, then the radio's related
                        // material rolls on beyond the catalog, exactly the
                        // playlist detail's radio contract.
                        Button {
                            let tracks = indices.map { player.libraryTracks[$0] }
                            Task { await player.playPlaylistRadio(tracks) }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "dot.radiowaves.left.and.right")
                                Text("开始电台")
                            }
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(.quaternary, in: Capsule())
                        }
                        .disabled(indices.isEmpty)
                    }
                }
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

    var body: some View {
        NavigationStack {
            List {
                ForEach(groups, id: \.name) { group in
                    LibraryGroupRow(icon: "square.stack", name: group.name, count: group.count) {
                        albumDetailName = group.name
                        isAlbumDetailPresented = true
                    }
                }
            }
            .overlay {
                if groups.isEmpty {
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
