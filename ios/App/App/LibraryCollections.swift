import SwiftUI

struct HistoryPage: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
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
        let groups = term.isEmpty ? LocalPlayHistory.groups(from: player.lastPlayedTable, granularity: bucket) : []
        let matches = LocalPlayHistory.filtering(bvids: entries, query: term) { bvid in
            let track = player.historyTrack(bvid: bvid)
            let title = track.map { player.displayName(for: $0) } ?? titles[bvid] ?? bvid
            return (title: title, artist: track?.artist ?? "")
        }
        let checked = matches.filter { selection.contains($0) }

        NavigationStack {
            List {
                if player.isWatchHistoryPaused {
                    Label("历史记录已暂停", systemImage: "pause.circle")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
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
                if entries.isEmpty && !player.isWatchHistoryPaused {
                    ContentUnavailableView("还没有播放记录", systemImage: "clock")
                } else if !term.isEmpty && matches.isEmpty {
                    ContentUnavailableView.search(text: term)
                }
            }
            .searchable(text: $query, prompt: "搜索播放历史")
            .navigationTitle("播放历史")
            .navigationBarTitleDisplayMode(.inline)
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
                            player.removePlayHistoryBatch(checked)
                            exitSelection()
                        } label: {
                            Label("删除", systemImage: "trash")
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(checked.isEmpty)
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                    .background(.bar)
                }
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
                        Menu {
                            // 270: YTM history play-all — the page's whole
                            // recency list (orphans folded by the pure plan)
                            // becomes the queue, in newest-first order or
                            // seeded-shuffled. Closed on fire so the takeover
                            // surfaces the player immediately.
                            Button {
                                Task { await player.playHistoryAll(shuffle: false) }
                                dismiss()
                            } label: {
                                Label("播放全部", systemImage: "play.circle")
                            }
                            .disabled(entries.isEmpty)
                            Button {
                                Task { await player.playHistoryAll(shuffle: true) }
                                dismiss()
                            } label: {
                                Label("随机播放全部", systemImage: "shuffle")
                            }
                            .disabled(entries.isEmpty)
                            Toggle("暂停记录最近播放", isOn: Binding(
                                get: { player.isWatchHistoryPaused },
                                set: { player.setWatchHistoryPaused($0) }
                            ))
                            Picker("聚合粒度", selection: $bucket) {
                                ForEach(LocalPlayHistory.HistoryBucket.allCases, id: \.self) { mode in
                                    Text(mode == .day ? "按天" : mode == .week ? "按周" : "按月")
                                        .tag(mode)
                                }
                            }
                            .pickerStyle(.inline)
                            Button("清除最近播放", role: .destructive) { player.clearPlayHistory() }
                                .disabled(entries.isEmpty)
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                        .accessibilityLabel("历史记录操作")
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
                    player.removePlayHistoryBatch(checked)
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
    }

    @ViewBuilder
    private func historyRow(_ bvid: String, title: String?, cover: String?) -> some View {
        let cid = player.recentParts[bvid]
        let checked = Binding<Bool>(
            get: { selection.contains(bvid) },
            set: { value in
                if value { selection.insert(bvid) } else { selection.remove(bvid) }
            }
        )
        if let index = player.libraryIndex(bvid: bvid, cid: cid) {
            let interaction: QueueRow.Interaction = isSelecting
                ? .select(checked: checked.wrappedValue, toggle: { checked.wrappedValue.toggle() })
                : .collection
            QueueRow(index: index, icon: "clock.arrow.circlepath", highlightsPlaying: true,
                     isLibraryTrack: true, interaction: interaction,
                     removeFromHistory: isSelecting ? nil : { player.removePlayHistory(bvid: bvid) })
        } else {
            let item = BiliSearchItem(bvid: bvid, title: title ?? bvid, author: "",
                                      durationSeconds: 0, pic: cover.flatMap(BiliSearch.httpsPic), play: 0)
            let current = player.track.bvid == bvid && (cid == nil || cid == player.track.cid)
            CollectionTrackRow(item: item, isCurrent: current, selection: isSelecting ? checked : nil,
                               removeTitle: "从历史移除", removeIcon: "clock.badge.xmark", play: {
                await player.playSearchResult(item, knownCID: cid, album: "播放历史")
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
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let entries = player.orderedLikedBvids
        let tracks = player.libraryIndices(for: entries).map { player.libraryTracks[$0] }.filter(\.hasPlaybackSource)
        NavigationStack {
            List {
                ForEach(entries, id: \.self) { bvid in
                    savedRow(bvid, tracks: tracks)
                }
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
                }
            }
            .navigationTitle("喜欢的歌曲")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        Task { await player.playTracks(tracks) }
                    } label: {
                        Label(tracks.count == entries.count ? "播放全部" : "播放已加载曲目", systemImage: "play.circle")
                    }
                    .disabled(tracks.isEmpty)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    private func savedRow(_ bvid: String, tracks: [DemoTrack]) -> some View {
        let track = player.libraryTrack(bvid: bvid)
        let title = track.map { player.displayName(for: $0) } ?? LocalLikeStore.title(for: bvid)
        let item = BiliSearchItem(bvid: bvid, title: title, author: track?.artist ?? "",
                                  durationSeconds: 0, pic: track?.artworkURL, play: 0)
        let current = track.map { player.track.mediaID == $0.mediaID } ?? (player.track.bvid == bvid)
        return CollectionTrackRow(item: item, isCurrent: current,
                                  removeTitle: "从喜欢的歌曲移出", removeIcon: "heart.slash", play: {
            if let start = tracks.firstIndex(where: { $0.bvid == bvid }) {
                await player.playTracks(tracks, startingAt: start)
            } else {
                await player.playSearchResult(item, album: "喜欢的歌曲")
            }
        }, remove: {
            if player.likedBvids.contains(bvid) { player.toggleLike(bvid: bvid) }
        })
    }
}

private struct CollectionTrackRow: View {
    @Environment(MusicPlayerModel.self) private var player
    @State private var pending = false
    let item: BiliSearchItem
    let isCurrent: Bool
    var selection: Binding<Bool>? = nil
    let removeTitle: String
    let removeIcon: String
    let play: @MainActor () async -> Void
    let remove: () -> Void

    var body: some View {
        let title = item.title
        let isActive = isCurrent && !player.queue.isEmpty
        let isWaiting = pending && !isActive && selection == nil
        HStack(spacing: 6) {
            Button {
                if let selection {
                    selection.wrappedValue.toggle()
                } else if isActive {
                    player.togglePlayback()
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

            if selection == nil {
                Menu {
                    removeAction
                } label: {
                    Image(systemName: "ellipsis")
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("\(title)的更多操作")
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if selection == nil { removeAction }
        }
    }

    private var removeAction: some View {
        Button(role: .destructive, action: remove) {
            Label(removeTitle, systemImage: removeIcon)
        }
    }
}

/// The 收藏夹绑定 sheet (feat 65, 摘导入流程后的形状 — B 站's shared
/// favorites folder): one link/fid field, a bind button, and the live
/// status line. The bind runs the model's halves — the page pull
/// (network) then applyFavImport (catalog+playlist writes) — and the
/// model records the fid↔same-name-playlist binding in the same call
/// (一一对应,feat 76 同步链从这一刻接管); the sheet reports the one-line
/// outcome and failures surface as the same line instead of a toast so a
/// failed pull stays readable.
struct FavImportPage: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    /// The field holds a shared link (…favlist?media_id=…) or bare digits;
    /// BiliFav.parseFid sorts the shapes out.
    @State private var input = ""
    /// The bind's outcome line, nil while a run is in flight or before
    /// the first attempt. favImportStatus (the model's own) carries the
    /// in-flight progress.
    @State private var outcome: String?
    @State private var isImporting = false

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
                    Text("粘贴 B 站收藏夹分享链接（含 media_id=…）或纯数字 fid；曲目保存到曲库和同名歌单，歌单与收藏夹一一对应并自动同步新增。")
                }
                Section {
                    // feat 111 账号收藏夹 picker: model-side sheet flag so
                    // the smoke probe can present it like every other sheet.
                    Button {
                        player.isFavPickerPresented = true
                    } label: {
                        Label("从账号收藏夹选择", systemImage: "folder.badge.person.crop")
                    }
                    .disabled(isImporting)
                }
                Section {
                    Button {
                        isImporting = true
                        outcome = nil
                        Task {
                            let result = await player.importBiliFavorites(input: input)
                            outcome = result ?? "绑定失败：检查链接或网络"
                            isImporting = false
                        }
                    } label: {
                        Label("绑定", systemImage: "square.and.arrow.down")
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
                }
            }
            .navigationTitle("绑定收藏夹")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
            // feat 111: the picker is a model-side sheet (isFavPickerPresented)
            // so the smoke probe can present it; a pick writes the fid back
            // into the field for the same 绑定 flow.
            .sheet(isPresented: Binding(
                get: { player.isFavPickerPresented },
                set: { player.isFavPickerPresented = $0 }
            )) {
                FavFolderPickerSheet { fid in
                    input = fid
                }
            }
        }
    }
}

/// feat 111 账号收藏夹 picker: the signed-in account's created folders as
/// tappable rows; a pick hands the fid back to the host sheet's field
/// for the same 绑定 flow. CI runs credential-less, so the needLogin
/// hint is the smoke-visible surface (zero network legs) — the loaded
/// rows leg runs only on a real device with SESSDATA filled.
struct FavFolderPickerSheet: View {
    @Environment(MusicPlayerModel.self) private var player
    let onPick: (String) -> Void

    var body: some View {
        NavigationStack {
            favPickerList
                .navigationTitle("选择收藏夹")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("取消") { player.isFavPickerPresented = false }
                    }
                }
                .onAppear { player.loadFavFolders() }
        }
    }

    // List+switch 深上下文整表达式 type-check 超时(run 48566762504):
    // switch 四 case 内联大表达式+ForEach 嵌套把 body 撑爆。拆层——
    // switch 只分发,每个 case 一条成员引用。
    @ViewBuilder
    private var favPickerList: some View {
        List {
            switch player.favFolderPickerState {
            case .idle, .loading:
                favPickerLoadingRow
            case .needLogin:
                favPickerNeedLoginView
            case .failed:
                favPickerFailedView
            case .loaded:
                favPickerLoadedRows
            }
        }
    }

    @ViewBuilder
    private var favPickerLoadingRow: some View {
        HStack(spacing: 10) {
            ProgressView()
            Text("正在加载收藏夹…")
                .foregroundStyle(Color.secondary)
        }
    }

    @ViewBuilder
    private var favPickerNeedLoginView: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("未登录 B 站")
                .font(.headline)
            Text("在「B 站字幕登录」里填入 SESSDATA 后重试。")
                .font(.footnote)
                .foregroundStyle(Color.secondary)
        }
    }

    @ViewBuilder
    private var favPickerFailedView: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("加载失败")
                .font(.headline)
            Button("重试") { player.loadFavFolders() }
        }
    }

    @ViewBuilder
    private var favPickerLoadedRows: some View {
        // List+switch 深上下文里 ForEach 对成员属性的泛型推断悬崖:
        // keypath \.id 推不出 → Data 重载淘汰,级联飘到 Binding 重载。
        // 局部 let 提取具体数组类型一刀切开(同 QueueView 悬崖家族)。
        let folders = player.favFolders
        if folders.isEmpty {
            Text("没有自建收藏夹")
                .foregroundStyle(Color.secondary)
        }
        ForEach(folders, id: \.id) { folder in
            favFolderRow(folder)
        }
    }

    private func favFolderRow(_ folder: BiliFavFolderSummary) -> some View {
        Button {
            onPick(folder.id)
            player.isFavPickerPresented = false
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(folder.title)
                    Text("\(folder.mediaCount) 个视频")
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote)
                    .foregroundStyle(Color(uiColor: .tertiaryLabel))
            }
        }
        .foregroundStyle(Color.primary)
    }
}

