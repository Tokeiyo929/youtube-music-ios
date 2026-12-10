import SwiftUI

/// The Songs library sheet (YTM's Library → Songs): every queue track
/// under search, liked-only, and one of three sort orders. The ordering
/// lives in the pure `PlaybackState.libraryRows` so the core test layer
/// pins it.
struct LibraryView: View {
    @Environment(MusicPlayerModel.self) private var player
    @State private var query = ""
    @State private var likedOnly = false
    /// feat 54 (YTM's subscribed channels): the 我的关注 filter keeps only
    /// the rows whose artist is followed, layered after the query + liked
    /// filters like the liked-only toggle.
    @State private var followedOnly = false
    @State private var sort: PlaybackState.LibrarySort = .title
    /// feat 60 (YTM's multi-select): the 曲库 batch mode, mirroring the
    /// playlist detail's checked rows — the selection holds queue indices,
    /// so actions ride the same pure batch helpers.
    @State private var isSelecting = false
    @State private var selection: Set<Int> = []

    /// Queue indices surviving the query + liked filters, the followed
    /// pass and the chosen sort — through the shared pure composite, so
    /// the row list and the 全部随机播放 button see one ordering (62).
    private var visibleIndices: [Int] {
        PlaybackState.libraryVisibleIndices(
            rows: player.queue.enumerated().map { row in
                (index: row.offset,
                 title: row.element.title,
                 artist: row.element.artist,
                 duration: row.element.duration)
            },
            bvids: player.queue.map(\.bvid),
            counts: player.playCounts,
            recentBvids: player.recentBvids,
            likedBvids: player.likedBvids,
            followedArtists: player.followedArtists,
            query: query,
            likedOnly: likedOnly,
            followedOnly: followedOnly,
            sort: sort)
    }

