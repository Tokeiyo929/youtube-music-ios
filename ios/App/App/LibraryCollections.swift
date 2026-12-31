import SwiftUI

private extension Binding where Value == Set<String> {
    func membership(of bvid: String) -> Binding<Bool> {
        Binding<Bool>(
            get: { wrappedValue.contains(bvid) },
            set: { selected in
                if selected { wrappedValue.insert(bvid) } else { wrappedValue.remove(bvid) }
            }
        )
    }
}

struct HistoryPage: View {
    var embedded = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        LibraryPageStack(embedded: embedded) {
            LocalHistoryList(dismiss: dismiss, embedded: embedded)
                .navigationTitle("播放历史")
                .navigationBarTitleDisplayMode(.inline)
        }
    }

}

private struct LocalHistoryList: View {
    @Environment(MusicPlayerModel.self) private var player
    let dismiss: DismissAction
    let embedded: Bool
    @State private var query = ""
    @State private var pageDetail: PagesSheetData?
    @State private var videoLookup = VideoLookup()
    // Feature 110's bucketing granularity, persisted like YTM remembers
    // your last History view; the smoke probe writes this key directly and
    // re-presents the page so the first render shows the new bucketing.
    @AppStorage("historyBucket") private var bucket: LocalPlayHistory.HistoryBucket = .day
    // Feature 203's multi-select: rows toggle checkmarks in selection
    // mode instead of playing, and the bottom bar sweeps the checked
    // rows out of the history in one batch.
    @State private var isSelecting = false
    @State private var selection: Set<String> = []

