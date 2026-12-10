import SwiftUI
import UIKit

/// One rendered History bucket in the queue sheet: the section label and
/// its queue indices, Identifiable so the List's ForEach keys sections by
/// label without tuple keypath edge cases.
private struct HistorySection: Identifiable {
    let label: String
    let indices: [Int]
    var id: String { label }
    /// Group-qualified row identity: a bare enumerated offset would collide
    /// across the sibling sections sharing this List's identity space (the
    /// queue rows above key on the Int queue index, liked and chart rows on
    /// their own offsets).
    var identifiableIndices: [(id: String, index: Int)] {
        indices.enumerated().map { ("\(id)#\($0.offset)", $0.element) }
    }
}

/// Stable scroll anchor at the top of the 最近播放 block, for the smoke
/// tour's history capture. Kept off the row identity space above.
private enum HistoryScrollAnchor {
    static let id = "history-block-top"
}

struct QueueView: View {
    @Environment(MusicPlayerModel.self) private var player
    @State private var query = ""
    /// Search filter chips (YTM's 全部/歌曲/艺人 row): the scope the query
    /// matches under while searching.
    @State private var searchScope: SearchScope = .all
    /// Version filter chips (the release-form row under the scope chips):
    /// narrows the hits to one 发行形态 while searching.
    @State private var versionFilter: VersionFilter = .all
    /// Recent search terms (YouTube Music's search history): suggestions
    /// under the field while it is empty, persisted across launches.
    @State private var searchHistory = LocalSearchHistory.all()
    /// Jump-to-playing token: the toolbar button sits outside the
    /// ScrollViewReader scope, so the tap increments this counter and an
    /// onChange inside the reader performs the scroll.
    @State private var jumpToken = 0
    /// Reorder mode (Up Next's drag handles). Kept explicit — tapping a row
    /// plays it, so drag and tap must never fight for the same gesture.
    @State private var isReordering = false
    /// 72's queue multiselect (the library multiselect's batch mode over
    /// queue rows): the checked indices live in a Set and the batch pills
    /// act on them. Entering from a row's menu pre-checks that row.
    @State private var isSelecting = false
    @State private var selection: Set<Int> = []
    /// 歌单 detail sheet (YTM's playlist page): tapping a 歌单 row browses
    /// the list's own tracks, with 播放全部 and per-row removal.
    @State private var isPlaylistDetailPresented = false
    @State private var detailPlaylistName = ""
    /// The artist page, opened from a 艺人 library row.
    @State private var isArtistDetailPresented = false
    @State private var artistDetailName = ""
    /// The album page, opened from a 专辑 library row.
    @State private var isAlbumDetailPresented = false
    @State private var albumDetailName = ""
    /// 保存为歌单 naming alert: the prompt asks for the list name, 保存
    /// commits the whole Up Next into it.
    @State private var isSaveQueuePrompted = false
    @State private var saveQueueName = ""

    /// Commits the current term to the persisted history (dedupe + cap in
    /// the pure helper). Blank queries record nothing.
    private func recordSearch() {
        let updated = LocalSearchHistory.updated(searchHistory, with: query)
        guard updated != searchHistory else { return }
        searchHistory = updated
        LocalSearchHistory.save(updated)
    }

    /// Indices surviving the search filter (scope + version chips), in
    /// queue order; each stays an original-queue index so tapping a row
    /// still plays the right track.
    private var visibleIndices: [Int] {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if query.isEmpty, versionFilter == .all { return Array(player.queue.indices) }
        return player.queue.indices.filter {
            PlaybackState.searchPasses(scope: searchScope,
                                       title: player.queue[$0].title,
                                       artist: player.queue[$0].artist,
                                       query: query)
                && PlaybackState.versionPasses(version: player.queue[$0].version,
                                               filter: versionFilter)
        }
    }

    private var historySections: [HistorySection] {
        var positions: [String: Int] = [:]
        for (index, item) in player.queue.enumerated() { positions[item.bvid] = index }
        return LocalPlayHistory.groups(from: player.historyTally()).compactMap { group in
            let indices = group.bvids.compactMap { positions[$0] }
            return indices.isEmpty ? nil : HistorySection(label: group.label, indices: indices)
        }
    }

    private var likedRows: [(id: String, index: Int)] {
        player.queue.indices.compactMap { index in
            guard player.likedBvids.contains(player.queue[index].bvid) else { return nil }
            return (id: "liked#\(index)", index: index)
        }
    }

    private var chartRows: [(id: String, rank: Int, index: Int)] {
        let indices = PlaybackState.playlistOrder(catalogBvids: player.queue.map(\.bvid), wanted: player.hotChartBvids)
        return indices.enumerated().map { ("chart#\($0.element)", $0.offset + 1, $0.element) }
    }

    /// The 艺人 section's rows (YTM's library artists): distinct artists
    /// with their catalog counts, grouped by the pure helper.
    private var artistGroups: [(name: String, count: Int)] {
        PlaybackState.artistGroups(artists: player.queue.map(\.artist))
    }

    /// The 专辑 section's rows (YTM's library albums): distinct albums
    /// with their catalog counts, grouped by the pure helper.
    private var albumGroups: [(name: String, count: Int)] {
        PlaybackState.albumGroups(albums: player.queue.map(\.album))
    }