    var body: some View {
        let visible = visibleIndices
        @Bindable var player = player
        NavigationStack {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(Color.secondary)
                    TextField("搜索曲库", text: $query)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if !query.isEmpty {
                        Button { query = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(Color.secondary)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: 40)
                .background(.quaternary, in: Capsule())
                .padding(.horizontal, PlayerStyle.sidePadding)
                .padding(.top, 8)
                // YTM's Library primary chips (Downloads/Playlists/Songs/
                // Albums/Artists): quick entries to the library's other
                // faces. Playlists has no target here — playlist browsing
                // lives in the queue page (QueueView:420), and re-mounting
                // that surface over this sheet would double its presentation
                // site — so the row covers the four faces this sheet opens;
                // 歌曲 stays selected because it is this page.
                libraryFaceChips
                    .padding(.horizontal, PlayerStyle.sidePadding)
                    .padding(.top, 6)
                // The batch pills live in their own @ViewBuilder var: the
                // 15-era body sat at the type-check cliff and the
                // multiselect additions pushed the whole-body constraint
                // graph over (CI 47926227294 timed out at `var body` and
                // cascaded bogus scope errors into exitSelection).
                batchPills
                // 62's 全部随机播放 pill (YTM's Library Songs shuffle):
                // a fresh roll over exactly the rows the sheet shows —
                // hidden in batch mode, where selection owns the rows.
                if !isSelecting {
                    LibraryShuffleButton(disabled: visible.isEmpty) {
                        Task { await player.playLibraryShuffled(indices: visibleIndices) }
                    }
                    .padding(.horizontal, PlayerStyle.sidePadding)
                    .padding(.top, 8)
                }
                // Sort chips (YTM's 排序依据 row) plus the liked-only
                // toggle. Fixed size: squeezed CJK glyphs vanish.
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(PlaybackState.LibrarySort.allCases, id: \.self) { candidate in
                            Button {
                                sort = candidate
                            } label: {
                                Text(candidate.label)
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(sort == candidate ? Color.primary : Color.secondary)
                                    .padding(.horizontal, 14)
                                    .frame(height: 32)
                                    .background(sort == candidate ? Color.primary.opacity(0.15) : Color(uiColor: .quaternarySystemFill), in: Capsule())
                                    .fixedSize()
                            }
                        }
                        Button {
                            likedOnly.toggle()
                        } label: {
                            Text(likedOnly ? "仅收藏 ✓" : "仅收藏")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(likedOnly ? Color.primary : Color.secondary)
                                .padding(.horizontal, 14)
                                .frame(height: 32)
                                .background(likedOnly ? Color.primary.opacity(0.15) : Color(uiColor: .quaternarySystemFill), in: Capsule())
                                .fixedSize()
                        }
                        Button {
                            followedOnly.toggle()
                        } label: {
                            Text(followedOnly ? "我的关注 ✓" : "我的关注")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(followedOnly ? Color.primary : Color.secondary)
                                .padding(.horizontal, 14)
                                .frame(height: 32)
                                .background(followedOnly ? Color.primary.opacity(0.15) : Color(uiColor: .quaternarySystemFill), in: Capsule())
                                .fixedSize()
                        }
                        Spacer()
                    }
                    .padding(.horizontal, PlayerStyle.sidePadding)
                }
                .padding(.top, 6)
                List {
                    // 播放历史 entry (YTM's History page lives in the
                    // library): opens the History sheet over this sheet,
                    // every store entry bucketed by day.
                    Section {
                        Button {
                            player.isHistoryPresented = true
                        } label: {
                            Label("播放历史", systemImage: "clock.arrow.circlepath")
                                .foregroundStyle(Color.primary)
                        }
                        // 稍后听 entry (YTM's Listen Later, a system
                        // collection): opens its page with the entry count.
                        Button {
                            player.isListenLaterPresented = true
                        } label: {
                            Label(player.listenLaterBvids.isEmpty ? "稍后听" : "稍后听 · \(player.listenLaterBvids.count)",
                                  systemImage: "bookmark")
                                .foregroundStyle(Color.primary)
                        }
                        // 喜欢的歌曲 entry (YTM's Likes playlist, a system
                        // collection): opens its page with the entry count —
                        // newest like first, same row shape as 稍后听.
                        Button {
                            player.isLikedPresented = true
                        } label: {
                            Label(player.likedBvids.isEmpty ? "喜欢的歌曲" : "喜欢的歌曲 · \(player.likedBvids.count)",
                                  systemImage: "heart")
                                .foregroundStyle(Color.primary)
                        }
                        // 收藏夹导入 entry (feat 65, no YTM counterpart):
                        // opens the link/fid field sheet over this sheet,
                        // same row shape as the two above.
                        Button {
                            player.isFavImportPresented = true
                        } label: {
                            Label("导入收藏夹", systemImage: "square.and.arrow.down")
                                .foregroundStyle(Color.primary)
                        }
                        // 艺人 browse entry (YTM's Library → Artists tab,
                        // feat 78): the artistGroups rows over the queue,
                        // each tapping through to its artist page — same row
                        // shape as the collection entries above.
                        Button {
                            player.isLibraryArtistsPresented = true
                        } label: {
                            Label("艺人", systemImage: "person.3")
                                .foregroundStyle(Color.primary)
                        }
                        // 专辑 browse entry (YTM's Library → Albums tab,
                        // feat 78): the albums sibling of the 艺人 row above.
                        Button {
                            player.isLibraryAlbumsPresented = true
                        } label: {
                            Label("专辑", systemImage: "square.stack")
                                .foregroundStyle(Color.primary)
                        }
                    }
                    // 电台 (YTM's Library → radio seeds): the tracks 加入
                    // 电台-ed from the row menus, newest first. A seed row
                    // taps through the same playSearchResult lane the search
                    // sheet uses — firstCID resolution covers the bvid-only
                    // shape, and a seed already queued plays in place.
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
                                            // 播放中标记：radio on 且队列头就是
                                            // 这颗种子时点亮（与 titleBlock 的
                                            // 电台运行态行同源条件）。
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
                                        // 开始电台 (YTM's Start radio): the
                                        // seed rides startSearchResultRadio —
                                        // the bvid-only shape resolves its cid
                                        // through the same firstCID lane the
                                        // row tap uses, then seedRadio takes
                                        // the queue over with related songs
                                        // behind it and the radio toggle on.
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
                                        // 复制链接 (feat 94, YTM's share copy
                                        // link): bare watch URL to the
                                        // clipboard; the bottom toast confirms.
                                        Button {
                                            player.copyTrackLink(bvid: bvid)
                                        } label: {
                                            Label("复制链接", systemImage: "link")
                                        }
                                    }
                                }
                            }
                        }
                    }
                    ForEach(visible, id: \.self) { index in
                        LibraryRowButton(
                            index: index,
                            isSelecting: isSelecting,
                            isChecked: selection.contains(index),
                            onToggle: {
                                if selection.contains(index) {
                                    selection.remove(index)
                                } else {
                                    selection.insert(index)
                                }
                            },
                            onPlay: {
                                if index == player.queueIndex {
                                    player.togglePlayback()
                                } else {
                                    Task { await player.play(at: index) }
                                }
                            },
                            onEnterSelection: {
                                isSelecting = true
                                selection.insert(index)
                            })
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("曲库")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // feat 60: while selecting the trailing 完成 ends the batch
                // mode instead of the sheet (the playlist detail's exit).
                // sheet 时代普通模式的"完成"(isLibraryPresented=false)已摘 —
                // 曲库升为根 tab 后退出由 tab 栏完成(YTM 图4 顶栏无按钮)。
                ToolbarItem(placement: .topBarTrailing) {
                    if isSelecting {
                        Button("完成") { exitSelection() }
                    }
                }
            }
            .onAppear {
                // 60-library-multiselect's净零 probe drill: the harness
                // lands directly in the batch mode with the first two
                // visible rows checked (31-playlist-select's pattern).
                if player.harnessLibrarySelectDrill && !isSelecting {
                    isSelecting = true
                    selection = Set(visibleIndices.prefix(2))
                }
                // 收藏夹订阅 (feat 76): one silent sync pass when the
                // library opens — no bindings (or CI's empty pull legs)
                // make it a no-op, on device it pulls the newcomers.
                Task { _ = await player.syncFavSubscriptions() }
            }
        }
        // The History sheet lives over the 曲库 sheet (its 播放历史 entry is
        // the opener), on the view that actually holds a @Bindable player —
        // QueueView's @Environment has no $player projection (CI 47619089459).
        .sheet(isPresented: $player.isHistoryPresented) {
            HistoryPage().environment(player)
        }
        .sheet(isPresented: $player.isListenLaterPresented) {
            ListenLaterPage().environment(player)
        }
        // 喜欢的歌曲 sheet over the library (the Listen Later page's
        // sibling): like-ordered rows with the orphan title ladder.
        .sheet(isPresented: $player.isLikedPresented) {
            LikedSongsPage().environment(player)
        }
        // 收藏夹导入 sheet over the library (the History/Listen Later
        // page's sibling): the link field page owns its own progress line.
        .sheet(isPresented: $player.isFavImportPresented) {
            FavImportPage().environment(player)
        }
        // 艺人 browse sheet over the library (YTM's Library → Artists tab,
        // feat 78): grouped rows tapping through to the artist page.
        .sheet(isPresented: $player.isLibraryArtistsPresented) {
            LibraryArtistsPage().environment(player)
        }
        // 专辑 browse sheet over the library (YTM's Library → Albums tab,
        // feat 78): the albums sibling of the 艺人 sheet above.
        .sheet(isPresented: $player.isLibraryAlbumsPresented) {
            LibraryAlbumsPage().environment(player)
        }
        // 缓存 sheet over the library (the chip row's opener): like the
        // History/Artists sheets above, the flag is double-mounted with
        // the root — while this sheet is up the local site wins, after
        // dismissal the root's takes over.
        .sheet(isPresented: $player.isCacheManagerPresented) {
            CacheView().environment(player)
        }
    }

    /// The chip row above: kept out of body like batchPills — the whole
    /// body's constraint graph sat at the type-check cliff (CI
    /// 47926227294), so each added row is one identifier there.
    @ViewBuilder
    private var libraryFaceChips: some View {
        HStack(spacing: 8) {
            Button {
                player.isCacheManagerPresented = true
            } label: {
                chipLabel("缓存", selected: false)
            }
            // 歌曲 is this sheet itself: rendered selected, not tappable
            // noise that resets filters.
            Text("歌曲")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.primary)
                .padding(.horizontal, 14)
                .frame(height: 32)
                .background(Color.primary.opacity(0.15), in: Capsule())
                .fixedSize()
            Button {
                player.isLibraryAlbumsPresented = true
            } label: {
                chipLabel("专辑", selected: false)
            }
            Button {
                player.isLibraryArtistsPresented = true
            } label: {
                chipLabel("艺人", selected: false)
            }
            Spacer()
        }
    }

    /// One chip's capsule styling, the sort chips' visual contract.
    private func chipLabel(_ text: String, selected: Bool) -> some View {
        Text(text)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(selected ? Color.primary : Color.secondary)
            .padding(.horizontal, 14)
            .frame(height: 32)
            .background(selected ? Color.primary.opacity(0.15) : Color(uiColor: .quaternarySystemFill), in: Capsule())
            .fixedSize()
    }

    /// 60's batch pills (extracted from the sheet body: the whole-body
    /// constraint graph blew the type-check budget in CI 47926227294).
    /// A @ViewBuilder var keeps the if-branching legal outside `body`.
    @ViewBuilder
    private var batchPills: some View {
        if isSelecting {
            // Multi-select action pills (the playlist detail's
            // checked-row toolbar, over queue indices): the batch
            // runs through the same pure helpers, and the removal
            // pill silently drops the sounding row on the model
            // side.
            HStack(spacing: 10) {
                Button {
                    if selection.count == visibleIndices.count {
                        selection = []
                    } else {
                        selection = Set(visibleIndices)
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: selection.count == visibleIndices.count ? "circle" : "checkmark.circle")
                        Text(selection.count == visibleIndices.count ? "取消全选" : "全选")
                    }
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(Color.primary)
                    .padding(.horizontal, 18)
                    .frame(height: 42)
                    .background(.quaternary, in: Capsule())
                }
                Button {
                    let rows = player.queue.enumerated().map { row in
                        (index: row.offset, title: row.element.title,
                         artist: row.element.artist, duration: row.element.duration)
                    }
                    let indices = PlaybackState.batchQueueIndices(rows: rows, selected: selection)
                    Task { await player.appendIndicesToQueue(indices: indices) }
                    exitSelection()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "text.badge.plus")
                        Text("加队列")
                    }
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(Color.primary)
                    .padding(.horizontal, 18)
                    .frame(height: 42)
                    .background(.quaternary, in: Capsule())
                }
                .disabled(selection.isEmpty)
                // 61's third pill: batch-download the checked rows.
                // Unlike the other two it stays in the batch mode —
                // a multi-stop run must not cancel the next checked
                // row's picking, and the toasts arrive per attempt.
                Button {
                    player.downloadSelected(indices: selection)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.down.circle")
                        Text("下载")
                    }
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(Color.primary)
                    .padding(.horizontal, 18)
                    .frame(height: 42)
                    .background(.quaternary, in: Capsule())
                }
                .disabled(selection.isEmpty)
                // 79's fourth pill: 加入歌单 over the checked rows — the
                // queue multiselect's same funnel, append-only semantics
                // so already-saved rows stay put and the toast counts
                // only what joined.
                Menu {
                    ForEach(player.playlists, id: \.name) { playlist in
                        Button(playlist.name) {
                            let added = player.addIndicesToPlaylist(playlist.name, indices: selection)
                            if added > 0 {
                                Task { await player.showAppendToast("已加入 \(added) 首到「\(playlist.name)」") }
                            }
                            exitSelection()
                        }
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "music.note.list")
                        Text("加入歌单")
                    }
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(Color.primary)
                    .padding(.horizontal, 18)
                    .frame(height: 42)
                    .background(.quaternary, in: Capsule())
                }
                .disabled(selection.isEmpty)
                Button {
                    player.removeQueueIndices(indices: selection)
                    exitSelection()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "trash")
                        Text("移出")
                    }
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(Color.red)
                    .padding(.horizontal, 18)
                    .frame(height: 42)
                    .background(.quaternary, in: Capsule())
                }
                .disabled(selection.isEmpty)
            }
            .padding(.horizontal, PlayerStyle.sidePadding)
            .padding(.top, 4)
        }
    }

    /// feat 60: one exit path for the batch mode — both pills and the
    /// trailing 完成 drop the selection so a re-entry starts clean.
    private func exitSelection() {
        isSelecting = false
        selection = []
    }
}

