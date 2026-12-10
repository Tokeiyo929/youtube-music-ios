import SwiftUI

struct QueueView: View {
    private enum Mode: Equatable { case browse, search, reorder, select }

    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    @FocusState private var searchFocused: Bool
    @State private var mode = Mode.browse
    @State private var query = ""
    @State private var searchScope = SearchScope.all
    @State private var versionFilter = VersionFilter.all
    @State private var selection: Set<Int> = []
    @State private var selectionOrigin = Mode.browse
    @State private var showsPlayed = false
    @State private var showsHistory = false
    @State private var isSaveQueuePrompted = false
    @State private var saveQueueName = ""

    private var isSelecting: Bool { mode == .select }

    private var visibleIndices: [Int] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return player.queuePlaybackOrder.filter { index in
            let item = player.queue[index]
            let title = player.displayName(for: item.bvid, fallback: item.title)
            return PlaybackState.searchPasses(scope: searchScope, title: title, artist: item.artist, query: term)
                && PlaybackState.versionPasses(version: item.version, filter: versionFilter)
        }
    }

    private var selectableIndices: [Int] {
        let source = selectionOrigin == .search ? visibleIndices : player.queuePlaybackOrder
        return source.filter { $0 != player.queueIndex }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                switch mode {
                case .browse:
                    if !player.queue.isEmpty { nowPlaying }
                case .search:
                    searchBar
                case .select:
                    selectionControls
                case .reorder:
                    EmptyView()
                }
                queueList
            }
            .navigationTitle(mode == .select ? "已选 \(selection.count) 首" : "播放队列")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(mode == .browse ? "关闭" : "完成", action: closeOrFinish)
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if mode == .browse {
                        Button("搜索队列", systemImage: "magnifyingglass") { mode = .search }
                            .labelStyle(.iconOnly)
                            .disabled(player.queue.isEmpty)
                        queueMenu
                    }
                }
            }
            .alert("保存为歌单", isPresented: $isSaveQueuePrompted) {
                TextField("歌单名称", text: $saveQueueName)
                Button("保存") {
                    let name = saveQueueName.trimmingCharacters(in: .whitespacesAndNewlines)
                    let added = player.saveQueueAsPlaylist(named: name)
                    if added > 0 {
                        Task { await player.showAppendToast("已保存 \(added) 首到「\(name)」") }
                    }
                    saveQueueName = ""
                }
                Button("取消", role: .cancel) { saveQueueName = "" }
            }
            .sheet(isPresented: $showsHistory) { HistoryPage() }
            #if DEBUG
            .onAppear(perform: openSmokeFixture)
            .onChange(of: player.harnessScrollHistory) { _, show in
                if show { openSmokeFixture() }
            }
            #endif
        }
        .appColorScheme()
        .presentationDragIndicator(.visible)
        .overlay(alignment: .bottom) { removalUndoPill }
    }

    private var queueList: some View {
        let upcoming = player.upNextQueueIndices
        let played = player.playedQueueIndices
        let next = player.upcomingIndex
        let revision = player.queueRevision
        return List {
            switch mode {
            case .search:
                let matches = visibleIndices
                if matches.isEmpty {
                    ContentUnavailableView("没有匹配的曲目", systemImage: "magnifyingglass")
                } else {
                    ForEach(matches, id: \.self) { queueRow($0, upcomingIndex: next) }
                }
            case .select:
                ForEach(selectableIndices, id: \.self) { queueRow($0, upcomingIndex: nil) }
            case .browse, .reorder:
                Section {
                    if upcoming.isEmpty {
                        Text(queueEndLabel(current: player.queueIndex, next: next))
                            .foregroundStyle(.secondary)
                    }
                    ForEach(upcoming, id: \.self) { queueRow($0, upcomingIndex: next) }
                        .onMove(perform: mode == .reorder ? { offsets, destination in
                            guard revision == player.queueRevision, upcoming == player.upNextQueueIndices else { return }
                            let start = played.count + 1
                            player.moveQueue(from: IndexSet(offsets.map { start + $0 }), to: start + destination)
                        } : nil)
                } header: {
                    Text("接下来播放")
                }
                if mode == .browse && !played.isEmpty {
                    Section {
                        DisclosureGroup("已播 \(played.count) 首", isExpanded: $showsPlayed) {
                            ForEach(played, id: \.self) { queueRow($0, upcomingIndex: nil) }
                        }
                    }
                }
            }
        }
        .listStyle(.plain)
        .environment(\.editMode, .constant(mode == .reorder ? EditMode.active : EditMode.inactive))
        .scrollDismissesKeyboard(.interactively)
        .onChange(of: player.queueIndex) { _, index in
            selection.remove(index)
            if mode == .reorder { mode = .browse }
        }
        .onChange(of: player.queueRevision) { _, _ in
            if mode == .select { exitSelection() }
        }
    }

    private func queueRow(_ index: Int, upcomingIndex: Int?) -> some View {
        let interaction: QueueRow.Interaction
        switch mode {
        case .browse, .search:
            interaction = .queue(select: index == player.queueIndex ? nil : { enterSelection(first: index) })
        case .reorder:
            interaction = .reorder
        case .select:
            interaction = .select(checked: selection.contains(index)) {
                if !selection.insert(index).inserted { selection.remove(index) }
            }
        }
        return QueueRow(index: index, icon: "music.note", highlightsPlaying: true,
                        interaction: interaction, isUpcoming: index == upcomingIndex && index != player.queueIndex)
    }

    private var nowPlaying: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("正在播放")
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 16)
            MiniPlayerBar(allowsSwipeToOpen: false) {
                player.isPlayerPresented = true
                dismiss()
            }
        }
        .padding(.top, 8)
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            TextField("搜索当前队列", text: $query)
                .focused($searchFocused)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
                .onSubmit { finishSearchEditing() }
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
            if !query.isEmpty {
                Button {
                    query = ""
                    searchFocused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("清空队列搜索")
            }
            Menu {
                Picker("搜索范围", selection: $searchScope) {
                    ForEach(SearchScope.allCases, id: \.self) { scope in
                        Text(PlaybackState.searchScopeLabel(scope)).tag(scope)
                    }
                }
                Picker("歌曲版本", selection: $versionFilter) {
                    ForEach(VersionFilter.allCases, id: \.self) { version in
                        Text(PlaybackState.versionFilterLabel(version)).tag(version)
                    }
                }
            } label: {
                Image(systemName: "line.3.horizontal.decrease.circle")
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("筛选")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .onAppear {
            #if DEBUG
            if player.harnessQueueFilter { return }
            #endif
            searchFocused = true
        }
    }

    private var queueMenu: some View {
        Menu {
            Section {
                Button("排序接下来的歌曲", systemImage: "arrow.up.arrow.down") { mode = .reorder }
                    .disabled(player.upNextQueueIndices.count < 2)
                Button("选择歌曲", systemImage: "checkmark.circle") {
                    selectionOrigin = .browse
                    mode = .select
                }
                    .disabled(player.queue.count < 2)
                Button("保存为歌单", systemImage: "text.badge.plus") { isSaveQueuePrompted = true }
                    .disabled(player.queue.isEmpty)
                Button("移除重复曲目", systemImage: "rectangle.on.rectangle.slash") {
                    if let message = player.deduplicateQueue() {
                        Task { await player.showAppendToast(message) }
                    }
                }
                .disabled(player.queue.count < 2)
            }
            Section {
                Button("播放历史", systemImage: "clock.arrow.circlepath") { showsHistory = true }
            }
            Section {
                Button(role: .destructive) {
                    player.clearUpNext()
                } label: {
                    Label("清除接下来播放", systemImage: "text.badge.minus")
                }
                .disabled(player.upNextQueueIndices.isEmpty)
                Button(role: .destructive) {
                    player.clearPlayed()
                } label: {
                    Label("清除已播", systemImage: "clock.badge.xmark")
                }
                .disabled(player.playedQueueIndices.isEmpty)
                Button(role: .destructive) {
                    player.clearQueue()
                } label: {
                    Label("清空队列", systemImage: "trash")
                }
                .disabled(player.queue.count < 2)
            }
        } label: {
            Label("队列操作", systemImage: "ellipsis.circle")
                .labelStyle(.iconOnly)
        }
    }

    private func closeOrFinish() {
        guard mode != .browse else {
            dismiss()
            return
        }
        if mode == .select {
            exitSelection()
            return
        }
        if mode == .search { finishSearchEditing() }
        query = ""
        searchScope = .all
        versionFilter = .all
        mode = .browse
    }

    private func finishSearchEditing() {
        let previous = LocalSearchHistory.all()
        let updated = LocalSearchHistory.updated(previous, with: query)
        if updated != previous { LocalSearchHistory.save(updated) }
        searchFocused = false
    }

    #if DEBUG
    private func openSmokeFixture() {
        if player.harnessScrollHistory {
            player.harnessScrollHistory = false
            showsHistory = true
        } else if player.harnessQueueFilter {
            mode = .search
            query = "Đ"
            versionFilter = .mv
        } else if player.harnessQueueSelectDrill {
            mode = .select
            selection = Set(player.queue.indices.filter { $0 != player.queueIndex }.prefix(2))
        }
    }
    #endif

    private func enterSelection(first index: Int) {
        selectionOrigin = mode
        searchFocused = false
        mode = .select
        selection = [index]
    }

    private func exitSelection() {
        mode = selectionOrigin
        selection = []
    }

    private var selectionControls: some View {
        let selectable = Set(selectableIndices)
        let checked = selection.intersection(selectable)
        let allSelected = !selectable.isEmpty && checked == selectable
        let revision = player.queueRevision
        return HStack {
            Button(allSelected ? "取消全选" : "全选") { selection = allSelected ? [] : selectable }
                .frame(minHeight: 44)
                .disabled(selectable.isEmpty)
            Spacer()
            Menu {
                Button {
                    guard revision == player.queueRevision else { return }
                    player.likeQueueBvids(indices: checked)
                    exitSelection()
                } label: {
                    Label("收藏", systemImage: "hand.thumbsup")
                }
                Button {
                    guard revision == player.queueRevision else { return }
                    player.downloadSelected(indices: checked)
                } label: {
                    Label("下载", systemImage: "arrow.down.circle")
                }
                Menu("加入歌单") {
                    ForEach(player.playlists, id: \.name) { playlist in
                        Button(playlist.name) {
                            guard revision == player.queueRevision else { return }
                            let added = player.addIndicesToPlaylist(playlist.name, indices: checked)
                            if added > 0 {
                                Task { await player.showAppendToast("已加入 \(added) 首到「\(playlist.name)」") }
                            }
                            exitSelection()
                        }
                    }
                }
                .disabled(player.playlists.isEmpty)
                Button(role: .destructive) {
                    guard revision == player.queueRevision else { return }
                    player.removeQueueIndices(indices: checked)
                    exitSelection()
                } label: {
                    Label("移出队列", systemImage: "minus.circle")
                }
            } label: {
                Label("批量操作", systemImage: "ellipsis.circle")
                    .frame(minHeight: 44)
            }
            .disabled(checked.isEmpty)
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, PlayerStyle.sidePadding)
    }

    @ViewBuilder
    private var removalUndoPill: some View {
        if let undo = player.queueUndoOffer {
            HStack(spacing: 12) {
                Text(undo.message)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(2)
                Spacer(minLength: 8)
                Button("撤销") { player.undoQueueChange() }
                    .font(.footnote.weight(.bold))
                    .padding(.vertical, 8)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 6)
            .background(.black.opacity(0.8), in: RoundedRectangle(cornerRadius: 18))
            .padding(.horizontal, PlayerStyle.sidePadding)
            .padding(.bottom, 12)
            .task(id: undo.token) {
                do { try await Task.sleep(for: .seconds(5)) } catch { return }
                player.dismissQueueUndo(token: undo.token)
            }
        } else if let message = player.appendToast {
            Text(message)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.black.opacity(0.8), in: Capsule())
                .padding(.bottom, 12)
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
private func queueEndLabel(current: Int, next: Int?) -> String {
    guard let next else { return "没有下一首" }
    return next == current ? "将继续循环当前曲目" : "将从队列开头继续播放"
}

struct PlayerQueuePane: View {
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        let upcoming = player.upNextQueueIndices
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Text("接下来播放")
                    .font(.footnote.weight(.bold))
                Text(PlaybackState.queueRemainder(
                    count: upcoming.count,
                    totalSeconds: upcoming.reduce(0) { $0 + player.queue[$1].duration }
                ))
                .font(.caption2.weight(.semibold))
                .foregroundStyle(PlayerStyle.muted)
                Spacer()
                Button {
                    player.presentedSheet = .queue
                } label: {
                    Image(systemName: "list.bullet")
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("打开播放队列")
            }
            .foregroundStyle(Color.white)
            .padding(.horizontal, 16)
            .frame(height: 44)
            if !upcoming.isEmpty {
                List(upcoming, id: \.self) { index in
                    paneRow(index: index, track: player.queue[index])
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "music.note.list")
                        .font(.title2)
                    Text(queueEndLabel(current: player.queueIndex, next: player.upcomingIndex))
                        .font(.footnote.weight(.semibold))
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
    enum Interaction {
        case standard
        case queue(select: (() -> Void)?)
        case collection
        case reorder
        case select(checked: Bool, toggle: () -> Void)
    }

    @Environment(MusicPlayerModel.self) private var player
    let index: Int
    let icon: String
    let highlightsPlaying: Bool
    var isLibraryTrack = false
    var interaction = Interaction.standard
    var isUpcoming = false
    var removeFromHistory: (() -> Void)? = nil

    private var showsMenuButton: Bool {
        switch interaction {
        case .queue, .collection: return true
        default: return false
        }
    }

    private var isReordering: Bool {
        if case .reorder = interaction { return true }
        return false
    }

    private var isSelecting: Bool {
        if case .select = interaction { return true }
        return false
    }

    private var isChecked: Bool {
        if case let .select(checked, _) = interaction { return checked }
        return false
    }

    // The row's own save-to-playlist prompt (YTM's track menu): creating a
    // new list from a queue row drops that row's track in, not the playing
    // one.
    @State private var isRowPlaylistPromptPresented = false
    @State private var rowPlaylistName = ""
    @State private var playlistItem: DemoTrack?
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
        let tracks = isLibraryTrack ? player.libraryTracks : player.queue
        if tracks.indices.contains(index) {
            rowContent(tracks[index])
        }
    }

    private func rowContent(_ item: DemoTrack) -> some View {
        let isPlaying = highlightsPlaying && (isLibraryTrack
            ? item.mediaID == player.track.mediaID : index == player.queueIndex)
        return HStack(spacing: 4) {
            playButton(item, isPlaying: isPlaying)
                .contextMenu {
                    if !showsMenuButton, !isSelecting, !isReordering { rowActions(item, isCurrent: isPlaying) }
                }
            if showsMenuButton {
                Menu {
                    rowActions(item, isCurrent: isPlaying)
                } label: {
                    Image(systemName: "ellipsis")
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("\(item.title)的更多操作")
            }
        }
        // YouTube Music's Up Next swipe: flick a row away to drop it from
        // the queue. removeQueue protects the playing row, so the action
        // shows on every row but only bites upcoming ones.
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if let removeFromHistory {
                Button(role: .destructive, action: removeFromHistory) {
                    Label("从历史移除", systemImage: "clock.badge.xmark")
                }
            } else if !isLibraryTrack, !isSelecting, !isReordering, index != player.queueIndex {
                Button(role: .destructive) { removeFromQueue(item) } label: {
                    Label("移出队列", systemImage: "minus.circle")
                }
            }
        }
        .alert("新建歌单", isPresented: $isRowPlaylistPromptPresented) {
            TextField("歌单名称", text: $rowPlaylistName)
            Button("创建") {
                if let playlistItem {
                    player.createPlaylist(named: rowPlaylistName, item: playlistItem)
                }
                playlistItem = nil
                rowPlaylistName = ""
            }
            Button("取消", role: .cancel) {
                playlistItem = nil
                rowPlaylistName = ""
            }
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

    private func playButton(_ item: DemoTrack, isPlaying: Bool) -> some View {
        Button {
            // The batch mode owns the tap: a checked row toggles instead
            // of playing (the library multiselect's tap semantics).
            if case let .select(_, toggle) = interaction {
                toggle()
            } else if isPlaying {
                player.togglePlayback()
            } else if isLibraryTrack {
                Task { await player.playLibraryTrack(item) }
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
                if showsMenuButton || isSelecting || isReordering {
                    AsyncImage(url: item.artworkURL) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        Image(systemName: isPlaying ? "speaker.wave.2.fill" : icon)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(.quaternary)
                    }
                    .frame(width: 42, height: 42)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .accessibilityHidden(true)
                } else {
                    Image(systemName: isPlaying ? "speaker.wave.2.fill" : icon)
                        .foregroundStyle(isPlaying ? Color.primary : Color.secondary)
                }
                VStack(alignment: .leading, spacing: 2) {
                    // Version badge (YTM's release-form pill) rides the
                    // title line; fixed font and no scale-to-fit — squeezed
                    // CJK glyphs vanish (minimumScaleFactor lesson).
                    HStack(spacing: 6) {
                        Text(player.displayName(for: item.bvid, fallback: item.title))
                            .font(isPlaying ? .body.bold() : .body)
                            .foregroundStyle(Color.primary)
                            .lineLimit(2)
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
                        .lineLimit(1)
                }
                if isUpcoming {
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
                if showsMenuButton {
                    Text(PlaybackState.clockText(item.duration))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isReordering)
        .accessibilityAddTraits(isPlaying || isChecked ? .isSelected : [])
    }

    @ViewBuilder
    private func rowActions(_ item: DemoTrack, isCurrent: Bool) -> some View {
        // 图3 spine: YTM's sheet opens with the three tiles (Play next
        // / Save to playlist / Share) then the row list starting Start
        // mix. The contextMenu is the iOS-native peer, so the tiles
        // become the head rows in the same order.
        // 72's batch entry (the library multiselect's menu contract):
        // entering pre-checks this row, so the pills act from row one.
        if case let .queue(select) = interaction, let select {
            Button {
                select()
            } label: {
                Label("多选", systemImage: "checkmark.circle")
            }
        }
        // 从头播放 (YTM's Restart song): only the row that is actually
        // playing has a playhead worth resetting.
        if isCurrent {
            Button {
                player.restartTrack()
            } label: {
                Label("从头播放", systemImage: "arrow.counterclockwise")
            }
        }
        Button {
            if isLibraryTrack {
                player.enqueueNext(item)
            } else if ownsQueueRow(item) {
                player.playNext(at: index)
            }
        } label: {
            Label("下一首播放", systemImage: "text.line.first.and.arrowtriangle.forward")
        }
        // 加入歌单 (YTM's Save to playlist in the track menu): every
        // local list toggles this row's membership; ✓ marks current ones.
        Menu {
            ForEach(player.playlists, id: \.name) { playlist in
                Button(player.isInPlaylist(playlist.name, trackID: item.mediaID) ? "\(playlist.name) ✓" : playlist.name) {
                    player.togglePlaylist(playlist.name, item: item)
                }
            }
            Button("新建歌单…") {
                playlistItem = item
                isRowPlaylistPromptPresented = true
            }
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
            Task { await player.appendToQueue([item]) }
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
            Task { await player.cacheTrack(item) }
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
        if isCurrent {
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

        if !isLibraryTrack, index != player.queueIndex {
            Button(role: .destructive) { removeFromQueue(item) } label: {
                Label("移出队列", systemImage: "minus.circle")
            }
        }
    }

    private func ownsQueueRow(_ item: DemoTrack) -> Bool {
        player.queue.indices.contains(index) && player.queue[index].mediaID == item.mediaID
    }

    private func removeFromQueue(_ item: DemoTrack) {
        guard ownsQueueRow(item) else { return }
        player.removeQueue(at: index)
    }
}