    var body: some View {
        let entries = player.recentBvids
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let titles = LocalPlayHistory.titleSnapshots()
        let covers = LocalPlayHistory.picSnapshots()
        let groups = term.isEmpty ? LocalPlayHistory.groups(from: player.lastPlayedTable, granularity: bucket, orderedBvids: entries) : []
        let matches = LocalPlayHistory.filtering(bvids: entries, query: term) { bvid in
            let track = player.historyTrack(bvid: bvid)
            let title = track?.title ?? titles[bvid] ?? bvid
            return (title: title, artist: track?.artist ?? "")
        }
        let checked = isSelecting ? matches.filter { selection.contains($0) } : []
        let playable = matches.lazy.compactMap { player.historyTrack(bvid: $0) }.filter(\.hasPlaybackSource)

        List {
            if term.isEmpty {
                ForEach(groups) { group in
                    Section(group.label) {
                        ForEach(group.bvids, id: \.self) { bvid in
                            historyRow(bvid, title: titles[bvid], cover: covers[bvid]).songRow()
                        }
                    }
                }
            } else {
                ForEach(matches, id: \.self) { bvid in
                    historyRow(bvid, title: titles[bvid], cover: covers[bvid]).songRow()
                }
            }
        }
        .onChange(of: matches) { _, visible in
            if isSelecting { selection.formIntersection(visible) }
        }
        .musicList()
        .overlay {
            if entries.isEmpty {
                ContentUnavailableView("还没有播放记录", systemImage: "clock")
            } else if !term.isEmpty && matches.isEmpty {
                ContentUnavailableView.search(text: term)
            }
        }
        .navigationDestination(item: $pageDetail) { PagesDetailView(sheet: $0) }
        .onDisappear { videoLookup.cancel() }
        .onChange(of: query) { videoLookup.cancel() }
        .onChange(of: isSelecting) { videoLookup.cancel() }
        .searchable(text: $query, prompt: "搜索播放历史")
        .safeAreaInset(edge: .bottom) {
            if isSelecting {
                HStack {
                    Text("已选 \(checked.count)")
                        .font(.subheadline.weight(.medium))
                        .monospacedDigit()
                    Spacer()
                    // 205: batch like rides the same only-add plan as
                    // the queue multiselect (72) — rows stay put and
                    // selection leaves, mirroring the delete path.
                    Button {
                        player.likeHistoryBvids(checked)
                        exitSelection()
                    } label: {
                        Label("点赞", systemImage: "hand.thumbsup")
                    }
                    .buttonStyle(.bordered)
                    .disabled(checked.isEmpty)
                    Button(role: .destructive) {
                        player.beginHistoryBatchDelete(checked)
                    } label: {
                        Label("删除", systemImage: "trash")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(checked.isEmpty)
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
                .background(.bar)
            } else if let undo = player.historyUndoOffer() {
                UndoBanner(message: undo.message) { player.undoHistoryRemoval() }
            }
        }
        // feat 300 批量删除弹窗: isPresented 绑 pendingHistoryBatchDelete
        // (286 弹窗同构), 取消经 cancelHistoryBatchDelete 回 nil, 选择
        // 原样保留; 确认键真删除后退出选择。
        .confirmationDialog(
            Text(PlaybackState.HistoryBatchDeletePrompt.confirmTitle(count: checked.count)),
            isPresented: Binding(
                get: { player.pendingHistoryBatchDelete != nil },
                set: { if !$0 { player.cancelHistoryBatchDelete() } }
            ),
            titleVisibility: .visible
        ) {
            Button(role: .destructive) {
                player.confirmHistoryBatchDelete()
                exitSelection()
            } label: {
                Text(PlaybackState.HistoryBatchDeletePrompt.actionLabel())
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text(PlaybackState.HistoryBatchDeletePrompt.confirmMessage())
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                if isSelecting {
                    Button("取消") { exitSelection() }
                } else {
                    Button("选择") { isSelecting = true }
                        .disabled(matches.isEmpty)
                }
            }
            if !isSelecting {
                ToolbarItem(placement: .topBarTrailing) {
                    historyOverflowMenu(playable: Array(playable))
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                if !embedded && !isSelecting { Button("完成") { dismiss() } }
            }
        }
        #if DEBUG
        .onAppear {
            if let seeded = player.harnessHistorySearchQuery { query = seeded }
            if !isSelecting { selection = [] } // stale picks from an earlier presentation
            // 203 drill: preselect the two newest rows so the probe
            // never touches this page-local selection state, same
            // drill-pair pattern as the 201/202 playlist sheets.
            if player.harnessHistoryBatchDrill, selection.isEmpty {
                isSelecting = true
                selection = Set(matches.prefix(2))
                player.harnessHistoryBatchDrill = false
            }
        }
        .onChange(of: player.harnessHistoryBatchFire) { _, fire in
            if fire, isSelecting {
                // feat 300: 直驱腿走真闸 (begin+confirm 同刻)——批量
                // 删除本体只经闸门执行, 烟测与生产同门。
                player.beginHistoryBatchDelete(checked)
                player.confirmHistoryBatchDelete()
                player.harnessHistoryBatchFire = false
            }
        }
        // 205 fire: rides the drill pair's preselection and runs the
        // batch like through the same likeHistoryBvids as the bar.
        .onChange(of: player.harnessHistoryLikeFire) { _, fire in
            if fire, isSelecting {
                player.likeHistoryBvids(checked)
                player.harnessHistoryLikeFire = false
            }
        }
        #endif
    }

    private func historyOverflowMenu(playable: [DemoTrack]) -> some View {
        Menu {
            Button {
                playVisible(playable, shuffle: false)
            } label: {
                Label("播放全部", systemImage: "play.circle")
            }
            .disabled(playable.isEmpty)
            Button {
                playVisible(playable, shuffle: true)
            } label: {
                Label("随机播放全部", systemImage: "shuffle")
            }
            .disabled(playable.isEmpty)
            Picker("聚合粒度", selection: $bucket) {
                ForEach(LocalPlayHistory.HistoryBucket.allCases, id: \.self) { mode in
                    Text(mode == .day ? "按天" : mode == .week ? "按周" : "按月")
                        .tag(mode)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .accessibilityLabel("历史记录操作")
    }

    private func playVisible(_ tracks: [DemoTrack], shuffle: Bool) {
        guard !tracks.isEmpty else { return }
        player.revealSelectedTrack()
        Task { await player.playHistoryAll(tracks, shuffle: shuffle) }
        if !embedded { dismiss() }
    }

    @ViewBuilder
    private func historyRow(_ bvid: String, title: String?, cover: String?) -> some View {
        let cid = player.recentParts[bvid]
        let checked = $selection.membership(of: bvid)
        if let song = player.historyTrack(bvid: bvid) {
            let interaction: QueueRow.Interaction = isSelecting
                ? .select(checked: checked.wrappedValue, toggle: { checked.wrappedValue.toggle() })
                : .collection(onTap: videoLookup.cancel)
            QueueRow(item: song, icon: "clock.arrow.circlepath", interaction: interaction,
                     removeFromHistory: isSelecting ? nil : { player.removePlayHistory(bvid: bvid) })
        } else {
            let item = BiliSearchItem(bvid: bvid, title: title ?? bvid, author: "",
                                      durationSeconds: 0, pic: cover.flatMap(BiliSearch.httpsPic), play: 0)
            let current = player.track.bvid == bvid && (cid == nil || cid == player.track.cid)
            let track = cid.map { player.searchTrack(item, cid: $0, page: nil) }
            CollectionTrackRow(lookup: videoLookup, item: item, track: track, isCurrent: current,
                               selection: isSelecting ? checked : nil,
                               removeTitle: "从历史移除", removeIcon: "clock.badge.xmark", play: {
                if let cid {
                    await player.playSearchResult(item, knownCID: cid, revealPlayer: true)
                } else {
                    await videoLookup.resolve(item, using: player, action: .open) { pageDetail = $0 }
                }
            }, remove: {
                player.removePlayHistory(bvid: bvid)
            })
        }
    }

    private func exitSelection() {
        isSelecting = false
        selection = []
    }
}

struct SavedTracksPage: View {
    var embedded = false
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    // 294: search + multi-select ride the HistoryPage template — rows
    // toggle checkmarks in selection mode instead of playing, and the
    // bottom bar sweeps the checked rows out of the likes in one batch.
    @State private var query = ""
    @State private var pageDetail: PagesSheetData?
    @State private var videoLookup = VideoLookup()
    @State private var isSelecting = false
    @State private var selection: Set<String> = []

    var body: some View {
        let entries = player.orderedLikedBvids
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = LocalPlayHistory.filtering(bvids: entries, query: term) { bvid in
            let track = player.libraryTrack(bvid: bvid)
            let title = track?.title ?? LocalLikeStore.title(for: bvid)
            return (title: title, artist: track?.artist ?? "")
        }
        let tracks = player.libraryIndices(for: matches).map { player.libraryTracks[$0] }.filter(\.hasPlaybackSource)
        let checked = isSelecting ? matches.filter { selection.contains($0) } : []
        LibraryPageStack(embedded: embedded) {
            List {
                ForEach(matches, id: \.self) { bvid in
                    savedRow(bvid, tracks: tracks).songRow()
                }
            }
            .onChange(of: matches) { _, visible in
                if isSelecting { selection.formIntersection(visible) }
            }
            .musicList()
            .task { await player.refreshLikedFromBilibili() }
            .refreshable { await player.refreshLikedFromBilibili() }
            .overlay {
                if entries.isEmpty {
                    ContentUnavailableView(player.likeSyncIssue ?? "还没有点赞的歌曲", systemImage: "heart")
                } else if !term.isEmpty && matches.isEmpty {
                    ContentUnavailableView.search(text: term)
                }
            }
            .navigationDestination(item: $pageDetail) { PagesDetailView(sheet: $0) }
            .onDisappear { videoLookup.cancel() }
            .onChange(of: query) { videoLookup.cancel() }
            .onChange(of: isSelecting) { videoLookup.cancel() }
            .searchable(text: $query, prompt: "搜索点赞的歌曲")
            .navigationTitle("点赞")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                if isSelecting {
                    HStack {
                        Text("已选 \(checked.count)")
                            .font(.subheadline.weight(.medium))
                            .monospacedDigit()
                        Spacer()
                        Button(role: .destructive) {
                            // feat 318 批量移出挂闸: 按钮只挂起闸, 真移出在
                            // 确认键触发 (300 批量删除同范式——单点爱心即时
                            // 自逆零摩擦, 批量一次丢 N 首摩擦必须≥它)。
                            player.beginLikedBatchUnlike(checked)
                        } label: {
                            Label("移出", systemImage: "heart.slash")
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(checked.isEmpty)
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                    .background(.bar)
                } else if let undo = player.likedBatchUnlikeUndoOffer() {
                    UndoBanner(message: undo.message) { player.undoLikedBatchUnlike() }
                }
            }
            // feat 318 批量移出弹窗: isPresented 绑 pendingLikedBatchUnlike
            // (300 弹窗同构), 取消经 cancelLikedBatchUnlike 回 nil, 选择
            // 原样保留; 确认键真移出后退出选择。
            .confirmationDialog(
                Text(PlaybackState.LikedBatchUnlikePrompt.confirmTitle(count: checked.count)),
                isPresented: Binding(
                    get: { player.pendingLikedBatchUnlike != nil },
                    set: { if !$0 { player.cancelLikedBatchUnlike() } }
                ),
                titleVisibility: .visible
            ) {
                Button(role: .destructive) {
                    player.confirmLikedBatchUnlike()
                    exitSelection()
                } label: {
                    Text(PlaybackState.LikedBatchUnlikePrompt.actionLabel())
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text(PlaybackState.LikedBatchUnlikePrompt.confirmMessage())
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if isSelecting {
                        Button("取消") { exitSelection() }
                    } else {
                        Button("选择") { isSelecting = true }
                            .disabled(matches.isEmpty)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if !isSelecting {
                        Button {
                            player.revealSelectedTrack()
                            Task { await player.playTracks(tracks, origin: "喜欢的歌曲") }
                        } label: {
                            Label(tracks.count == entries.count ? "播放全部" : "播放已加载曲目", systemImage: "play.circle")
                        }
                        .disabled(tracks.isEmpty)
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if !embedded && !isSelecting { Button("完成") { dismiss() } }
                }
            }
            #if DEBUG
            .onAppear {
                if let seeded = player.harnessLikedSearchQuery { query = seeded }
                if !isSelecting { selection = [] }
                if player.harnessLikedBatchDrill, selection.isEmpty {
                    isSelecting = true
                    selection = Set(matches.prefix(2))
                    player.harnessLikedBatchDrill = false
                }
            }
            .onChange(of: player.harnessLikedUnlikeFire) { _, fire in
                if fire, isSelecting {
                    // feat 318: 直驱腿走真闸 (begin+confirm 同刻)——批量
                    // 移出本体只经闸门执行, 烟测与生产同门。
                    player.beginLikedBatchUnlike(checked)
                    player.confirmLikedBatchUnlike()
                    player.harnessLikedUnlikeFire = false
                }
            }
            #endif
        }
    }

    private func exitSelection() {
        isSelecting = false
        selection = []
    }

    private func savedRow(_ bvid: String, tracks: [DemoTrack]) -> some View {
        let track = player.libraryTrack(bvid: bvid)
        let title = track?.title ?? LocalLikeStore.title(for: bvid)
        let item = BiliSearchItem(bvid: bvid, title: title, author: track?.artist ?? "",
                                  durationSeconds: 0, pic: track?.artworkURL, play: 0)
        let current = player.track.bvid == bvid
        let checked = $selection.membership(of: bvid)
        return CollectionTrackRow(lookup: videoLookup, item: item, track: track, isCurrent: current,
                                  selection: isSelecting ? checked : nil,
                                  removeTitle: "取消点赞", removeIcon: "heart.slash", play: {
            if let start = tracks.firstIndex(where: { $0.bvid == bvid }) {
                await player.selectListRow(at: start, in: tracks, origin: "喜欢的歌曲")
            } else {
                await videoLookup.resolve(item, using: player, action: .open) { pageDetail = $0 }
            }
        }, remove: {
            if player.likedBvids.contains(bvid) { player.toggleLike(bvid: bvid) }
        })
    }
}

private struct CollectionTrackRow: View {
    @Environment(MusicPlayerModel.self) private var player
    @State private var pending = false
    let lookup: VideoLookup
    let item: BiliSearchItem
    let track: DemoTrack?
    let isCurrent: Bool
    var selection: Binding<Bool>? = nil
    let removeTitle: String
    let removeIcon: String
    let play: @MainActor () async -> Void
    var remove: (() -> Void)? = nil

    var body: some View {
        let title = item.title
        let isActive = isCurrent && !player.queue.isEmpty
        let isWaiting = pending && !isActive && selection == nil
        HStack(spacing: 6) {
            Button {
                if let selection {
                    selection.wrappedValue.toggle()
                    return
                }
                lookup.cancel()
                if isActive {
                    player.toggleCurrentTrack()
                } else {
                    pending = true
                    Task {
                        defer { pending = false }
                        await play()
                    }
                }
            } label: {
                HStack(spacing: PlayerStyle.rowGap) {
                    if let selection {
                        Image(systemName: selection.wrappedValue ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(selection.wrappedValue ? Color.primary : Color.secondary)
                    }
                    SongThumbnail(url: item.pic)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(PlayerStyle.songTitle)
                            .lineLimit(1)
                        if !item.author.isEmpty {
                            Text(item.author)
                                .font(PlayerStyle.songSubtitle)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                    if isWaiting {
                        ProgressView()
                    } else if isActive && selection == nil {
                        CurrentTrackIndicator()
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isWaiting)
            .accessibilityHint(selection == nil ? (isActive && player.isPlaying ? "暂停" : "播放") : "切换选择")
            .accessibilityAddTraits(selection?.wrappedValue == true ? .isSelected : [])
            .contextMenu {
                if selection == nil { actions }
            }

            if selection == nil {
                Menu {
                    actions
                } label: {
                    Image(systemName: "ellipsis").rotationEffect(.degrees(90))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .disabled(pending)
                .accessibilityLabel("\(title)的更多操作")
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if selection == nil { removeAction }
        }
    }

    @ViewBuilder
    private var actions: some View {
        if let track {
            TrackMenuActions(track: track, context: .collection)
        } else {
            VideoMenuActions(item: item, track: nil, offersNext: false) { action in
                pending = true
                Task {
                    defer { pending = false }
                    await lookup.resolve(item, using: player, action: action)
                }
            }
        }
        removeAction
    }

    @ViewBuilder
    private var removeAction: some View {
        if let remove {
            Button(role: .destructive, action: remove) {
                Label(removeTitle, systemImage: removeIcon)
            }
        }
    }
}

/// 曲库中浏览收藏夹，播放器中选择收藏的目标文件夹。
struct FavFoldersPage: View {
    let title: String
    var embedded = false
    var onPick: ((BiliFavFolderSummary) -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(MusicPlayerModel.self) private var player

    private enum Phase {
        case loading, needLogin, failed
        case loaded([BiliFavFolderSummary])
    }

    @State private var phase = Phase.loading
    @State private var attempt = 0

    var body: some View {
        LibraryPageStack(embedded: embedded) {
            List {
                switch phase {
                case .loading:
                    HStack {
                        ProgressView()
                        Text("正在加载收藏夹…").foregroundStyle(.secondary)
                    }
                case .needLogin:
                    Text("请先在「账号」页扫码登录 B 站")
                case .failed:
                    Button("加载失败，点按重试") { attempt += 1 }
                case .loaded(let folders):
                    if folders.isEmpty {
                        Text("没有自建收藏夹").foregroundStyle(.secondary)
                    }
                    ForEach(folders) { folder in
                        if onPick != nil {
                            Button { select(folder) } label: {
                                folderLabel(folder)
                            }
                            .foregroundStyle(.primary)
                        } else {
                            NavigationLink {
                                FavoriteVideosPage(folder: folder)
                                    .id(player.favoriteRevision)
                            } label: {
                                folderLabel(folder)
                            }
                        }
                    }
                }
            }
            .musicList()
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if !embedded { Button(onPick == nil ? "完成" : "取消") { dismiss() } }
                }
            }
            .task(id: attempt) { await load() }
            #if DEBUG
            .onChange(of: player.harnessFavTargetFire) { _, fire in
                guard let index = Int(fire), case .loaded(let folders) = phase,
                      folders.indices.contains(index) else { return }
                player.harnessFavTargetFire = ""
                select(folders[index])
            }
            #endif
        }
    }

    private func folderLabel(_ folder: BiliFavFolderSummary) -> some View {
        HStack(spacing: PlayerStyle.rowGap) {
            Image(systemName: "folder.fill")
                .foregroundStyle(.secondary)
                .frame(width: PlayerStyle.art, height: PlayerStyle.art)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 7))
            VStack(alignment: .leading, spacing: 3) {
                Text(folder.title).font(PlayerStyle.songTitle).lineLimit(1)
                Text("\(folder.mediaCount) 个视频").font(.footnote).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    private func select(_ folder: BiliFavFolderSummary) {
        guard let onPick else { return }
        onPick(folder)
        dismiss()
    }

    private func load() async {
        #if DEBUG
        if let folders = player.harnessFavTargetFolders {
            phase = .loaded(folders)
            player.harnessFavTargetOut = folders.map { "\($0.title)(\($0.mediaCount))" }.joined(separator: ",")
            return
        }
        #endif
        phase = .loading
        do {
            phase = .loaded(try await BiliDirectClient.shared.fetchFavFolders())
        } catch BiliDirectError.needLogin {
            phase = .needLogin
        } catch {
            if !Task.isCancelled { phase = .failed }
        }
    }
}

/// Edit the same folder membership Bilibili returned for this video.
struct FavoriteEditor: View {
    @State var selection: FavoriteSelection
    let save: (FavoriteSelection) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(selection.folders) { folder in
                let checked = selection.selected.contains(folder.id)
                Button {
                    if checked { selection.selected.remove(folder.id) }
                    else { selection.selected.insert(folder.id) }
                } label: {
                    HStack {
                        Text(folder.title)
                        Spacer()
                        Image(systemName: checked ? "checkmark.square.fill" : "square")
                            .foregroundStyle(checked ? Color.accentColor : Color.secondary)
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(checked ? .isSelected : [])
            }
            .musicList()
            .navigationTitle("选择收藏夹")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        save(selection)
                        dismiss()
                    }
                    .disabled(selection.original == selection.selected)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

private struct FavoriteVideosPage: View {
    @Environment(MusicPlayerModel.self) private var player
    let folder: BiliFavFolderSummary
    @State private var videos: [BiliFav.Video] = []
    @State private var nextPage: Int? = 1
    @State private var failed = false
    @State private var needsLogin = false
    @State private var lookup = VideoLookup()
    @State private var pageDetail: PagesSheetData?

    var body: some View {
        List {
            ForEach(videos, id: \.item.bvid) { video in
                RemoteTrackRow(item: video.item, cid: video.firstCID, showsPlayCount: false,
                               showsMenu: true, partCount: video.pageCount, favoriteFolderID: folder.id,
                               onCurrentTap: lookup.cancel,
                               videoAction: { action in
                    await lookup.resolve(video.item, using: player, action: action,
                                         fallbackCID: video.firstCID) { pageDetail = $0 }
                })
            }
            if needsLogin {
                Text("请重新扫码登录 B 站")
            } else if failed {
                Button("加载失败，点按重试") { failed = false }
            } else if let page = nextPage {
                ProgressView("正在加载收藏…")
                    .task(id: page) { await load(page: page) }
            } else if videos.isEmpty {
                ContentUnavailableView("暂无可播放的收藏", systemImage: "star")
            }
        }
        .musicList()
        .navigationTitle(folder.title)
        .navigationDestination(item: $pageDetail) { PagesDetailView(sheet: $0) }
        .onDisappear { lookup.cancel() }
    }

    private func load(page: Int) async {
        do {
            let result = try await BiliDirectClient.shared.favFolderItems(fid: folder.id, page: page)
            guard !Task.isCancelled, nextPage == page else { return }
            player.rememberFavorites(result.items)
            var seen = Set(videos.map(\.item.bvid))
            videos.append(contentsOf: result.items.filter { seen.insert($0.item.bvid).inserted })
            nextPage = result.hasMore ? page + 1 : nil
        } catch BiliDirectError.needLogin {
            needsLogin = true
        } catch {
            if !Task.isCancelled { failed = true }
        }
    }
}