/// 62's 全部随机播放 pill (YTM's Library Songs shuffle button): a dumb
/// capsule the sheet arms with the visible row count — the roll and the
/// queue takeover live on the model. A standalone struct keeps the
/// sheet's cliff-edge body light (the 47926227294 lesson).
private struct LibraryShuffleButton: View {
    let disabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "shuffle")
                Text("全部随机播放")
            }
            .font(.callout.weight(.semibold))
            .foregroundStyle(Color.primary)
            .frame(maxWidth: .infinity)
            .frame(height: 42)
            .background(.quaternary, in: Capsule())
        }
        .disabled(disabled)
    }
}

/// 60's library row (extracted from the sheet body: CI 47926227294 timed
/// out on the whole-body constraint graph at `var body` and cascaded
/// bogus scope errors into exitSelection — this row Button + contextMenu
/// was the heaviest sub-expression). The check column exists only while
/// selecting (YTM's selection UI swaps the row's leading space for the
/// mark); outside it a tap starts playback.
private struct LibraryRowButton: View {
    @Environment(MusicPlayerModel.self) private var player
    let index: Int
    let isSelecting: Bool
    let isChecked: Bool
    let onToggle: () -> Void
    let onPlay: () -> Void
    let onEnterSelection: () -> Void

    /// The row's track, resolved with a bounds guard. The queue can shrink
    /// underneath this row while the sheet is up — the 移出 pill itself
    /// removes on a presented sheet — and @Observable invalidation may
    /// re-evaluate a row with its captured index before ForEach's diff
    /// removes it (CI 47947552650 Index out of range after the drill's
    /// removeQueueIndices), so blind queue[index] here is a crash, not
    /// just a stale render.
    private var row: DemoTrack? {
        player.queue.indices.contains(index) ? player.queue[index] : nil
    }