    var body: some View {
        let visible = visibleIndices
        let history = query.isEmpty ? historySections : []
        let liked = query.isEmpty ? likedRows : []
        let chart = query.isEmpty ? chartRows : []
        let artists = query.isEmpty ? artistGroups : []
        let albums = query.isEmpty ? albumGroups : []
        let dailyMixCount = query.isEmpty ? player.dailyMixBvids.count : 0
        let supermixCount = query.isEmpty ? player.supermixBvids.count : 0
        NavigationStack {
            ScrollViewReader { proxy in
                VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(Color.secondary)
                    TextField("搜索队列", text: $query)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onSubmit { recordSearch() }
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
                // 72's batch pills live in their own @ViewBuilder var (the
                // library multiselect's toolbar over queue rows — the 60
                // body type-check cliff lesson, same extraction).
                batchPills
                if !player.queue.isEmpty {
                    // YouTube Music's playlist duration line under the
                    // queue title: how long the whole queue runs.
                    Text(PlaybackState.queueSummary(
                        count: player.queue.count,
                        totalSeconds: player.queue.reduce(0) { $0 + $1.duration }
                    ))
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(Color.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, PlayerStyle.sidePadding)
                    .padding(.top, 6)
                    // feat 96's remaining line beside the total: the header
                    // also says what's ahead of the playing row (YTM's
                    // "45 min left"), hidden at the queue's tail where
                    // nothing follows.
                    if player.queueIndex + 1 < player.queue.count {
                        Text(PlaybackState.queueRemainder(
                            count: player.queue.count - player.queueIndex - 1,
                            totalSeconds: player.queue.dropFirst(player.queueIndex + 1).reduce(0) { $0 + $1.duration }
                        ))
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(Color.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, PlayerStyle.sidePadding)
                        .padding(.top, 2)
                    }
                }
                // Search filter chips (YTM's results-page filter row): the
                // chips appear with the query and scope its matches.
                if !query.isEmpty {
                    HStack(spacing: 8) {
                        ForEach(SearchScope.allCases, id: \.self) { scope in
                            Button {
                                searchScope = scope
                            } label: {
                                Text(PlaybackState.searchScopeLabel(scope))
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(searchScope == scope ? Color.primary : Color.secondary)
                                    .padding(.horizontal, 14)
                                    .frame(height: 32)
                                    .background(searchScope == scope ? Color.primary.opacity(0.15) : Color(uiColor: .quaternarySystemFill), in: Capsule())
                            }
                        }
                        Spacer()
                    }
                    .padding(.horizontal, PlayerStyle.sidePadding)
                    .padding(.top, 6)
                    // Version filter chips (the release-form row): five
                    // pills overflow narrow phones with the scope row, so
                    // this row scrolls horizontally instead of wrapping.
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(VersionFilter.allCases, id: \.self) { filter in
                                Button {
                                    versionFilter = filter
                                } label: {
                                    Text(PlaybackState.versionFilterLabel(filter))
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(versionFilter == filter ? Color.primary : Color.secondary)
                                        .padding(.horizontal, 14)
                                        .frame(height: 32)
                                        .background(versionFilter == filter ? Color.primary.opacity(0.15) : Color(uiColor: .quaternarySystemFill), in: Capsule())
                                        // Fixed size: squeezed CJK glyphs
                                        // vanish (minimumScaleFactor lesson).
                                        .fixedSize()
                                }
                            }
                        }
                        .padding(.horizontal, PlayerStyle.sidePadding)
                    }
                    .padding(.top, 6)
                }
                List {
                    // Search history (YouTube Music's suggestions): tappable
                    // recent terms while the field is empty. Tapping fills
                    // the field and records the term so it moves to the
                    // front next time.
                    if query.isEmpty, !searchHistory.isEmpty {
                        Section("最近搜索") {
                            ForEach(searchHistory, id: \.self) { term in
                                Button {
                                    query = term
                                    recordSearch()
                                } label: {
                                    HStack {
                                        Label(term, systemImage: "clock.arrow.circlepath")
                                        Spacer()
                                        // Same per-row ✕ as the library search
                                        // sheet (feature 31): borderless keeps
                                        // the inner tap from selecting the row.
                                        Button {
                                            let updated = LocalSearchHistory.removing(term, from: searchHistory)
                                            guard updated != searchHistory else { return }
                                            searchHistory = updated
                                            LocalSearchHistory.save(updated)
                                        } label: {
                                            Image(systemName: "xmark.circle")
                                                .foregroundStyle(Color.secondary)
                                        }
                                        .buttonStyle(.borderless)
                                        .accessibilityLabel("删除搜索记录\(term)")
                                    }
                                }
                            }
                            Button("清除搜索记录", role: .destructive) {
                                searchHistory = []
                                LocalSearchHistory.clearAll()
                            }
                        }
                    }
                    // Empty states: a search with no hits, or a queue drained
                    // to nothing, would otherwise render a blank sheet.
                    if !query.isEmpty, visible.isEmpty {
                        Label("无匹配曲目", systemImage: "magnifyingglass")
                            .foregroundStyle(Color.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 24)
                            .listRowBackground(Color.clear)
                    } else if query.isEmpty, player.queue.isEmpty {
                        Label("队列为空", systemImage: "music.note.list")
                            .foregroundStyle(Color.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 24)
                            .listRowBackground(Color.clear)
                    }
                    // onMove lives on ForEach (DynamicViewContent), not on
                    // List — chaining it on the List shorthand was a compile
                    // error that cascaded into the modifiers below (run
                    // 46932753651). Filtered offsets are not queue offsets,
                    // so reordering is nil while searching.
                    ForEach(visible, id: \.self) { index in
                        QueueRow(index: index, icon: "music.note", highlightsPlaying: true,
                                 isSelecting: isSelecting,
                                 isChecked: selection.contains(index),
                                 onToggleSelect: {
                                     if selection.contains(index) {
                                         selection.remove(index)
                                     } else {
                                         selection.insert(index)
                                     }
                                 },
                                 onEnterSelection: { enterSelection(first: index) })
                            // Row identity for the reader: the playing row
                            // scrolls into view on open and on track advance.
                            .id(index)
                    }
                    .onMove(perform: isReordering && !isSelecting && query.isEmpty ? { source, destination in
                        player.moveQueue(from: source, to: destination)
                    } : nil)
                    // 历史暂停 (YTM's "History is paused" notice): the pause
                    // freezes the timeline without wiping it, so the notice
                    // rides above the section whether or not old rows render.
                    if player.isWatchHistoryPaused {
                        Section {
                            Label("历史记录已暂停，新播放不会保存", systemImage: "pause.circle")
                                .font(.footnote)
                                .foregroundStyle(Color.secondary)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .listRowBackground(Color.clear)
                        }
                    }
                    // 最近播放 (YouTube Music History): the tracks this
                    // queue served, bucketed 今天/昨天/本周/更早 like the
                    // site's History page, each bucket most recent first.
                    // Row ids are group-qualified (see HistorySection) so
                    // sibling buckets never share identity in this List.
                    if !history.isEmpty {
                        Color.clear.frame(height: 1).opacity(0)
                            .id(HistoryScrollAnchor.id)
                        ForEach(history) { group in
                            Section("最近播放 · \(group.label)") {
                                ForEach(group.identifiableIndices, id: \.id) { row in
                                    // 删除 (YTM's History-page row removal):
                                    // only this host adds the entry; the row's
                                    // bvid drops from the record, the queue and
                                    // tallies stay.
                                    QueueRow(index: row.index, icon: "clock.arrow.circlepath", highlightsPlaying: false, removeFromHistory: {
                                        player.removePlayHistory(bvid: player.queue[row.index].bvid)
                                    })
                                }
                            }
                        }
                    }
                    // 我喜欢的音乐 (YouTube Music's liked songs): every queued
                    // track currently liked, in queue order. Same row
                    // component, so the menu and swipe apply here too.
                    if !liked.isEmpty {
                        Section("我喜欢的音乐") {
                            ForEach(liked, id: \.id) { row in
                                QueueRow(index: row.index, icon: "hand.thumbsup.fill", highlightsPlaying: false)
                            }
                        }
                    }
                    // 每日混合 (YTM's Daily Mix): one row over the
                    // personal local-signal mix; tap takes the queue over
                    // in scored order, same takeover as a playlist.
                    if dailyMixCount > 0 {
                        Section("每日混合") {
                            DailyMixRow(count: dailyMixCount)
                        }
                    }
                    // 超级混音 (YTM's Supermix): the dice roll over liked +
                    // related — tap plays a fresh shuffled takeover, 换一批
                    // re-rolls without playing.
                    if supermixCount > 0 {
                        Section("超级混音") {
                            SupermixRow(count: supermixCount)
                        }
                    }
                    // 热门 50 (YTM's Explore charts): the catalog's
                    // most-played tracks, ranked by local play count. A
                    // numbered row per place, the takeover pill on top.
                    if !chart.isEmpty {
                        Section("热门 50") {
                            HotChartHeader()
                            ForEach(chart, id: \.id) { row in
                                HotChartRow(rank: row.rank, index: row.index)
                            }
                        }
                    }
                    // 艺人 section (YTM's library artists): one row per
                    // distinct artist with its catalog count; tap opens the
                    // artist page.
                    if !artists.isEmpty {
                        Section("艺人") {
                            ForEach(artists, id: \.name) { group in
                                LibraryGroupRow(icon: "music.person", name: group.name, count: group.count) {
                                    artistDetailName = group.name
                                    isArtistDetailPresented = true
                                }
                            }
                        }
                    }
                    // 专辑 section (YTM's library albums): the same
                    // grouping over album names; tap opens the album page.
                    if !albums.isEmpty {
                        Section("专辑") {
                            ForEach(albums, id: \.name) { group in
                                LibraryGroupRow(icon: "music.note.list", name: group.name, count: group.count) {
                                    albumDetailName = group.name
                                    isAlbumDetailPresented = true
                                }
                            }
                        }
                    }
                    // 歌单 section (YTM's library playlists): one row per
                    // local playlist, its catalog-mapped count as "N 首".
                    // Tap plays the list in its own order; long-press deletes.
                    // The row lives in PlaylistRow — this List's body already
                    // sits near the type-check cliff, and an inline closure
                    // with a method-call interpolation pushed it over
                    // (run 47053630769).
                    if query.isEmpty, !player.playlists.isEmpty {
                        // feat 80's grouped rendering: group blocks lead
                        // (name-ascending headers, each deletable from its
                        // context menu), the ungrouped tail keeps the
                        // page's own order. The rows stay in PlaylistRow —
                        // this List's body already sits near the
                        // type-check cliff, and an inline closure with a
                        // method-call interpolation pushed it over
                        // (run 47053630769).
                        PlaylistsSection { name in
                            detailPlaylistName = name
                            isPlaylistDetailPresented = true
                        }
                    }
                }
                // EditMode's inference across the ternary chokes the app
                // target's compiler (runs 8bbd04b/ad9b37e) — spell the cases.
                .environment(\.editMode, .constant(isReordering ? EditMode.active : EditMode.inactive))
                .animation(.default, value: isReordering)
                // Pull to refresh (Up Next's reload): new worker videos join
                // the queue without a relaunch.
                .refreshable { await player.refreshCatalog() }
                // 歌单 detail (YTM's playlist page), presented over this
                // sheet from a 歌单 row tap.
                .sheet(isPresented: $isPlaylistDetailPresented) {
                    PlaylistDetailView(name: detailPlaylistName)
                }
                .sheet(isPresented: $isArtistDetailPresented) {
                    ArtistDetailView(name: artistDetailName)
                }
                .sheet(isPresented: $isAlbumDetailPresented) {
                    AlbumDetailView(name: albumDetailName)
                }
            }
            // YTM's Up Next opens with the current track at the top; the
            // sheet follows the playing row while it stays open. The smoke
            // tour instead opens on the 最近播放 block: the flag is set
            // before the sheet exists, so the scroll happens at appear time
            // with no post-presentation state change.
            .onAppear {
                if player.harnessQueueFilter {
                    // Sixth capture seeds the search state before the first
                    // frame: the query diacritic-insensitively matches rows
                    // of several release forms (Đã/DJ/Đề) and 官方MV is the
                    // selected chip, so the capture shows the chips row and
                    // the narrowed subset the filter leaves behind.
                    query = "Đ"
                    versionFilter = .mv
                } else if player.harnessScrollHistory {
                    // A lazy List never materializes rows outside the
                    // viewport, so an anchor ~64 rows down has no
                    // registered value and proxy.scrollTo is a silent
                    // no-op (run 47188078358: both attempts left the
                    // capture at the queue top). Phase 1 hard-scrolls the
                    // backing UIScrollView to the bottom through UIKit —
                    // that materializes the history region — and the
                    // delayed proxy call then refines onto the anchor.
                    TestHarness.scrollFirstListToBottom(onConverged: {
                        // Only after the crawl converges is the anchor row
                        // materialized and its value registered — this is
                        // the first scrollTo that can actually land.
                        proxy.scrollTo(HistoryScrollAnchor.id, anchor: .top)
                    })
                    // Fallback refinement in case the crawl exits without
                    // converging (no scroll view, or a false stability
                    // read); harmless when the anchor is already registered.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
                        proxy.scrollTo(HistoryScrollAnchor.id, anchor: .top)
                    }
                } else if player.queue.indices.contains(player.queueIndex) {
                    proxy.scrollTo(player.queueIndex, anchor: .top)
                }
            }
            .onChange(of: player.queueIndex) { _, newIndex in
                guard player.queue.indices.contains(newIndex) else { return }
                withAnimation { proxy.scrollTo(newIndex, anchor: .top) }
            }
            .onChange(of: jumpToken) { _, _ in
                guard jumpToken > 0, player.queue.indices.contains(player.queueIndex) else { return }
                withAnimation { proxy.scrollTo(player.queueIndex, anchor: .top) }
                player.note("queue jumped to playing")
            }
            }
            .navigationTitle("播放队列")
            .toolbar {
                // Keyboard bar: the search field needs an escape hatch, and
                // committing on the way out keeps the history honest.
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("完成") {
                        if !query.isEmpty { recordSearch() }
                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    }
                }
                // Sorting stays a deliberate mode (like YTM's Up Next edit):
                // handles appear, tap-to-play yields. Searching drops the
                // handles — filtered offsets are not queue offsets.
                ToolbarItem(placement: .topBarLeading) {
                    Button(isReordering ? "完成排序" : "排序") {
                        isReordering.toggle()
                        if isReordering { player.note("queue reorder mode on") }
                    }
                    // Batch mode owns the rows while it is up; handles
                    // inside a selection would fight the checkmarks.
                    .disabled(isSelecting)
                }
                // YTM's Up Next "jump to current": one tap recenters the
                // sheet on the playing row after scrolling away. Inert with
                // an empty queue.
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        jumpToken += 1
                    } label: {
                        Image(systemName: "waveform")
                    }
                    .accessibilityLabel("回到正在播放")
                    .disabled(player.queue.isEmpty)
                }
                // 保存为歌单 (YTM's save-the-queue): the whole Up Next
                // becomes a named playlist through the naming alert; the
                // confirm toast reports how many tracks actually joined.
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isSaveQueuePrompted = true
                    } label: {
                        Image(systemName: "square.and.arrow.down")
                    }
                    .accessibilityLabel("保存为歌单")
                    .disabled(player.queue.isEmpty)
                }
                // 清除 Up Next (YTM's queue overflow clear): one tap ends
                // the pending session at the playing row; 歌单/喜欢 rows in
                // the tail survive so their pages keep their content.
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .destructive) {
                        player.clearUpNext()
                    } label: {
                        Image(systemName: "arrow.up.to.line")
                    }
                    .accessibilityLabel("清除接下来播放")
                    .disabled(player.queueIndex + 1 >= player.queue.count)
                }
                // 52's 清除已播 (the played-prefix trim, the mirror of the
                // tail clear): one tap drops the played rows before the
                // cursor; 歌单/喜欢 rows in the head survive so their pages
                // keep their content.
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .destructive) {
                        player.clearPlayed()
                    } label: {
                        Image(systemName: "arrow.down.to.line")
                    }
                    .accessibilityLabel("清除已播")
                    .disabled(player.queueIndex <= 0)
                }
                // 63's 去重 (the queue dedupe): one tap collapses every
                // repeated bvid to its surviving copy — the playing row
                // always keeps its slot, and the removal rides the same
                // funnel as the 移出 pill, so 撤销/persistence stay intact.
                // Non-destructive: it only trims redundant rows.
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        let toast = player.deduplicateQueue()
                        if let toast {
                            Task { await player.showAppendToast(toast) }
                        }
                    } label: {
                        Image(systemName: "arrow.triangle.2.circlepath")
                    }
                    .accessibilityLabel("去重")
                    .disabled(player.queue.count <= 1)
                }
                // 48's 清空队列 (YTM's clear queue): only the playing row
                // survives — the sounding track never drops, and the
                // snackbar's 撤销 restores the whole queue in one shot, so
                // the destructive tap stays reversible.
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .destructive) {
                        player.clearQueue()
                    } label: {
                        Image(systemName: "trash")
                    }
                    .accessibilityLabel("清空队列")
                    .disabled(player.queue.count <= 1)
                }
                // 72's dual branch (the library multiselect's trailing
                // contract): batch mode's 完成 exits the selection instead
                // of the sheet, so a re-entry starts clean.
                ToolbarItem(placement: .topBarTrailing) {
                    if isSelecting {
                        Button("完成") { exitSelection() }
                    } else {
                        Button("完成") { player.isQueuePresented = false }
                    }
                }
            }
            .alert("保存为歌单", isPresented: $isSaveQueuePrompted) {
                TextField("歌单名称", text: $saveQueueName)
                Button("保存") {
                    let added = player.saveQueueAsPlaylist(named: saveQueueName)
                    if added > 0 {
                        let listName = saveQueueName.trimmingCharacters(in: .whitespacesAndNewlines)
                        Task { await player.showAppendToast("已保存 \(added) 首到「\(listName)」") }
                    }
                    saveQueueName = ""
                }
                Button("取消", role: .cancel) { saveQueueName = "" }
            } message: {
                Text("当前队列的 \(player.queue.count) 首会进入这个歌单；已有的歌会跳过。")
            }
            .onAppear {
                // 72's net-zero probe drill: the harness lands directly in
                // the batch mode with the first two queue rows checked (the
                // library multiselect drill's contract).
                if player.harnessQueueSelectDrill && !isSelecting {
                    isSelecting = true
                    selection = Set(player.queue.indices.prefix(2))
                }
            }
            .onChange(of: query) { _, newValue in
                if !newValue.isEmpty { isReordering = false }
            }
        }
        .appColorScheme()
        // 41's removal undo snackbar lives INSIDE the queue sheet: the
        // root's .overlay toast sits beneath any presented sheet, and this
        // action only exists on this sheet — YTM anchors its snackbar to
        // the queue panel the same way. The 5s auto-retire rides the
        // pill's own task keyed by the snapshot token, so a newer removal
        // restarts the window and an undone one cancels it outright.
        .overlay(alignment: .bottom) { removalUndoPill }
    }

    /// 72's one pair of selection paths: entering from a row menu
    /// pre-checks that row (the library multiselect's contract); both the
    /// trailing 完成 and the acting pills drop the selection so the next
    /// entry starts clean.
    private func enterSelection(first index: Int) {
        isSelecting = true
        selection = [index]
    }

    private func exitSelection() {
        isSelecting = false
        selection = []
    }

    /// 72's queue multiselect pills (the library multiselect's batch
    /// toolbar over queue rows): 全选 lives on the sheet's own visible
    /// range — the exact rows the list shows — the batch actions act on
    /// exactly the checked indices, and every action but 下载 drops the
    /// selection afterwards. Own @ViewBuilder var: the 60 body
    /// type-check cliff lesson, same extraction the library made.
    @ViewBuilder
    private var batchPills: some View {
        if isSelecting {
            HStack(spacing: 10) {
                Button {
                    if selection.count == visibleIndices.count {
                        selection = []
                    } else {
                        selection = Set(visibleIndices)
                    }
                } label: {
                    Label(selection.count == visibleIndices.count ? "取消全选" : "全选",
                          systemImage: selection.count == visibleIndices.count ? "circle" : "checkmark.circle")
                }
                // 收藏所选 (the library batch like): the model funnel is
                // the core batchLikePlan — only-add semantics, so rows
                // already liked stay liked and nothing flips to a dislike.
                Button {
                    player.likeQueueBvids(indices: selection)
                    exitSelection()
                } label: {
                    Label("收藏", systemImage: "hand.thumbsup")
                }
                .disabled(selection.isEmpty)
                // 下载所选 keeps the selection up (the library batch
                // download's contract) so more pills can follow.
                Button {
                    player.downloadSelected(indices: selection)
                } label: {
                    Label("下载", systemImage: "arrow.down.circle")
                }
                .disabled(selection.isEmpty)
                // 加入歌单 (YTM's save-to-playlist over a batch): every
                // list appends the checked rows it lacks — already-saved
                // rows stay put, the toast reports how many joined (+0
                // keeps the pill silent since nothing changed).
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
                    Label("加入歌单", systemImage: "music.note.list")
                }
                .disabled(selection.isEmpty)
                // 移除所选 rides removeQueueIndices — the same funnel as
                // the row swipe and the 去重 trim, so 撤销/persistence
                // stay intact.
                Button(role: .destructive) {
                    player.removeQueueIndices(indices: selection)
                    exitSelection()
                } label: {
                    Label("移除", systemImage: "minus.circle")
                }
                .disabled(selection.isEmpty)
            }
            .font(.footnote)
            .buttonStyle(.bordered)
            .padding(.horizontal, PlayerStyle.sidePadding)
            .padding(.top, 4)
        }
    }

    /// The 撤销 snackbar (YTM's remove-from-queue): the removed row's
    /// title on the shared dark capsule with a 撤销 action. @ViewBuilder
    /// is mandatory — the body is a bare `if` in a computed var, and
    /// opaque-return inference has no return statement to see otherwise.
    @ViewBuilder
    private var removalUndoPill: some View {
        if let clear = player.clearUndoOffer {
            // 48's clear-queue undo rides the same capsule — the newest
            // action owns the snackbar, and a clear that just landed is
            // newer than any removal beneath it.
            HStack(spacing: 12) {
                Text(PlaybackState.clearQueueToast(removed: clear.preRows.count - clear.postCount))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Button("撤销") {
                    player.undoLastQueueClear()
                }
                .font(.footnote.weight(.bold))
                .foregroundStyle(.white)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(.black.opacity(0.78), in: Capsule())
            .padding(.horizontal, PlayerStyle.sidePadding)
            .padding(.bottom, 16)
            .task(id: clear.token) {
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                player.dismissClearUndo(token: clear.token)
            }
        } else if let undo = player.removalUndoOffer {
            HStack(spacing: 12) {
                Text(PlaybackState.removalToast(title: undo.row.title))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Button("撤销") {
                    player.undoLastQueueRemoval()
                }
                .font(.footnote.weight(.bold))
                .foregroundStyle(.white)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(.black.opacity(0.78), in: Capsule())
            .padding(.horizontal, PlayerStyle.sidePadding)
            .padding(.bottom, 16)
            .task(id: undo.token) {
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                player.dismissRemovalUndo(token: undo.token)
            }
        }
    }
}

/// The full History page (YouTube Music's History): every play-history
/// entry bucketed 今天/昨天/周X/日期 through the same `LocalPlayHistory
/// .groups` the queue sheet's 最近播放 block reads. Unlike those
/// queue-backed sections, entries whose bvid left the queue still render —
/// the page records plays, not queue state — falling back to the raw bvid,
/// and a row still in the queue reuses QueueRow (tap plays it, 删除 swipe
/// shares the queue sheet's LocalPlayHistory.remove path). The paused
/// banner explains a frozen timeline, mirroring YTM's paused-history note.
struct HistoryPage: View {
    @Environment(MusicPlayerModel.self) private var player
    @State private var query = ""

    var body: some View {
        @Bindable var player = player
        let historyGroups = groups
        let queryIsBlank = query.trimmingCharacters(in: .whitespaces).isEmpty
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(Color.secondary)
                        TextField("搜索播放历史", text: $query)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        if !query.isEmpty {
                            Button { query = "" } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(Color.secondary)
                            }
                        }
                    }
                    .listRowBackground(Color.clear)
                }
                if player.isWatchHistoryPaused {
                    Section {
                        Label("历史记录已暂停，新播放不会保存", systemImage: "pause.circle")
                            .font(.footnote)
                            .foregroundStyle(Color.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .listRowBackground(Color.clear)
                    }
                }
                if historyGroups.isEmpty {
                    Section {
                        Label("还没有播放记录", systemImage: "clock")
                            .foregroundStyle(Color.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .listRowBackground(Color.clear)
                    }
                }
                ForEach(historyGroups, id: \.label) { group in
                    // The dedicated page speaks YTM's own header language
                    // (今天 / 昨天 / 周六 / 10月15日) — no 最近播放 prefix,
                    // that qualifier belongs to the queue sheet's block.
                    // The blank-query bucketed mode only: a typed query
                    // swaps the buckets for YTM's flat 结果 list.
                    if queryIsBlank {
                        Section(group.label) {
                            ForEach(group.bvids, id: \.self) { bvid in
                                historyRow(bvid)
                            }
                        }
                    }
                }
                if !queryIsBlank {
                    if filteredBvids.isEmpty {
                        Section {
                            Label("无匹配的播放记录", systemImage: "questionmark.circle")
                                .foregroundStyle(Color.secondary)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .listRowBackground(Color.clear)
                        }
                    } else {
                        Section("结果") {
                            ForEach(filteredBvids, id: \.self) { bvid in
                                historyRow(bvid)
                            }
                        }
                    }
                }
            }
            .navigationTitle("播放历史")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                // The harness seeds the query before presenting (the
                // 06-queue-filter pattern); production users type into
                // the field above instead.
                if let seeded = player.harnessHistorySearchQuery { query = seeded }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    // YTM's History overflow: pause and clear live right on
                    // the page, same actions as the queue sheet's menu.
                    Menu {
                        Button(player.isWatchHistoryPaused ? "暂停记录最近播放 ✓" : "暂停记录最近播放") {
                            player.setWatchHistoryPaused(!player.isWatchHistoryPaused)
                        }
                        Button("清除最近播放", role: .destructive) { player.clearPlayHistory() }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { player.isHistoryPresented = false }
                }
            }
        }
    }

    /// The section model, derived per body pass — but the body must touch
    /// the observable `recentBvids` mirror for a swipe-delete's write to
    /// invalidate this page: the store itself lives in defaults (not
    /// @Observable), so unlike the queue sheet (re-rendered constantly by
    /// playback ticks) this standalone page would freeze after a deletion
    /// unless the mirror drives it. The mirror's keys stay in sync with
    /// the store (record/remove/seed all refresh it), so intersecting the
    /// store's timestamps with the mirror's key set both buckets the same
    /// entries and gives the re-render a reason.
    private var groups: [PlayHistoryGroup] {
        let mirror = player.recentBvids
        let tally = player.historyTally()
        let synced = Dictionary(uniqueKeysWithValues: mirror.compactMap { bvid in
            tally[bvid].map { (bvid, $0) }
        })
        return LocalPlayHistory.groups(from: synced)
    }

    /// The flat 结果 list for a typed query: rows in recency order (the
    /// buckets' within-day order is per-day, so the flat list re-sorts the
    /// synced store newest-first), matched through the same effective
    /// titles historyRow renders. Pure-local — filtering never touches
    /// the store or the mirror.
    private var filteredBvids: [String] {
        let mirror = player.recentBvids
        let tally = player.historyTally()
        let synced = Dictionary(uniqueKeysWithValues: mirror.compactMap { bvid in
            tally[bvid].map { (bvid, $0) }
        })
        let ordered = synced.sorted { $0.value > $1.value }.map { $0.key }
        let titles = Dictionary(uniqueKeysWithValues: ordered.map { bvid in
            (bvid, effectiveTitle(bvid))
        })
        // The artist arm: queue-resolved rows match on their queue item's
        // artist (搜歌手名翻出听过的歌); orphans have no artist anywhere
        // (the snapshot only stores a title), so they stay title-only.
        let artists = Dictionary(uniqueKeysWithValues: ordered.compactMap { bvid in
            player.queue.first { $0.bvid == bvid }.map { (bvid, $0.artist) }
        })
        return LocalPlayHistory.filtering(bvids: ordered, titles: titles, artists: artists, query: query)
    }

    /// The title a history row renders: queue-resolved bvids show the
    /// queue item's title, orphans fall back to the record-time snapshot
    /// and then the raw id — the filter must see exactly what the row
    /// shows, so a query that matches the visible text matches the row.
    private func effectiveTitle(_ bvid: String) -> String {
        // feat 67 别名在阶梯最外层: alias wins over the queue item's
        // title, the record-time snapshot, and the raw id alike, so the
        // filter sees exactly what the row shows.
        if let index = player.queue.firstIndex(where: { $0.bvid == bvid }) {
            return player.displayName(for: bvid, fallback: player.queue[index].title)
        }
        return player.displayName(for: bvid, fallback: LocalPlayHistory.title(for: bvid) ?? bvid)
    }

    /// One history row: a queue-resolved bvid reuses QueueRow verbatim
    /// (tap plays it; the icon marks it as history). An orphaned bvid is
    /// still tappable (YouTube Music's history rows all play): the tap
    /// goes through acceptSpotlight, whose queue-miss path resolves the
    /// bvid over the pagelist chain and plays it — the row then re-renders
    /// queue-resolved. The orphan shows its record-time title snapshot
    /// (record 落的存储, the radio seeds' pattern) with a note icon,
    /// falling back to the raw id plus a question mark only when neither
    /// the queue nor the snapshot knows it. Both keep the 删除 swipe so
    /// either path can clear the entry.
    @ViewBuilder
    private func historyRow(_ bvid: String) -> some View {
        if let index = player.queue.firstIndex(where: { $0.bvid == bvid }) {
            QueueRow(
                index: index,
                icon: "clock.arrow.circlepath",
                highlightsPlaying: false,
                removeFromHistory: { player.removePlayHistory(bvid: bvid) }
            )
        } else if let snapshot = LocalPlayHistory.title(for: bvid) {
            Button {
                Task { await player.acceptSpotlight(bvid: bvid, title: snapshot) }
            } label: {
                HStack(spacing: 10) {
                    if let picURL = LocalPlayHistory.pic(for: bvid).flatMap(URL.init(string:)) {
                        // The record-time cover snapshot makes the orphan
                        // row a real thumbnail row like YTM's history (and
                        // like the search/chart rows): placeholder keeps
                        // the old note icon when the URL is dead or
                        // offline.
                        AsyncImage(url: picURL) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            Image(systemName: "music.note")
                                .foregroundStyle(Color.secondary)
                        }
                        .frame(width: 32, height: 32)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    } else {
                        Image(systemName: "music.note")
                            .foregroundStyle(Color.secondary)
                    }
                    Text(player.displayName(for: bvid, fallback: snapshot))
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                        .lineLimit(1)
                }
            }
            .swipeActions(edge: .trailing) {
                Button(role: .destructive) {
                    player.removePlayHistory(bvid: bvid)
                } label: {
                    Label("删除", systemImage: "trash")
                }
            }
        } else {
            Button {
                Task { await player.acceptSpotlight(bvid: bvid, title: "") }
            } label: {
                HStack {
                    Image(systemName: "questionmark.circle")
                        .foregroundStyle(Color.secondary)
                    Text(bvid)
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                        .lineLimit(1)
                }
            }
            .swipeActions(edge: .trailing) {
                Button(role: .destructive) {
                    player.removePlayHistory(bvid: bvid)
                } label: {
                    Label("删除", systemImage: "trash")
                }
            }
        }
    }
}

