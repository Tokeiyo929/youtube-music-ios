import SwiftUI

struct PlaylistsView: View {
    @Environment(MusicPlayerModel.self) private var player
    @State private var openedPlaylist: String?

    var body: some View {
        List {
            PlaylistsSection { openedPlaylist = $0 }
        }
        .listStyle(.plain)
        .overlay {
            if player.playlists.isEmpty {
                ContentUnavailableView("暂无歌单", systemImage: "music.note.list")
            }
        }
        .navigationTitle("歌单")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    PlaylistBackupView()
                } label: {
                    Label("备份与导入", systemImage: "arrow.up.arrow.down.circle")
                }
                .labelStyle(.iconOnly)
            }
        }
        .navigationDestination(item: $openedPlaylist) { name in
            PlaylistDetailView(name: name)
        }
    }
}

private struct PlaylistRow: View {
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
        let tracks = player.playlistTracks(name: name)
        let count = tracks.count
        // 自定义封面优先 (feat 68): a single-element array makes the
        // collage component fill all four quadrants with the one image.
        let covers = player.playlistCoverURL(for: name).map { [$0] }
            ?? tracks.prefix(4).map(\.artworkURL)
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

private struct PlaylistsSection: View {
    @Environment(MusicPlayerModel.self) private var player
    let onOpen: (String) -> Void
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

private struct MergePlaylistSheet: View {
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
                        CachedArtwork(url: slots[index]) { image in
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

struct PlaylistDetailView: View {
    @Environment(MusicPlayerModel.self) private var player
    let name: String
    @State private var isReordering = false
    @State private var sortKey: PlaylistSortKey = .custom
    @State private var isSearching = false
    @State private var query = ""
    @FocusState private var searchFocused: Bool
    @State private var isSelecting = false
    @State private var selection: Set<DemoTrack.MediaID> = []
    @State private var isEditingDescription = false
    @State private var descriptionDraft = ""

    var body: some View {
        let storedTracks = player.playlistTracks(name: name)
        let tracks = sortedTracks(storedTracks)
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let visible = needle.isEmpty ? tracks : tracks.filter {
            PlaybackState.searchPasses(scope: .all, title: $0.title, artist: $0.artist, query: needle)
        }
        let visibleIDs = isSelecting ? Set(visible.map(\.mediaID)) : []
        let checked = selection.intersection(visibleIDs)
        List {
            if !isSelecting && !isSearching && !isReordering {
                Section {
                    playlistHeader(tracks: storedTracks)
                    PlaylistPlaybackActions(tracks: tracks)
                }
            }
            if isSearching && !isSelecting {
                TextField("搜索此歌单", text: $query)
                    .focused($searchFocused)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
            }
            Section {
                if visible.isEmpty {
                    ContentUnavailableView(query.isEmpty ? "歌单暂无歌曲" : "没有匹配的歌曲", systemImage: "music.note")
                }
                ForEach(visible, id: \.mediaID) { item in
                    trackRow(item, tracks: tracks, checked: checked)
                }
                .onMove(perform: isReordering ? moveTracks : nil)
            } header: {
                if isSelecting {
                    selectionControls(tracks: storedTracks, visibleIDs: visibleIDs, checked: checked)
                }
            }
            // feat 130 歌单推荐补全（YTM 的 "Suggest songs for this
            // playlist"）：详情尾部的猜你想加入 shelf。行点击逐条入单
            // 并从 shelf 消失，「全部加入」一次收完；漏斗已在 core 钉测
            // （三面剔除+去重截断），加载由 .task(id:) 自驱。
            if !isSelecting && !isSearching && !isReordering {
                let suggestions = player.suggestions(for: name)
                if !suggestions.isEmpty {
                    Section {
                        ForEach(suggestions, id: \.item.bvid) { row in
                            Button {
                                player.addSuggestionToPlaylist(name, row: row)
                            } label: {
                                HStack(spacing: 12) {
                                    CachedArtwork(url: row.item.pic) { image in
                                        image.resizable().aspectRatio(contentMode: .fill)
                                    } placeholder: {
                                        Color(uiColor: .systemGray5)
                                    }
                                    .frame(width: 44, height: 44)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(row.item.title)
                                            .font(.body)
                                            .lineLimit(1)
                                        Text(row.item.author)
                                            .font(.caption)
                                            .foregroundStyle(Color(uiColor: .secondaryLabel))
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    Image(systemName: "plus.circle")
                                        .foregroundStyle(Color(uiColor: .secondaryLabel))
                                }
                            }
                            .buttonStyle(.plain)
                        }
                        Button("全部加入") {
                            player.addAllSuggestionsToPlaylist(name)
                        }
                    } header: {
                        Text("猜你想加入")
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(isSelecting ? "已选 \(checked.count) 首" : name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar(hasTracks: !tracks.isEmpty) }
        .environment(\.editMode, .constant(isReordering ? EditMode.active : EditMode.inactive))
        .appColorScheme()
        .task(id: name) {
            await player.loadPlaylistSuggestions(for: name)
        }
        .alert("编辑描述", isPresented: $isEditingDescription) {
            TextField("描述", text: $descriptionDraft)
            Button("保存") { player.setPlaylistDescription(descriptionDraft, for: name) }
            Button("取消", role: .cancel) {}
        } message: {
            Text("留空则清除描述")
        }
        .onChange(of: visibleIDs) { _, ids in
            if isSelecting { selection.formIntersection(ids) }
        }
        .onAppear {
            if player.harnessPlaylistSelectDrill {
                player.harnessPlaylistSelectDrill = false
                selection = Set(visible.prefix(2).map(\.mediaID))
                isSelecting = true
                player.note("select drill armed")
            }
            if player.harnessPlaylistDescriptionDrill {
                player.harnessPlaylistDescriptionDrill = false
                descriptionDraft = player.playlistDescription(for: name)
                player.note("description drill armed")
                Task {
                    try? await Task.sleep(for: .milliseconds(900))
                    isEditingDescription = true
                }
            }
        }
    }

    private func sortedTracks(_ tracks: [DemoTrack]) -> [DemoTrack] {
        guard sortKey != .custom else { return tracks }
        let rows = tracks.enumerated().map { index, item in
            (index: index, title: item.title, artist: item.artist, duration: item.duration)
        }
        return PlaybackState.playlistSorted(rows, key: sortKey).map { tracks[$0] }
    }

    private func playlistHeader(tracks: [DemoTrack]) -> some View {
        let covers = player.playlistCoverURL(for: name).map { [$0] } ?? tracks.prefix(4).map(\.artworkURL)
        let description = player.playlistDescription(for: name)
        return HStack(alignment: .top, spacing: 16) {
            PlaylistCover(covers: covers, size: 92)
            VStack(alignment: .leading, spacing: 6) {
                Text(name)
                    .font(.title3.bold())
                Text(PlaybackState.queueSummary(count: tracks.count, totalSeconds: tracks.reduce(0) { $0 + $1.duration }))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                if !description.isEmpty {
                    Text(description)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
            Button {
                descriptionDraft = description
                isEditingDescription = true
            } label: {
                Image(systemName: "square.and.pencil")
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("编辑描述")
        }
        .padding(.vertical, 4)
    }

    @ToolbarContentBuilder
    private func toolbar(hasTracks: Bool) -> some ToolbarContent {
        if isSelecting || isReordering || isSearching {
            ToolbarItem(placement: .topBarTrailing) {
                Button("完成") {
                    if isSelecting {
                        exitSelection()
                    } else if isReordering {
                        isReordering = false
                    } else {
                        searchFocused = false
                        isSearching = false
                        query = ""
                    }
                }
            }
        } else {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    isSearching = true
                    searchFocused = true
                } label: {
                    Image(systemName: "magnifyingglass")
                }
                .accessibilityLabel("搜索此歌单")
                .disabled(!hasTracks)
                Menu {
                    Picker("排序方式", selection: $sortKey) {
                        Text("自定义顺序").tag(PlaylistSortKey.custom)
                        Text("标题").tag(PlaylistSortKey.title)
                        Text("艺人").tag(PlaylistSortKey.artist)
                        Text("时长").tag(PlaylistSortKey.duration)
                    }
                    Button("编辑顺序", systemImage: "line.3.horizontal") {
                        sortKey = .custom
                        isReordering = true
                    }
                    ShareLink(item: player.playlistShareText(name)) {
                        Label("分享", systemImage: "square.and.arrow.up")
                    }
                    // feat 132 出站深链: 收件人装有本 App 点开直达歌单。
                    ShareLink(item: AppDeepLink.playlist(name)) {
                        Label("App 内链接", systemImage: "app")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("排序、编辑和分享")
                .disabled(!hasTracks)
            }
        }
    }

    private func selectionControls(tracks: [DemoTrack], visibleIDs: Set<DemoTrack.MediaID>, checked: Set<DemoTrack.MediaID>) -> some View {
        let allSelected = !visibleIDs.isEmpty && visibleIDs == checked
        return HStack {
            Button(allSelected ? "取消全选" : "全选") {
                selection = allSelected ? [] : visibleIDs
            }
            .frame(minHeight: 44)
            .disabled(visibleIDs.isEmpty)
            Spacer()
            Menu {
                Button {
                    let selected = selection.intersection(visibleIDs)
                    let chosen = tracks.filter { selected.contains($0.mediaID) }
                    Task { await player.appendToQueue(chosen) }
                    exitSelection()
                } label: {
                    Label("加入队列", systemImage: "text.badge.plus")
                }
                Button(role: .destructive) {
                    player.removePlaylistTracks(name: name, ids: selection.intersection(visibleIDs))
                    exitSelection()
                } label: {
                    Label("从歌单移除", systemImage: "minus.circle")
                }
            } label: {
                Label("批量操作", systemImage: "ellipsis.circle")
                    .frame(minHeight: 44)
            }
            .disabled(checked.isEmpty)
        }
        .buttonStyle(.borderless)
    }

    private func trackRow(_ item: DemoTrack, tracks: [DemoTrack], checked: Set<DemoTrack.MediaID>) -> some View {
        let isCurrent = item.mediaID == player.track.mediaID && !player.queue.isEmpty
        let isChecked = checked.contains(item.mediaID)
        let icon = isSelecting
            ? (isChecked ? "checkmark.circle.fill" : "circle")
            : (isCurrent ? "speaker.wave.2.fill" : "music.note")
        return Button {
            if isSelecting {
                if selection.remove(item.mediaID) == nil { selection.insert(item.mediaID) }
            } else if isCurrent {
                player.togglePlayback()
            } else if let start = tracks.firstIndex(where: { $0.mediaID == item.mediaID }) {
                searchFocused = false
                Task { await player.playTracks(tracks, startingAt: start, shuffle: false) }
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .foregroundStyle(isCurrent || isChecked ? Color.primary : Color.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(player.displayName(for: item.bvid, fallback: item.title))
                            .font(isCurrent ? .body.bold() : .body)
                            .lineLimit(1)
                        if let badge = TrackVersion(raw: item.version) {
                            Text(badge.label)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Text(item.artist)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                if player.isAudioCached(item) {
                    Image(systemName: "arrow.down.circle.fill")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isReordering)
        .accessibilityAddTraits(isChecked ? [.isSelected] : [])
        .contextMenu {
            if !isSelecting && !isReordering {
                Button {
                    searchFocused = false
                    selection = [item.mediaID]
                    isSelecting = true
                } label: {
                    Label("多选", systemImage: "checkmark.circle")
                }
                Button(role: .destructive) {
                    player.removePlaylistTracks(name: name, ids: [item.mediaID])
                } label: {
                    Label("从歌单移除", systemImage: "minus.circle")
                }
            }
        }
    }

    private func moveTracks(from source: IndexSet, to destination: Int) {
        guard isReordering else { return }
        player.reorderPlaylist(name: name, from: source, to: destination)
    }

    private func exitSelection() {
        isSelecting = false
        selection.removeAll()
    }
}

struct PlaylistPlaybackActions: View {
    @Environment(MusicPlayerModel.self) private var player
    @State private var isCachingAll = false
    let tracks: [DemoTrack]
    var onPlay: () -> Void = {}

    var body: some View {
        HStack {
            Button {
                start(shuffle: false)
            } label: {
                Label("播放全部", systemImage: "play.fill")
                    .frame(minHeight: 44)
            }
            .disabled(tracks.isEmpty)
            Spacer()
            Button {
                start(shuffle: true)
            } label: {
                Image(systemName: "shuffle")
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("随机播放")
            .disabled(tracks.isEmpty)
            Menu {
                // YTM's playlist-detail Start radio: the whole playlist is
                // the seed pool, one roll picks the start track, the related
                // tail takes over after the takeover.
                Button {
                    Task { await player.playPlaylistRadio(tracks) }
                } label: {
                    Label("开始电台", systemImage: "dot.radiowaves.left.and.right")
                }
                Button {
                    Task { await player.appendToQueue(tracks) }
                } label: {
                    Label("加入队列", systemImage: "text.badge.plus")
                }
                Button {
                    isCachingAll = true
                    Task {
                        defer { isCachingAll = false }
                        // feat 162: 逐首静默缓存，聚合一条回执——失败也报
                        // 数，不再无声。空歌单直接免回执，别把 0==0 误
                        // 报成失败。
                        guard !tracks.isEmpty else { return }
                        var failed = 0
                        for track in tracks {
                            if !(await player.cacheTrack(track, announce: false)) { failed += 1 }
                        }
                        if failed == tracks.count {
                            await player.showAppendToast("下载时出现问题，请稍后重试")
                        } else if failed > 0 {
                            await player.showAppendToast("\(tracks.count - failed) 首已下载，\(failed) 首失败")
                        } else {
                            await player.showAppendToast("已下载 \(tracks.count) 首")
                        }
                    }
                } label: {
                    Label("缓存全部", systemImage: "arrow.down.circle")
                }
                .disabled(isCachingAll)
            } label: {
                if isCachingAll {
                    ProgressView().frame(width: 44, height: 44)
                } else {
                    Image(systemName: "ellipsis").frame(width: 44, height: 44)
                }
            }
            .accessibilityLabel("歌单操作")
            .disabled(tracks.isEmpty)
        }
        .buttonStyle(.borderless)
    }

    private func start(shuffle: Bool) {
        let start = shuffle ? tracks.indices.randomElement() : tracks.indices.first
        guard let start else { return }
        onPlay()
        Task { await player.playTracks(tracks, startingAt: start, shuffle: shuffle, keepCurrentItem: true) }
    }
}