    var body: some View {
        if let row {
            Button {
                // In the batch mode a row tap flips its check instead of
                // starting playback, like the playlist detail's checked rows.
                if isSelecting {
                    onToggle()
                } else {
                    onPlay()
                }
            } label: {
                HStack(spacing: 10) {
                    if isSelecting {
                        Image(systemName: isChecked ? "checkmark.circle.fill" : "circle")
                            .font(.body)
                            .foregroundStyle(isChecked ? Color.primary : Color.secondary)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(player.displayName(for: row.bvid, fallback: row.title))
                            .font(.body)
                            .foregroundStyle(Color.primary)
                            .lineLimit(1)
                        Text("\(row.artist) · \(PlaybackState.clockText(row.duration)) · \(player.playCount(for: row.bvid)) 次")
                            .font(.footnote)
                            .foregroundStyle(Color.secondary)
                            .lineLimit(1)
                    }
                }
            }
            .buttonStyle(.plain)
            // 加入电台 (YTM's radio membership in the row menu): flips the
            // bvid's seed membership; ✓ marks the ones already in the pool.
            .contextMenu {
                Button {
                    // The batch entry — the playlist detail's multi-select arm,
                    // here over the visible rows' queue indices.
                    onEnterSelection()
                } label: {
                    Label("多选", systemImage: "checkmark.circle")
                }
                Button {
                    player.toggleRadioSeed(bvid: row.bvid, title: row.title)
                } label: {
                    Label(player.isSeededRadio(row.bvid) ? "从电台移出" : "加入电台",
                          systemImage: player.isSeededRadio(row.bvid) ? "dot.radiowaves.left.and.right.slash" : "dot.radiowaves.left.and.right")
                }
                // 加入/移出稍后听 (YTM's row-menu Listen Later): the
                // ✓ marks the ones already collected, same language as
                // the radio menu above.
                Button {
                    player.toggleListenLater(track: row)
                } label: {
                    Label(player.isInListenLater(row.bvid) ? "从稍后听移出" : "加入稍后听",
                          systemImage: player.isInListenLater(row.bvid) ? "bookmark.slash" : "bookmark")
                }
                // 复制链接 (feat 94, YTM's share copy link): the canonical
                // watch URL straight to the clipboard; the bottom toast
                // confirms it.
                Button {
                    player.copyTrackLink(bvid: row.bvid)
                } label: {
                    Label("复制链接", systemImage: "link")
                }
            }
        }
    }
}

/// One playlist row in the queue sheet's 歌单 section: tap opens the list's
/// detail page, long-press renames or deletes it. A standalone view keeps
/// the method-call interpolation out of the queue List's type-check load;
/// the rename prompt is row-local (own @State + alert) so the queue List
/// carries zero extra load — the alert pushed over the cliff when it lived
/// on the sheet (run 47125986540).
struct PlaylistRow: View {
    @Environment(MusicPlayerModel.self) private var player
    let name: String
    let onOpen: () -> Void
    @State private var isRenaming = false
    @State private var renameDraft = ""
    @State private var isEditingCover = false
    @State private var coverDraft = ""
    @State private var isMerging = false
    // feat 80's row-local group prompt: 新建分组 uses the same alert
    // shape as the rename prompt so the queue List carries zero extra
    // type-check load.
    @State private var isCreatingGroup = false
    @State private var groupDraft = ""