/// The 稍后听 page (YTM's Listen Later, feat 64): a non-deletable system
/// collection rendered as one flat list in stored order — new adds sit on
/// top. A queued row taps through in place; an orphan (its track left the
/// queue) rides the same playSearchResult lane the radio-seed row uses,
/// bootstrapping from the record-time title snapshot. The mirror
/// (listenLaterBvids) drives the list so a row-menu removal re-renders:
/// the store lives in defaults, not @Observable.
struct ListenLaterPage: View {
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        @Bindable var player = player
        let entries = player.listenLaterBvids
        NavigationStack {
            List {
                if entries.isEmpty {
                    Section {
                        Label("还没有稍后听曲目", systemImage: "bookmark")
                            .foregroundStyle(Color.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .listRowBackground(Color.clear)
                    }
                }
                Section {
                    ForEach(entries, id: \.self) { bvid in
                        listenLaterRow(bvid)
                    }
                }
            }
            .navigationTitle("稍后听")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // YTM's page menu: play all (the queue takeover) and the
                // whole-list clear live right here.
                if !entries.isEmpty {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            Task { await player.playListenLater() }
                        } label: {
                            Image(systemName: "play.circle")
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Button("清空稍后听", role: .destructive) { player.clearListenLater() }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { player.isListenLaterPresented = false }
                }
            }
        }
    }

    @ViewBuilder
    private func listenLaterRow(_ bvid: String) -> some View {
        // Queue-resolved rows render the live item; orphans fall back to
        // the record-time snapshot, then the raw id — the History page's
        // effectiveTitle ladder, minus the search layer.
        let queuedIndex = player.queue.firstIndex(where: { $0.bvid == bvid })
        let title = queuedIndex.map { player.queue[$0].title }
            ?? LocalListenLater.title(for: bvid)
            ?? bvid
        Button {
            if let queuedIndex {
                Task { await player.play(at: queuedIndex) }
            } else {
                Task {
                    await player.playSearchResult(
                        BiliSearchItem(bvid: bvid, title: title, author: "",
                                       durationSeconds: 0, pic: nil, play: 0),
                        album: "稍后听")
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(player.displayName(for: bvid, fallback: title))
                    .font(.body)
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
                if queuedIndex == nil {
                    Text("不在当前队列")
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                        .lineLimit(1)
                }
                // 播放中标记：队列头就是这条时点亮（the radio-seed
                // row's same-source condition）。
                if player.queue.first?.bvid == bvid {
                    HStack(spacing: 4) {
                        Image(systemName: "play.circle.fill")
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
                player.removeListenLater(bvid: bvid)
            } label: {
                Label("从稍后听移出", systemImage: "bookmark.slash")
            }
        }
    }
}

/// The 喜欢的歌曲 page (YTM's Likes playlist, feat 66): a non-deletable
/// system collection rendered as one flat list in like order — newest like
/// on top. A queued row taps through in place; an orphan rides the same
/// playSearchResult lane as the listen-later row, bootstrapping from the
/// like-time title snapshot. The mirror (likedBvids) drives re-renders —
/// a row-menu unlike flips the same toggleLike(bvid:) the queue row menu
/// uses, so both surfaces stay in step.
struct LikedSongsPage: View {
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        @Bindable var player = player
        // Like-ordered projection of the mirror: the store keeps the order,
        // the mirror keeps the @Observable re-render trigger. Filtering by
        // the mirror tolerates a transient store/mirror race.
        let entries = LocalLikeStore.ordered().filter { player.likedBvids.contains($0) }
        NavigationStack {
            List {
                if entries.isEmpty {
                    Section {
                        Label("还没有喜欢的歌曲", systemImage: "heart")
                            .foregroundStyle(Color.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .listRowBackground(Color.clear)
                    }
                }
                Section {
                    ForEach(entries, id: \.self) { bvid in
                        likedRow(bvid)
                    }
                }
            }
            .navigationTitle("喜欢的歌曲")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // YTM's page menu: play all (the queue takeover). No
                // whole-list clear — YTM's likes playlist has none.
                if !entries.isEmpty {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            Task { await player.playLikedSongs() }
                        } label: {
                            Image(systemName: "play.circle")
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { player.isLikedPresented = false }
                }
            }
        }
    }

    @ViewBuilder
    private func likedRow(_ bvid: String) -> some View {
        // Same row ladder as the listen-later page: queue-resolved live
        // item, orphan falls back to the like-time snapshot, then the raw
        // id (LocalLikeStore.title(for:) already ends at the raw bvid).
        let queuedIndex = player.queue.firstIndex(where: { $0.bvid == bvid })
        let title = queuedIndex.map { player.queue[$0].title }
            ?? LocalLikeStore.title(for: bvid)
        Button {
            if let queuedIndex {
                Task { await player.play(at: queuedIndex) }
            } else {
                Task {
                    await player.playSearchResult(
                        BiliSearchItem(bvid: bvid, title: title, author: "",
                                       durationSeconds: 0, pic: nil, play: 0),
                        album: "喜欢的歌曲")
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(player.displayName(for: bvid, fallback: title))
                    .font(.body)
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
                if queuedIndex == nil {
                    Text("不在当前队列")
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                        .lineLimit(1)
                }
                // 播放中标记：队列头就是这条时点亮（the listen-later
                // row's same-source condition）。
                if player.queue.first?.bvid == bvid {
                    HStack(spacing: 4) {
                        Image(systemName: "play.circle.fill")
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
                player.toggleLike(bvid: bvid)
            } label: {
                Label("从喜欢的歌曲移出", systemImage: "heart.slash")
            }
        }
    }
}

/// The 收藏夹导入 sheet (feat 65, no YTM counterpart — B 站's shared
/// favorites folder): one link/fid field, an import button, and the live
/// status line. The import runs the model's two halves — the page pull
/// (network) then applyFavImport (catalog+playlist writes) — and the
/// sheet reports the one-line outcome; failures surface as the same line
/// instead of a toast so a failed pull stays readable.
struct FavImportPage: View {
    @Environment(MusicPlayerModel.self) private var player
    /// The field holds a shared link (…favlist?media_id=…) or bare digits;
    /// BiliFav.parseFid sorts the shapes out.
    @State private var input = ""
    /// The import's outcome line, nil while a run is in flight or before
    /// the first attempt. favImportStatus (the model's own) carries the
    /// in-flight progress.
    @State private var outcome: String?
    @State private var isImporting = false
    /// feat 76 订阅: the folder the last successful import landed, plus
    /// the toggle's rendered state — captured from the funnel's
    /// lastFavImport once the import returns, since the sheet itself only
    /// sees the outcome line.
    @State private var lastSub: (fid: String, title: String)?
    @State private var subscribedNow = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("收藏夹链接或 fid", text: $input)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .disabled(isImporting)
                } footer: {
                    Text("粘贴 B 站收藏夹分享链接（含 media_id=…）或纯数字 fid；导入的曲目加入队列并新建歌单，同名歌单只补缺的曲目。")
                }
                Section {
                    Button {
                        isImporting = true
                        outcome = nil
                        Task {
                            let result = await player.importBiliFavorites(input: input)
                            outcome = result ?? "导入失败：检查链接或网络"
                            if result != nil, let last = player.lastFavImport {
                                lastSub = last
                                subscribedNow = LocalFavSubStore.isSubscribed(last.fid)
                            }
                            isImporting = false
                        }
                    } label: {
                        Label("导入", systemImage: "square.and.arrow.down")
                    }
                    .disabled(isImporting || input.trimmingCharacters(in: .whitespaces).isEmpty)
                    // Progress (第 N 页…) and the finished outcome share
                    // one line — both are transient, both read best in place.
                    if isImporting, let status = player.favImportStatus {
                        Text(status)
                            .font(.footnote)
                            .foregroundStyle(Color.secondary)
                    } else if let outcome {
                        Text(outcome)
                            .font(.footnote)
                            .foregroundStyle(Color.secondary)
                    }
                    // 收藏夹订阅 (feat 76): offered only after a successful
                    // import, over the funnel's lastFavImport binding; the
                    // label flips so the row is its own confirmation.
                    if let last = lastSub {
                        Button {
                            if subscribedNow {
                                player.removeFavSubscription(fid: last.fid)
                            } else {
                                player.recordFavSubscription(fid: last.fid, title: last.title)
                            }
                            subscribedNow.toggle()
                        } label: {
                            Label(subscribedNow ? "已订阅（点按取消）" : "订阅此收藏夹，自动同步新增",
                                  systemImage: subscribedNow ? "bell.fill" : "bell")
                        }
                    }
                }
            }
            .navigationTitle("导入收藏夹")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { player.isFavImportPresented = false }
                }
            }
        }
    }
}

