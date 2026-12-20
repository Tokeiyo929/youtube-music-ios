import AVFoundation
import ShazamKit
import Speech
import SwiftUI
import UIKit

private enum MusicSearchKind: Hashable, CaseIterable {
    case videos
    case users

    var label: String { self == .videos ? "视频" : "UP主" }
}

/// Keep the selected part when following a shared video or a b23 redirect.
struct SearchVideoLink {
    let bvid: String
    let page: Int?
    let startAt: Double?

    init?(_ text: String) {
        guard let id = BiliVideoLinkProbe.detect(text),
              let match = text.range(of: id) else { return nil }
        bvid = id
        let suffix = text[match.lowerBound...].prefix { $0.isASCII && !$0.isWhitespace }
        guard let url = URL(string: String(suffix)) else { return nil }
        (page, startAt) = TrackLink.position(in: url)
    }

    static func resolve(_ code: String, session: URLSession = .shared) async throws -> SearchVideoLink {
        #if DEBUG
        if let injected = TestHarness.harnessShortCodeRedirect?[code], let link = SearchVideoLink(injected) {
            return link
        }
        #endif
        guard let url = URL(string: "https://b23.tv/\(code)") else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        request.setValue(BiliDirectClient.browserUA, forHTTPHeaderField: "User-Agent")
        let (_, response) = try await session.data(for: request)
        guard let final = response.url, let link = SearchVideoLink(final.absoluteString) else {
            throw URLError(.badURL)
        }
        return link
    }
}

enum SearchVideoAction { case open, next, append }

extension MusicPlayerModel {
    func videoPages(_ bvid: String) async throws -> [BiliPage] {
        #if DEBUG
        if let injected = TestHarness.harnessOffsitePageList?[bvid] {
            return MusicService.PlayingArchive(detail: nil, pages: injected).pages
        }
        #endif
        let pages: [BiliPage]
        if bvid == track.bvid, let existing = playingArchive?.pages, !existing.isEmpty {
            pages = existing
        } else {
            pages = try await BiliDirectClient.shared.pageList(bvid: bvid)
        }
        return MusicService.PlayingArchive(detail: nil, pages: pages).pages
    }

    func handleVideo(_ item: BiliSearchItem, pages: [BiliPage], fallbackCID: UInt64?,
                     action: SearchVideoAction, link: SearchVideoLink? = nil) async {
        if pages.count > 1 {
            let sheet = PagesSheetData(bvid: item.bvid, title: item.title, author: item.author,
                                       pic: item.pic, pages: pages)
            switch action {
            case .open:
                if let page = link?.page, let index = pages.firstIndex(where: { $0.page == page }) {
                    await playTracks(sheet.tracks(using: self), startingAt: index,
                                    keepCurrentItem: true, origin: sheet.title, startAt: link?.startAt)
                } else {
                    presentedSheet = .pages(sheet)
                }
            case .next, .append:
                appendToQueue(sheet.tracks(using: self), next: action == .next)
            }
            return
        }

        // A failed page lookup must not strand a locally playable song.
        guard let cid = pages.first?.cid ?? fallbackCID ?? libraryTrack(bvid: item.bvid)?.cid
                ?? queue.first(where: { $0.bvid == item.bvid })?.cid,
              cid != 0 else {
            showAppendToast("无法加载这首歌")
            return
        }
        switch action {
        case .open:
            if track.bvid == item.bvid, track.cid == cid {
                if let link {
                    if let seconds = link.startAt { seek(to: seconds) }
                    remotePlay()
                } else {
                    togglePlayback()
                }
            } else {
                await playSearchResult(item, knownCID: cid, startAt: link?.startAt)
            }
        case .next, .append:
            queueSearchResult(item, cid: cid, next: action == .next)
        }
    }
}

struct MusicSearchView: View {
    @Environment(MusicPlayerModel.self) private var player
    @State private var linkQuery: String?
    @State private var pageLists: [String: [BiliPage]] = [:]
    @State private var openingVideo: UUID?
    @State private var query = ""
    @State private var submittedQuery: String?
    @State private var searchTask: Task<Void, Never>?
    @State private var paginationTask: Task<Void, Never>?
    @State private var searchGeneration = UUID()
    @State private var results: [BiliSearchItem] = []
    @State private var users: [BiliSearchUser] = []
    @State private var kind: MusicSearchKind = .videos
    @State private var sort: MusicSearchSort = .comprehensive
    @State private var durationFilter: MusicSearchDuration = .all
    @State private var isSearching = false
    @State private var failure = false
    @State private var paginationFailed = false
    @State private var searchPage = 1
    @State private var hasMoreResults = false
    @State private var isLoadingMore = false
    /// Recent terms: the same persisted store the queue search feeds.
    @State private var searchHistory = LocalSearchHistory.all()
    /// 打字中的实时联想（YTM 的 suggestions row）：防抖 250ms 拉一次
    /// suggest 端点；提交后清空，让位给结果列表。
    @State private var suggestions: [String] = []
    @State private var suggestTask: Task<Void, Never>?
    private enum Chart: String, CaseIterable {
        case hot = "热门榜"
        case region = "音乐区榜"
    }

    private struct ChartRow {
        let item: BiliSearchItem
        let cid: UInt64?
    }

    @State private var chart: Chart = .hot
    @State private var charts: [Chart: [ChartRow]] = [:]
    @State private var failedChart: Chart?
    @FocusState private var fieldFocused: Bool
    /// feat 147 语音搜索面：麦克风按钮 → 识别会话 → cleanup 落词的同片
    /// 三个状态。CI 模拟器没有麦克风，种子走 harnessVoiceTranscript 在
    /// 按钮点直进 acceptTranscript，不碰真识别腿。
    @State private var isListening = false
    @State private var liveTranscript = ""
    @State private var voiceFailure: String?
    @State private var voiceEngine: VoiceSearchEngine?

    /// feat 183 听歌识曲面：识曲按钮 → SHManagedSession → 结果卡。
    /// CI 模拟器没有麦克风也没有 Shazam 服务，种子走 harnessSongMatch
    /// 在按钮点直落结果卡，与真识别腿同路（同一 parse→verdict 裁定）。
    @State private var isIdentifying = false
    @State private var songMatchOutcome: SongMatchPlan.Outcome?
    @State private var identifyTask: Task<Void, Never>?
    /// feat 186 识曲历史：入口在识曲按钮旁的历史按钮，sheet 呈现。
    @State private var showSongMatchHistory = false

    private func recordSearch() {
        let updated = LocalSearchHistory.updated(searchHistory, with: query)
        guard updated != searchHistory else { return }
        searchHistory = updated
        LocalSearchHistory.save(updated)
    }

    private func resetSearchResults() {
        searchTask?.cancel()
        paginationTask?.cancel()
        searchGeneration = UUID()
        submittedQuery = nil
        linkQuery = nil
        openingVideo = nil
        pageLists.removeAll()
        isSearching = false
        failure = false
        results = []
        users = []
        searchPage = 1
        hasMoreResults = false
        isLoadingMore = false
        paginationFailed = false
    }

    private func runSearch(_ term: String) {
        let keyword = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !keyword.isEmpty else { return }
        resetSearchResults()
        query = keyword
        fieldFocused = false
        suggestTask?.cancel()
        suggestions = []
        if let link = SearchVideoLink(keyword) {
            openVideoLink { link }
            return
        }
        if let code = BiliShortCodeProbe.detect(keyword) {
            openVideoLink { try await SearchVideoLink.resolve(code) }
            return
        }
        submittedQuery = keyword
        recordSearch()
        isSearching = true
        let generation = searchGeneration
        let scope = kind
        let order = sort.rawValue
        searchTask = Task {
            defer { if searchGeneration == generation { isSearching = false } }
            do {
                switch scope {
                case .videos:
                    let hits = try await BiliDirectClient.shared.search(keyword: keyword, order: order, duration: durationFilter.rawValue)
                    guard !Task.isCancelled, searchGeneration == generation else { return }
                    results = hits
                    hasMoreResults = !hits.isEmpty
                    #if DEBUG
                    player.harnessSearchResults = hits
                    #endif
                case .users:
                    let hits = try await BiliDirectClient.shared.searchUsers(keyword: keyword)
                    guard !Task.isCancelled, searchGeneration == generation else { return }
                    users = hits
                    hasMoreResults = !hits.isEmpty
                }
            } catch {
                guard !Task.isCancelled, searchGeneration == generation else { return }
                failure = true
            }
        }
    }

    private func openVideoLink(_ resolve: @escaping () async throws -> SearchVideoLink) {
        linkQuery = query
        isSearching = true
        let generation = searchGeneration
        searchTask = Task {
            defer { if searchGeneration == generation { isSearching = false } }
            do {
                let link = try await resolve()
                try Task.checkCancellation()
                let pages = try await videoPages(link.bvid)
                guard !Task.isCancelled, searchGeneration == generation,
                      player.selectedTab == .search, !player.isPlayerPresented,
                      player.presentedSheet == nil else { return }
                guard let first = pages.first else { throw BiliDirectError.badPageListResponse }
                let title = pages.count > 1 || first.title.isEmpty ? link.bvid : first.title
                let item = BiliSearchItem(bvid: link.bvid, title: title, author: "站外视频",
                                          durationSeconds: pages.reduce(0) { $0 + $1.seconds }, pic: nil, play: 0)
                results = [item]
                isSearching = false
                pageLists[item.bvid] = pages
                await player.handleVideo(item, pages: pages, fallbackCID: nil, action: .open, link: link)
            } catch {
                guard !Task.isCancelled, searchGeneration == generation else { return }
                failure = true
                player.showAppendToast("打不开这条链接")
            }
        }
    }