    var body: some View {
        let indices = player.playlistIndices(name: name)
        let count = indices.count
        // 自定义封面优先 (feat 68): a single-element array makes the
        // collage component fill all four quadrants with the one image.
        let covers = player.playlistCoverURL(for: name).map { [$0] }
            ?? indices.prefix(4).map { player.queue[$0].artworkURL }
        Button {
            onOpen()
        } label: {
            HStack(spacing: 14) {
                PlaylistCover(covers: covers)
                VStack(alignment: .leading, spacing: 2) {
                    // 置顶徽标 (feat 70): a small pin rides the title so a
                    // pinned list is recognizable without reading order.
                    HStack(spacing: 5) {
                        Text(name)
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .lineLimit(1)
                        if player.isPlaylistPinned(name) {
                            Image(systemName: "pin.fill")
                                .font(.caption2)
                                .foregroundStyle(Color.secondary)
                        }
                    }
                    Text("\(count) 首")
                        .font(.caption)
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
            }
            .padding(.vertical, 4)
        }
        .contextMenu {
            // 置顶 (feat 70, YTM's pin to top): the label flips with the
            // state; the mirror re-sorts so pinned lists lead the section.
            Button {
                player.togglePlaylistPin(name)
            } label: {
                Label(player.isPlaylistPinned(name) ? "取消置顶" : "置顶歌单",
                      systemImage: player.isPlaylistPinned(name) ? "pin.slash" : "pin")
            }
            Button("重命名歌单") {
                renameDraft = name
                isRenaming = true
            }
            // 自定义封面 (feat 68): same row-local alert shape as the
            // rename prompt; 恢复默认封面 only shows when a custom URL
            // exists, like 67's 恢复原名.
            Button("自定义封面") {
                coverDraft = player.playlistCovers[name] ?? ""
                isEditingCover = true
            }
            if player.playlistCovers[name] != nil {
                Button("恢复默认封面") { player.removePlaylistCover(for: name) }
            }
            // 合并 (feat 69): only worth a menu entry when another list
            // exists to merge into; the picker lives in a row-local sheet.
            if player.playlists.count >= 2 {
                Button("合并到其他歌单…") { isMerging = true }
            }
            // 去重 (feat 98, YTM's playlist edit dedupe): keeps the first
            // occurrence of every track, reports the drop count in a
            // toast; an empty list folds to zero and the toast still
            // lands.
            Button {
                Task {
                    let removed = player.deduplicatePlaylist(name)
                    await player.showAppendToast("去重完成：移除 \(removed) 首重复")
                }
            } label: {
                Label("移除重复歌曲", systemImage: "square.on.square.intersection.dashed")
            }
            // 收藏夹订阅 (feat 76): a bound list gets its manual sync row
            // (the toast says what landed) plus the unsubscribe row — both
            // ride the model's store wrappers, the sync reusing the import
            // funnel's write chain.
            if let sub = player.favSubscription(for: name) {
                Button {
                    Task {
                        if let summary = await player.syncFavSubscriptions() {
                            await player.showAppendToast(summary)
                        }
                    }
                } label: {
                    Label("同步收藏夹新增", systemImage: "arrow.triangle.2.circlepath")
                }
                Button(role: .destructive) {
                    player.removeFavSubscription(fid: sub.fid)
                } label: {
                    Label("取消订阅收藏夹", systemImage: "bell.slash")
                }
            }
            // 分组 (feat 80, YTM's playlist folders): the Move-to-group
            // submenu lists every live group plus a 新建分组… row-local
            // prompt; the current group reads a ✓. One group per list —
            // re-assigning moves it, and a bound list also gets the
            // 移出分组 row.
            Menu {
                ForEach(player.playlistGroupNames, id: \.self) { group in
                    Button {
                        player.assignPlaylist(name, to: group)
                    } label: {
                        if player.playlistGroup(for: name) == group {
                            Label(group, systemImage: "checkmark")
                        } else {
                            Text(group)
                        }
                    }
                }
                Button("新建分组…") {
                    groupDraft = ""
                    isCreatingGroup = true
                }
            } label: {
                if let current = player.playlistGroup(for: name) {
                    Label(current, systemImage: "folder")
                } else {
                    Label("移入分组", systemImage: "folder.badge.plus")
                }
            }
            if player.playlistGroup(for: name) != nil {
                Button("移出分组") { player.unassignPlaylist(name) }
            }
            Button("删除歌单", role: .destructive) { player.deletePlaylist(name) }
        }
        .alert("新建分组", isPresented: $isCreatingGroup) {
            TextField("分组名称", text: $groupDraft)
            Button("保存") {
                let trimmed = groupDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { return }
                player.assignPlaylist(name, to: trimmed)
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("新建分组并把这份歌单移进去")
        }
        .alert("重命名歌单", isPresented: $isRenaming) {
            TextField("歌单名称", text: $renameDraft)
            Button("保存") {
                player.renamePlaylist(name, to: renameDraft)
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("重命名不改歌单里的曲目")
        }
        .alert("自定义封面", isPresented: $isEditingCover) {
            TextField("封面图片 URL", text: $coverDraft)
            Button("保存") {
                player.setPlaylistCover(coverDraft, for: name)
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("粘贴图片链接；留空恢复自动拼贴")
        }
        .sheet(isPresented: $isMerging) {
            MergePlaylistSheet(source: name)
        }
    }
}

/// The queue sheet's 歌单 section (feat 80, YTM's playlist folders): the
/// page's rows split into their group blocks — one Section per group, a
/// name-ascending header whose context menu carries 播放分组/加入队列
/// (feat 81's group takeover/append over the flattened members),
/// 重命名分组 (feat 82's row-local prompt, same @State+alert shape as
/// PlaylistRow's 新建分组…) and
/// 删除分组 (members fold back to ungrouped, the lists themselves
/// stay) — and the
/// ungrouped tail keeps the page's own order under the plain 歌单
/// header. The partition rides the pure function so the core layer pins
/// both orders; the nested ForEach lives here so the queue List's body
/// stays off the type-check cliff.
struct PlaylistsSection: View {
    @Environment(MusicPlayerModel.self) private var player
    let onOpen: (String) -> Void
    // Row-local rename prompt state (feat 82): kept here so the queue
    // List's body never hosts it.
    @State private var renamingGroup = ""
    @State private var renameDraft = ""
    @State private var isRenamingGroup = false

    var body: some View {
        let partition = PlaybackState.playlistGroupsPartition(
            playlists: player.playlists,
            groups: player.playlistGroups,
            collapsed: player.collapsedPlaylistGroups,
            order: player.playlistGroupOrder)
        Group {
            ForEach(partition.grouped, id: \.group) { block in
                Section {
                    ForEach(block.names, id: \.self) { name in
                        PlaylistRow(name: name) { onOpen(name) }
                    }
                } header: {
                    Text(block.group)
                        .contextMenu {
                            Button {
                                Task { await player.playPlaylistGroup(block.group) }
                            } label: {
                                Label("播放分组", systemImage: "play.fill")
                            }
                            Button {
                                Task { await player.appendPlaylistGroup(block.group) }
                            } label: {
                                Label("加入队列", systemImage: "text.badge.plus")
                            }
                            Button {
                                renamingGroup = block.group
                                renameDraft = block.group
                                isRenamingGroup = true
                            } label: {
                                Label("重命名分组", systemImage: "pencil")
                            }
                            Button {
                                player.togglePlaylistGroupCollapsed(block.group)
                            } label: {
                                Label(player.collapsedPlaylistGroups.contains(block.group) ? "展开分组" : "折叠分组",
                                      systemImage: player.collapsedPlaylistGroups.contains(block.group) ? "chevron.up" : "chevron.down")
                            }
                            Button {
                                player.movePlaylistGroup(block.group, up: true)
                            } label: {
                                Label("上移分组", systemImage: "arrow.up.to.line")
                            }
                            Button {
                                player.movePlaylistGroup(block.group, up: false)
                            } label: {
                                Label("下移分组", systemImage: "arrow.down.to.line")
                            }
                            Divider()
                            Button(role: .destructive) {
                                player.deletePlaylistGroup(block.group)
                            } label: {
                                Label("删除分组", systemImage: "folder.badge.minus")
                            }
                        }
                }
            }
            if !partition.ungrouped.isEmpty {
                Section("歌单") {
                    ForEach(partition.ungrouped, id: \.self) { name in
                        PlaylistRow(name: name) { onOpen(name) }
                    }
                }
            }
        }
        .alert("重命名分组", isPresented: $isRenamingGroup) {
            TextField("分组名称", text: $renameDraft)
            Button("保存") {
                player.renamePlaylistGroup(renamingGroup, to: renameDraft)
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("重命名不改分组里的歌单")
        }
    }
}

/// The playlist merge confirm face (feat 69's 合并到其他歌单): pick the
/// target among the other lists, optionally drop the source on merge.
/// A picker can't live in an alert, so this is its own sheet; the
/// NavigationStack lives inside the sheet or the toolbar never renders
/// (bare-presentation rule).
struct MergePlaylistSheet: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    let source: String
    @State private var target: String?
    @State private var deleteSource = false

    private var candidates: [String] {
        player.playlists.map(\.name).filter { $0 != source }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("把「\(source)」合并到") {
                    ForEach(candidates, id: \.self) { name in
                        Button {
                            target = name
                        } label: {
                            HStack {
                                Text(name)
                                    .foregroundStyle(Color.primary)
                                Spacer()
                                if target == name {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(Color.accentColor)
                                }
                            }
                        }
                    }
                    if target != nil {
                        Toggle("合并后删除本歌单", isOn: $deleteSource)
                    }
                }
            }
            .navigationTitle("合并歌单")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("合并") {
                        guard let target else { return }
                        player.mergePlaylist(from: source, into: target, deleteSource: deleteSource)
                        dismiss()
                    }
                    .disabled(target == nil)
                }
            }
        }
    }
}

