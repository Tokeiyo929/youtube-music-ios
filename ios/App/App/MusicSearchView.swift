import SwiftUI
import UIKit

/// 搜索页（YTM 的 search 页）：App 直连 B 站搜索（BiliDirectClient），
/// 结果行点加号入队。入队要过 pagelist 补 cid，所以行按钮是异步的，
/// 进行中的 bvid 挂在 pendingBvids 上避免连点重复请求。

/// 搜索范围 chips 的两个档位：视频结果走 search_type=video，
/// UP主 结果走 search_type=bili_user（响应形状不同构，解码分开）。
private enum MusicSearchKind: Hashable, CaseIterable {
    case videos
    case users

    var label: String { self == .videos ? "视频" : "UP主" }
}

struct MusicSearchView: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var results: [BiliSearchItem] = []
    /// UP主 hits: the user-shaped sibling of `results` (mid-keyed rows).
    @State private var users: [BiliSearchUser] = []
    /// Scope chips (YTM's 视频/UP主 row): which result kind the keyword
    /// fetches. Chip tap re-runs the search — one request per explicit
    /// action keeps the risk-control exposure flat.
    @State private var kind: MusicSearchKind = .videos
    /// 排序筛选（YTM 的 filter row）：仅视频域有此参数；换排序即重跑
    /// 搜索（页码随 runSearch 归零），风控暴露维持一次显式动作一请求。
    @State private var sort: MusicSearchSort = .comprehensive
    /// UP主 space sheet: tapping a user row pulls their upload list
    /// (space/wbi/arc/search) into a nested sheet that reuses the same
    /// search row and enqueue path.
    @State private var isSpacePresented = false
    @State private var spaceUser: BiliSearchUser?
    @State private var spaceItems: [BiliSearchItem] = []
    @State private var isSpaceLoading = false
    @State private var spaceFailure = false
    /// 投稿列表的无限滚动游标，语义同搜索侧（spaceVideos ps=30）。
    @State private var spacePage = 1
    @State private var hasMoreSpace = false
    @State private var isLoadingMoreSpace = false
    @State private var isSearching = false
    @State private var failure = false
    @State private var failureDetail: String?
    /// 无限滚动（YTM 的结果列表滚到底自动续页）：页码与"还有没有下一页"
    /// 的游标。满页才续——"最后一页返回行数"为 0 或去重后为空就收尾；
    /// 续页失败同样收尾，不打断已有结果。
    @State private var searchPage = 1
    @State private var hasMoreResults = false
    @State private var isLoadingMore = false
    @State private var pendingBvids: Set<String> = []
    /// Recent terms: the same persisted store the queue search feeds.
    @State private var searchHistory = LocalSearchHistory.all()
    /// 打字中的实时联想（YTM 的 suggestions row）：防抖 250ms 拉一次
    /// suggest 端点；提交后清空，让位给结果列表。
    @State private var suggestions: [String] = []
    @State private var suggestTask: Task<Void, Never>?
    /// 热门榜行（YTM browse 位）：搜索页空态的音乐区榜单，cid 内联
    /// 零请求入队。失败静默——榜单缺席不值得打扰搜索主流程。
    @State private var chartRows: [BiliRelatedRow] = []
    @State private var chartLoaded = false
    /// 榜单区排序切换（热门榜 ranking/v2 ↔ 音乐区最新投稿）。「最新」
    /// 行不带内联 cid，走搜索行同款 firstCID 补齐路径。
    @State private var chartShowsLatest = false
    @State private var latestRows: [BiliSearchItem] = []
    @State private var latestLoaded = false
    /// 最新投稿的子分区（YTM New releases 的风格分档）：tids 全部来自
    /// 探针实测——235/198 老分区表已漂到运动区，硬编码旧表会混进篮球。
    @State private var latestTids: UInt64 = 28
    @State private var isSwitchingLatestZone = false
    @FocusState private var fieldFocused: Bool

    /// 最新投稿子分区（YTM New releases 的风格分档）。tids 探针实测
    /// （kw=音乐+pubdate，typename 与标签吻合才收录）：28 全部/31 翻
    /// 唱/59 演奏/29 音乐现场/30 VOCALOID；235/198/199 在 2026 分区
    /// 改版后返回篮球/街舞/明星舞蹈，不照旧分区表硬编码。
    private enum LatestZone: CaseIterable {
        case all, cover, perform, live, vocaloid

        var tids: UInt64 {
            switch self {
            case .all: return 28
            case .cover: return 31
            case .perform: return 59
            case .live: return 29
            case .vocaloid: return 30
            }
        }

        var label: String {
            switch self {
            case .all: return "全部"
            case .cover: return "翻唱"
            case .perform: return "演奏"
            case .live: return "现场"
            case .vocaloid: return "VOCALOID"
            }
        }
    }

    private var queuedBvids: Set<String> { Set(player.queue.map(\.bvid)) }

    private func recordSearch() {
        let updated = LocalSearchHistory.updated(searchHistory, with: query)
        guard updated != searchHistory else { return }
        searchHistory = updated
        LocalSearchHistory.save(updated)
    }

    private func runSearch(_ term: String) {
        let keyword = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !keyword.isEmpty else { return }
        query = keyword
        recordSearch()
        fieldFocused = false
        isSearching = true
        failure = false
        failureDetail = nil
        results = []
        users = []
        searchPage = 1
        hasMoreResults = false
        isLoadingMore = false
        suggestTask?.cancel()
        suggestions = []
        Task {
            defer { isSearching = false }
            switch kind {
            case .videos:
                do {
                    results = try await BiliDirectClient.shared.search(keyword: keyword, order: sort.rawValue)
                    hasMoreResults = !results.isEmpty
                    // Row count on stdout: the console can then tell a healthy
                    // signed leg from a silent empty-success without a body.
                    print("SEARCH ok rows=\(results.count)"); fflush(stdout)
                    // Test-only: park the hits so the eighth capture can drive
                    // the production enqueue path from the model.
                    player.harnessSearchResults = results
                } catch {
                    // The failure state alone can't tell a dead route from a
                    // risk-control code or a decode miss — surface the concrete
                    // error on stdout (the smoke console captures it) and in the
                    // UI so a CI screenshot is self-describing.
                    failure = true
                    failureDetail = String(describing: error)
                    print("SEARCH error: \(failureDetail)"); fflush(stdout)
                }
            case .users:
                do {
                    users = try await BiliDirectClient.shared.searchUsers(keyword: keyword)
                    hasMoreResults = !users.isEmpty
                    print("SEARCHU ok rows=\(users.count)"); fflush(stdout)
                } catch {
                    failure = true
                    failureDetail = String(describing: error)
                    print("SEARCHU error: \(failureDetail)"); fflush(stdout)
                }
            }
        }
    }

    /// 滚到底时拉下一页结果：按 bvid/mid 去重后合并，去重后为空说明
    /// 到头了（空页、风控重复页或 gaia 空成功形状），把 footer 收起来。
    /// 失败同样收尾——续页不该把已经拿到的一页结果变成失败态。
    private func loadMoreResults() {
        guard hasMoreResults, !isLoadingMore, !isSearching, !failure else { return }
        let keyword = query
        let nextPage = searchPage + 1
        isLoadingMore = true
        Task {
            defer { isLoadingMore = false }
            switch kind {
            case .videos:
                do {
                    let rows = try await BiliDirectClient.shared.search(keyword: keyword, page: nextPage, order: sort.rawValue)
                    let known = Set(results.map(\.bvid))
                    let fresh = rows.filter { !known.contains($0.bvid) }
                    print("SEARCH more p\(nextPage) rows=\(rows.count) fresh=\(fresh.count)"); fflush(stdout)
                    if fresh.isEmpty {
                        hasMoreResults = false
                    } else {
                        searchPage = nextPage
                        results += fresh
                    }
                } catch {
                    hasMoreResults = false
                    print("SEARCH more error: \(error)"); fflush(stdout)
                }
            case .users:
                do {
                    let rows = try await BiliDirectClient.shared.searchUsers(keyword: keyword, page: nextPage)
                    let known = Set(users.map(\.mid))
                    let fresh = rows.filter { !known.contains($0.mid) }
                    print("SEARCHU more p\(nextPage) rows=\(rows.count) fresh=\(fresh.count)"); fflush(stdout)
                    if fresh.isEmpty {
                        hasMoreResults = false
                    } else {
                        searchPage = nextPage
                        users += fresh
                    }
                } catch {
                    hasMoreResults = false
                    print("SEARCHU more error: \(error)"); fflush(stdout)
                }
            }
        }
    }

    private func enqueue(_ item: BiliSearchItem) {
        guard pendingBvids.insert(item.bvid).inserted else { return }
        Task {
            await player.appendSearchResult(item)
            pendingBvids.remove(item.bvid)
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                searchField
                // Scope chips appear with the query, mirroring the QueueView
                // filter row: they re-run the current keyword under the new
                // kind rather than refetching both kinds up front.
                if !query.isEmpty {
                    kindChips
                    // 排序 chips 只属于视频域：用户搜索无 order 参数。
                    if kind == .videos && suggestions.isEmpty {
                        sortChips
                    }
                }
                resultsList
            }
            .navigationTitle("搜索")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .appColorScheme()
        .sheet(isPresented: $isSpacePresented) {
            spaceSheet
        }
        .onChange(of: query) { _, newValue in
            refreshSuggestions(newValue)
        }
        .onAppear {
            // Harness seed (the QueueView's harnessQueueFilter contract:
            // state exists before presentation, consumed exactly once at
            // onAppear), so the seventh smoke capture shows the real
            // wbi-signed result list instead of the empty state.
            if let seed = player.harnessSearchQuery {
                player.harnessSearchQuery = nil
                runSearch(seed)
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Color.secondary)
            TextField("搜索歌曲或 UP 主", text: $query)
                .focused($fieldFocused)
                .submitLabel(.search)
                .onSubmit { runSearch(query) }
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button {
                    query = ""
                    results = []
                    users = []
                    suggestions = []
                    failure = false
                    fieldFocused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color.secondary)
                }
                .accessibilityLabel("清空搜索")
            }
        }
        .font(.body)
        .frame(height: 40)
        .background(.quaternary, in: Capsule())
        .padding(.horizontal, PlayerStyle.sidePadding)
        .padding(.top, 8)
    }

    @ViewBuilder private var resultsList: some View {
        if isSearching {
            Spacer()
            ProgressView()
            Spacer()
        } else if failure {
            Spacer()
            Label("搜索失败，稍后再试", systemImage: "wifi.exclamationmark")
                .foregroundStyle(Color.secondary)
            if let detail = failureDetail {
                Text(detail)
                    .font(.caption2)
                    .foregroundStyle(Color.secondary)
                    .padding(.horizontal, 24)
                    .multilineTextAlignment(.center)
            }
            Spacer()
        } else if !suggestions.isEmpty {
            // YTM's typing suggestions: live rows replace stale results
            // while the field holds an unsubmitted query. Submit clears
            // the list so the result set takes over again.
            suggestionList
        } else if query.isEmpty {
            historyList
        } else if kind == .users {
            List {
                ForEach(users, id: \.mid) { user in
                    userRow(user)
                }
                moreFooter
            }
            .listStyle(.plain)
        } else if results.isEmpty {
            Spacer()
            Label("无结果", systemImage: "magnifyingglass")
                .foregroundStyle(Color.secondary)
            Spacer()
        } else {
            List {
                ForEach(results, id: \.bvid) { item in
                    searchRow(item)
                }
                moreFooter
            }
            .listStyle(.plain)
        }
    }

    /// 无限滚动的列表尾部：滚入视口即触发续页，加载中转圈。
    /// 收起时机由 loadMoreResults 决定（空页/去重空/失败都收）。
    @ViewBuilder private var moreFooter: some View {
        if hasMoreResults {
            HStack {
                Spacer()
                if isLoadingMore {
                    ProgressView()
                } else {
                    Text("上拉加载更多")
                        .font(.caption)
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
            }
            .frame(maxWidth: .infinity)
            .listRowBackground(Color.clear)
            .onAppear { loadMoreResults() }
        }
    }

    private var historyList: some View {
        List {
            if !searchHistory.isEmpty {
                Section("最近搜索") {
                    ForEach(searchHistory, id: \.self) { term in
                        Button {
                            runSearch(term)
                        } label: {
                            HStack {
                                Label(term, systemImage: "clock.arrow.circlepath")
                                Spacer()
                                // YouTube Music's per-row ✕: drops just this
                                // term (feature 31). borderless keeps the
                                // inner tap from falling through to the row.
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
            } else {
                Text("搜一首歌试试")
                    .foregroundStyle(Color.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .listRowBackground(Color.clear)
            }
            Section {
                // 排序 chip：与 UP 投稿页 orderChips 同款 Capsule 样式
                // （fixedSize 防 CJK 字形在压缩 chip 里消失）。
                HStack(spacing: 8) {
                    chartChip("热门榜", selected: !chartShowsLatest) {
                        guard chartShowsLatest else { return }
                        chartShowsLatest = false
                    }
                    chartChip("最新投稿", selected: chartShowsLatest) {
                        guard !chartShowsLatest else { return }
                        chartShowsLatest = true
                        guard !latestLoaded else { return }
                        Task { await loadLatest(tids: latestTids) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .listRowBackground(Color.clear)

                if chartShowsLatest {
                    // 子分区横滚排：全部(28)/翻唱/演奏/现场/VOCALOID，
                    // 切换即重拉（失败回退 previous 行，同 switchOrder）。
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(LatestZone.allCases, id: \.tids) { zone in
                                chartChip(zone.label, selected: latestTids == zone.tids) {
                                    switchLatestZone(zone)
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .listRowBackground(Color.clear)

                    if latestRows.isEmpty {
                        if latestLoaded {
                            Text(isSwitchingLatestZone ? "换分区重拉中…" : "暂时拉不到最新投稿")
                                .font(.subheadline)
                                .foregroundStyle(Color.secondary)
                                .frame(maxWidth: .infinity)
                                .listRowBackground(Color.clear)
                        } else {
                            HStack { Spacer(); ProgressView() }
                                .frame(maxWidth: .infinity)
                                .listRowBackground(Color.clear)
                        }
                    } else {
                        ForEach(Array(latestRows.prefix(20)), id: \.bvid) { item in
                            chartRow(item, cid: nil)
                        }
                    }
                } else {
                    if chartRows.isEmpty {
                        HStack { Spacer(); ProgressView() }
                            .frame(maxWidth: .infinity)
                            .listRowBackground(Color.clear)
                    } else {
                        ForEach(Array(chartRows.prefix(20)), id: \.item.bvid) { row in
                            chartRow(row.item, cid: row.cid)
                        }
                    }
                }
            }
        }
        .task { await loadChart() }
    }

    /// 榜单区排序 chip：同 orderChips 的 Capsule 语言（白字白底选中态、
    /// fixedSize 防压缩 chip 里 CJK 字形消失），tap 即切模式；「最新」
    /// 首切触发懒加载。
    private func chartChip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(selected ? Color.primary : Color.secondary)
                .padding(.horizontal, 14)
                .frame(height: 32)
                .background(selected ? Color.primary.opacity(0.15) : Color(uiColor: .quaternarySystemFill), in: Capsule())
                // Fixed size: squeezed CJK glyphs vanish.
                .fixedSize()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(selected ? "\(title)（当前）" : title)
    }

    /// 榜单一次加载：失败也置位——空态不再反复打端点（同 related 的
    /// 降级信号语义，失败证据走 stdout）。
    private func loadChart() async {
        guard !chartLoaded else { return }
        chartLoaded = true
        do {
            chartRows = try await BiliDirectClient.shared.rankingChart()
            print("CHART ok rows=\(chartRows.count)"); fflush(stdout)
        } catch {
            print("CHART fail: \(error)"); fflush(stdout)
        }
    }

    /// 榜单行：样式与相关推荐行同款（封面/标题/作者·时长·播放数），
    /// 行 tap 即播、+ 只入队，pendingBvids 兼作双击去重（同搜索行语
    /// 义）。热门榜行 cid 内联零请求直通；最新投稿行 cid 为 nil，走
    /// 搜索行同款 firstCID 补齐。
    private func chartRow(_ item: BiliSearchItem, cid: UInt64?) -> some View {
        let album = chartShowsLatest ? "最新投稿" : "热门榜"
        return HStack(spacing: 12) {
            AsyncImage(url: item.pic) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Rectangle().fill(.quaternary)
            }
            .frame(width: 56, height: 36)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text("\(item.author) · \(PlaybackState.clockText(Double(item.durationSeconds))) · \(playCountLabel(item.play))")
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
                    .lineLimit(1)
            }
            Spacer()
            Button {
                guard pendingBvids.insert(item.bvid).inserted else { return }
                Task {
                    await player.appendSearchResult(item, knownCID: cid, album: album)
                    pendingBvids.remove(item.bvid)
                }
            } label: {
                if player.queue.contains(where: { $0.bvid == item.bvid }) {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Color.secondary)
                } else if pendingBvids.contains(item.bvid) {
                    ProgressView()
                } else {
                    Image(systemName: "plus")
                }
            }
            .disabled(player.queue.contains(where: { $0.bvid == item.bvid }) || pendingBvids.contains(item.bvid))
            .accessibilityLabel("加入队列")
        }
        .padding(.vertical, 2)
        .onTapGesture {
            guard pendingBvids.insert(item.bvid).inserted else { return }
            Task {
                await player.playSearchResult(item, knownCID: cid, album: album)
                pendingBvids.remove(item.bvid)
            }
        }
        // 榜单行同款菜单（YTM's result-row overflow）：下一首播放骑
        // playNext/插入路径，加入队列走原 append；cid 内联直通零请求。
        .contextMenu {
            Button {
                guard pendingBvids.insert(item.bvid).inserted else { return }
                Task {
                    await player.playSearchResultNext(item, knownCID: cid, album: album)
                    pendingBvids.remove(item.bvid)
                }
            } label: {
                Label("下一首播放", systemImage: "text.line.first.and.arrowtriangle.forward")
            }
            Button {
                guard pendingBvids.insert(item.bvid).inserted else { return }
                Task {
                    await player.appendSearchResult(item, knownCID: cid, album: album)
                    pendingBvids.remove(item.bvid)
                }
            } label: {
                Label("加入队列", systemImage: "plus.circle")
            }
            Button {
                guard pendingBvids.insert(item.bvid).inserted else { return }
                Task {
                    await player.startSearchResultRadio(item, knownCID: cid, album: album)
                    pendingBvids.remove(item.bvid)
                }
            } label: {
                Label("开始电台", systemImage: "dot.radiowaves.left.and.right")
            }
        }
    }

    /// 最新投稿一次加载：失败也置位——空态不再反复打端点（同榜单的
    /// 降级信号语义，失败证据走 stdout）。等待期间若用户又点了别的
    /// 子分区，丢弃旧结果（stale guard），避免慢腿覆盖新分区。
    private func loadLatest(tids: UInt64) async {
        latestLoaded = true
        do {
            let fetched = try await BiliDirectClient.shared.latestZone(tids: tids)
            guard tids == latestTids else {
                print("LATEST stale tids=\(tids) vs \(latestTids), discard \(fetched.count) rows"); fflush(stdout)
                return
            }
            latestRows = fetched
            print("LATEST ok tids=\(tids) rows=\(fetched.count)"); fflush(stdout)
        } catch {
            guard tids == latestTids else {
                print("LATEST fail stale tids=\(tids): \(error)"); fflush(stdout)
                return
            }
            print("LATEST fail tids=\(tids): \(error)"); fflush(stdout)
        }
    }

    /// 切子分区：同 switchOrder 的失败回退——换分区先把行清空进加载
    /// 态，失败恢复 previous 行而不是把旧分区变成空态。
    private func switchLatestZone(_ zone: LatestZone) {
        guard zone.tids != latestTids else { return }
        let previous = latestRows
        latestTids = zone.tids
        latestRows = []
        isSwitchingLatestZone = true
        Task {
            defer { isSwitchingLatestZone = false }
            do {
                let fetched = try await BiliDirectClient.shared.latestZone(tids: zone.tids)
                guard zone.tids == latestTids else {
                    print("LATEST stale switch tids=\(zone.tids) vs \(latestTids), discard \(fetched.count) rows"); fflush(stdout)
                    return
                }
                latestRows = fetched
                print("LATEST switch ok tids=\(zone.tids) rows=\(fetched.count)"); fflush(stdout)
            } catch {
                guard zone.tids == latestTids else {
                    print("LATEST switch fail stale tids=\(zone.tids): \(error)"); fflush(stdout)
                    return
                }
                latestRows = previous
                print("LATEST switch fail tids=\(zone.tids), restore previous: \(error)"); fflush(stdout)
            }
        }
    }

    private var suggestionList: some View {
        List {
            Section("搜索联想") {
                ForEach(suggestions, id: \.self) { term in
                    Button {
                        runSearch(term)
                    } label: {
                        Label(term, systemImage: "magnifyingglass")
                    }
                }
            }
        }
    }

    /// 防抖拉联想：每次键入取消上一次的拉取，静默 250ms 后再打
    /// suggest 端点；传输失败静默吞掉——联想失败不值得打扰搜索主流程。
    private func refreshSuggestions(_ term: String) {
        suggestTask?.cancel()
        let keyword = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !keyword.isEmpty else {
            suggestions = []
            return
        }
        suggestTask = Task {
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled else { return }
            let fetched = (try? await BiliDirectClient.shared.suggestions(term: keyword)) ?? []
            guard !Task.isCancelled else { return }
            suggestions = fetched
        }
    }

    private func searchRow(_ item: BiliSearchItem) -> some View {
        HStack(spacing: 12) {
            AsyncImage(url: item.pic) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Rectangle().fill(.quaternary)
            }
            .frame(width: 56, height: 36)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text("\(item.author) · \(PlaybackState.clockText(Double(item.durationSeconds))) · \(playCountLabel(item.play))")
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
                    .lineLimit(1)
            }
            Spacer()
            // The playing row carries YTM's equalizer mark; it coexists with
            // the + (a playing hit can also be queued — checkmark then).
            if player.track.bvid == item.bvid {
                PlayingBarsIndicator()
            }
            Button {
                enqueue(item)
            } label: {
                if queuedBvids.contains(item.bvid) {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Color.secondary)
                } else if pendingBvids.contains(item.bvid) {
                    ProgressView()
                } else {
                    Image(systemName: "plus")
                }
            }
            .disabled(queuedBvids.contains(item.bvid) || pendingBvids.contains(item.bvid))
            .accessibilityLabel("加入队列")
        }
        .padding(.vertical, 2)
        // Row tap plays now (YouTube Music's core interaction; the +
        // button only queues). The pending set doubles as the double-tap
        // guard, and the plus shows the same spinner while the cid
        // resolves. An already-queued hit replays its existing entry.
        .onTapGesture {
            guard pendingBvids.insert(item.bvid).inserted else { return }
            Task {
                await player.playSearchResult(item)
                pendingBvids.remove(item.bvid)
                dismiss()
            }
        }
        // YTM's result-row overflow: both queue placements live here —
        // next (directly after the sounding row) and append. An
        // already-queued hit rides the move path, so the entry stays live.
        .contextMenu {
            Button {
                guard pendingBvids.insert(item.bvid).inserted else { return }
                Task {
                    await player.playSearchResultNext(item)
                    pendingBvids.remove(item.bvid)
                }
            } label: {
                Label("下一首播放", systemImage: "text.line.first.and.arrowtriangle.forward")
            }
            Button {
                enqueue(item)
            } label: {
                Label("加入队列", systemImage: "plus.circle")
            }
            Button {
                guard pendingBvids.insert(item.bvid).inserted else { return }
                Task {
                    await player.startSearchResultRadio(item)
                    pendingBvids.remove(item.bvid)
                }
            } label: {
                Label("开始电台", systemImage: "dot.radiowaves.left.and.right")
            }
        }
    }

    /// Scope chips (YTM's results-page filter row): same capsule idiom as
    /// the QueueView filter chips, but a tap re-runs the keyword under the
    /// new kind instead of filtering locally.
    private var kindChips: some View {
        HStack(spacing: 8) {
            ForEach(MusicSearchKind.allCases, id: \.self) { candidate in
                Button {
                    guard candidate != kind else { return }
                    kind = candidate
                    runSearch(query)
                } label: {
                    Text(candidate.label)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(kind == candidate ? Color.primary : Color.secondary)
                        .padding(.horizontal, 14)
                        .frame(height: 32)
                        .background(kind == candidate ? Color.primary.opacity(0.15) : Color(uiColor: .quaternarySystemFill), in: Capsule())
                        // Fixed size: squeezed CJK glyphs vanish.
                        .fixedSize()
                }
            }
            Spacer()
        }
        .padding(.horizontal, PlayerStyle.sidePadding)
        .padding(.top, 6)
    }

    /// 排序 chips（YTM filter row 的第二行）：只有视频域挂——B 站的
    /// bili_user 搜索没有 order 参数。点选即重跑搜索，与 kind chips
    /// 同一 capsule 惯用法。
    private var sortChips: some View {
        HStack(spacing: 8) {
            ForEach(MusicSearchSort.allCases, id: \.self) { candidate in
                Button {
                    guard candidate != sort else { return }
                    sort = candidate
                    runSearch(query)
                } label: {
                    Text(candidate.label)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(sort == candidate ? Color.primary : Color.secondary)
                        .padding(.horizontal, 14)
                        .frame(height: 32)
                        .background(sort == candidate ? Color.primary.opacity(0.15) : Color(uiColor: .quaternarySystemFill), in: Capsule())
                        // Fixed size: squeezed CJK glyphs vanish.
                        .fixedSize()
                }
            }
            Spacer()
        }
        .padding(.horizontal, PlayerStyle.sidePadding)
        .padding(.top, 6)
    }

    /// UP主 row: avatar, name, 粉丝/投稿 counts. Tapping opens the
    /// space sheet — user rows carry no playable content, so there is no
    /// play-now gesture here (only videos play on tap).
    private func userRow(_ user: BiliSearchUser) -> some View {
        HStack(spacing: 12) {
            AsyncImage(url: user.pic) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Circle().fill(.quaternary)
            }
            .frame(width: 40, height: 40)
            .clipShape(Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(user.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text("\(BiliVideoDetail.countText(user.fans))粉丝 · \(BiliVideoDetail.countText(user.videos))个视频")
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
                    .lineLimit(1)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(Color.secondary)
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .onTapGesture { openSpace(user) }
        .accessibilityLabel("\(user.name)的投稿")
    }

    /// Pulls the UP主's first upload page and presents the space sheet.
    /// The sheet shows its own loading/error states, so the fetch runs
    /// after presentation starts rather than gating it.
    private func openSpace(_ user: BiliSearchUser) {
        guard !isSpaceLoading else { return }
        spaceUser = user
        spaceItems = []
        spaceFailure = false
        spacePage = 1
        hasMoreSpace = false
        isLoadingMoreSpace = false
        isSpaceLoading = true
        isSpacePresented = true
        Task {
            defer { isSpaceLoading = false }
            do {
                spaceItems = try await BiliDirectClient.shared.spaceVideos(mid: user.mid)
                hasMoreSpace = !spaceItems.isEmpty
                print("SPACE ok rows=\(spaceItems.count) mid=\(user.mid)"); fflush(stdout)
            } catch {
                spaceFailure = true
                print("SPACE error: \(error)"); fflush(stdout)
            }
        }
    }

    /// 投稿续页：与 loadMoreResults 同款终止条件（去重空/失败即收）。
    private func loadMoreSpace() {
        guard hasMoreSpace, !isLoadingMoreSpace, !isSpaceLoading,
              let user = spaceUser else { return }
        let nextPage = spacePage + 1
        isLoadingMoreSpace = true
        Task {
            defer { isLoadingMoreSpace = false }
            do {
                let rows = try await BiliDirectClient.shared.spaceVideos(mid: user.mid, page: nextPage)
                let known = Set(spaceItems.map(\.bvid))
                let fresh = rows.filter { !known.contains($0.bvid) }
                print("SPACE more p\(nextPage) rows=\(rows.count) fresh=\(fresh.count)"); fflush(stdout)
                if fresh.isEmpty {
                    hasMoreSpace = false
                } else {
                    spacePage = nextPage
                    spaceItems += fresh
                }
            } catch {
                hasMoreSpace = false
                print("SPACE more error: \(error)"); fflush(stdout)
            }
        }
    }

    /// UP主投稿列表 sheet: same row view as the video results (plus
    /// button enqueues, row tap plays and closes the whole search), so
    /// everything from here into the queue rides the tested path.
    private var spaceSheet: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if isSpaceLoading {
                    Spacer()
                    ProgressView()
                    Spacer()
                } else if spaceFailure {
                    Spacer()
                    Label("投稿加载失败，稍后再试", systemImage: "wifi.exclamationmark")
                        .foregroundStyle(Color.secondary)
                    Spacer()
                } else if spaceItems.isEmpty {
                    Spacer()
                    Text("没有投稿")
                        .foregroundStyle(Color.secondary)
                    Spacer()
                } else {
                    List {
                        ForEach(spaceItems, id: \.bvid) { item in
                            searchRow(item)
                        }
                        if hasMoreSpace {
                            HStack {
                                Spacer()
                                if isLoadingMoreSpace {
                                    ProgressView()
                                } else {
                                    Text("上拉加载更多")
                                        .font(.caption)
                                        .foregroundStyle(Color.secondary)
                                }
                                Spacer()
                            }
                            .frame(maxWidth: .infinity)
                            .listRowBackground(Color.clear)
                            .onAppear { loadMoreSpace() }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle(spaceUser?.name ?? "投稿")
            .navigationBarTitleDisplayMode(.inline)
        }
        .appColorScheme()
    }

    /// B 站播放数的紧凑中文记法（12345 → 1.2万），超万亿的量级不出现
    /// 在搜索首页，不做更高档位。
    private func playCountLabel(_ count: Int) -> String {
        if count >= 100_000_000 {
            return String(format: "%.1f亿播放", Double(count) / 100_000_000)
        }
        if count >= 10_000 {
            return String(format: "%.1f万播放", Double(count) / 10_000)
        }
        return "\(count)播放"
    }
}

/// 合集页（YTM 专辑页的对应物）：详情卡合集入口的整季列表。剧集行
/// 形状同搜索行（+ 入队、tap 播放并关闭），但 cid 由 ugc_season 现成
/// 给出——入队零请求直通，不落 pagelist。
struct SeasonDetailView: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    let season: BiliSeason
    /// 入队转圈与双击去重（同搜索行的 pending set 语义）。
    @State private var pendingBvids: Set<String> = []

    var body: some View {
        List {
            Section {
                ForEach(season.items, id: \.bvid) { item in
                    episodeRow(item)
                }
            } header: {
                Text("\(season.items.count) 集")
            }
        }
        .listStyle(.plain)
        .navigationTitle(season.title)
        .navigationBarTitleDisplayMode(.inline)
        .appColorScheme()
    }

    private func episodeRow(_ item: BiliSearchItem) -> some View {
        HStack(spacing: 12) {
            Group {
                if let pic = item.pic {
                    AsyncImage(url: pic) { image in
                        image.resizable().aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Rectangle().fill(.quaternary)
                    }
                } else {
                    Rectangle().fill(.quaternary)
                }
            }
            .frame(width: 56, height: 36)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text("\(item.author) · \(PlaybackState.clockText(Double(item.durationSeconds)))")
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
                    .lineLimit(1)
            }
            Spacer()
            // 正播行带均衡器标记；与 + 并存（正播也能再入队）。
            if player.track.bvid == item.bvid {
                PlayingBarsIndicator()
            }
            Button {
                enqueue(item)
            } label: {
                if player.queue.contains(where: { $0.bvid == item.bvid }) {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Color.secondary)
                } else if pendingBvids.contains(item.bvid) {
                    ProgressView()
                } else {
                    Image(systemName: "plus")
                }
            }
            .disabled(player.queue.contains(where: { $0.bvid == item.bvid }) || pendingBvids.contains(item.bvid))
            .accessibilityLabel("加入队列")
        }
        .padding(.vertical, 2)
        // 行 tap 即播（同搜索行：+ 只入队）。cid 直通，零请求起播。
        .onTapGesture {
            guard pendingBvids.insert(item.bvid).inserted else { return }
            Task {
                await player.playSearchResult(item, knownCID: season.cids[item.bvid], album: season.title)
                pendingBvids.remove(item.bvid)
                dismiss()
            }
        }
    }

    private func enqueue(_ item: BiliSearchItem) {
        guard pendingBvids.insert(item.bvid).inserted else { return }
        Task {
            await player.appendSearchResult(item, knownCID: season.cids[item.bvid], album: season.title)
            pendingBvids.remove(item.bvid)
        }
    }
}

/// 分P sheet 的快照：tap 时从 archiveDetail 与正播 track 拷出，切歌换
/// 详情不惊扰已打开的列表（同 seasonSheetData 语义）。
struct PagesSheetData {
    let bvid: String
    let title: String
    let author: String
    let pic: URL?
    let pages: [BiliPage]
}

/// 分P列表页（YTM 碟片多音轨的对应物）：同一 bvid 下的全部分P，行
/// 形状镜像 SeasonDetailView，但身份按页序号——200 行共用一个 bvid，
/// 按 bvid 做 ForEach id 或正播标记都会整列误亮。正播/已在队列按
/// cid 匹配；cid 直通 knownCID，零请求起播。
struct PagesDetailView: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    let sheet: PagesSheetData
    /// 入队转圈与双击去重：pending 集合按页序号（行不可按 bvid 区分）。
    @State private var pendingPages: Set<Int> = []

    /// part 缺失/坏形状归空串，显示侧兜底 "P{n}"（同解码侧注释）。
    private func displayTitle(_ page: BiliPage) -> String {
        page.title.isEmpty ? "P\(page.page)" : page.title
    }

    /// 分P行落 BiliSearchItem 形状——入队/播放链路零适配（同一
    /// playSearchResult/appendSearchResult）。pic 全行共用视频封面。
    private func item(_ page: BiliPage) -> BiliSearchItem {
        BiliSearchItem(
            bvid: sheet.bvid,
            title: displayTitle(page),
            author: sheet.author,
            durationSeconds: page.seconds,
            pic: sheet.pic,
            play: 0
        )
    }

    var body: some View {
        List {
            Section {
                ForEach(sheet.pages, id: \.page) { page in
                    pageRow(page)
                }
            } header: {
                Text("\(sheet.pages.count) P")
            }
        }
        .listStyle(.plain)
        .navigationTitle(sheet.title)
        .navigationBarTitleDisplayMode(.inline)
        .appColorScheme()
    }

    private func pageRow(_ page: BiliPage) -> some View {
        let item = item(page)
        return HStack(spacing: 12) {
            Group {
                if let pic = item.pic {
                    AsyncImage(url: pic) { image in
                        image.resizable().aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Rectangle().fill(.quaternary)
                    }
                } else {
                    Rectangle().fill(.quaternary)
                }
            }
            .frame(width: 56, height: 36)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            VStack(alignment: .leading, spacing: 2) {
                Text("P\(page.page)  \(displayTitle(page))")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text("\(sheet.author) · \(PlaybackState.clockText(Double(page.seconds)))")
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
                    .lineLimit(1)
            }
            Spacer()
            // 正播行带均衡器标记；分P共用 bvid，按 cid 匹配才能单行亮。
            if player.track.cid == page.cid {
                PlayingBarsIndicator()
            }
            Button {
                enqueue(page)
            } label: {
                if player.queue.contains(where: { $0.cid == page.cid }) {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Color.secondary)
                } else if pendingPages.contains(page.page) {
                    ProgressView()
                } else {
                    Image(systemName: "plus")
                }
            }
            .disabled(player.queue.contains(where: { $0.cid == page.cid }) || pendingPages.contains(page.page))
            .accessibilityLabel("加入队列")
        }
        .padding(.vertical, 2)
        // 行 tap 即播（同搜索行：+ 只入队）。cid 直通，零请求起播。
        .onTapGesture {
            guard pendingPages.insert(page.page).inserted else { return }
            Task {
                await player.playSearchResult(item, knownCID: page.cid, album: sheet.title)
                pendingPages.remove(page.page)
                dismiss()
            }
        }
    }

    private func enqueue(_ page: BiliPage) {
        guard pendingPages.insert(page.page).inserted else { return }
        Task {
            await player.appendSearchResult(item(page), knownCID: page.cid, album: sheet.title)
            pendingPages.remove(page.page)
        }
    }
}

/// UP主投稿列表（B站空间页的对应物）：sheet 自解析 UP主 mid（搜索
/// 用户接口取名字精确匹配的第一条）再分页拉 x/space/wbi/arc/search，
/// 同 CommentsView 的自取分页模式。mid 解析失败整页降级——详情是
/// 增强不是依赖。投稿项不带 cid，行 tap 走 playSearchResult 的
/// firstCID 兜底起播。
struct SpaceVideosView: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    let artistName: String

    @State private var mid: UInt64?
    @State private var rows: [BiliSearchItem] = []
    @State private var page = 1
    @State private var hasMoreResults = true
    @State private var isLoadingMore = false
    @State private var isResolving = true
    @State private var failure = false
    @State private var failureDetail = ""
    /// 入队转圈与双击去重（同搜索页的 pendingBvids 语义）。
    @State private var pendingBvids: Set<String> = []
    /// 投稿排序（YTM filter row 的对应物）：space arc/search 只有
    /// pubdate（端点缺省=最新发布）与 click（最多播放）两个 order。
    @State private var order: SpaceVideoSort = .pubdate

    private enum SpaceVideoSort: String, CaseIterable {
        case pubdate
        case click

        var label: String {
            switch self {
            case .pubdate: return "最新发布"
            case .click: return "最多播放"
            }
        }
    }

    var body: some View {
        Group {
            if failure {
                ContentUnavailableView {
                    Label("无法加载UP主投稿", systemImage: "person.crop.square.badge.xmark")
                } description: {
                    Text(failureDetail)
                }
            } else if isResolving {
                ProgressView()
            } else if rows.isEmpty {
                ContentUnavailableView("暂无投稿", systemImage: "person.crop.square",
                                       description: Text("该 UP 主还没有公开投稿"))
            } else {
                VStack(spacing: 0) {
                    orderChips
                    List {
                        Section {
                            ForEach(rows, id: \.bvid) { item in
                                spaceRow(item)
                            }
                            if hasMoreResults {
                                HStack { Spacer(); if isLoadingMore { ProgressView() } }
                                    .frame(height: 44)
                                    .onAppear { loadMore() }
                            }
                        } header: {
                            Text("投稿")
                        }
                    }
                    .listStyle(.plain)
                }
            }
        }
        .navigationTitle(artistName)
        .navigationBarTitleDisplayMode(.inline)
        .task { await resolveAndLoad() }
        .appColorScheme()
    }

    private func resolveAndLoad() async {
        defer { isResolving = false }
        do {
            let users = try await BiliDirectClient.shared.searchUsers(keyword: artistName)
            // 名字完全一致的行优先——搜索会捞同名前缀的无关 UP主。
            guard let resolved = (users.first { $0.name == artistName } ?? users.first)?.mid,
                  resolved != 0 else {
                failure = true
                failureDetail = "没有找到「\(artistName)」的 UP 主空间"
                print("SPACE no mid for \(artistName)"); fflush(stdout)
                return
            }
            mid = resolved
            let fetched = try await BiliDirectClient.shared.spaceVideos(mid: resolved, page: 1)
            rows = fetched
            hasMoreResults = !fetched.isEmpty
            print("SPACE ok mid=\(resolved) rows=\(fetched.count)"); fflush(stdout)
        } catch {
            failure = true
            failureDetail = String(describing: error)
            print("SPACE error: \(failureDetail)"); fflush(stdout)
        }
    }

    /// 排序 chips（同搜索页 sortChips 的惯用法）：点选即重拉首页。
    /// 换序失败回退旧列表——排序切换不该把已有内容变成失败态。
    private var orderChips: some View {
        HStack(spacing: 8) {
            ForEach(SpaceVideoSort.allCases, id: \.self) { candidate in
                Button {
                    switchOrder(candidate)
                } label: {
                    Text(candidate.label)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(order == candidate ? Color.primary : Color.secondary)
                        .padding(.horizontal, 14)
                        .frame(height: 32)
                        .background(order == candidate ? Color.primary.opacity(0.15) : Color(uiColor: .quaternarySystemFill), in: Capsule())
                        // Fixed size: squeezed CJK glyphs vanish.
                        .fixedSize()
                }
            }
            Spacer()
        }
        .padding(.horizontal, PlayerStyle.sidePadding)
        .padding(.top, 6)
    }

    private func switchOrder(_ candidate: SpaceVideoSort) {
        guard candidate != order, let mid else { return }
        order = candidate
        let previous = rows
        rows = []
        hasMoreResults = false
        isResolving = true
        Task {
            defer { isResolving = false }
            do {
                let fetched = try await BiliDirectClient.shared.spaceVideos(mid: mid, page: 1, order: candidate.rawValue)
                rows = fetched
                hasMoreResults = !fetched.isEmpty
                print("SPACE order=\(candidate.rawValue) rows=\(fetched.count)"); fflush(stdout)
            } catch {
                rows = previous
                hasMoreResults = !previous.isEmpty
                print("SPACE order error: \(error)"); fflush(stdout)
            }
        }
    }

    /// 滚到底时拉下一页投稿：按 bvid 去重后合并，去重后为空说明到头
    /// 了；失败同样收尾——续页不该把已拿到的一页变成失败态（同搜索页）。
    private func loadMore() {
        guard hasMoreResults, !isLoadingMore, let mid, !failure else { return }
        let nextPage = page + 1
        isLoadingMore = true
        Task {
            defer { isLoadingMore = false }
            do {
                let fetched = try await BiliDirectClient.shared.spaceVideos(mid: mid, page: nextPage, order: order.rawValue)
                let known = Set(rows.map(\.bvid))
                let fresh = fetched.filter { !known.contains($0.bvid) }
                print("SPACE more p\(nextPage) rows=\(fetched.count) fresh=\(fresh.count)"); fflush(stdout)
                if fresh.isEmpty {
                    hasMoreResults = false
                } else {
                    page = nextPage
                    rows += fresh
                }
            } catch {
                hasMoreResults = false
                print("SPACE more error: \(error)"); fflush(stdout)
            }
        }
    }

    /// B 站播放数的紧凑中文记法（同搜索页的 playCountLabel）。
    private func playCountLabel(_ count: Int) -> String {
        if count >= 100_000_000 {
            return String(format: "%.1f亿播放", Double(count) / 100_000_000)
        }
        if count >= 10_000 {
            return String(format: "%.1f万播放", Double(count) / 10_000)
        }
        return "\(count)播放"
    }

    private func spaceRow(_ item: BiliSearchItem) -> some View {
        HStack(spacing: 12) {
            AsyncImage(url: item.pic) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Rectangle().fill(.quaternary)
            }
            .frame(width: 56, height: 36)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text("\(PlaybackState.clockText(Double(item.durationSeconds))) · \(playCountLabel(item.play))")
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
                    .lineLimit(1)
            }
            Spacer()
            // 正播行带均衡器标记；投稿行 bvid 各自独立，直接按 bvid 匹配。
            if player.track.bvid == item.bvid {
                PlayingBarsIndicator()
            }
            Button {
                guard pendingBvids.insert(item.bvid).inserted else { return }
                Task {
                    await player.appendSearchResult(item, knownCID: nil, album: artistName)
                    pendingBvids.remove(item.bvid)
                }
            } label: {
                if player.queue.contains(where: { $0.bvid == item.bvid }) {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Color.secondary)
                } else if pendingBvids.contains(item.bvid) {
                    ProgressView()
                } else {
                    Image(systemName: "plus")
                }
            }
            .disabled(player.queue.contains(where: { $0.bvid == item.bvid }) || pendingBvids.contains(item.bvid))
            .accessibilityLabel("加入队列")
        }
        .padding(.vertical, 2)
        // 行 tap 即播（同分P行：+ 只入队，播完回艺人页）。cid 现场走
        // firstCID 兜底，pending 集合兼作双击去重。
        .onTapGesture {
            guard pendingBvids.insert(item.bvid).inserted else { return }
            Task {
                await player.playSearchResult(item, knownCID: nil, album: artistName)
                pendingBvids.remove(item.bvid)
                dismiss()
            }
        }
    }
}

