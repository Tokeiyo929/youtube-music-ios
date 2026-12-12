import SwiftUI

struct HistoryPage: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    // Feature 110's bucketing granularity, persisted like YTM remembers
    // your last History view; the smoke probe writes this key directly and
    // re-presents the page so the first render shows the new bucketing.
    @AppStorage("historyBucket") private var bucket: LocalPlayHistory.HistoryBucket = .day

    var body: some View {
        let entries = player.recentBvids
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let titles = LocalPlayHistory.titleSnapshots()
        let covers = LocalPlayHistory.picSnapshots()
        let groups = term.isEmpty ? LocalPlayHistory.groups(from: player.historyTally(), granularity: bucket) : []
        let matches = LocalPlayHistory.filtering(bvids: entries, query: term) { bvid in
            let track = player.libraryTrack(bvid: bvid)
            let title = player.displayName(for: bvid, fallback: track?.title ?? titles[bvid] ?? bvid)
            return (title: title, artist: track?.artist ?? "")
        }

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
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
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
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            #if DEBUG
            .onAppear {
                if let seeded = player.harnessHistorySearchQuery { query = seeded }
            }
            #endif
        }
    }

    @ViewBuilder
    private func historyRow(_ bvid: String, title: String?, cover: String?) -> some View {
        if let index = player.libraryIndex(bvid: bvid) {
            QueueRow(index: index, icon: "clock.arrow.circlepath", highlightsPlaying: true,
                     isLibraryTrack: true, interaction: .collection,
                     removeFromHistory: { player.removePlayHistory(bvid: bvid) })
        } else {
            let item = BiliSearchItem(bvid: bvid, title: title ?? bvid, author: "",
                                      durationSeconds: 0, pic: cover.flatMap(BiliSearch.httpsPic), play: 0)
            CollectionTrackRow(item: item, isCurrent: player.track.bvid == bvid,
                               removeTitle: "从历史移除", removeIcon: "clock.badge.xmark", play: {
                await player.playSearchResult(item, album: "播放历史")
            }, remove: {
                player.removePlayHistory(bvid: bvid)
            })
        }
    }
}

struct SavedTracksPage: View {
    enum Kind {
        case liked, listenLater

        var title: String { self == .liked ? "喜欢的歌曲" : "稍后听" }
        var icon: String { self == .liked ? "heart" : "bookmark" }
        var removeIcon: String { self == .liked ? "heart.slash" : "bookmark.slash" }
    }

    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    let kind: Kind

    var body: some View {
        let entries = kind == .liked ? player.orderedLikedBvids : player.listenLaterBvids
        let tracks = player.libraryIndices(for: entries).map { player.libraryTracks[$0] }.filter { $0.cid != 0 }
        NavigationStack {
            List {
                ForEach(entries, id: \.self) { bvid in
                    savedRow(bvid, tracks: tracks)
                }
            }
            .listStyle(.plain)
            .overlay {
                if entries.isEmpty {
                    ContentUnavailableView(kind == .liked ? "还没有喜欢的歌曲" : "还没有稍后听曲目",
                                           systemImage: kind.icon)
                }
            }
            .navigationTitle(kind.title)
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
                if kind == .listenLater {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            // 剪贴板导入 (feat 125)：空列表也要能导——首条
                            // 收藏恰恰发生在列表还空着的时候，入口不能压在
                            // 非空条件下；清空保留原非空门。
                            Button("从剪贴板导入") { player.importListenLaterFromClipboard() }
                            if !entries.isEmpty {
                                Button("清空稍后听", role: .destructive) { player.clearListenLater() }
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                        .accessibilityLabel("稍后听操作")
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    private func savedRow(_ bvid: String, tracks: [DemoTrack]) -> some View {
        let track = player.libraryTrack(bvid: bvid)
        let title: String
        if let track {
            title = track.title
        } else if kind == .liked {
            title = LocalLikeStore.title(for: bvid)
        } else {
            title = LocalListenLater.title(for: bvid) ?? bvid
        }
        let cover = track?.artworkURL ?? (kind == .listenLater ? LocalListenLater.pic(for: bvid).flatMap(BiliSearch.httpsPic) : nil)
        let item = BiliSearchItem(bvid: bvid, title: title, author: track?.artist ?? "",
                                  durationSeconds: 0, pic: cover, play: 0)
        let current = track.map { player.track.mediaID == $0.mediaID } ?? (player.track.bvid == bvid)
        return CollectionTrackRow(item: item, isCurrent: current,
                                  removeTitle: "从\(kind.title)移出", removeIcon: kind.removeIcon, play: {
            if let start = tracks.firstIndex(where: { $0.bvid == bvid }) {
                await player.playTracks(tracks, startingAt: start)
            } else {
                await player.playSearchResult(item, album: kind.title)
            }
        }, remove: {
            if kind == .liked {
                if player.likedBvids.contains(bvid) { player.toggleLike(bvid: bvid) }
            } else {
                player.removeListenLater(bvid: bvid)
            }
        })
    }
}

private struct CollectionTrackRow: View {
    @Environment(MusicPlayerModel.self) private var player
    @State private var pending = false
    let item: BiliSearchItem
    let isCurrent: Bool
    let removeTitle: String
    let removeIcon: String
    let play: @MainActor () async -> Void
    let remove: () -> Void

    var body: some View {
        let title = player.displayName(for: item.bvid, fallback: item.title)
        let isActive = isCurrent && !player.queue.isEmpty
        let isWaiting = pending && !isActive
        HStack(spacing: 6) {
            Button {
                if isActive {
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
                    AsyncImage(url: item.pic) { image in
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
                    if isWaiting || (isActive && player.isBuffering) {
                        ProgressView()
                    } else if isActive && player.isPlaying {
                        PlayingBarsIndicator()
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isWaiting)
            .accessibilityHint(isActive && player.isPlaying ? "暂停" : "播放")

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
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            removeAction
        }
    }

    private var removeAction: some View {
        Button(role: .destructive, action: remove) {
            Label(removeTitle, systemImage: removeIcon)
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
    @Environment(\.dismiss) private var dismiss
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
                    Text("粘贴 B 站收藏夹分享链接（含 media_id=…）或纯数字 fid；导入的曲目会保存到曲库和歌单，同名歌单只补缺少的曲目。")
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
                    Button("完成") { dismiss() }
                }
            }
            // feat 111: the picker is a model-side sheet (isFavPickerPresented)
            // so the smoke probe can present it; a pick writes the fid back
            // into the field for the same 导入 flow.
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
/// tappable rows; a pick hands the fid back to the host sheet's import
/// field for the same 导入 flow. CI runs credential-less, so the needLogin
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