/// A playlist row's cover (YTM's collage): the list's first tracks'
/// artwork tiled two-by-two, repeated to fill all four quadrants; a list
/// with no catalog rows falls back to the placeholder glyph. Standalone
/// view, same type-check-cliff rule as PlaylistRow.
private struct PlaylistCover: View {
    let covers: [URL]
    /// Rows wear the compact 34pt tile; the detail header scales the same
    /// collage up (YTM's playlist page hero).
    var size: CGFloat = 34

    var body: some View {
        Group {
            if covers.isEmpty {
                Image(systemName: "music.note.list")
                    .font(size >= 64 ? .largeTitle : .body)
                    .foregroundStyle(Color.primary)
            } else {
                let slots = (0..<4).map { covers[$0 % covers.count] }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 1), GridItem(.flexible(), spacing: 1)], spacing: 1) {
                    ForEach(slots.indices, id: \.self) { index in
                        AsyncImage(url: slots[index]) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            Color(uiColor: .tertiarySystemFill)
                        }
                    }
                }
            }
        }
        .frame(width: size, height: size)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: size * 0.18))
        .clipShape(RoundedRectangle(cornerRadius: size * 0.18))
    }
}

/// 每日混合's single row (YTM's Daily Mix card): the mix's count and a
/// play action that takes the queue over in scored order. Standalone
/// view, same type-check-cliff rule as PlaylistRow.

/// 歌单 detail (YTM's playlist page): the list's own tracks in playlist
/// order behind a 播放全部 header; 加入队列 lines the rows up without
/// touching playback, and long-press removes a row from the list.
/// Standalone view, same type-check-cliff rule as PlaylistRow.

struct PlaylistDetailView: View {
    @Environment(MusicPlayerModel.self) private var player
    let name: String
    /// Edit mode (YTM's playlist page 编辑 button): drag handles move rows
    /// through the stored playlist order. Explicit cases — the ternary
    /// inference chokes the app target's compiler.
    @State private var isReordering = false
    /// 缓存全部 runs the row cache loop one track at a time; the pill
    /// disables itself until the sweep ends (cached rows short-circuit).
    @State private var isCachingAll = false
    /// 排序 (YTM's playlist "Sort by" menu): display-only reordering; the
    /// stored order stays intact and drag reordering pins back to custom.
    @State private var sortKey: PlaylistSortKey = .custom
    /// 内搜索 (YTM's 在此播放列表中搜索): filters the displayed rows only;
    /// the stored playlist order stays untouched. Search and drag reordering
    /// are mutually exclusive — a filtered subset can't map moves back to
    /// the stored order.
    @State private var query = ""
    /// 多选 (YTM's playlist long-press multi-select): rows show checkmark
    /// circles and taps toggle membership. Explicit case — the ternary
    /// inference chokes the app target's compiler.
    @State private var isSelecting = false
    /// The checked queue indices — stable identity, so a sort or filter
    /// flip never reshuffles what the user checked. Actions project it
    /// through the stored order (batchQueueIndices).
    @State private var selection: Set<Int> = []
    /// 编辑描述 (feat 85): the hero's prose blurb edits through a
    /// row-local alert — the same @State+alert shape as the rename prompt,
    /// so the queue List carries zero extra load.
    @State private var isEditingDescription = false
    @State private var descriptionDraft = ""

