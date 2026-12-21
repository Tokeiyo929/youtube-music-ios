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
    // feat 343: B 站账号观看历史分段。String 原生 AppStorage——烟测
    // probe 直接写 UserDefaults 后重呈现即切换（historyBucket 同款）。
    // 未登录不渲染 picker,恒走本机段。
    @AppStorage("historySource") private var source: String = "local"
    @State private var biliRows: [BiliHistory.Row] = []
    @State private var biliCursor: Int?
    @State private var biliDone = false
    @State private var biliLoading = false
    @State private var biliError: String?

    var body: some View {
        @Bindable var player = player
        let entries = player.recentBvids
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let titles = LocalPlayHistory.titleSnapshots()
        let covers = LocalPlayHistory.picSnapshots()
        let groups = term.isEmpty ? LocalPlayHistory.groups(from: player.lastPlayedTable, granularity: bucket, orderedBvids: entries) : []
        let matches = LocalPlayHistory.filtering(bvids: entries, query: term) { bvid in
            let track = player.historyTrack(bvid: bvid)
            let title = track.map { player.displayName(for: $0) } ?? titles[bvid] ?? bvid
            return (title: title, artist: track?.artist ?? "")
        }
        let checked = isSelecting ? matches.filter { selection.contains($0) } : []
        let playable = matches.lazy.compactMap { player.historyTrack(bvid: $0) }.filter(\.hasPlaybackSource)

        NavigationStack {
            List {
                // feat 343 来源分段:登录态才给 picker;B 站段行没有本机
                // 搜索/选择/溢出菜单语义（服务端记录,搜索词不适用）。
                if BiliSessdataKey.value() != nil {
                    Section {
                        Picker("来源", selection: $source) {
                            Text("本机").tag("local")
                            Text("B 站账号").tag("bili")
                        }
                        .pickerStyle(.segmented)
                    }
                }
                if source == "bili" {
                    ForEach(biliRows.indices, id: \.self) { i in
                        biliRow(biliRows[i])
                            // 游标续翻:末行 onAppear 触发下一页（x/v2/history
                            // 无 is_end,不足一页即到底,biliDone 收口）。
                            .onAppear {
                                if i == biliRows.count - 1, !biliDone, !biliLoading {
                                    Task { await loadBiliHistory(reset: false) }
                                }
                            }
                    }
                    if biliLoading {
                        Section { HStack { Spacer(); ProgressView(); Spacer() } }
                    }
                    if let err = biliError, biliRows.isEmpty {
                        Section {
                            Text(err)
                                .font(.footnote)
                                .foregroundStyle(Color.secondary)
                        }
                    }
                } else if term.isEmpty {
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
            .task(id: source) {
                if source == "bili" && biliRows.isEmpty && !biliLoading {
                    await loadBiliHistory(reset: true)
                }
            }
            .onChange(of: matches) { _, visible in
                if isSelecting { selection.formIntersection(visible) }
            }
            .listStyle(.plain)
            .overlay {
                if source == "bili" {
                    // 首页拉取成功但零行=服务端真空态;错误行内联在
                    // List 里,这里只接住干净空。
                    if biliRows.isEmpty && !biliLoading && biliError == nil {
                        ContentUnavailableView("B 站没有观看记录", systemImage: "clock")
                    }
                } else if entries.isEmpty {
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
                            .disabled(matches.isEmpty || source == "bili")
                    }
                }
                // 溢出菜单（播放全部/CSV/清除）全是本机语义,B 站段隐藏。
                if !isSelecting && source != "bili" {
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
            // feat 279: unified searchable picker sheet — history rows
            // open the toggle face through the shared QueueRow menu.
            .sheet(isPresented: $player.isPlaylistPickerPresented) {
                SaveToPlaylistSheet()
            }
        }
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
                await player.playSearchResult(item, knownCID: cid)
            }, remove: {
                player.removePlayHistory(bvid: bvid)
            })
        }
    }

    private func exitSelection() {
        isSelecting = false
        selection = []
    }

    // feat 343 B 站账号段行:服务端记录没有本地移除语义,行尾按钮
    // 缺省 nil（CollectionTrackRow 343 起 remove 可选）;菜单八项与
    // 播放链整条复用搜索契约,knownCID 免 pagelist 跳网。
    @ViewBuilder
    private func biliRow(_ row: BiliHistory.Row) -> some View {
        let item = row.searchItem
        let current = player.track.bvid == row.bvid && row.cid == player.track.cid
        CollectionTrackRow(item: item, isCurrent: current,
                           removeTitle: "从历史移除", removeIcon: "clock.badge.xmark", play: {
            await player.playSearchResult(item, knownCID: UInt64(row.cid))
        })
    }

    // 分段加载:x/v2/history 无 is_end,不足一页（ps=20）即到底;
    // 游标=本页最小 view_at。失败/登录墙即停不无限重试,错误行
    // 内联在 List 里。
    private func loadBiliHistory(reset: Bool) async {
        guard !biliLoading else { return }
        if reset {
            biliCursor = nil
            biliDone = false
            biliError = nil
        }
        guard !biliDone else { return }
        biliLoading = true
        defer { biliLoading = false }
        #if DEBUG
        if reset, let seeded = TestHarness.harnessBiliHistory {
            biliRows = seeded
            biliDone = true
            return
        }
        #endif
        do {
            let page = try await BiliDirectClient.shared.historyPage(cursor: reset ? nil : biliCursor)
            if reset { biliRows = page.rows } else { biliRows += page.rows }
            if let next = page.cursor, page.rows.count >= 20 {
                biliCursor = next
            } else {
                biliDone = true
            }
            biliError = nil
        } catch BiliDirectError.needLogin {
            biliError = PlaybackState.biliLoginHint
            biliDone = true
        } catch {
            biliError = PlaybackState.failureText(for: error)
            biliDone = true
        }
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
    @State private var isSelecting = false
    @State private var selection: Set<String> = []

    var body: some View {
        // 336 宿主 sheet 的 $player 投影需要本地 @Bindable 遮蔽
        // (HistoryPage:18 同款; @Environment 直接 $player 不可用)。
        @Bindable var player = player
        let entries = player.orderedLikedBvids
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = LocalPlayHistory.filtering(bvids: entries, query: term) { bvid in
            let track = player.libraryTrack(bvid: bvid)
            let title = track.map { player.displayName(for: $0) } ?? LocalLikeStore.title(for: bvid) ?? bvid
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
            // feat 336: 喜欢页行菜单「加入歌单」的统一 picker 面宿主——
            // 缺挂点则动作死接线 (sheet-bare-presentation 同族), 与
            // HistoryPage/LibraryView/QueueView 三宿主同款。
            .sheet(isPresented: $player.isPlaylistPickerPresented) {
                SaveToPlaylistSheet()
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
        let title = track.map { player.displayName(for: $0) } ?? LocalLikeStore.title(for: bvid)
        let item = BiliSearchItem(bvid: bvid, title: title, author: track?.artist ?? "",
                                  durationSeconds: 0, pic: track?.artworkURL, play: 0)
        let current = track.map { player.track.mediaID == $0.mediaID } ?? (player.track.bvid == bvid)
        return CollectionTrackRow(item: item, isCurrent: current,
                                  removeTitle: "从喜欢的歌曲移出", removeIcon: "heart.slash", play: {
            if let start = tracks.firstIndex(where: { $0.bvid == bvid }) {
                await player.selectListRow(at: start, in: tracks, origin: "喜欢的歌曲")
            } else {
                await player.playSearchResult(item)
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
    // 343: B 站账号历史行没有本地移除语义（服务端记录,行菜单八项
    // 通用保留）,nil=不渲染行尾按钮与滑删。
    var remove: (() -> Void)? = nil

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
                    // feat 336 行菜单补全: QueueRow.rowActions 的精选面对齐
                    // (从头播放/下一首播放/复制进度链接/睡眠定时器不搬——它们
                    // 挂播放位置或播放器级语义, 回退行没有曲库锚)。喜欢页行
                    // 必然命中取消点赞=原移出动作, 菜单与行尾按钮并存。
                    // DemoTrack 锚: libraryTrack 曲库命中优先, 338 searchTrack 同款
                    // (cid 0=挂载时解析, 零网络)。
                    let track = player.searchTrack(item, cid: 0, page: nil)
                    Button {
                        player.presentPlaylistPicker(.toggle(item: track))
                    } label: {
                        Label("加入歌单", systemImage: "music.note.list")
                    }
                    Button {
                        player.appendToQueue([track])
                    } label: {
                        Label("加入队列", systemImage: "text.badge.plus")
                    }
                    Button {
                        player.toggleLike(bvid: item.bvid, item: track)
                    } label: {
                        Label(player.likedBvids.contains(item.bvid) ? "取消点赞" : "点赞",
                              systemImage: player.likedBvids.contains(item.bvid) ? "hand.thumbsup.fill" : "hand.thumbsup")
                    }
                    Button {
                        player.favToBilibili(bvid: item.bvid)
                    } label: {
                        Label(player.bilibiliFavBvids.contains(item.bvid) ? "已收进 B 站收藏夹" : "收进 B 站收藏夹",
                              systemImage: player.bilibiliFavBvids.contains(item.bvid) ? "star.fill" : "star")
                    }
                    let cached = player.isAudioCached(track)
                    let downloading = player.isDownloading(track)
                    Button {
                        player.downloadTracks([track])
                    } label: {
                        Label(cached ? "已缓存" : (downloading ? "缓存中" : "立即缓存"),
                              systemImage: cached ? "checkmark.circle" : "arrow.down.circle")
                    }
                    .disabled(cached || downloading)
                    Button {
                        player.copyTrackLink(track.bilibiliURL)
                    } label: {
                        Label("复制链接", systemImage: "link")
                    }
                    Button {
                        UIApplication.shared.open(track.bilibiliURL)
                    } label: {
                        Label("在B站打开", systemImage: "safari")
                    }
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

    @ViewBuilder
    private var removeAction: some View {
        if let remove {
            Button(role: .destructive, action: remove) {
                Label(removeTitle, systemImage: removeIcon)
            }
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