/// 相关推荐列表（YTM Radio 的对应物）：archive/related 游客可达，行
/// 自带 cid——tap 即播零请求、+ 直接入队（同分P行的 knownCID 路径）。
/// 端点一次全量无分页；空载荷=风控降级信号，空态文案据此提示。
struct RelatedVideosView: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    let bvid: String

    @State private var rows: [BiliRelatedRow] = []
    @State private var isResolving = true
    @State private var failure = false
    @State private var failureDetail = ""
    /// 入队转圈与双击去重（同搜索/投稿页的 pendingBvids 语义）。
    @State private var pendingBvids: Set<String> = []

    var body: some View {
        Group {
            if failure {
                ContentUnavailableView {
                    Label("无法加载相关推荐", systemImage: "dot.radiowaves.left.and.right")
                } description: {
                    Text(failureDetail)
                }
            } else if isResolving {
                ProgressView()
            } else if rows.isEmpty {
                // 行数 0 = gaia 空成功形状的降级信号（decode 非空才早退），
                // 不是"真没有相关"——文案按风控提示。
                ContentUnavailableView("暂无相关推荐", systemImage: "dot.radiowaves.left.and.right",
                                       description: Text("风控可能拦下了这次请求，稍后再试"))
            } else {
                List {
                    Section {
                        ForEach(rows, id: \.item.bvid) { row in
                            relatedRow(row)
                        }
                    } header: {
                        Text("\(rows.count) 条")
                    }
                }
                .listStyle(.plain)
            }
        }
        .navigationTitle("相关推荐")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .appColorScheme()
    }

    private func load() async {
        defer { isResolving = false }
        do {
            rows = try await BiliDirectClient.shared.relatedVideos(bvid: bvid)
            print("RELATED ok rows=\(rows.count)"); fflush(stdout)
        } catch {
            failure = true
            failureDetail = String(describing: error)
            print("RELATED error: \(failureDetail)"); fflush(stdout)
        }
    }

    /// B 站播放数的紧凑中文记法（同搜索/投稿页的 playCountLabel）。
    private func playCountLabel(_ count: Int) -> String {
        if count >= 100_000_000 {
            return String(format: "%.1f亿播放", Double(count) / 100_000_000)
        }
        if count >= 10_000 {
            return String(format: "%.1f万播放", Double(count) / 10_000)
        }
        return "\(count)播放"
    }

    private func relatedRow(_ row: BiliRelatedRow) -> some View {
        let item = row.item
        return HStack(spacing: 12) {
            AsyncImage(url: item.pic) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Rectangle().fill(.quaternary)
            }
            .frame(width: 56, height: 36)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text("\(item.author) · \(PlaybackState.clockText(Double(item.durationSeconds))) · \(playCountLabel(item.play))")
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
                    .lineLimit(1)
            }
            Spacer()
            // 正播行带均衡器标记；related 行 bvid 各自独立，按 bvid 匹配。
            if player.track.bvid == item.bvid {
                PlayingBarsIndicator()
            }
            Button {
                guard pendingBvids.insert(item.bvid).inserted else { return }
                Task {
                    await player.appendSearchResult(item, knownCID: row.cid, album: "相关推荐")
                    pendingBvids.remove(item.bvid)
                }
            } label: {
                if player.queue.contains(where: { $0.bvid == item.bvid }) {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Color.secondary)
                } else if pendingBvids.contains(item.bvid) {
                    ProgressView()
                } else {
                    Image(systemName: "plus")
                }
            }
            .disabled(player.queue.contains(where: { $0.bvid == item.bvid }) || pendingBvids.contains(item.bvid))
            .accessibilityLabel("加入队列")
        }
        .padding(.vertical, 2)
        // 行 tap 即播（同分P行：+ 只入队，播完回播放页）。cid 现成直通
        // 零请求，pending 集合兼作双击去重。
        .onTapGesture {
            guard pendingBvids.insert(item.bvid).inserted else { return }
            Task {
                await player.playSearchResult(item, knownCID: row.cid, album: "相关推荐")
                pendingBvids.remove(item.bvid)
                dismiss()
            }
        }
        // 相关行同款菜单（YTM's result-row overflow）：下一首播放骑
        // playNext/插入路径，加入队列走原 append；cid 现成直通零请求。
        .contextMenu {
            Button {
                guard pendingBvids.insert(item.bvid).inserted else { return }
                Task {
                    await player.playSearchResultNext(item, knownCID: row.cid, album: "相关推荐")
                    pendingBvids.remove(item.bvid)
                }
            } label: {
                Label("下一首播放", systemImage: "text.line.first.and.arrowtriangle.forward")
            }
            Button {
                guard pendingBvids.insert(item.bvid).inserted else { return }
                Task {
                    await player.appendSearchResult(item, knownCID: row.cid, album: "相关推荐")
                    pendingBvids.remove(item.bvid)
                }
            } label: {
                Label("加入队列", systemImage: "plus.circle")
            }
            Button {
                guard pendingBvids.insert(item.bvid).inserted else { return }
                Task {
                    await player.startSearchResultRadio(item, knownCID: row.cid, album: "相关推荐")
                    pendingBvids.remove(item.bvid)
                }
            } label: {
                Label("开始电台", systemImage: "dot.radiowaves.left.and.right")
            }
        }
    }
}

private func playCountLabel(_ count: Int) -> String {
    if count >= 100_000_000 {
        return String(format: "%.1f亿播放", Double(count) / 100_000_000)
    }
    if count >= 10_000 {
        return String(format: "%.1f万播放", Double(count) / 10_000)
    }
    return "\(count)播放"
}