private struct DailyMixRow: View {
    @Environment(MusicPlayerModel.self) private var player
    let count: Int

    var body: some View {
        Button {
            Task { await player.playDailyMix() }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "sparkles")
                    .foregroundStyle(Color.primary)
                    .frame(width: 44, height: 44)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 2) {
                    Text("每日混合")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    Text("\(count) 首")
                        .font(.caption)
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
            }
            .padding(.vertical, 4)
        }
        // 换一批 (YTM's Daily Mix refresh): a long-press rotates the mix.
        .contextMenu {
            Button {
                player.reshuffleDailyMix()
            } label: {
                Label("换一批", systemImage: "arrow.triangle.2.circlepath")
            }
            .disabled(count == 0)
        }
    }
}

/// 超级混音's single row (YTM's Supermix card): the pool's count and a
/// play action that takes the queue over in shuffled order — every tap
/// is a new roll. Standalone view, same type-check-cliff rule as
/// PlaylistRow.
private struct SupermixRow: View {
    @Environment(MusicPlayerModel.self) private var player
    let count: Int

    var body: some View {
        Button {
            Task { await player.playSupermix() }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "die.face.5")
                    .foregroundStyle(Color.primary)
                    .frame(width: 44, height: 44)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 2) {
                    Text("超级混音")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    Text("\(count) 首 · 每次都不同")
                        .font(.caption)
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
            }
            .padding(.vertical, 4)
        }
        // 换一批 (YTM's Supermix refresh): a long-press re-rolls the mix
        // without playing it.
        .contextMenu {
            Button {
                player.rerollSupermix()
            } label: {
                Label("换一批", systemImage: "arrow.triangle.2.circlepath")
            }
            .disabled(count == 0)
        }
    }
}