    var body: some View {
        let indices = player.playlistIndices(name: name)
        let rows = indices.map { index in
            (index: index, title: player.queue[index].title, artist: player.queue[index].artist, duration: player.queue[index].duration)
        }
        // Filter the row tuples (title/artist match), then sort — the sort
        // is a permutation, so filtering first lands on the same subset in
        // the same order as filtering the sorted display.
        let visible = PlaybackState.playlistSorted(
            PlaybackState.playlistFiltered(rows, query: query),
            key: isReordering ? .custom : sortKey
        )
        // 自定义封面优先 (feat 68): a single-element array makes the
        // collage component fill all four quadrants with the one image.
        let covers = player.playlistCoverURL(for: name).map { [$0] }
            ?? indices.prefix(4).map { player.queue[$0].artworkURL }
        // NavigationStack host: the sheet presents this view bare, and
        // .toolbar needs a navigation context — without the stack the
        // 已选 N/完成 and 编辑/排序/分享 items never rendered (both call
        // sites present the view directly; CI 47665606429's capture froze
        // no bar at all).
        NavigationStack {
        List {
            // Hero header (YTM's playlist page top): the big collage cover
            // beside the name and track count — plus the prose blurb
            // (feat 85) and the pencil that edits it.
            Section {
                HStack(spacing: 16) {
                    PlaylistCover(covers: covers, size: 92)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(name)
                            .font(.title3.bold())
                            .foregroundStyle(Color.primary)
                            .lineLimit(3)
                        Text(player.runtimeSummary(indices))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(Color.secondary)
                        let description = player.playlistDescription(for: name)
                        if !description.isEmpty {
                            Text(description)
                                .font(.subheadline)
                                .foregroundStyle(Color.secondary)
                                .lineLimit(4)
                        }
                    }
                    Spacer()
                    // 编辑描述 (feat 85): the pencil pre-fills the draft with
                    // the current prose so a cancel lands back where it
                    // started. borderless keeps the tap target inside the
                    // icon instead of the whole hero row.
                    Button {
                        descriptionDraft = player.playlistDescription(for: name)
                        isEditingDescription = true
                    } label: {
                        Image(systemName: "square.and.pencil")
                            .font(.subheadline)
                            .foregroundStyle(Color.secondary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.vertical, 4)
            }
            if !indices.isEmpty {
                // 内搜索 (YTM's 在此播放列表中搜索): a queue-page-style capsule
                // over the rows. Typing is locked out during 编辑 so the drag
                // handles always see the full stored order.
                Section {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(Color.secondary)
                        TextField("搜索此歌单", text: $query)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .disabled(isReordering || isSelecting)
                        if !query.isEmpty {
                            Button { query = "" } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(Color.secondary)
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .background(.quaternary, in: Capsule())
                }
                .listRowBackground(Color.clear)
            }
            Section {
                if isSelecting {
                    // 多选's action pills (YTM's checked-row toolbar): the
                    // batch runs in the playlist's stored order through
                    // batchQueueIndices, and either action ends the mode.
                    HStack(spacing: 10) {
                        Button {
                            if selection.count == indices.count {
                                selection = []
                            } else {
                                selection = Set(indices)
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: selection.count == indices.count ? "circle" : "checkmark.circle")
                                Text(selection.count == indices.count ? "取消全选" : "全选")
                            }
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(.quaternary, in: Capsule())
                        }
                        Button {
                            Task {
                                await player.appendIndicesToQueue(indices: PlaybackState.batchQueueIndices(rows: rows, selected: selection))
                                exitSelection()
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "text.badge.plus")
                                Text("加队列")
                            }
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(.quaternary, in: Capsule())
                        }
                        .disabled(selection.isEmpty)
                        Button(role: .destructive) {
                            player.removePlaylistTracks(name: name, indices: PlaybackState.batchQueueIndices(rows: rows, selected: selection))
                            exitSelection()
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "trash")
                                Text("移除")
                            }
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Color.red)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(.quaternary, in: Capsule())
                        }
                        .disabled(selection.isEmpty)
                    }
                } else {
                // Three pills overflow narrow phones; the row scrolls
                // sideways instead of clipping.
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                    Button {
                        Task { await player.playPlaylist(name) }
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
                    // 随机播放 (YTM's playlist page second button): same
                    // takeover with shuffle armed.
                    Button {
                        Task { await player.playPlaylistShuffled(name) }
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
                    // 加入队列 (YTM's playlist add-to-queue): the list's rows
                    // line up at the queue's tail without touching playback.
                    Button {
                        Task { await player.appendPlaylist(name) }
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
                    // 缓存全部 (YTM's playlist download): sweeps every row
                    // through cacheTrack; rows already on disk skip out.
                    Button {
                        Task {
                            isCachingAll = true
                            for index in indices { await player.cacheTrack(at: index) }
                            isCachingAll = false
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.down.circle")
                            Text("缓存全部")
                        }
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .padding(.horizontal, 18)
                        .frame(height: 42)
                        .background(.quaternary, in: Capsule())
                    }
                    .disabled(indices.isEmpty || isCachingAll)
                    }
                }
                }
                ForEach(Array(visible.enumerated()), id: \.offset) { _, index in
                    PlaylistDetailRow(index: index, playlist: name,
                                      isSelecting: isSelecting,
                                      isChecked: selection.contains(index),
                                      onEnterSelection: { enterSelection(at: index) },
                                      onToggle: { toggleSelection(at: index) })
                }
                .onMove { source, destination in
                    // A filtered subset can't map moves back to the stored
                    // order; 编辑 and search are kept mutually exclusive.
                    guard query.isEmpty else { return }
                    player.reorderPlaylist(name: name, from: source, to: destination)
                }
                if !query.isEmpty, visible.isEmpty {
                    Text("没有匹配的歌曲")
                        .font(.callout)
                        .foregroundStyle(Color.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        }
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if isSelecting {
                ToolbarItem(placement: .topBarLeading) {
                    Text("已选 \(selection.count)")
                        .font(.callout.monospacedDigit())
                        .foregroundStyle(Color.secondary)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { exitSelection() }
                }
            } else {
                ToolbarItem(placement: .topBarTrailing) {
                    // 编辑 re-enters the stored order first (YTM's custom order):
                    // drag handles only make sense over the real sequence, so it
                    // waits for any search filter to clear first.
                    Button(isReordering ? "完成" : "编辑") {
                        isReordering.toggle()
                        if isReordering {
                            sortKey = .custom
                            query = ""
                        }
                    }
                    .disabled(!isReordering && !query.isEmpty)
                }
                // 排序 (YTM's playlist "Sort by" menu): a display-only reorder;
                // the stored order and edit mode stay untouched.
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Picker("排序方式", selection: $sortKey) {
                            Text("自定义顺序").tag(PlaylistSortKey.custom)
                            Text("标题").tag(PlaylistSortKey.title)
                            Text("艺人").tag(PlaylistSortKey.artist)
                            Text("时长").tag(PlaylistSortKey.duration)
                        }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down")
                    }
                    .disabled(indices.isEmpty || isReordering)
                }
                // 分享 (YTM's playlist share): plain-text export through the
                // system sheet.
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: player.playlistShareText(name)) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .disabled(indices.isEmpty)
                }
            }
        }
        .environment(\.editMode, .constant(isReordering ? EditMode.active : EditMode.inactive))
        .appColorScheme()
        .alert("编辑描述", isPresented: $isEditingDescription) {
            TextField("描述", text: $descriptionDraft)
            Button("保存") {
                player.setPlaylistDescription(descriptionDraft, for: name)
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("留空则清除描述")
        }
        .onAppear {
            // 31-playlist-select's drill: the probe arms the flag before
            // the harness sheet presents, so onAppear lands straight in
            // 多选 with the first two rows checked — the capture freezes
            // the mode surface without UI automation (the same
            // onAppear-consumes-the-key pattern as the History page).
            if player.harnessPlaylistSelectDrill {
                player.harnessPlaylistSelectDrill = false
                isSelecting = true
                selection = Set(player.playlistIndices(name: name).prefix(2))
                player.note("select drill armed")
            }
            // 85-description's drill: raise 编辑描述 over the detail sheet
            // with the draft pre-filled from the store (the same
            // onAppear-consumes-the-key pattern as the select drill). The
            // raise lands on a Task beat so the alert isn't swallowed by
            // the sheet's own entrance animation.
            if player.harnessPlaylistDescriptionDrill {
                player.harnessPlaylistDescriptionDrill = false
                descriptionDraft = player.playlistDescription(for: name)
                player.note("description drill armed")
                Task<Void, Never> {
                    try? await Task.sleep(nanoseconds: 900_000_000)
                    isEditingDescription = true
                }
            }
        }
    }

    /// Enters 多选 from a row's context menu with that row checked. A no-op
    /// when already selecting — the context menu stays reachable under the
    /// checkmarks and re-firing it must not reset the selection.
    private func enterSelection(at index: Int) {
        guard !isSelecting else { return }
        isSelecting = true
        selection = [index]
    }

    private func toggleSelection(at index: Int) {
        if selection.contains(index) {
            selection.remove(index)
        } else {
            selection.insert(index)
        }
    }

    private func exitSelection() {
        isSelecting = false
        selection = []
    }
}