    private func videoPages(_ bvid: String) async throws -> [BiliPage] {
        if let pages = pageLists[bvid] { return pages }
        return try await player.videoPages(bvid)
    }

    private func remoteVideoAction(_ item: BiliSearchItem, cid: UInt64?) -> (SearchVideoAction) async -> Void {
        { action in
            fieldFocused = false
            let generation = searchGeneration
            let selection = player.trackSelection
            let request = UUID()
            if action == .open { openingVideo = request }
            let pages = (try? await videoPages(item.bvid)) ?? []
            guard !Task.isCancelled, generation == searchGeneration else { return }
            if action == .open {
                guard openingVideo == request, selection == player.trackSelection, player.selectedTab == .search,
                      !player.isPlayerPresented, player.presentedSheet == nil else { return }
                openingVideo = nil
            }
            if !pages.isEmpty { pageLists[item.bvid] = pages }
            await player.handleVideo(item, pages: pages, fallbackCID: cid, action: action)
        }
    }

    private func searchRow(_ item: BiliSearchItem, cid: UInt64? = nil) -> some View {
        let knownPages = pageLists[item.bvid] ?? (player.track.bvid == item.bvid ? player.playingArchive?.pages : nil)
        return RemoteTrackRow(item: item, cid: knownPages?.first?.cid ?? cid,
                              showsPlayCount: linkQuery == nil, showsMenu: true,
                              partCount: knownPages?.count, onCurrentTap: endVideoLookup,
                              videoAction: remoteVideoAction(item, cid: cid))
    }

    private func lyricMatchRow(_ match: LyricsSearch.Match) -> some View {
        let track = player.libraryTrack(bvid: match.bvid, cid: match.cid)
        let item = BiliSearchItem(bvid: match.bvid, title: track?.title ?? match.bvid,
                                  author: track?.artist ?? "",
                                  durationSeconds: track.map { Int($0.duration.rounded()) } ?? 0,
                                  pic: track?.artworkURL, play: 0)
        let snippet = LyricsSearch.snippet(line: match.line, query: submittedQuery ?? query)
        return RemoteTrackRow(item: item, cid: match.cid, displayTitle: snippet,
                              showsPlayCount: false, showsMenu: true, partCount: 1,
                              onCurrentTap: endVideoLookup, videoAction: { action in
            endVideoLookup()
            if action == .open {
                await player.playSearchResult(item, knownCID: match.cid)
            } else {
                player.queueSearchResult(item, cid: match.cid, next: action == .next)
            }
        })
    }

    private func endVideoLookup() {
        fieldFocused = false
        openingVideo = nil
    }

    private var lyricSearchMatches: [LyricsSearch.Match] {
        let q = submittedQuery ?? query
        guard kind == .videos, !q.isEmpty else { return [] }
        return LyricsSearch.matches(query: q, entries: LocalLyricsStore.entries())
    }

    private func loadMoreResults() {
        guard let keyword = submittedQuery, hasMoreResults, !isLoadingMore, !isSearching, !failure else { return }
        let generation = searchGeneration
        let scope = kind
        let order = sort.rawValue
        let nextPage = searchPage + 1
        isLoadingMore = true
        paginationFailed = false
        paginationTask = Task {
            defer { if searchGeneration == generation { isLoadingMore = false } }
            do {
                switch scope {
                case .videos:
                    let hits = try await BiliDirectClient.shared.search(keyword: keyword, page: nextPage, order: order, duration: durationFilter.rawValue)
                    guard !Task.isCancelled, searchGeneration == generation else { return }
                    var known = Set(results.map(\.bvid))
                    let fresh = hits.filter { known.insert($0.bvid).inserted }
                    results += fresh
                    hasMoreResults = !fresh.isEmpty
                case .users:
                    let hits = try await BiliDirectClient.shared.searchUsers(keyword: keyword, page: nextPage)
                    guard !Task.isCancelled, searchGeneration == generation else { return }
                    var known = Set(users.map(\.mid))
                    let fresh = hits.filter { known.insert($0.mid).inserted }
                    users += fresh
                    hasMoreResults = !fresh.isEmpty
                }
                if hasMoreResults { searchPage = nextPage }
            } catch {
                guard !Task.isCancelled, searchGeneration == generation else { return }
                paginationFailed = true
            }
        }
    }