/// 热门 50's takeover pill: the header row that plays the whole chart in
/// ranked order (the 播放全部 of the chart). Standalone view, same
/// type-check-cliff rule as PlaylistRow.
private struct HotChartHeader: View {
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        Button {
            Task { await player.playHotChart() }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "flame.fill")
                    .foregroundStyle(Color.primary)
                    .frame(width: 44, height: 44)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 2) {
                    Text("热门 50")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    Text("\(player.hotChartBvids.count) 首")
                        .font(.caption)
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
            }
            .padding(.vertical, 4)
        }
    }
}

/// One ranked row of the 热门 50 chart: the place number in front of the
/// generic queue row. Standalone view, same type-check-cliff rule as
/// PlaylistRow.
struct HotChartRow: View {
    @Environment(MusicPlayerModel.self) private var player
    let rank: Int
    let index: Int

    var body: some View {
        HStack(spacing: 8) {
            Text("\(rank)")
                .font(.footnote.monospacedDigit().weight(.bold))
                .foregroundStyle(rank <= 3 ? Color.primary : Color.secondary)
                .frame(width: 24)
            QueueRow(index: index, icon: "flame", highlightsPlaying: true)
        }
    }
}

/// One row of the 艺人/专辑 sections (YTM's library artists and albums
/// tabs): the icon hero, the group's name and its catalog count; the tap
/// callback opens the matching page. Standalone view, same
/// type-check-cliff rule as PlaylistRow.
struct LibraryGroupRow: View {
    let icon: String
    let name: String
    let count: Int
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .foregroundStyle(Color.primary)
                    .frame(width: 44, height: 44)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    Text("\(count) 首")
                        .font(.caption)
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
            }
            .padding(.vertical, 4)
        }
    }
}