/// The artist page (YTM's artist page): a big icon hero beside the name
/// and track count, the 播放全部/随机播放/加入队列 pills, then every catalog
/// track by that artist in catalog order. QueueRow keeps the generic row menu.
struct ArtistDetailView: View {
    @Environment(MusicPlayerModel.self) private var player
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
        let albumGroups = PlaybackState.albumGroups(albums: indices.map { player.queue[$0].album })
        let popular = PlaybackState.popularTracks(indices.map { index in
            (index: index, plays: player.playCount(for: player.queue[index].bvid))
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
                    QueueRow(index: index, icon: "music.person", highlightsPlaying: true)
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
        .sheet(isPresented: $isAlbumDetailPresented) {
            AlbumDetailView(name: albumDetailName)
        }
        .sheet(isPresented: $isSpaceVideosPresented) {
            SpaceVideosView(artistName: name)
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
        let albumArtist = indices.first.map { player.queue[$0].artist }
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
                    }
                }
                ForEach(Array(indices.enumerated()), id: \.offset) { _, index in
                    QueueRow(index: index, icon: "music.note.list", highlightsPlaying: true)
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
        .sheet(isPresented: $isArtistDetailPresented) {
            ArtistDetailView(name: artistDetailName)
        }
        .sheet(isPresented: $isSiblingAlbumPresented) {
            AlbumDetailView(name: siblingAlbumName)
        }
        .appColorScheme()
    }
}

/// One row of the 歌单 detail: tap plays that track, long-press folds it
/// out of the list (YTM's remove from playlist).
private struct PlaylistDetailRow: View {
    @Environment(MusicPlayerModel.self) private var player
    let index: Int
    let playlist: String
    /// 多选 state from the parent page: checkmark circles replace the
    /// note/speaker icon and a tap toggles membership instead of playing.
    let isSelecting: Bool
    let isChecked: Bool
    let onEnterSelection: () -> Void
    let onToggle: () -> Void

    var body: some View {
        // Stale-input hardening: index is a queue subscript handed down by
        // the parent's render pass. A queue rewrite between parent renders
        // (harness probe 32 seeds a 5-row queue under the still-live drill
        // sheet — CI 47675115703's ContiguousArrayBuffer.swift:690 fatal,
        // reproduced across the 44UI/45/46/47 runs) left this row's next
        // body pass subscripting past the new count. Render nothing; the
        // parent drops the row on its own next pass.
        if index < player.queue.count {
            rowContent
        } else {
            EmptyView()
        }
    }

    private var rowContent: some View {
        // View.body is implicitly @ViewBuilder, so the icon/tint picks must
        // be declarative lets with ternaries — bare if/else assignment
        // statements fail buildExpression (CI 47665339883). rowContent is a
        // plain computed view: single return, no builder needed.
        let item = player.queue[index]
        let isCurrent = index == player.queueIndex
        let leadingIcon = isSelecting
            ? (isChecked ? "checkmark.circle.fill" : "circle")
            : (isCurrent ? "speaker.wave.2.fill" : "music.note")
        let leadingTint: Color = (isSelecting || isCurrent) ? .primary : .secondary
        return Button {
            if isSelecting {
                onToggle()
            } else {
                player.isQueuePresented = false
                Task { await player.play(at: index) }
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: leadingIcon)
                    .foregroundStyle(leadingTint)
                VStack(alignment: .leading, spacing: 2) {
                    // Version badge (the queue row's release-form pill):
                    // playlist pages carry it too, so 翻唱/DJ版 stay visible
                    // wherever the row lives. Fixed size — squeezed CJK
                    // glyphs vanish (minimumScaleFactor lesson).
                    HStack(spacing: 6) {
                        Text(player.displayName(for: item.bvid, fallback: item.title))
                            .font(index == player.queueIndex ? .body.bold() : .body)
                            .foregroundStyle(Color.primary)
                            .lineLimit(1)
                        if let badge = TrackVersion(raw: item.version) {
                            Text(badge.label)
                                .font(.caption2)
                                .foregroundStyle(Color.secondary)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(Color.primary.opacity(0.15)))
                                .fixedSize()
                        }
                    }
                    Text(item.artist)
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                }
                if player.isAudioCached(item) {
                    // Smart Downloads badge, same one the queue rows show:
                    // this row plays from disk even with no network.
                    Image(systemName: "arrow.down.circle.fill")
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
            }
        }
        .contextMenu {
            // 多选 entry (YTM's long-press multi-select): the context menu
            // is already the row's learned long-press gesture, so the mode
            // hangs off it instead of fighting it with a second gesture.
            Button {
                onEnterSelection()
            } label: {
                Label("多选", systemImage: "checkmark.circle")
            }
            Button(role: .destructive) {
                player.togglePlaylist(playlist, bvid: item.bvid)
            } label: {
                Label("从歌单移除", systemImage: "minus.circle")
            }
        }
    }
}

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
        PlaybackState.artistGroups(artists: player.queue.map(\.artist))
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
        PlaybackState.albumGroups(albums: player.queue.map(\.album))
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