/// feat 212 选夹收进 picker: same four-state list as FavFolderPickerSheet
/// but self-contained — a pick runs the real write path straight through
/// (favToBilibili(folderID:folderTitle:)) instead of handing a fid back.
/// The presentation site calls loadFavFolders(); the sheet itself stays
/// passive so the smoke harness can seed .loaded without being clobbered
/// by an onAppear re-pull. The 212 fire key rides the loaded rows: an
/// onChange consumes the index and walks the same pick callback, echoing
/// 「fid|title|bvid」 through harnessFavTargetFired.
struct BiliFavTargetSheet: View {
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        NavigationStack {
            favTargetList
                .navigationTitle("收进指定收藏夹")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("取消") { player.isFavTargetPickerPresented = false }
                    }
                }
                #if DEBUG
                .onAppear {
                    // 212 Out 回写: 行清单进 note 链的观察面(烟窗拍1判据)。
                    if player.favFolderPickerState == .loaded, player.harnessFavTargetOut.isEmpty {
                        let folders = player.favFolders
                        player.harnessFavTargetOut = folders
                            .map { "\($0.title)(\($0.mediaCount))" }
                            .joined(separator: ",")
                    }
                }
                .onChange(of: player.harnessFavTargetFire) { fire in
                    // 211 火种同门: 视图消费火种走真回调路径,回报后同刻清空。
                    guard !fire.isEmpty, let index = Int(fire) else { return }
                    let folders = player.favFolders
                    guard folders.indices.contains(index) else { return }
                    let folder = folders[index]
                    let bvid = player.pendingFavTargetBvid ?? player.track.bvid
                    player.favToBilibili(bvid: bvid, folderID: folder.id, folderTitle: folder.title)
                    player.pendingFavTargetBvid = nil
                    player.harnessFavTargetFired = "\(folder.id)|\(folder.title)|\(bvid)"
                    player.harnessFavTargetFire = ""
                }
                #endif
        }
    }

    // List+switch 深上下文: switch 只分发,每个 case 一条成员引用
    // (48566762504 悬崖同族)。
    @ViewBuilder
    private var favTargetList: some View {
        List {
            switch player.favFolderPickerState {
            case .idle, .loading:
                favTargetLoadingRow
            case .needLogin:
                favTargetNeedLoginView
            case .failed:
                favTargetFailedView
            case .loaded:
                favTargetLoadedRows
            }
        }
    }

    @ViewBuilder
    private var favTargetLoadingRow: some View {
        HStack(spacing: 10) {
            ProgressView()
            Text("正在加载收藏夹…")
                .foregroundStyle(Color.secondary)
        }
    }

    @ViewBuilder
    private var favTargetNeedLoginView: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("未登录 B 站")
                .font(.headline)
            Text("在「B 站字幕登录」里填入 SESSDATA 后重试。")
                .font(.footnote)
                .foregroundStyle(Color.secondary)
        }
    }

    @ViewBuilder
    private var favTargetFailedView: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("加载失败")
                .font(.headline)
            Button("重试") { player.loadFavFolders() }
        }
    }

    @ViewBuilder
    private var favTargetLoadedRows: some View {
        // ForEach keypath 悬崖: 局部 let 提取具体数组类型(543 同族)。
        let folders = player.favFolders
        if folders.isEmpty {
            Text("没有自建收藏夹")
                .foregroundStyle(Color.secondary)
        }
        ForEach(folders, id: \.id) { folder in
            favTargetRow(folder)
        }
    }

    private func favTargetRow(_ folder: BiliFavFolderSummary) -> some View {
        Button {
            let bvid = player.pendingFavTargetBvid ?? player.track.bvid
            player.favToBilibili(bvid: bvid, folderID: folder.id, folderTitle: folder.title)
                    player.pendingFavTargetBvid = nil
            player.isFavTargetPickerPresented = false
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(folder.title)
                    Text("\(folder.mediaCount) 个视频")
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
                Image(systemName: "star")
                    .font(.footnote)
                    .foregroundStyle(Color(uiColor: .tertiaryLabel))
            }
        }
        .foregroundStyle(Color.primary)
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
            QueueRow(index: index, icon: "flame", highlightsPlaying: true, isLibraryTrack: true)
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