/// feat 38 iPad split layout: the right-hand pane replacing the compact
/// up-next strip. Always-on queue beside the player column in the
/// regular size class. Painted in the brand player face — this pane is
/// part of the player page (not sheet chrome), so it keeps the dark
/// palette under the feat 36 contract, and the rows use the player-face
/// white/gray ladder instead of QueueRow's scheme-adaptive absolute
/// colors (which would render black-on-dark in light mode).
struct PlayerQueuePane: View {
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "list.bullet")
                    .font(.footnote.weight(.semibold))
                Text("接下来播放")
                    .font(.footnote.weight(.bold))
                let remaining = max(0, player.queue.count - player.queueIndex - 1)
                // feat 96: the pane's bare count grows the wall clock —
                // "接下来 12 首 · 45 分钟" reads at a glance; empty at the
                // queue's tail where nothing follows.
                Text(PlaybackState.queueRemainder(
                    count: remaining,
                    totalSeconds: player.queue.dropFirst(player.queueIndex + 1).reduce(0) { $0 + $1.duration }
                ))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(PlayerStyle.muted)
                Spacer()
            }
            .foregroundStyle(Color.white)
            .padding(.horizontal, 16)
            .frame(height: 44)
            if player.queueIndex + 1 < player.queue.count {
                List(Array(player.queue.enumerated().dropFirst(player.queueIndex + 1)), id: \.offset) { pair in
                    paneRow(index: pair.offset, track: pair.element)
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "music.note.list")
                        .font(.title2)
                    Text("没有下一首")
                        .font(.footnote.weight(.semibold))
                    Button("打开播放队列") { player.isQueuePresented = true }
                        .font(.caption)
                }
                .foregroundStyle(PlayerStyle.muted)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(PlayerStyle.background)
    }

    private func paneRow(index: Int, track: DemoTrack) -> some View {
        Button {
            Task {
                guard player.queue.indices.contains(index), player.queue[index].mediaID == track.mediaID else { return }
                await player.play(at: index)
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "music.note")
                    .font(.footnote)
                    .foregroundStyle(PlayerStyle.muted)
                VStack(alignment: .leading, spacing: 2) {
                    Text(player.displayName(for: track.bvid, fallback: track.title))
                        .font(.body)
                        .lineLimit(1)
                        .foregroundStyle(Color.white)
                    Text(track.artist)
                        .font(.footnote)
                        .lineLimit(1)
                        .foregroundStyle(PlayerStyle.muted)
                }
                Spacer()
                Text("\(player.playCount(for: track.bvid))\u{00A0}次")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(PlayerStyle.muted.opacity(0.7))
            }
        }
        .buttonStyle(.plain)
    }
}

