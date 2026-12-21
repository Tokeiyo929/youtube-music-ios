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
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            LocalHistoryList(dismiss: dismiss)
                .navigationTitle("播放历史")
                .navigationBarTitleDisplayMode(.inline)
        }
    }

}

private struct LocalHistoryList: View {
    @Environment(MusicPlayerModel.self) private var player
    let dismiss: DismissAction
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
                            historyRow(bvid, title: titles[bvid], cover: covers[bvid])
                        }
                    }
                }
            } else {
                ForEach(matches, id: \.self) { bvid in
                    historyRow(bvid, title: titles[bvid], cover: covers[bvid])
                }
            }
        }
        .onChange(of: matches) { _, visible in
            if isSelecting { selection.formIntersection(visible) }
        }
        .listStyle(.plain)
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
                        // feat 300 批量删除挂闸: 按钮只挂起闸, 真删除
                        // 在确认键触发 (284 范式——同域清除最近播放早已
                        // 挂闸, 批量行删除摩擦必须≥它)。确认前不退选择。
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
                // feat 307 删除撤销条: 与 251/303 同族 pill, 无论删除
                // 从哪面触发 (行菜单 / 批量条确认 / 清除最近播放) 都
                // 挂在页底; 窗口内重播过的行不参与撤销。
                historyUndoPill(undo)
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
                // 203: entering selection replaces the rows' play-tap
                // with checkmark toggles; the menu (with 清除最近播放)
                // steps aside so the two destructive paths never mix.
                if isSelecting {
                    Button("取消") { exitSelection() }
                } else {
                    Button("选择") { isSelecting = true }
                        .disabled(matches.isEmpty)
                }
            }
            if !isSelecting {
                ToolbarItem(placement: .topBarTrailing) {
                    historyOverflowMenu(playable: Array(playable), entriesEmpty: entries.isEmpty)
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                if !isSelecting { Button("完成") { dismiss() } }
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

    // 276 cliff ladder: 菜单块从 body 单表达式摘出——ShareLink 行加入后
    // 整个 body 超出 type-check 预算, 编译器锚在 body 头 (:17:25)。
    // body 局部值以参数传入, 帮助函数不再引用 matches 派生链。
    private func historyOverflowMenu(playable: [DemoTrack], entriesEmpty: Bool) -> some View {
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
            // feat 276 播放历史导出 CSV: 文本经系统分享面板
            // 出去, 与 226 统计导出同门; 内容真源
            // player.historyCSV (recentBvids 序, epoch 秒)。
            ShareLink(item: player.historyCSV) {
                Label("导出 CSV", systemImage: "square.and.arrow.up")
            }
            .disabled(entriesEmpty)
            // feat 286 清除播放历史二次确认: 菜单项只挂起闸, 真清理在
            // 确认键触发 (284 范式——重破坏动作摩擦必须≥轻的行级删除)。
            Button("清除最近播放", role: .destructive) { player.beginHistoryClear() }
                .disabled(entriesEmpty)
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .accessibilityLabel("历史记录操作")
        // isPresented 绑 pendingHistoryClear, 取消经 cancelHistoryClear
        // 回 false, 不动任何记录 (284 CacheView 弹窗同构)。
        .confirmationDialog(
            Text(PlaybackState.HistoryClearPrompt.confirmTitle()),
            isPresented: Binding(
                get: { player.pendingHistoryClear },
                set: { if !$0 { player.cancelHistoryClear() } }
            ),
            titleVisibility: .visible
        ) {
            Button(role: .destructive) {
                player.confirmHistoryClear()
            } label: {
                Text(PlaybackState.HistoryClearPrompt.actionLabel())
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text(PlaybackState.HistoryClearPrompt.confirmMessage(count: player.recentBvids.count))
        }
    }

    private func playVisible(_ tracks: [DemoTrack], shuffle: Bool) {
        guard !tracks.isEmpty else { return }
        Task { await player.playHistoryAll(tracks, shuffle: shuffle) }
        dismiss()
    }

    @ViewBuilder
    private func historyRow(_ bvid: String, title: String?, cover: String?) -> some View {
        let cid = player.recentParts[bvid]
        let checked = $selection.membership(of: bvid)
        if let song = player.libraryTrack(bvid: bvid, cid: cid) {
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
                    await player.playSearchResult(item, knownCID: cid)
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

    // feat 307: same pill shape as PlaylistViews.playlistUndoPill —
    // absolute colors because the page chrome is dark in both schemes
    // (见 [[hierarch-foreground-resolves-relative-to-tint]])。
    private func historyUndoPill(_ undo: MusicPlayerModel.HistoryUndo) -> some View {
        HStack(spacing: 10) {
            Text(undo.message)
                .font(.subheadline)
                .foregroundColor(.white)
            Spacer(minLength: 8)
            Button("撤销") {
                player.undoHistoryRemoval()
            }
            .font(.subheadline.weight(.semibold))
            .foregroundColor(.yellow)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.black.opacity(0.82), in: RoundedRectangle(cornerRadius: 18))
        .padding(.horizontal)
        .padding(.bottom, 4)
    }
}

struct SavedTracksPage: View {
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
        NavigationStack {
            List {
                ForEach(matches, id: \.self) { bvid in
                    savedRow(bvid, tracks: tracks)
                }
            }
            .onChange(of: matches) { _, visible in
                if isSelecting { selection.formIntersection(visible) }
            }
            .listStyle(.plain)
            .task {
                // feat 185: 进喜欢的歌曲页时拉一次 B站点赞列表合入本地序
                // (未登录/风控静默降级,本地列表照常显示)。
                await player.refreshLikedFromBilibili()
            }
            .overlay {
                if entries.isEmpty {
                    ContentUnavailableView("还没有喜欢的歌曲", systemImage: "heart")
                } else if !term.isEmpty && matches.isEmpty {
                    ContentUnavailableView.search(text: term)
                }
            }
            .navigationDestination(item: $pageDetail) { PagesDetailView(sheet: $0) }
            .onDisappear { videoLookup.cancel() }
            .onChange(of: query) { videoLookup.cancel() }
            .onChange(of: isSelecting) { videoLookup.cancel() }
            .searchable(text: $query, prompt: "搜索喜欢的歌曲")
            .navigationTitle("喜欢的歌曲")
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
                    // feat 327 批量移出撤销 pill: 确认移出退出选择后亮五秒,
                    // 同 CacheView 312 pill 样式 (message + 撤销键), 快照住
                    // model——离页重进不重置窗口。
                    HStack(spacing: 12) {
                        Text(undo.message)
                            .font(.footnote.weight(.semibold))
                            .lineLimit(2)
                        Spacer(minLength: 8)
                        Button("撤销") {
                            player.undoLikedBatchUnlike()
                        }
                            .font(.footnote.weight(.bold))
                            .padding(.vertical, 8)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 6)
                    .background(.black.opacity(0.8), in: RoundedRectangle(cornerRadius: 18))
                    .padding(.horizontal, PlayerStyle.sidePadding)
                    .padding(.bottom, 12)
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
                            Task { await player.playTracks(tracks, origin: "喜欢的歌曲") }
                        } label: {
                            Label(tracks.count == entries.count ? "播放全部" : "播放已加载曲目", systemImage: "play.circle")
                        }
                        .disabled(tracks.isEmpty)
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if !isSelecting { Button("完成") { dismiss() } }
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
        let current = track.map { player.track.mediaID == $0.mediaID } ?? (player.track.bvid == bvid)
        let checked = $selection.membership(of: bvid)
        return CollectionTrackRow(lookup: videoLookup, item: item, track: track, isCurrent: current,
                                  selection: isSelecting ? checked : nil,
                                  removeTitle: "从喜欢的歌曲移出", removeIcon: "heart.slash", play: {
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
                HStack(spacing: 12) {
                    if let selection {
                        Image(systemName: selection.wrappedValue ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(selection.wrappedValue ? Color.primary : Color.secondary)
                    }
                    CachedArtwork(url: item.pic) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        Image(systemName: "music.note")
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(.quaternary)
                    }
                    .frame(width: 42, height: 42)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(isActive ? .body.weight(.semibold) : .body)
                            .lineLimit(1)
                        if !item.author.isEmpty {
                            Text(item.author)
                                .font(.footnote)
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
                    Image(systemName: "ellipsis")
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

struct FavImportPage: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    @State private var input = ""
    @State private var outcome: String?
    @State private var showsFolders = false
    @FocusState private var editing: Bool

    var body: some View {
        let busy = player.favImportStatus != nil
        NavigationStack {
            Form {
                Section {
                    TextField("收藏夹链接或 fid", text: $input)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .focused($editing)
                    Button {
                        editing = false
                        showsFolders = true
                    } label: {
                        Label("从账号收藏夹选择", systemImage: "folder.badge.person.crop")
                    }
                } footer: {
                    Text("绑定后，收藏夹里的歌曲会保存到同名歌单。多分 P 视频按顺序加入，新增内容会自动同步。")
                }
                .disabled(busy)

                Section {
                    Button {
                        editing = false
                        guard let fid = BiliFav.parseFid(input) else {
                            outcome = "请粘贴包含 fid 或 media_id 的收藏夹链接，或直接输入收藏夹编号"
                            return
                        }
                        outcome = nil
                        Task {
                            let result = await player.importBiliFavorites(fid: fid)
                            outcome = result ?? "未能读取歌曲，请检查网络和收藏夹访问权限"
                        }
                    } label: {
                        if let status = player.favImportStatus {
                            HStack {
                                ProgressView()
                                Text(status)
                            }
                        } else {
                            Label("绑定", systemImage: "square.and.arrow.down")
                        }
                    }
                    .disabled(busy || input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    if let outcome {
                        Text(outcome).font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
            .onChange(of: input) { _, _ in outcome = nil }
            .navigationTitle("绑定收藏夹")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .sheet(isPresented: $showsFolders) {
                FavFolderPickerSheet(title: "选择收藏夹", icon: "chevron.right") { folder in
                    input = folder.id
                }
            }
            #if DEBUG
            .onChange(of: player.harnessFavPickerPresented) { _, visible in showsFolders = visible }
            #endif
        }
    }
}

struct FavFolderPickerSheet: View {
    let title: String
    let icon: String
    let onPick: (BiliFavFolderSummary) -> Void
    @Environment(\.dismiss) private var dismiss
    #if DEBUG
    @Environment(MusicPlayerModel.self) private var player
    #endif

    private enum Phase {
        case loading, needLogin, failed
        case loaded([BiliFavFolderSummary])
    }

    @State private var phase = Phase.loading
    @State private var attempt = 0

    var body: some View {
        NavigationStack {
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
                        Button { select(folder) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(folder.title)
                                    Text("\(folder.mediaCount) 个视频")
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: icon).font(.footnote).foregroundStyle(.tertiary)
                            }
                            .contentShape(Rectangle())
                        }
                        .foregroundStyle(.primary)
                    }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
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

    private func select(_ folder: BiliFavFolderSummary) {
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