    /// feat 309 清除搜索记录撤销条 (251/303/307/308 pill 同族样式): 门在
    /// model (快照非空才亮), 这里只渲染。
    @ViewBuilder
    private var searchClearUndoPill: some View {
        if let undo = player.searchClearUndoOffer() {
            HStack(spacing: 12) {
                Text(undo.message)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(2)
                Spacer(minLength: 8)
                Button("撤销") {
                    player.undoSearchClear()
                    // 视图本地数组由 store 重读 (289 确认后的同款刷新)。
                    searchHistory = LocalSearchHistory.all()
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

    var body: some View {
        // 338 行菜单宿主 sheet 的 $player 投影需要本地 @Bindable 遮蔽
        // (@Environment 直接 $player 不可用, LibraryCollections 同款)。
        @Bindable var player = player
        NavigationStack {
            VStack(spacing: 0) {
                searchField
                if isListening || voiceFailure != nil {
                    voiceStatus
                }
                if isIdentifying {
                    identifyStatus
                } else if let outcome = songMatchOutcome {
                    songMatchCard(outcome)
                }
                if submittedQuery != nil {
                    searchFilters
                }
                resultsList
            }
            .toolbar(.hidden, for: .navigationBar)
            .scrollDismissesKeyboard(.interactively)
            // feat 309 清除搜索记录撤销条: 289 确认清空后页底 5 秒窗口,
            // 同 pill 族样式, 撤销走 undoSearchClear (快照补缺合并不踩新词)。
            .safeAreaInset(edge: .bottom, spacing: 0) { searchClearUndoPill }
        }
        .appColorScheme()
        .sheet(isPresented: $showSongMatchHistory) {
            // 内层 sheet 显式包 NavigationStack（sheet 裸呈现工具栏死
            // 接线铁律）；历史行点「搜索」回调进主查询链。
            NavigationStack {
                SongMatchHistoryView { text in
                    showSongMatchHistory = false
                    acceptTranscript(text)
                } onPlay: { text in
                    // feat 335: sheet 先关再直放（sheet-and-cover 铁律：
                    // 重呈现前先清旗）；Task 包 async 直放链。
                    showSongMatchHistory = false
                    Task { await player.playShazamHistoryText(text) }
                }
            }
        }
        // feat 338: 行菜单「加入歌单」宿主补挂——336 定案的死接线门
        // 族第六成员 (HistoryPage/LibraryView/QueueView/SavedTracksPage/
        // CacheView 之后), 不挂则 picker 永不呈现。
        .sheet(isPresented: $player.isPlaylistPickerPresented) {
            SaveToPlaylistSheet()
        }
        .onChange(of: player.selectedTab == .search ? player.pendingSearchSeed : nil, initial: true) { _, seed in
            guard let seed else { return }
            player.pendingSearchSeed = nil
            runSearch(seed)
        }
        .onChange(of: query) { _, newValue in
            openingVideo = nil
            if let active = submittedQuery ?? linkQuery, active != newValue.trimmingCharacters(in: .whitespacesAndNewlines) {
                resetSearchResults()
            }
            refreshSuggestions(newValue)
        }
        .onChange(of: player.isPlayerPresented) { _, isPresented in
            if isPresented {
                fieldFocused = false
                openingVideo = nil
            }
        }
        .onDisappear {
            openingVideo = nil
            if linkQuery != nil && isSearching { resetSearchResults() }
            stopVoiceSearch()
            stopIdentification()
        }
        #if DEBUG
        .onAppear {
            // feat 156 最佳匹配置顶卡: harness 侧门直注行集+query
            // (harnessSearchQuery 契约), 免网络腿直接落结果列表——CI gaia
            // 降级下真搜索恒空, 置顶卡渲染必走种子。评分本身在
            // BiliSearch.BestMatchPlan (core 域) 钉死, 这里只负责喂行。
            if let rows = player.harnessBestMatchRows, let seed = player.harnessBestMatchQuery {
                player.harnessBestMatchRows = nil
                player.harnessBestMatchQuery = nil
                submittedQuery = seed
                results = rows
                kind = .videos
            }
            // Harness seed (the QueueView's harnessQueueFilter contract:
            // state exists before presentation, consumed exactly once at
            // onAppear), so the seventh smoke capture shows the real
            // wbi-signed result list instead of the empty state.
            if let seed = player.harnessSearchQuery {
                player.harnessSearchQuery = nil
                // 133-search-duration rides the same seed contract: the
                // probe can't reach this sheet's internal @State, so the
                // duration chip is armed before presentation and consumed
                // exactly once here.
                if let duration = player.harnessSearchDuration {
                    durationFilter = MusicSearchDuration(rawValue: max(0, duration)) ?? .all
                    player.harnessSearchDuration = nil
                }
                runSearch(seed)
            }
            // feat 225 库内歌词全文搜索: harness 单发查询 (onAppear 消费
            // 即焚)。不走 runSearch——网络面保持空结果正是本地命中区的呈现
            // 前提 (resultsList 的 else-if 分支), submittedQuery 是
            // lyricSearchMatches 的读源, 回执写 Out=hits:N 供烟窗对账。
            if let seed = player.harnessLyricsQuery {
                player.harnessLyricsQuery = nil
                submittedQuery = seed
                kind = .videos
                player.harnessLyricsOut = "hits:\(lyricSearchMatches.count)"
            }
            // feat 147 语音搜索：mic 钮入口注册给尾窗 probe（106-follow-up
            // 同构），probe 经此触发与真点麦克风完全同径的种子消费。
            TestHarness.voiceSearchTrigger = { startVoiceSearch() }
        }
        #endif
    }

    /// feat 147 聆听态条：实时转写或失败文案，单行不高亮，随结果列下移。
    private var voiceStatus: some View {
        HStack(spacing: 6) {
            Image(systemName: isListening ? "waveform" : "exclamationmark.triangle")
            Text(isListening ? (liveTranscript.isEmpty ? "正在聆听…" : liveTranscript)
                             : (voiceFailure ?? "识别失败,请重试"))
                .lineLimit(1)
            Spacer()
            if isListening {
                Button("停止") { stopVoiceSearch() }
                    .foregroundStyle(Color.accentColor)
            }
        }
        .font(.footnote)
        .foregroundStyle(Color.secondary)
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
    }

    /// feat 183 识曲态条：同构 147 聆听条，单行不高亮。
    private var identifyStatus: some View {
        HStack(spacing: 6) {
            Image(systemName: "music.mic")
            Text("正在聆听环境音…")
                .lineLimit(1)
            Spacer()
            Button("停止") { stopIdentification() }
                .foregroundStyle(Color.accentColor)
        }
        .font(.footnote)
        .foregroundStyle(Color.secondary)
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
    }

    /// feat 183 结果卡：可搜=标题/艺人+「搜索这首歌」；不可搜=判词
    /// 文案只留关闭。识别产物只给确认不直接落词（可能不准）。
    private func songMatchCard(_ outcome: SongMatchPlan.Outcome) -> some View {
        VStack(spacing: 8) {
            if SongMatchPlan.searchText(outcome) != nil {
                HStack(spacing: 10) {
                    Image(systemName: "music.note")
                        .foregroundStyle(Color.accentColor)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(outcome.title ?? "")
                            .font(.subheadline).bold().lineLimit(1)
                        if let artist = outcome.artist, !artist.trimmingCharacters(in: .whitespaces).isEmpty {
                            Text(artist)
                                .font(.caption).foregroundStyle(Color.secondary).lineLimit(1)
                        }
                    }
                    Spacer()
                }
            } else {
                let message = SongMatchPlan.verdictText(outcome) ?? "没听出这是什么歌"
                Label(message, systemImage: outcome.errorMessage == nil ? "questionmark.circle" : "exclamationmark.triangle")
                    .font(.subheadline)
                    .foregroundStyle(Color.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack {
                if SongMatchPlan.searchText(outcome) != nil {
                    Button("搜索这首歌") { songMatchSearch(outcome) }
                        .buttonStyle(.borderedProminent).controlSize(.small)
                }
                Button("关闭") { songMatchOutcome = nil }
                    .buttonStyle(.bordered).controlSize(.small)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(12)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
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
            Button {
                if isListening { stopVoiceSearch() } else { startVoiceSearch() }
            } label: {
                Image(systemName: isListening ? "waveform.circle.fill" : "mic.circle")
                    .foregroundStyle(isListening ? Color.accentColor : Color.secondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("语音搜索")
            Button {
                if isIdentifying { stopIdentification() } else { startSongIdentification() }
            } label: {
                Image(systemName: "music.mic")
                    .foregroundStyle(isIdentifying ? Color.accentColor : Color.secondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("听歌识曲")
            // feat 186: 识曲历史入口——列表为空时按钮置灰但仍在（占位
            // 保布局稳定，与识曲按钮同族 44pt 圆形图标钮）。
            Button { showSongMatchHistory = true } label: {
                Image(systemName: "clock.arrow.circlepath")
                    .foregroundStyle(SongMatchHistoryStore.ordered().isEmpty
                                     ? Color.secondary.opacity(0.4) : Color.secondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("识曲历史")
            if !query.isEmpty {
                Button {
                    resetSearchResults()
                    suggestTask?.cancel()
                    suggestions = []
                    query = ""
                    fieldFocused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color.secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("清空搜索")
            }
        }
        .font(.body)
        .frame(minHeight: 44)
        .padding(.leading, 14)
        .background(.quaternary, in: Capsule())
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .padding(.top, 8)
    }

    // MARK: feat 147 语音搜索

    private func startVoiceSearch() {
        #if DEBUG
        if let seed = player.harnessVoiceTranscript {
            player.harnessVoiceTranscript = nil
            acceptTranscript(seed)
            return
        }
        #endif
        guard voiceEngine == nil, !isListening else { return }
        voiceFailure = nil
        SFSpeechRecognizer.requestAuthorization { status in
            Task { @MainActor in
                guard status == .authorized else {
                    voiceFailure = "语音识别未授权"
                    return
                }
                AVAudioSession.sharedInstance().requestRecordPermission { granted in
                    Task { @MainActor in
                        guard granted else {
                            voiceFailure = "麦克风未授权"
                            return
                        }
                        beginListening()
                    }
                }
            }
        }
    }

    private func beginListening() {
        isListening = true
        liveTranscript = ""
        let engine = VoiceSearchEngine()
        engine.onPartial = { text in liveTranscript = text }
        engine.onFinal = { text in
            stopVoiceSearch()
            acceptTranscript(text)
        }
        engine.onFailure = { _ in
            guard isListening else { return }
            stopVoiceSearch()
            voiceFailure = "识别失败,请重试"
        }
        voiceEngine = engine
        engine.start(locale: Locale(identifier: "zh-CN"))
    }

    private func stopVoiceSearch() {
        voiceEngine?.stop()
        voiceEngine = nil
        isListening = false
        liveTranscript = ""
    }

    /// final 转写的统一收口：cleanup 落词进真搜索；纯噪声转写（剥完
    /// 只剩符号）不落词，保持当前查询不动。
    private func acceptTranscript(_ raw: String) {
        let cleaned = VoiceQuery.cleanup(raw)
        guard !cleaned.isEmpty else { return }
        query = cleaned
        runSearch(cleaned)
    }

    // MARK: feat 183 听歌识曲

    private func startSongIdentification() {
        guard !isListening, !isIdentifying else { return }  // 与语音搜索互斥
        songMatchOutcome = nil
        #if DEBUG
        if let seed = player.harnessSongMatch {
            player.harnessSongMatch = nil
            presentSongMatch(SongMatchPlan.parseSeed(seed))
            return
        }
        #endif
        isIdentifying = true
        identifyTask = Task {
            let outcome = await SongRecognizer.identify()
            guard isIdentifying else { return }
            isIdentifying = false
            presentSongMatch(outcome)
        }
    }

    /// feat 186: 识别产出落卡前先入历史(成功与失败都是事件)，种子腿
    /// 与真腿共用同一记录点，判词面与卡片完全同源。
    private func presentSongMatch(_ outcome: SongMatchPlan.Outcome) {
        SongMatchHistoryStore.record(SongMatchPlan.historyEntry(outcome))
        songMatchOutcome = outcome
    }

    private func stopIdentification() {
        identifyTask?.cancel()
        identifyTask = nil
        isIdentifying = false
    }

    /// 结果卡的「搜索这首歌」：核心纯函数出词，cleanup 承重同语音
    /// 搜索收口；词为空（识别产物不可搜）只关卡不动查询。
    private func songMatchSearch(_ outcome: SongMatchPlan.Outcome) {
        songMatchOutcome = nil
        guard let text = SongMatchPlan.searchText(outcome) else { return }
        acceptTranscript(text)
    }

    @ViewBuilder private var resultsList: some View {
        if isSearching {
            ProgressView("正在搜索")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if failure {
            ContentUnavailableView {
                Label("搜索失败", systemImage: "wifi.exclamationmark")
            } actions: {
                Button("重试") { runSearch(query) }
                    .buttonStyle(.bordered)
            }
        } else if !suggestions.isEmpty {
            suggestionList
        } else if query.isEmpty {
            historyList
        } else if linkQuery != nil, let item = results.first {
            List { searchRow(item) }
                .listStyle(.plain)
        } else if submittedQuery == nil {
            ContentUnavailableView("输入关键词后搜索", systemImage: "magnifyingglass")
        } else if kind == .users && !users.isEmpty {
            List {
                ForEach(users, id: \.mid) { user in userRow(user) }
                moreFooter
            }
            .listStyle(.plain)
        } else if kind == .videos && !results.isEmpty {
            List {
                // feat 156 最佳匹配置顶卡:评分在 BiliSearch.BestMatchPlan
                // (core 域)钉死,零命中不渲染本节。行复用 RemoteTrackRow
                // ——点击/长按/入队与普通结果行同链,播放路径零分叉。
                if let top = BiliSearch.BestMatchPlan.topCard(
                    items: results, query: submittedQuery ?? query) {
                    Section("最佳匹配") {
                        searchRow(top)
                    }
                }
                ForEach(results, id: \.bvid) { item in
                    searchRow(item)
                }
                moreFooter
            }
            .listStyle(.plain)
        } else if !lyricSearchMatches.isEmpty {
            // feat 225 库内歌词命中: B 站网络面零结果 (真无结果/风控降级)
            // 时回本地已加载歌词——离线可查的兜底面。节头明示来源, 行
            // 点击/长按/入队与普通结果行同链 (searchRow 同一动作闭包)。
            List {
                Section {
                    ForEach(lyricSearchMatches) { match in
                        lyricMatchRow(match)
                    }
                } header: {
                    Text("库内歌词命中")
                } footer: {
                    Text("网络结果为空, 本地已加载歌词照样能查")
                }
            }
            .listStyle(.plain)
        } else {
            ContentUnavailableView.search(text: submittedQuery ?? query)
        }
    }

    @ViewBuilder private var moreFooter: some View {
        if hasMoreResults {
            HStack {
                Spacer()
                if isLoadingMore {
                    ProgressView()
                } else if paginationFailed {
                    Button("重试加载更多") { loadMoreResults() }
                } else {
                    Button("加载更多") { loadMoreResults() }
                }
                Spacer()
            }
            .listRowBackground(Color.clear)
            .onAppear { if !paginationFailed { loadMoreResults() } }
        }
    }

    private var historyList: some View {
        List {
            if !searchHistory.isEmpty {
                Section("最近搜索") {
                    ForEach(searchHistory, id: \.self) { term in
                        HStack(spacing: 8) {
                            Button {
                                runSearch(term)
                            } label: {
                                Label(term, systemImage: "clock.arrow.circlepath")
                                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            Button {
                                query = term
                                fieldFocused = true
                            } label: {
                                Image(systemName: "arrow.up.left")
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("将\(term)填入搜索框")
                        }
                        .swipeActions(edge: .trailing) {
                            Button("删除", role: .destructive) {
                                // feat 322: 删除走 model 单条写面 (store 真源
                                // + 撤销条), 视图本地数组由 store 重读——289
                                // 确认后与 309 撤销键的同款刷新。
                                player.removeSearchHistoryTerm(term)
                                searchHistory = LocalSearchHistory.all()
                            }
                        }
                    }
                    Button("清除搜索记录", role: .destructive) {
                        // feat 289: 菜单项只挂起确认闸，真正的清空在确认键。
                        player.beginSearchHistoryClear()
                    }
                    .confirmationDialog(
                        PlaybackState.SearchHistoryClearPrompt.confirmTitle(),
                        isPresented: Binding(
                            get: { player.pendingSearchHistoryClear },
                            set: { if !$0 { player.cancelSearchHistoryClear() } }
                        ),
                        titleVisibility: .visible
                    ) {
                        Button(PlaybackState.SearchHistoryClearPrompt.actionLabel(), role: .destructive) {
                            // 闸先摘再清 (284 判例)；视图侧数组由 store 重读。
                            player.confirmSearchHistoryClear()
                            searchHistory = LocalSearchHistory.all()
                        }
                        Button("取消", role: .cancel) {
                            player.cancelSearchHistoryClear()
                        }
                    } message: {
                        Text(PlaybackState.SearchHistoryClearPrompt.confirmMessage(count: searchHistory.count))
                    }
                }
            } else {
                Text("搜一首歌试试")
                    .foregroundStyle(Color.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .listRowBackground(Color.clear)
            }
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Chart.allCases, id: \.self) { option in
                            chartChip(option.rawValue, selected: chart == option) {
                                guard chart != option else { return }
                                openingVideo = nil
                                chart = option
                            }
                        }
                    }
                }
                .listRowBackground(Color.clear)

                if let rows = charts[chart] {
                    if rows.isEmpty {
                        Text("\(chart.rawValue)暂无内容").foregroundStyle(.secondary)
                    }
                    ForEach(rows, id: \.item.bvid) { row in
                        searchRow(row.item, cid: row.cid)
                    }
                } else if failedChart == chart {
                    Button("重试加载\(chart.rawValue)") { failedChart = nil }
                } else {
                    ProgressView("正在加载\(chart.rawValue)")
                        .task(id: chart) { await loadChart(chart) }
                }
            }
        }
        #if DEBUG
        .onAppear {
            if let seeds = player.harnessRegionRankRows {
                player.harnessRegionRankRows = nil
                charts[.region] = seeds.map { ChartRow(item: $0, cid: nil) }
                chart = .region
            }
        }
        #endif
    }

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

    private func loadChart(_ requested: Chart) async {
        guard requested == chart, charts[requested] == nil else { return }
        do {
            let rows: [ChartRow]
            switch requested {
            case .hot:
                let items = try await BiliDirectClient.shared.rankingChart()
                rows = items.prefix(20).map { ChartRow(item: $0.item, cid: $0.cid) }
            case .region:
                let items = try await BiliDirectClient.shared.regionRanking()
                rows = items.prefix(20).map { ChartRow(item: $0, cid: nil) }
            }
            guard !Task.isCancelled else { return }
            charts[requested] = rows
        } catch {
            guard !Task.isCancelled else { return }
            failedChart = requested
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
        guard !keyword.isEmpty, keyword != submittedQuery, keyword != linkQuery else {
            suggestions = []
            return
        }
        suggestions = []
        suggestTask = Task {
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            let fetched = (try? await BiliDirectClient.shared.suggestions(term: keyword)) ?? []
            guard !Task.isCancelled else { return }
            suggestions = fetched
        }
    }

    private var searchFilters: some View {
        HStack {
            Picker("结果类型", selection: $kind) {
                ForEach(MusicSearchKind.allCases, id: \.self) { candidate in
                    Text(candidate.label).tag(candidate)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: kind) { _, _ in runSearch(query) }

            if kind == .videos {
                Menu {
                    Picker("排序", selection: $sort) {
                        ForEach(MusicSearchSort.allCases, id: \.self) { candidate in
                            Text(candidate.label).tag(candidate)
                        }
                    }
                } label: {
                    Label(sort.label, systemImage: "arrow.up.arrow.down")
                        .frame(minHeight: 44)
                }
                .accessibilityLabel("搜索结果排序，\(sort.label)")
                .onChange(of: sort) { _, _ in runSearch(query) }
                Menu {
                    Picker("时长", selection: $durationFilter) {
                        ForEach(MusicSearchDuration.allCases, id: \.self) { candidate in
                            Text(candidate.label).tag(candidate)
                        }
                    }
                } label: {
                    Label(durationFilter.label, systemImage: "clock")
                        .frame(minHeight: 44)
                }
                .accessibilityLabel("搜索结果时长筛选，\(durationFilter.label)")
                .onChange(of: durationFilter) { _, _ in runSearch(query) }
            }
        }
        .padding(.horizontal, PlayerStyle.sidePadding)
        .padding(.top, 6)
    }

    private func userRow(_ user: BiliSearchUser) -> some View {
        NavigationLink {
            SpaceVideosView(artistName: user.name, knownMID: user.mid)
        } label: {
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
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(minHeight: 44)
        }
        .accessibilityHint("查看投稿")
    }
}

struct SeasonDetailView: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    let season: BiliSeason
    // feat 136 合集存为歌单：落表成功后按钮定格为已存态，防双击重复落表。
    @State private var savedAsPlaylist = false

    var body: some View {
        let entries = player.seasonSongItems(season)
        let tracks = player.playlistTracks(entries)
        List {
            Section {
                PlaylistPlaybackActions(tracks: tracks, origin: season.title)
            }
            Section {
                Button {
                    let added = player.createPlaylist(named: season.title, tracks: tracks)
                    if added > 0 { savedAsPlaylist = true }
                } label: {
                    Label(savedAsPlaylist ? "已存为歌单" : "存为歌单",
                          systemImage: savedAsPlaylist ? "checkmark.circle.fill" : "square.and.arrow.down.on.square")
                        .frame(minHeight: 44)
                }
                .disabled(tracks.isEmpty || savedAsPlaylist)
            }
            seasonSortPills
            RemotePlaylistRows(entries: entries, tracks: tracks, origin: season.title,
                               sections: player.seasonSongSort == nil ? season.sections : [],
                               showsPageNumbers: false)
        }
        .listStyle(.plain)
        .navigationTitle(season.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("完成") { dismiss() }
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                // feat 159 the season page's action menu: the 复制链接 is
                // the anchor one episode's bvid — decode guarantees at
                // least one playable row, so the empty case is the
                // disabled surface, not a broken link.
                Menu {
                    Button {
                        player.copySeasonLink(season.items.first?.item.bvid ?? "")
                    } label: {
                        Label("复制链接", systemImage: "link")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("合集操作")
                .disabled(season.items.isEmpty)
            }
        }
        .appColorScheme()
    }

    /// feat 249 合集页歌曲排序 pills: 与 247/248 同族 — nil=「默认」原
    /// 序, 选中态 accent 胶囊, 同真源 seasonSongItems。独立 var 拆片
    /// 防 body 单表达式推断超预算。
    @ViewBuilder
    private var seasonSortPills: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(PlaybackState.LibrarySort.pillCandidates, id: \.self) { candidate in
                    LibrarySortPill(candidate: candidate,
                                    isSelected: player.seasonSongSort == candidate,
                                    action: { player.setSeasonSongSort(candidate) })
                }
            }
        }
    }

}

struct PagesSheetData {
    let bvid: String
    let title: String
    let author: String
    let pic: URL?
    let pages: [BiliPage]

    var entries: [BiliPlaylistEntry] {
        pages.map { page in
            let item = BiliSearchItem(bvid: bvid, title: page.title.isEmpty ? "P\(page.page)" : page.title,
                                      author: author, durationSeconds: page.seconds, pic: pic, play: 0)
            return BiliPlaylistEntry(item: item, cid: page.cid, page: page.page)
        }
    }

    @MainActor func tracks(using player: MusicPlayerModel) -> [DemoTrack] {
        player.playlistTracks(entries)
    }
}

struct PagesDetailView: View {
    @Environment(MusicPlayerModel.self) private var player
    let sheet: PagesSheetData

    var body: some View {
        let entries = sheet.entries
        let tracks = player.playlistTracks(entries)
        return List {
            Section {
                PlaylistPlaybackActions(tracks: tracks, origin: sheet.title)
            }
            RemotePlaylistRows(entries: entries, tracks: tracks, origin: sheet.title,
                               sections: [], showsPageNumbers: true)
        }
        .listStyle(.plain)
        .overlay {
            if tracks.isEmpty { ContentUnavailableView("没有可播放的分 P", systemImage: "music.note.list") }
        }
        .navigationTitle(sheet.title)
        .navigationBarTitleDisplayMode(.inline)
        .appColorScheme()
    }
}

/// Sections are ranges in one ordered playlist. The absolute position also
/// distinguishes repeated appearances of the same video and part.
private struct RemotePlaylistRows: View {
    @Environment(MusicPlayerModel.self) private var player
    let entries: [BiliPlaylistEntry]
    let tracks: [DemoTrack]
    let origin: String
    let sections: [BiliSeasonSection]
    let showsPageNumbers: Bool

    var body: some View {
        let queue = player.queue
        let sameQueue = queue.elementsEqual(tracks) { $0.mediaID == $1.mediaID }
        let queued = Set(queue.map(\.mediaID))
        let current: Int? = sameQueue ? player.queueIndex : tracks.firstIndex { $0.mediaID == player.track.mediaID }
        if sections.count > 1 {
            ForEach(sections.indices, id: \.self) { index in
                let section = sections[index]
                Section(section.title.isEmpty ? "第 \(index + 1) 节" : section.title) {
                    rows(section.indices, current: current, queued: queued)
                }
            }
        } else {
            Section(showsPageNumbers ? "\(tracks.count) 首" : "\(tracks.count) 集") {
                rows(entries.indices, current: current, queued: queued)
            }
        }
    }

    private func rows(_ indices: Range<Int>, current: Int?, queued: Set<DemoTrack.MediaID>) -> some View {
        ForEach(indices, id: \.self) { index in
            let entry = entries[index]
            let name = entry.item.title
            let title = entry.page.map { page in
                let label = "P\(page)"
                return showsPageNumbers && name != label ? "\(label)  \(name)" : name
            } ?? name
            RemoteTrackRow(item: entry.item, cid: entry.cid, page: entry.page,
                           displayTitle: title,
                           showsPlayCount: false,
                           playlistRow: (isCurrent: current == index, isQueued: queued.contains(tracks[index].mediaID), play: {
                Task { await player.selectListRow(at: index, in: tracks, origin: origin) }
            }))
        }
    }
}

struct SpaceVideosView: View {
    @Environment(\.dismiss) private var dismiss
    let artistName: String
    var knownMID: UInt64? = nil
    var dismissAfterPlay = false

    @State private var mid: UInt64?
    @State private var rows: [BiliSearchItem] = []
    @State private var page = 1
    @State private var hasMoreResults = false
    @State private var isLoadingMore = false
    @State private var paginationFailed = false
    @State private var isResolving = true
    @State private var failureDetail: String?
    @State private var order: SpaceVideoSort = .pubdate
    @State private var pendingOrder: SpaceVideoSort?
    @State private var request: Task<Void, Never>?
    // feat 106 关注行状态：relation 查询失败降级未关注（nil 查询不该
    // 挡住投稿页呈现）；busy 防连点；hint 承载关注/取关成败文案（含
    // 未登录指引，同 103/104 行内 hint 风格）。
    @State private var isFollowed = false
    @State private var isFollowBusy = false
    @State private var followHint: String?
    // feat 138 合集货架：seasons_list 一页 chips；点开经 view(bvid:)
    // 拿整季（136 同通路），呈现走视图本地 sheet-over-sheet（78 详情
    // 页同契，关内层回投稿页不回根）。
    @State private var seasons: [BiliSeasonSummary] = []
    @State private var seasonDetail: BiliSeason?
    // feat 280 货架翻页：当前页号（首页=1）、「更多合集」chip 旗、
    // 翻页防重入。hasMore 由 SeasonShelfPlan 判定，种子侧门可覆写。
    @State private var seasonPageNum = 1
    @State private var seasonsHasMore = false
    @State private var isLoadingMoreSeasons = false

    private enum SpaceVideoSort: String, CaseIterable {
        case pubdate
        case click

        var label: String { self == .pubdate ? "最新发布" : "最多播放" }
    }

    var body: some View {
        Group {
            if let failureDetail {
                ContentUnavailableView {
                    Label("无法加载UP主投稿", systemImage: "person.crop.square.badge.xmark")
                } description: {
                    Text(failureDetail)
                } actions: {
                    Button("重试") { request = Task { await resolveAndLoad() } }
                }
            } else if isResolving {
                ProgressView()
            } else {
                VStack(spacing: 0) {
                    if mid != nil {
                        followHeader
                            .padding(.horizontal, PlayerStyle.sidePadding)
                            .padding(.top, 8)
                    }
                    if !seasons.isEmpty {
                        seasonShelf
                            .padding(.top, 6)
                    }
                    orderChips
                    if rows.isEmpty {
                        ContentUnavailableView("暂无投稿", systemImage: "person.crop.square")
                    } else {
                        List {
                            ForEach(rows, id: \.bvid) { item in
                                RemoteTrackRow(item: item, showsAuthor: knownMID != nil,
                                               showsMenu: knownMID != nil,
                                               afterPlay: dismissAfterPlay ? { dismiss() } : nil)
                            }
                            if hasMoreResults {
                                paginationRow
                                    .id(order)
                            }
                        }
                        .listStyle(.plain)
                    }
                }
            }
        }
        .navigationTitle(artistName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .sheet(item: $seasonDetail) { season in
            // 内层 sheet 显式包 NavigationStack（sheet 裸呈现工具栏死
            // 接线铁律：无宿主 .navigationTitle 恒不渲染）。
            NavigationStack { SeasonDetailView(season: season) }
        }
        .task {
            if mid == nil && failureDetail == nil { await resolveAndLoad() }
        }
        .onDisappear {
            request?.cancel()
            request = nil
            pendingOrder = nil
            isLoadingMore = false
        }
        .appColorScheme()
    }

    private var paginationRow: some View {
        HStack {
            Spacer()
            if isLoadingMore {
                ProgressView()
            } else {
                Button(paginationFailed ? "重试加载更多" : "加载更多") { loadMore() }
                    .disabled(pendingOrder != nil)
            }
            Spacer()
        }
        .onAppear { if !paginationFailed { loadMore() } }
    }

    /// feat 138 合集货架：横滚 chips（封面 120x68 + 标题 + 集数角标）。
    /// 禁 minimumScaleFactor（CJK 字形会被丢，chip 标题只 lineLimit(1)）。
    private var seasonShelf: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("合集")
                .font(.footnote)
                .foregroundColor(.secondary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(seasons, id: \.seasonId) { summary in
                        Button { openSeason(summary) } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                ZStack(alignment: .bottomTrailing) {
                                    if let cover = summary.cover, let url = URL(string: cover) {
                                        CachedArtworkPhase(url: url) { phase in
                                            if let image = phase.image {
                                                image.resizable().scaledToFill()
                                            } else {
                                                Color.secondary.opacity(0.12)
                                            }
                                        }
                                        .frame(width: 120, height: 68)
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                    } else {
                                        RoundedRectangle(cornerRadius: 8)
                                            .fill(Color.secondary.opacity(0.12))
                                            .frame(width: 120, height: 68)
                                    }
                                    Text("\(summary.total) 集")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 5))
                                        .padding(4)
                                }
                                Text(summary.title)
                                    .font(.caption)
                                    .lineLimit(1)
                                    .foregroundColor(.primary)
                                    .frame(width: 120, alignment: .leading)
                            }
                        }
                        .buttonStyle(.plain)
                        #if DEBUG
                        .onAppear {
                            // 138 尾窗 trigger：首个 chip onAppear 注册
                            //（同 106 关注行），probe 现场调用走真点开
                            // 路径。首胜注册——后续 chip 不覆盖。
                            if TestHarness.seasonShelfTrigger == nil {
                                TestHarness.seasonShelfTrigger = { openSeason(summary) }
                            }
                            TestHarness.seasonShelfReport?("shelf-chip \(summary.seasonId) total=\(summary.total)")
                        }
                        #endif
                    }
                    // feat 280「更多合集」chip：满页才有（hasMore），
                    // 点按拉下一页经 SeasonShelfPlan 并入；翻页中转
                    // ProgressView。probe 走 onAppear 注册的 trigger
                    // 真点按路径（138 seasonShelfTrigger 同形状）。
                    if seasonsHasMore {
                        Button {
                            Task { await loadMoreSeasons() }
                        } label: {
                            VStack(spacing: 4) {
                                if isLoadingMoreSeasons {
                                    ProgressView()
                                } else {
                                    Image(systemName: "square.grid.2x2")
                                        .font(.title3)
                                    Text("更多合集")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                            .frame(width: 64, height: 68)
                            .background(Color.secondary.opacity(0.12),
                                        in: RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                        #if DEBUG
                        .onAppear {
                            if TestHarness.seasonShelfMoreTrigger == nil {
                                TestHarness.seasonShelfMoreTrigger = { Task { await loadMoreSeasons() } }
                            }
                            TestHarness.seasonShelfReport?("more-chip on")
                        }
                        #endif
                    }
                }
            }
            #if DEBUG
            .onDisappear {
                TestHarness.seasonShelfTrigger = nil
                TestHarness.seasonShelfMoreTrigger = nil
            }
            #endif
        }
        .padding(.horizontal, PlayerStyle.sidePadding)
    }

    private func openSeason(_ summary: BiliSeasonSummary) {
        guard !summary.bvid.isEmpty else { return }
        Task { await openSeasonFromEntry(summary) }
    }

    private func openSeasonFromEntry(_ summary: BiliSeasonSummary) async {
        let season = await MusicPlayerModel.loadSeason(bvid: summary.bvid)
        guard let season, !season.items.isEmpty else {
            #if DEBUG
            TestHarness.seasonShelfReport?("open-empty \(summary.seasonId)")
            #endif
            return
        }
        seasonDetail = season
        #if DEBUG
        TestHarness.seasonShelfReport?("opened \(summary.seasonId) items=\(season.items.count)")
        #endif
    }

    /// 货架加载：CI 侧门种子优先；失败归空数组不挡投稿页。feat 280：
    /// 同时落首页续页旗（满页 pageSize 才有点「更多合集」，种子侧门
    /// 用 harnessSpaceSeasonsHasMore 覆写让烟窗免造 20 行满页）。
    private func loadSeasonShelf(mid: UInt64) async -> [BiliSeasonSummary] {
        #if DEBUG
        if let seeded = TestHarness.harnessSpaceSeasons {
            seasonsHasMore = TestHarness.harnessSpaceSeasonsHasMore
                ?? (seeded.count >= BiliDirectClient.SeasonShelfPlan.pageSize)
            return seeded
        }
        #endif
        do {
            let rows = try await BiliDirectClient.shared.seasonsList(mid: mid)
            let first = BiliDirectClient.SeasonShelfPlan.append(current: [], next: rows)
            seasonsHasMore = first.hasMore
            return rows
        } catch {
            seasonsHasMore = false
            return []
        }
    }

    /// feat 280 货架翻页加载更多：拉下一页经 SeasonShelfPlan 并进货架
    /// （keep-first 去重，重叠页/重复合集不产生重复 chip）；短页即末
    /// 页，hasMore=false 收掉「更多合集」chip。翻页失败静默保留 chip
    /// 可重试——货架并行可失败姿态，绝不挡投稿页。
    private func loadMoreSeasons() async {
        guard !isLoadingMoreSeasons, seasonsHasMore, let mid else { return }
        isLoadingMoreSeasons = true
        defer { isLoadingMoreSeasons = false }
        let next: [BiliSeasonSummary]?
        #if DEBUG
        next = TestHarness.harnessSpaceSeasonsNext
        #else
        next = nil
        #endif
        let rows: [BiliSeasonSummary]
        if let next {
            rows = next
        } else {
            do {
                rows = try await BiliDirectClient.shared.seasonsList(mid: mid, pageNum: seasonPageNum + 1)
            } catch {
                return
            }
        }
        applySeasonPage(next: rows)
    }

    /// 翻页应用：plan 合并落货架/续页旗/页号。DEBUG 回报合并面（烟
    /// 窗判据走 seasonShelfReport 同一通道：完整 id 序 + hasMore 定谳）。
    private func applySeasonPage(next: [BiliSeasonSummary]) {
        let plan = BiliDirectClient.SeasonShelfPlan.append(current: seasons, next: next,
                                                     pageSize: BiliDirectClient.SeasonShelfPlan.pageSize)
        seasons = plan.merged
        seasonsHasMore = plan.hasMore
        seasonPageNum += 1
        #if DEBUG
        TestHarness.seasonShelfReport?(
            "merged [\(plan.merged.map { String($0.seasonId) }.joined(separator: ","))] hasMore=\(plan.hasMore)")
        #endif
    }

    private func resolveAndLoad() async {
        failureDetail = nil
        isResolving = true
        defer { if !Task.isCancelled { isResolving = false } }
        do {
            let resolved: UInt64?
            if let knownMID {
                resolved = knownMID
            } else {
                let users = try await BiliDirectClient.shared.searchUsers(keyword: artistName)
                resolved = (users.first { $0.name == artistName } ?? users.first)?.mid
            }
            guard !Task.isCancelled else { return }
            guard let resolved, resolved != 0 else {
                failureDetail = "没有找到「\(artistName)」的 UP 主空间"
                return
            }
            let fetched = try await BiliDirectClient.shared.spaceVideos(mid: resolved)
            guard !Task.isCancelled else { return }
            mid = resolved
            rows = fetched
            hasMoreResults = !fetched.isEmpty
            // feat 138: 货架与投稿列表并行可失败——拉取失败给空货架，
            // 绝不挡投稿页呈现（106 relation 查询同姿态）。
            if !Task.isCancelled {
                seasons = await loadSeasonShelf(mid: resolved)
            }
            // feat 106: mid 落定后补拉关注关系（查询失败降级未关注）。
            await refreshRelation()
        } catch {
            guard !Task.isCancelled else { return }
            #if DEBUG
            if let seeded = TestHarness.harnessSpaceSeasons {
                seasons = seeded
                return
            }
            #endif
            failureDetail = PlaybackState.failureText(for: error)
        }
    }

    /// feat 106 关注行（B 站空间页的"关注 UP主"）：左侧 UP主身份、右侧
    /// 关注/已关注胶囊。先查 x/relation 落初始态；点按走 relation/modify，
    /// 未登录/风控给行内 hint（同 103/104 回报模式）。
    private var followHeader: some View {
        HStack(spacing: 10) {
            Image(systemName: "person.crop.circle")
                .font(.system(size: 22))
                .foregroundStyle(Color.secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(artistName)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
                if let followHint {
                    Text(followHint)
                        .font(.caption2)
                        .foregroundStyle(Color.secondary)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 0)
            Button {
                toggleFollow()
            } label: {
                HStack(spacing: 6) {
                    if isFollowBusy {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: isFollowed ? "person.checkmark" : "person.badge.plus")
                        Text(isFollowed ? "已关注" : "关注")
                    }
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.primary)
                .padding(.horizontal, 14)
                .frame(minHeight: 34)
                .background(.quaternary, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(isFollowBusy)
            .accessibilityLabel(isFollowed ? "已关注UP主" : "关注UP主")
            #if DEBUG
            // 106 尾窗 trigger：关注行 onAppear 注册、probe 现场调用走
            // 真提交路径（CI 无 SESSDATA，未登录分支给确定文案并单次回报）。
            .onAppear { TestHarness.followUpTrigger = { toggleFollow() } }
            .onDisappear { TestHarness.followUpTrigger = nil }
            #endif
        }
        .padding(.vertical, 8)
    }

    private func refreshRelation() async {
        guard let mid else { return }
        let relation = await BiliDirectClient.shared.queryRelation(mid: mid)
        isFollowed = relation?.isFollowed ?? false
    }

    private func toggleFollow() {
        guard !isFollowBusy, let mid else { return }
        let follow = !isFollowed
        isFollowBusy = true
        Task { await submitFollow(mid: mid, follow: follow) }
    }

    /// 与 CommentsView.send 同族：await 后直接写行内状态（View 方法
    /// 已在主上下文），outcome 三分支各给确定文案与单次回报。
    private func submitFollow(mid: UInt64, follow: Bool) async {
        let outcome: BiliLikeOutcome
        do {
            outcome = try await BiliDirectClient.shared.followUser(mid: mid, follow: follow)
        } catch {
            outcome = .rejected
        }
        isFollowBusy = false
        switch outcome {
        case .ok:
            isFollowed = follow
            followHint = follow ? "已关注「\(artistName)」" : "已取消关注"
            #if DEBUG
            TestHarness.followUpReport?(follow ? "followed" : "unfollowed")
            #endif
        case .notLoggedIn:
            followHint = PlaybackState.biliLoginHint
            #if DEBUG
            TestHarness.followUpReport?("not-logged-in hint")
            #endif
        case .rejected:
            followHint = "请求被拒绝（风控或服务端），稍后再试"
            #if DEBUG
            TestHarness.followUpReport?("rejected")
            #endif
        }
    }

    private var orderChips: some View {
        HStack(spacing: 8) {
            ForEach(SpaceVideoSort.allCases, id: \.self) { candidate in
                Button { switchOrder(candidate) } label: {
                    Text(candidate.label)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(order == candidate ? Color.primary : Color.secondary)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 32)
                        .background(order == candidate ? Color.primary.opacity(0.15) : Color(uiColor: .quaternarySystemFill),
                                    in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(order == candidate ? [.isSelected] : [])
                .disabled(pendingOrder != nil)
            }
            if pendingOrder != nil { ProgressView() }
            Spacer()
        }
        .padding(.horizontal, PlayerStyle.sidePadding)
        .padding(.top, 6)
    }

    private func switchOrder(_ candidate: SpaceVideoSort) {
        guard candidate != order, let mid, pendingOrder == nil else { return }
        request?.cancel()
        isLoadingMore = false
        pendingOrder = candidate
        request = Task {
            do {
                let fetched = try await BiliDirectClient.shared.spaceVideos(mid: mid, page: 1, order: candidate.rawValue)
                guard !Task.isCancelled else { return }
                page = 1
                rows = fetched
                hasMoreResults = !fetched.isEmpty
                paginationFailed = false
                pendingOrder = nil
                order = candidate
            } catch {
                guard !Task.isCancelled else { return }
                pendingOrder = nil
            }
        }
    }

    private func loadMore() {
        guard hasMoreResults, !isLoadingMore, let mid, pendingOrder == nil else { return }
        let nextPage = page + 1
        let currentOrder = order
        isLoadingMore = true
        paginationFailed = false
        request = Task {
            do {
                let fetched = try await BiliDirectClient.shared.spaceVideos(mid: mid, page: nextPage,
                                                                         order: currentOrder.rawValue)
                guard !Task.isCancelled else { return }
                var known = Set(rows.map(\.bvid))
                let fresh = fetched.filter { known.insert($0.bvid).inserted }
                rows += fresh
                page = nextPage
                hasMoreResults = !fresh.isEmpty
            } catch {
                guard !Task.isCancelled else { return }
                paginationFailed = true
            }
            isLoadingMore = false
        }
    }
}

private struct RemoteTrackRow: View {
    @Environment(MusicPlayerModel.self) private var player
    let item: BiliSearchItem
    var cid: UInt64? = nil
    var page: Int? = nil
    var displayTitle: String? = nil
    var showsAuthor = true
    var showsPlayCount = true
    var showsMenu = false
    var partCount: Int? = nil
    var onCurrentTap: (() -> Void)? = nil
    var videoAction: ((SearchVideoAction) async -> Void)? = nil
    var afterPlay: (() -> Void)? = nil
    var playlistRow: (isCurrent: Bool, isQueued: Bool, play: () -> Void)? = nil

    @State private var pending = false

    private var title: String { displayTitle ?? item.title }

    private var subtitle: String {
        var parts = [PlaybackState.clockText(Double(item.durationSeconds))]
        if showsAuthor && !item.author.isEmpty { parts.insert(item.author, at: 0) }
        if let partCount, partCount > 1 { parts.insert("\(partCount) 首", at: 0) }
        if showsPlayCount { parts.append("\(BiliVideoDetail.countText(item.play))播放") }
        return parts.joined(separator: " · ")
    }

    private func matches(_ track: DemoTrack) -> Bool {
        track.bvid == item.bvid && track.cid != 0 && (cid == nil || cid == 0 || track.cid == cid)
    }

    var body: some View {
        let single = videoAction == nil || partCount == 1
        let isCurrent = playlistRow?.isCurrent ?? (single && !player.queue.isEmpty && matches(player.track))
        let isWaiting = pending && !isCurrent
        let isQueued = playlistRow?.isQueued ?? (single && player.queue.contains(where: matches))
        HStack(spacing: 8) {
            Button {
                if let playlistRow {
                    playlistRow.play()
                    return
                }
                if isCurrent {
                    onCurrentTap?()
                    player.togglePlayback()
                    afterPlay?()
                } else if let videoAction {
                    perform { await videoAction(.open) }
                } else {
                    perform {
                        await player.playSearchResult(item, knownCID: cid)
                        if matches(player.track) { afterPlay?() }
                    }
                }
            } label: {
                HStack(spacing: 12) {
                    CachedArtwork(url: item.pic) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        Rectangle().fill(.quaternary)
                    }
                    .frame(width: 56, height: 36)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(2)
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    if isWaiting {
                        ProgressView()
                    } else if isCurrent {
                        CurrentTrackIndicator()
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isWaiting)
            .accessibilityHint((partCount ?? 0) > 1 ? "打开分 P 播放列表" : (isCurrent && player.isPlaying ? "暂停" : "播放"))
            // feat 338: 搜索行 contextMenu 对齐队列行精选面 (336 家族)。
            // 队列动作走本行既有 enqueue 链 (cid 已知走 queueSearchResult,
            // 未知走 handleVideo 回退), 其余七项与队列行逐字同款; 从头
            // 播放/复制进度链接/睡眠定时器挂播放位置或播放器级语义不搬。
            .contextMenu {
                if !isCurrent {
                    Button {
                        enqueue(.next)
                    } label: {
                        Label("下一首播放", systemImage: "text.line.first.and.arrowtriangle.forward")
                    }
                }
                Button {
                    player.presentPlaylistPicker(.toggle(item: player.searchTrack(item, cid: cid ?? 0, page: page)))
                } label: {
                    Label("加入歌单", systemImage: "music.note.list")
                }
                Button {
                    enqueue(.append)
                } label: {
                    Label("加入队列", systemImage: "text.badge.plus")
                }
                Button {
                    player.toggleLike(bvid: item.bvid, item: player.searchTrack(item, cid: cid ?? 0, page: page))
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
                let cacheTrack = player.searchTrack(item, cid: cid ?? 0, page: page)
                let cached = player.isAudioCached(cacheTrack)
                let downloading = player.isDownloading(cacheTrack)
                Button {
                    Task { await player.downloadSearchResult(item, cid: cid, page: page) }
                } label: {
                    Label(cached ? "已缓存" : (downloading ? "缓存中" : "立即缓存"),
                          systemImage: cached ? "checkmark.circle" : "arrow.down.circle")
                }
                .disabled(cached || downloading)
                Button {
                    player.copyTrackLink(TrackLink.url(for: item.bvid, page: page))
                } label: {
                    Label("复制链接", systemImage: "link")
                }
                Button {
                    UIApplication.shared.open(TrackLink.url(for: item.bvid, page: page))
                } label: {
                    Label("在B站打开", systemImage: "safari")
                }
            }

            if showsMenu {
                Menu {
                    if !isCurrent {
                        Button {
                            enqueue(.next)
                        } label: {
                            Label("下一首播放", systemImage: "text.line.first.and.arrowtriangle.forward")
                        }
                    }
                    Button(action: { enqueue(.append) }) {
                        Label(isQueued ? "已在队列" : "加入队列", systemImage: isQueued ? "checkmark" : "plus")
                    }
                    .disabled(isQueued)
                } label: {
                    controlIcon("ellipsis")
                }
                .buttonStyle(.borderless)
                .disabled(pending)
                .accessibilityLabel("\(title)的更多操作")
            } else {
                Button(action: { enqueue(.append) }) {
                    controlIcon(isQueued ? "checkmark" : "plus")
                }
                .buttonStyle(.borderless)
                .disabled(isQueued || pending)
                .accessibilityLabel(isQueued ? "已在队列" : "加入队列")
            }
        }
    }

    private func controlIcon(_ name: String) -> some View {
        Image(systemName: name)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }

    private func enqueue(_ action: SearchVideoAction) {
        if let videoAction {
            perform { await videoAction(action) }
        } else if let cid {
            player.queueSearchResult(item, cid: cid, page: page, next: action == .next)
        } else {
            perform {
                let pages = (try? await player.videoPages(item.bvid)) ?? []
                await player.handleVideo(item, pages: pages, fallbackCID: nil, action: action)
            }
        }
    }

    private func perform(_ action: @escaping @MainActor () async -> Void) {
        guard !pending else { return }
        pending = true
        Task {
            defer { pending = false }
            await action()
        }
    }
}

// feat 147 语音识别引擎：一次听写会话的封装——音频 tap 把 PCM 喂给
// SFSpeechRecognizer，首段 final 结果即收口交给 onFinal，部分结果走
// onPartial。引擎与音频会话只在会话内存活，stop 后整体丢弃；结果闭
// 包统一跳回主线程再上报。
final class VoiceSearchEngine {
    var onPartial: ((String) -> Void)?
    var onFinal: ((String) -> Void)?
    var onFailure: ((String) -> Void)?

    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?

    /// zh-CN 识别器不可用或音频会话起不来都算 unavailable，由调用侧
    /// 决定提示面，不静默吞掉。
    func start(locale: Locale) {
        guard let recognizer = SFSpeechRecognizer(locale: locale), recognizer.isAvailable else {
            onFailure?("unavailable")
            return
        }
        let session = AVAudioSession.sharedInstance()
        do {
            // playAndRecord 不打断本 app 正在播的歌；duckOthers 压低别家。
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
            try session.setActive(true)
        } catch {
            onFailure?("audio")
            return
        }
        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        request = req
        audioEngine.inputNode.installTap(onBus: 0, bufferSize: 1024, format: audioEngine.inputNode.outputFormat(forBus: 0)) { buffer, _ in
            req.append(buffer)
        }
        audioEngine.prepare()
        do {
            try audioEngine.start()
        } catch {
            audioEngine.inputNode.removeTap(onBus: 0)
            onFailure?("audio")
            return
        }
        task = recognizer.recognitionTask(with: req) { [weak self] result, error in
            guard let self else { return }
            if let result {
                let text = result.bestTranscription.formattedString
                DispatchQueue.main.async {
                    self.onPartial?(text)
                    if result.isFinal {
                        self.onFinal?(text)
                        self.stop()
                    }
                }
            }
            if error != nil {
                DispatchQueue.main.async {
                    self.onFailure?("recognition")
                    self.stop()
                }
            }
        }
    }

    func stop() {
        request?.endAudio()
        audioEngine.inputNode.removeTap(onBus: 0)
        audioEngine.stop()
        task?.cancel()
        task = nil
        request = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

/// feat 183 ShazamKit 包装：类型面封死在这里，core 只见 SongMatchPlan
/// 三元。SHManagedSession 是 iOS 17+ 的托管识别会话（免 entitlement
/// 免 delegate 样板），result() async throws 的返回类型静态拼法是
/// SHSession.Result——Apple 文档 JSON 铁证（shsession/result 页）：
/// @frozen enum，三 case match(_:) / noMatch(_:) / error(_:_:)。
/// .match 载荷是 SHMatch（mediaItems 按匹配质量有序），SHMediaItem
/// .title/.artist 可空字符串。noMatch/error 的关联值不绑（裸 case
/// 模式匹配任意 arity），绕开文档页外的类型面。15s 竞争兜底——超时
/// 先到按「没听出」收口，后台腿随取消/会话销毁自然结束。CI 模拟器
/// 无 Shazam 服务，真腿盲区由种子契约覆盖。
/// feat 186 识曲历史页：成功行=标题+艺人+「搜索」动作；失败/没听出
/// 行=判词文案+不可搜（无动作钮，历史的意义是记录识别过什么）。
/// 每次呈现时从 store 现读（记录点写侧同域，无独立状态要同步）。
struct SongMatchHistoryView: View {
    /// 可搜行的「搜索」动作：父层收口到主查询链（sheet 先关再喂词）。
    let onSearch: (String) -> Void

    /// feat 335 可搜行的「播放」动作：父层先关 sheet 再直放——识别词
    /// 在 model 侧搜索+playPick 选行（335 纯函数），不回写搜索页状态。
    let onPlay: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(MusicPlayerModel.self) private var player

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MM-dd HH:mm"
        return f
    }()

    private var rows: [SongMatchHistoryEntry] { SongMatchHistoryStore.ordered() }

    var body: some View {
        List {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, entry in
                historyRow(entry)
            }
            .onDelete { offsets in
                // feat 323: 删除走 model 写面 (store 真源 + 撤销条)——原先
                // 裸删，而同域清空有 302 确认 + 311 撤销，破坏梯度倒挂
                // (轻面无闸但更易误触)。撤销快照挂上即触发 body 重算
                // (与 pill 同一观察面)，rows 由 store 重读刷新。
                player.removeShazamHistoryRows(at: offsets)
            }
        }
        .navigationTitle("识曲历史")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                // feat 302: 既有确认闸从视图本地 @State 升级走 model pending
                // 闸 (284 族统一门)——烟测探针直驱同一闸门, 文案走 prompt
                // 纯函数单源。
                Button("清空") { player.beginShazamHistoryClear() }
                    .disabled(rows.isEmpty)
            }
        }
        .confirmationDialog(
            Text(PlaybackState.ShazamHistoryClearPrompt.confirmTitle()),
            isPresented: Binding(
                get: { player.pendingShazamHistoryClear },
                set: { if !$0 { player.cancelShazamHistoryClear() } }
            ),
            titleVisibility: .visible
        ) {
            Button(PlaybackState.ShazamHistoryClearPrompt.actionLabel(), role: .destructive) {
                player.confirmShazamHistoryClear()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text(PlaybackState.ShazamHistoryClearPrompt.confirmMessage(count: rows.count))
        }
        .overlay {
            if rows.isEmpty {
                ContentUnavailableView("还没有识曲记录", systemImage: "music.mic",
                                       description: Text("点识曲按钮识别过的歌会出现在这里"))
            }
        }
        // feat 311 清除识曲记录撤销条: 309 同族 pill, 页底 5 秒窗口。
        // 撤销走 undoShazamClear (快照补缺合并), 行面由 model 可观察变化
        // 触发 rows 计算属性重读 store 带回。
        .safeAreaInset(edge: .bottom, spacing: 0) { shazamClearUndoPill }
    }

    /// feat 311 清除识曲记录撤销条 (251/303/307/308/309 pill 同族样式):
    /// 门在 model (快照非空才亮), 这里只渲染。
    @ViewBuilder
    private var shazamClearUndoPill: some View {
        if let undo = player.shazamClearUndoOffer() {
            HStack(spacing: 12) {
                Text(undo.message)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(2)
                Spacer(minLength: 8)
                Button("撤销") {
                    player.undoShazamClear()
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

    @ViewBuilder private func historyRow(_ entry: SongMatchHistoryEntry) -> some View {
        if let text = entry.searchText {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(entry.title ?? "")
                        .font(.subheadline).bold().lineLimit(1)
                    if let artist = entry.artist, !artist.isEmpty {
                        Text(artist).font(.caption).foregroundStyle(Color.secondary).lineLimit(1)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    HStack(spacing: 8) {
                        // feat 335: 播放是主动作（183 结果卡同款
                        // borderedProminent 主动作 + bordered 次动作）。
                        Button("播放") { onPlay(text) }
                            .buttonStyle(.borderedProminent).controlSize(.small)
                        Button("搜索") { onSearch(text) }
                            .buttonStyle(.bordered).controlSize(.small)
                    }
                    Text(Self.timeFormatter.string(from: Date(timeIntervalSince1970: entry.timestamp)))
                        .font(.caption2).foregroundStyle(Color.secondary)
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.verdict ?? "没听出这是什么歌")
                    .font(.subheadline).foregroundStyle(Color.secondary)
                Text(Self.timeFormatter.string(from: Date(timeIntervalSince1970: entry.timestamp)))
                    .font(.caption2).foregroundStyle(Color.secondary)
            }
        }
    }
}

struct SongRecognizer {
    static func identify() async -> SongMatchPlan.Outcome {
        let session = SHManagedSession()
        return await withTaskGroup(of: SongMatchPlan.Outcome.self) { group in
            group.addTask {
                do {
                    let result = try await session.result()
                    switch result {
                    case .match(let match):
                        let item = match.mediaItems.first
                        return SongMatchPlan.Outcome(title: item?.title, artist: item?.artist,
                                                     errorMessage: nil)
                    case .noMatch:
                        return SongMatchPlan.Outcome(title: nil, artist: nil, errorMessage: nil)
                    case .error:
                        return SongMatchPlan.Outcome(title: nil, artist: nil,
                                                     errorMessage: "识别出错，稍后再试")
                    }
                } catch {
                    return SongMatchPlan.Outcome(title: nil, artist: nil,
                                                 errorMessage: error.localizedDescription)
                }
            }
            group.addTask {
                try? await Task.sleep(nanoseconds: 15_000_000_000)
                return SongMatchPlan.Outcome(title: nil, artist: nil, errorMessage: nil)
            }
            let first = await group.next() ?? SongMatchPlan.Outcome(title: nil, artist: nil, errorMessage: nil)
            group.cancelAll()
            return first
        }
    }
}