struct QueueRow: View {
    @Environment(MusicPlayerModel.self) private var player
    let index: Int
    let icon: String
    let highlightsPlaying: Bool
    // The 最近播放 host's per-row 删除 (YouTube Music's History page row
    // menu): nil for every other host, so the menu stays identical there.
    var removeFromHistory: (() -> Void)? = nil
    // 72's queue multiselect (the library multiselect's row contract): nil
    // for every other host, so non-queue call sites stay untouched.
    var isSelecting: Bool = false
    var isChecked: Bool = false
    var onToggleSelect: (() -> Void)? = nil
    var onEnterSelection: (() -> Void)? = nil
    // The row's own save-to-playlist prompt (YTM's track menu): creating a
    // new list from a queue row drops that row's track in, not the playing
    // one.
    @State private var isRowPlaylistPromptPresented = false
    @State private var rowPlaylistName = ""
    // The track menu's navigation (YTM's 查看艺人/查看专辑): the sheets
    // present from the row itself, so every host (queue, library,
    // playlist, artist and album pages) gets the entries for free.
    @State private var isRowArtistPresented = false
    @State private var isRowAlbumPresented = false
    // feat 67 行级重命名 prompt (歌单重命名的 row-local 同款): the alias
    // edit lives on the row itself, so every host page gets it for free.
    @State private var isRowRenamePresented = false
    @State private var rowRenameDraft = ""

    var body: some View {
        // Same stale-input hardening as PlaylistDetailRow: a parent-supplied
        // queue subscript goes stale when the queue is rewritten between
        // parent renders (queue sheet up during a probe seed or a removal
        // race). Render nothing for one pass; the parent drops the row next.
        if index < player.queue.count {
            rowContent
        } else {
            EmptyView()
        }
    }

    private var rowContent: some View {
        let item = player.queue[index]
        let isPlaying = highlightsPlaying && index == player.queueIndex
        return Button {
            // The batch mode owns the tap: a checked row toggles instead
            // of playing (the library multiselect's tap semantics).
            if isSelecting {
                onToggleSelect?()
            } else if isPlaying {
                player.togglePlayback()
            } else {
                Task {
                    guard player.queue.indices.contains(index),
                          player.queue[index].mediaID == item.mediaID else { return }
                    await player.play(at: index)
                }
            }
        } label: {
            HStack(spacing: 12) {
                if isSelecting {
                    Image(systemName: isChecked ? "checkmark.circle.fill" : "circle")
                        .font(.body)
                        .foregroundStyle(isChecked ? Color.primary : Color.secondary)
                }
                Image(systemName: isPlaying ? "speaker.wave.2.fill" : icon)
                    .foregroundStyle(isPlaying ? Color.primary : Color.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    // Version badge (YTM's release-form pill) rides the
                    // title line; fixed font and no scale-to-fit — squeezed
                    // CJK glyphs vanish (minimumScaleFactor lesson).
                    HStack(spacing: 6) {
                        Text(player.displayName(for: item.bvid, fallback: item.title))
                            .font(isPlaying ? .body.bold() : .body)
                            .foregroundStyle(Color.primary)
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
                if index == player.upcomingIndex, index != player.queueIndex {
                    Text("接下来")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
                if player.blockedArtists.contains(item.artist) {
                    // Blocked artist badge (YTM's 屏蔽歌手): the auto-advance
                    // skips this row; the icon states the queue-wide mute.
                    Image(systemName: "person.slash")
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                }
                if player.isAudioCached(item) {
                    // Smart Downloads badge: this row plays
                    // from disk even with no network.
                    Image(systemName: "arrow.down.circle.fill")
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                }
                Text("\(player.playCount(for: item.bvid))\u{00A0}次")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(Color.secondary)
            }
        }
        // YouTube Music's Up Next long-press menu; the playing
        // row and the already-next row are no-ops.
        .contextMenu {
            // 图3 spine: YTM's sheet opens with the three tiles (Play next
            // / Save to playlist / Share) then the row list starting Start
            // mix. The contextMenu is the iOS-native peer, so the tiles
            // become the head rows in the same order.
            // 72's batch entry (the library multiselect's menu contract):
            // entering pre-checks this row, so the pills act from row one.
            if let onEnterSelection {
                Button {
                    onEnterSelection()
                } label: {
                    Label("多选", systemImage: "checkmark.circle")
                }
            }
            // 从头播放 (YTM's Restart song): only the row that is actually
            // playing has a playhead worth resetting.
            if player.track.bvid == item.bvid {
                Button {
                    player.restartTrack()
                } label: {
                    Label("从头播放", systemImage: "arrow.counterclockwise")
                }
            }
            Button {
                player.playNext(at: index)
            } label: {
                Label("下一首播放", systemImage: "text.line.first.and.arrowtriangle.forward")
            }
            // 加入歌单 (YTM's Save to playlist in the track menu): every
            // local list toggles this row's membership; ✓ marks current ones.
            Menu {
                ForEach(player.playlists, id: \.name) { playlist in
                    Button(player.isInPlaylist(playlist.name, bvid: item.bvid) ? "\(playlist.name) ✓" : playlist.name) {
                        player.togglePlaylist(playlist.name, bvid: item.bvid)
                    }
                }
                Button("新建歌单…") { isRowPlaylistPromptPresented = true }
            } label: {
                Label("加入歌单", systemImage: "music.note.list")
            }
            ShareLink(item: item.bilibiliURL) {
                Label("分享", systemImage: "square.and.arrow.up")
            }
            // 开始电台 (YTM's Start radio in the track menu): the queued
            // track takes the queue over with its related songs queued
            // behind; the row's cid rides along, so zero resolution.
            Button {
                Task { await player.seedRadio(from: item) }
            } label: {
                Label("开始电台", systemImage: "dot.radiowaves.left.and.right")
            }
            // 加入队列 (YTM's Add to queue in the track menu): the row's
            // track waits once more at the tail, playback untouched;
            // duplicates play once each. The row's cid rides along.
            Button {
                player.appendQueueItem(at: index)
            } label: {
                Label("加入队列", systemImage: "text.badge.plus")
            }
            Button {
                player.toggleLike(bvid: item.bvid)
            } label: {
                Label(player.likedBvids.contains(item.bvid) ? "取消收藏" : "收藏",
                      systemImage: player.likedBvids.contains(item.bvid) ? "hand.thumbsup.fill" : "hand.thumbsup")
            }
            // 踩 (YTM's thumbs-down in the track menu): the daily mix
            // drops this row's track; disliking the playing one skips it.
            Button {
                player.toggleDislike(bvid: item.bvid)
            } label: {
                Label(player.dislikedBvids.contains(item.bvid) ? "取消踩" : "踩",
                      systemImage: player.dislikedBvids.contains(item.bvid) ? "hand.thumbsdown.fill" : "hand.thumbsdown")
            }
            // 立即缓存 (YTM's Download), then the track menu navigation:
            // 查看专辑 → 查看艺人 open the row's own metadata pages; an
            // empty album name (some catalog rows carry none) hides the
            // album entry.
            Button {
                Task { await player.cacheTrack(at: index) }
            } label: {
                Label("立即缓存", systemImage: "arrow.down.circle")
            }
            if !item.album.isEmpty {
                Button {
                    isRowAlbumPresented = true
                } label: {
                    Label("查看专辑", systemImage: "music.note.list")
                }
            }
            Button {
                isRowArtistPresented = true
            } label: {
                Label("查看艺人", systemImage: "music.person")
            }
            // 屏蔽歌手 (YTM's track menu block): the auto-advance skips
            // every row of this artist; a manual skip is never intercepted.
            Button {
                player.toggleBlockedArtist(item.artist)
            } label: {
                Label(player.blockedArtists.contains(item.artist) ? "取消屏蔽歌手" : "屏蔽歌手",
                      systemImage: player.blockedArtists.contains(item.artist) ? "person.slash.fill" : "person.slash")
            }
            // feat 54 关注歌手 (YTM's subscribed channels): the row menu's
            // follow toggle, the block toggle's sibling — following keeps
            // the artist's rows in the library's 我的关注 filter instead.
            Button {
                player.toggleFollowedArtist(item.artist)
            } label: {
                Label(player.followedArtists.contains(item.artist) ? "取消关注歌手" : "关注歌手",
                      systemImage: player.followedArtists.contains(item.artist) ? "person.checkmark" : "person.badge.plus")
            }
            // feat 67 重命名 (本地歌曲别名): the row's displayed title
            // overrides with the alias everywhere; the original title
            // seeds the draft so a no-change save stays 净零.
            Button {
                rowRenameDraft = player.displayName(for: item.bvid, fallback: item.title)
                isRowRenamePresented = true
            } label: {
                Label("重命名", systemImage: "pencil")
            }
            // 恢复原名 only shows when an alias exists: dropping the store
            // row is 净零, so the entry mirrors the override's own presence.
            if player.trackAliases[item.bvid] != nil {
                Button {
                    player.removeTrackAlias(for: item.bvid)
                } label: {
                    Label("恢复原名", systemImage: "arrow.uturn.backward")
                }
            }
            // 复制链接 (feat 94, YTM's share copy link): the canonical
            // watch URL straight to the clipboard — no share sheet hop —
            // and the bottom toast confirms it.
            Button {
                player.copyTrackLink(bvid: item.bvid)
            } label: {
                Label("复制链接", systemImage: "link")
            }
            // 复制进度链接 (feat 97, YTM's copy link at current time): the
            // playing row's clock rides the share link, so the recipient
            // lands mid-song; the paused/bare clock keeps the plain link.
            if player.track.bvid == item.bvid {
                Button {
                    player.copyTrackLink(bvid: item.bvid, at: player.progress * player.duration)
                } label: {
                    Label("复制进度链接", systemImage: "link.circle.fill")
                }
            }
            // 睡眠定时器 (YTM's Sleep Timer, the track menu's last row):
            // the overflow menu's same duration choices, restarted per
            // pick, with 播完本曲停止 riding along as the armed marker.
            Menu {
                ForEach(SleepTimer.choices, id: \.self) { minutes in
                    Button("\(Int(minutes)) 分钟") { player.setSleepTimer(minutes: minutes) }
                }
                if player.isStopAfterTrackArmed {
                    Button("播完本曲停止 ✓") { player.setStopAfterTrack(false) }
                } else {
                    Button("播完本曲停止") { player.setStopAfterTrack(true) }
                }
            } label: {
                Label("睡眠定时器", systemImage: "moon.zzz")
            }
            // 删除 (YouTube Music's History-page row removal): only the
            // 最近播放 host passes this in — the row drops out of the
            // history record while the queue and its own play tally stay.
            if let removeFromHistory {
                Button(role: .destructive) {
                    removeFromHistory()
                } label: {
                    Label("从历史移除", systemImage: "clock.badge.xmark")
                }
            }
        }
        // YouTube Music's Up Next swipe: flick a row away to drop it from
        // the queue. removeQueue protects the playing row, so the action
        // shows on every row but only bites upcoming ones.
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                player.removeQueue(at: index)
            } label: {
                Label("移出队列", systemImage: "minus.circle")
            }
        }
        .alert("新建歌单", isPresented: $isRowPlaylistPromptPresented) {
            TextField("歌单名称", text: $rowPlaylistName)
            Button("创建") {
                player.createPlaylist(named: rowPlaylistName.trimmingCharacters(in: .whitespaces), bvid: item.bvid)
                rowPlaylistName = ""
            }
            Button("取消", role: .cancel) { rowPlaylistName = "" }
        } message: {
            Text("将该曲目加入新歌单")
        }
        .alert("重命名歌曲", isPresented: $isRowRenamePresented) {
            TextField("歌曲名称", text: $rowRenameDraft)
            Button("保存") {
                // The store's 净零 semantics swallow blank drafts and
                // no-change saves, so the alias never plants an empty row.
                player.setTrackAlias(rowRenameDraft, for: item.bvid, original: item.title)
                rowRenameDraft = ""
            }
            Button("取消", role: .cancel) { rowRenameDraft = "" }
        } message: {
            Text("仅在本地显示,原视频标题不变")
        }
        .sheet(isPresented: $isRowArtistPresented) {
            ArtistDetailView(name: item.artist)
        }
        .sheet(isPresented: $isRowAlbumPresented) {
            AlbumDetailView(name: item.album)
        }
    }
}
