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

// MARK: - b23.tv 短码重定向解析

/// feat 152 短码解析失败（终态 URL 里探不出 BV——短码过期/失效落到
/// 错误页时正是这个形状）。
enum BiliShortCodeError: Error { case badRedirect }

/// 短码 → BV 号。URLSession 跟随 302，终态 URL（response.url）带
/// 真视频页地址，用 151 的 BiliVideoLinkProbe 从中探出 BV。重定向
/// 链只需 GET 一次（终态页也不必等它加载完——response 在拿到响应头
/// 即返回）；浏览器 UA 与 B 站 web 接口门禁同理带上。
/// 住在本文件而非 BiliDirect.swift：core 车道（CorePlaybackTests 那组
/// swiftc 文件清单）不含 TestHarness.swift，而 resolve 读
/// TestHarness.harnessShortCodeRedirect 侧门——引用 TestHarness 的
/// 代码不得住 core 车道文件（151 的 harnessOffsitePageList 消费侧
/// 同理住在 app 层）。
enum BiliShortCodeResolver {
    static func resolve(_ code: String, session: URLSession = .shared) async throws -> String {
        let finalURL: String
        if let injected = TestHarness.harnessShortCodeRedirect?[code] {
            // 152 侧门: 注入重定向终态免网络腿 (probe 呈现前种、还原清)。
            finalURL = injected
        } else {
            guard let url = URL(string: "https://b23.tv/\(code)") else {
                throw BiliShortCodeError.badRedirect
            }
            var request = URLRequest(url: url)
            request.timeoutInterval = 10
            request.setValue(BiliDirectClient.browserUA, forHTTPHeaderField: "User-Agent")
            let (_, response) = try await session.data(for: request)
            guard let final = response.url?.absoluteString else {
                throw BiliShortCodeError.badRedirect
            }
            finalURL = final
        }
        guard let bvid = BiliVideoLinkProbe.detect(finalURL) else {
            throw BiliShortCodeError.badRedirect
        }
        return bvid
    }
}

struct MusicSearchView: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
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
    @State private var chartRows: [BiliRelatedRow] = []
    @State private var chartLoaded = false
    @State private var chartLoading = false
    @State private var chartFailure = false
    @State private var chartShowsLatest = false
    /// 135 音乐区分区榜（ranking/region rid=28）：三态榜单的第三面。
    /// 旗与 chartShowsLatest 互斥（chip 三选一），由各 chip 点击点同步。
    @State private var chartShowsRegion = false
    /// 139 综合热门 / 入站必刷：榜单族的第四、五面，与前三面互斥。
    @State private var chartShowsPopular = false
    @State private var chartShowsPrecious = false
    @State private var regionRows: [BiliSearchItem] = []
    @State private var regionLoaded = false
    @State private var regionLoading = false
    @State private var regionFailure = false
    @State private var latestRows: [BiliSearchItem] = []
    @State private var latestLoaded = false
    /// 最新投稿的子分区（YTM New releases 的风格分档）：tids 全部来自
    /// 探针实测——235/198 老分区表已漂到运动区，硬编码旧表会混进篮球。
    @State private var latestTids: UInt64 = 28
    @State private var latestLoading = false
    @State private var latestFailure = false
    @State private var latestTask: Task<Void, Never>?
    /// 139 综合热门/入站必刷(feat 139):x/web-interface/popular 族双面,
    /// 免签名同族端点,种子走 harness 侧门直注(与 regionRank 同契约)。
    @State private var popularRows: [BiliSearchItem] = []
    @State private var popularLoaded = false
    @State private var popularLoading = false
    @State private var popularFailure = false
    @State private var preciousRows: [BiliSearchItem] = []
    @State private var preciousLoaded = false
    @State private var preciousLoading = false
    @State private var preciousFailure = false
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
        if let bvid = BiliVideoLinkProbe.detect(keyword) {
            openOffsiteBV(bvid)
            return
        }
        // feat 152: 不透明短码(b23.tv/xxxx)——BV 探测 miss 后进来，302
        // 重定向解析出 BV 回 151 挂流链；解析不出走全文搜索。
        if let code = BiliShortCodeProbe.detect(keyword) {
            openOffsiteShortCode(code)
            return
        }
        resetSearchResults()
        submittedQuery = keyword
        query = keyword
        recordSearch()
        fieldFocused = false
        suggestTask?.cancel()
        suggestions = []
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

    /// feat 151 站外 BV 直达：粘贴文本探出 BV 号后跳过全文搜索，直接
    /// pagelist 取 P1 组 BiliSearchItem 走 playSearchResult 挂流（命中
    /// 曲库/队列则免挂流），成功后退出搜索页回播放面；失败只落
    /// toast/note，搜索页保持。不记搜索历史（recordSearch 跳过）。
    private func openOffsiteBV(_ bvid: String) {
        resetSearchResults()
        isSearching = true
        let generation = searchGeneration
        searchTask = Task {
            defer { if searchGeneration == generation { isSearching = false } }
            await mountOffsiteBV(bvid, generation: generation)
        }
    }

    /// feat 152 不透明短码：BV 探测 miss 后进来，b23.tv 短码先走 302
    /// 重定向解析出 BV，再回 151 挂流链；解析不出只落 toast/note，
    /// 不降级全文搜索（用户明确给了链接，搜出来的是别的东西）。
    private func openOffsiteShortCode(_ code: String) {
        resetSearchResults()
        isSearching = true
        let generation = searchGeneration
        searchTask = Task {
            defer { if searchGeneration == generation { isSearching = false } }
            do {
                let bvid = try await BiliShortCodeResolver.resolve(code)
                guard !Task.isCancelled, searchGeneration == generation else { return }
                await mountOffsiteBV(bvid, generation: generation)
            } catch {
                guard !Task.isCancelled, searchGeneration == generation else { return }
                player.note("short code resolve failed for \(code)")
                Task { await player.showAppendToast("打不开这条链接") }
            }
        }
    }

    /// 151/152 共用挂流尾：BV 号 → 页表 → P1 组 item → playSearchResult
    /// → 命中即退出搜索页。只能在调用方已建好的 searchTask 内执行
    /// （重入 resetSearchResults 会 cancel 当前 searchTask）。
    private func mountOffsiteBV(_ bvid: String, generation: UUID) async {
        do {
            // 151 侧门: 注入页表免网络腿 (probe 呈现前种、还原清)。
            let pages: [BiliPage]
            if let injected = TestHarness.harnessOffsitePageList?[bvid] {
                pages = injected
            } else {
                pages = try await BiliDirectClient.shared.pageList(bvid: bvid)
            }
            guard !Task.isCancelled, searchGeneration == generation else { return }
            guard let first = pages.first else { throw BiliDirectError.badPageListResponse }
            let item = BiliSearchItem(bvid: bvid, title: first.title, author: "站外视频", durationSeconds: first.seconds, pic: nil, play: 0)
            await player.playSearchResult(item, knownCID: first.cid, album: "站外直开")
            if player.track.bvid == bvid { dismiss() }
        } catch {
            guard !Task.isCancelled, searchGeneration == generation else { return }
            player.note("offsite open failed for \(bvid)")
            Task { await player.showAppendToast("打不开这条链接") }
        }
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

    var body: some View {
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
        }
        .appColorScheme()
        .sheet(isPresented: $showSongMatchHistory) {
            // 内层 sheet 显式包 NavigationStack（sheet 裸呈现工具栏死
            // 接线铁律）；历史行点「搜索」回调进主查询链。
            NavigationStack {
                SongMatchHistoryView { text in
                    showSongMatchHistory = false
                    acceptTranscript(text)
                }
            }
        }
        .onChange(of: query) { _, newValue in
            if let submittedQuery, submittedQuery != newValue.trimmingCharacters(in: .whitespacesAndNewlines) {
                resetSearchResults()
            }
            refreshSuggestions(newValue)
        }
        .onChange(of: player.isPlayerPresented) { _, isPresented in
            if isPresented { fieldFocused = false }
        }
        .onDisappear {
            stopVoiceSearch()
            stopIdentification()
        }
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
            // feat 143 话题 chip 点击走同一 consume-on-read 契约（product
            // 面）：置词后切 tab，搜索页出现时触发一次真搜索并清词。
            if let seed = player.pendingSearchSeed {
                player.pendingSearchSeed = nil
                runSearch(seed)
            }
            // feat 147 语音搜索：mic 钮入口注册给尾窗 probe（106-follow-up
            // 同构），probe 经此触发与真点麦克风完全同径的种子消费。
            TestHarness.voiceSearchTrigger = { startVoiceSearch() }
        }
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

    /// 麦克风按钮入口。种子契约（harnessVoiceTranscript）在按钮点消费：
    /// CI 模拟器没有麦克风与授权弹窗，种子直走 acceptTranscript 与真
    /// final 结果同路；真路径先要语音授权再要麦克风授权。
    private func startVoiceSearch() {
        if let seed = player.harnessVoiceTranscript {
            player.harnessVoiceTranscript = nil
            acceptTranscript(seed)
            return
        }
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

    /// 识曲按钮入口。种子契约（harnessSongMatch）在按钮点消费：
    /// CI 模拟器没有麦克风与 Shazam 服务，种子直走结果卡与真
    /// SHManagedSession 结果同路（同一 parse→verdict 裁定）；真路径
    /// 等 15s 竞争兜底，手动停止只撤旗不覆盖结果。
    private func startSongIdentification() {
        guard !isListening, !isIdentifying else { return }  // 与语音搜索互斥
        songMatchOutcome = nil
        if let seed = player.harnessSongMatch {
            player.harnessSongMatch = nil
            presentSongMatch(SongMatchPlan.parseSeed(seed))
            return
        }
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
                        RemoteTrackRow(item: top, showsMenu: true, onPlay: { fieldFocused = false })
                    }
                }
                ForEach(results, id: \.bvid) { item in
                    RemoteTrackRow(item: item, showsMenu: true, onPlay: { fieldFocused = false })
                }
                moreFooter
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
                                searchHistory = LocalSearchHistory.removing(term, from: searchHistory)
                                LocalSearchHistory.save(searchHistory)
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
                ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    chartChip("热门榜", selected: !chartShowsLatest && !chartShowsRegion && !chartShowsPopular && !chartShowsPrecious) {
                        guard chartShowsLatest || chartShowsRegion || chartShowsPopular || chartShowsPrecious else { return }
                        chartShowsLatest = false
                        chartShowsRegion = false
                        chartShowsPopular = false
                        chartShowsPrecious = false
                    }
                    // 135 音乐区分区榜：ranking/region rid=28 的周榜
                    // （day=1 实测行数最多），免签端点，行无 cid 走兜底链。
                    chartChip("音乐区榜", selected: chartShowsRegion) {
                        guard !chartShowsRegion else { return }
                        chartShowsRegion = true
                        chartShowsLatest = false
                        if !regionLoaded && !regionLoading { loadRegion() }
                    }
                    // 139 综合热门:popular?ps=20&pn=1 免签,行形状与 ranking 同族。
                    chartChip("综合热门", selected: chartShowsPopular) {
                        guard !chartShowsPopular else { return }
                        chartShowsPopular = true
                        chartShowsLatest = false
                        chartShowsRegion = false
                        chartShowsPrecious = false
                        if !popularLoaded && !popularLoading { loadPopular() }
                    }
                    // 139 入站必刷:popular/precious 免签,data.title/explain 包裹。
                    chartChip("入站必刷", selected: chartShowsPrecious) {
                        guard !chartShowsPrecious else { return }
                        chartShowsPrecious = true
                        chartShowsLatest = false
                        chartShowsRegion = false
                        chartShowsPopular = false
                        if !preciousLoaded && !preciousLoading { loadPrecious() }
                    }
                }
                }
                .listRowBackground(Color.clear)

                if chartShowsRegion {
                    if regionLoading {
                        ProgressView("正在加载分区榜")
                    } else if regionFailure {
                        Button("重试加载分区榜") {
                            regionFailure = false
                            loadRegion()
                        }
                    } else if regionRows.isEmpty {
                        Text("分区榜暂无内容").foregroundStyle(.secondary)
                    } else {
                        ForEach(regionRows.prefix(20), id: \.bvid) { item in
                            chartRow(item, cid: nil)
                        }
                    }
                } else if chartShowsLatest {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(LatestZone.allCases, id: \.tids) { zone in
                                chartChip(zone.label, selected: latestTids == zone.tids) {
                                    if zone.tids != latestTids { loadLatest(tids: zone.tids) }
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .listRowBackground(Color.clear)

                    if latestLoading {
                        ProgressView("正在加载投稿")
                    } else if latestFailure {
                        Button("重试加载投稿") { loadLatest(tids: latestTids) }
                    } else if latestRows.isEmpty {
                        Text("暂无投稿").foregroundStyle(.secondary)
                    } else {
                        ForEach(latestRows.prefix(20), id: \.bvid) { item in
                            chartRow(item, cid: nil)
                        }
                    }
                } else if chartShowsPopular {
                    if popularLoading {
                        ProgressView("正在加载综合热门")
                    } else if popularFailure {
                        Button("重试加载综合热门") {
                            popularFailure = false
                            loadPopular()
                        }
                    } else if popularRows.isEmpty {
                        Text("综合热门暂无内容").foregroundStyle(.secondary)
                    } else {
                        ForEach(popularRows.prefix(20), id: \.bvid) { item in
                            chartRow(item, cid: nil)
                        }
                    }
                } else if chartShowsPrecious {
                    if preciousLoading {
                        ProgressView("正在加载入站必刷")
                    } else if preciousFailure {
                        Button("重试加载入站必刷") {
                            preciousFailure = false
                            loadPrecious()
                        }
                    } else if preciousRows.isEmpty {
                        Text("入站必刷暂无内容").foregroundStyle(.secondary)
                    } else {
                        ForEach(preciousRows.prefix(20), id: \.bvid) { item in
                            chartRow(item, cid: nil)
                        }
                    }
                } else {
                    if chartLoading || (!chartLoaded && !chartFailure) {
                        ProgressView("正在加载热门榜")
                    } else if chartFailure {
                        Button("重试加载热门榜") {
                            chartFailure = false
                            Task { await loadChart() }
                        }
                    } else if chartRows.isEmpty {
                        Text("热门榜暂无内容").foregroundStyle(.secondary)
                    } else {
                        ForEach(chartRows.prefix(20), id: \.item.bvid) { row in
                            chartRow(row.item, cid: row.cid)
                        }
                    }
                }
            }
        }
        .task { await loadChart() }
        // 135 分区榜种子自驱：probe 够不到视图本地 @State chip，所以
        // 侧门在出现即跑的消费点直接掀 region 面——armed 即翻旗+触发
        // loadRegion（loadRegion 内消费一次即清）。
        .task {
            if player.harnessRegionRankRows != nil {
                chartShowsRegion = true
                chartShowsLatest = false
                loadRegion()
            }
        }
        .task {
            if player.harnessPopularRows != nil {
                chartShowsPopular = true
                loadPopular()
            }
        }
        .task {
            if player.harnessPreciousRows != nil {
                chartShowsPrecious = true
                loadPrecious()
            }
        }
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

    private func loadChart() async {
        guard !chartLoaded, !chartLoading else { return }
        chartLoading = true
        defer { chartLoading = false }
        do {
            let fetched = try await BiliDirectClient.shared.rankingChart()
            guard !Task.isCancelled else { return }
            chartRows = fetched
            chartLoaded = true
        } catch {
            guard !Task.isCancelled else { return }
            chartFailure = true
        }
    }

    /// 139 综合热门拉取:popularList 免签客户端,行数 0 即降级(置 failure)。
    private func loadPopular() {
        guard !popularLoaded, !popularLoading else { return }
        popularLoading = true
        Task {
            defer { popularLoading = false }
            if let seeds = player.harnessPopularRows {
                player.harnessPopularRows = nil
                popularRows = seeds
                popularLoaded = true
                return
            }
            do {
                let rows = try await BiliDirectClient.shared.popularList()
                guard !Task.isCancelled else { return }
                popularRows = rows
                popularLoaded = true
            } catch {
                guard !Task.isCancelled else { return }
                popularFailure = true
            }
        }
    }

    /// 139 入站必刷拉取:preciousPopular 免签客户端,契约同上。
    private func loadPrecious() {
        guard !preciousLoaded, !preciousLoading else { return }
        preciousLoading = true
        Task {
            defer { preciousLoading = false }
            if let seeds = player.harnessPreciousRows {
                player.harnessPreciousRows = nil
                preciousRows = seeds
                preciousLoaded = true
                return
            }
            do {
                let rows = try await BiliDirectClient.shared.preciousPopular()
                guard !Task.isCancelled else { return }
                preciousRows = rows
                preciousLoaded = true
            } catch {
                guard !Task.isCancelled else { return }
                preciousFailure = true
            }
        }
    }

    private func chartRow(_ item: BiliSearchItem, cid: UInt64?) -> some View {
        RemoteTrackRow(item: item, cid: cid,
                       album: chartShowsLatest ? "最新投稿" : (chartShowsRegion ? "音乐区榜" : (chartShowsPopular ? "综合热门" : (chartShowsPrecious ? "入站必刷" : "热门榜"))),
                       showsMenu: true)
    }

    /// 135 分区榜拉取：免签端点无 wbi 无降级腿，失败/空数组都归
    /// regionFailure 渲染重试面，与 loadLatest 的 Task 包装同款。
    /// harnessRegionRankRows 侧门：armed before presentation，这里消费
    /// 一次即清，真网络腿不碰。
    private func loadRegion() {
        guard !regionLoaded, !regionLoading else { return }
        regionLoading = true
        Task {
            defer { regionLoading = false }
            if let seeds = player.harnessRegionRankRows {
                player.harnessRegionRankRows = nil
                regionRows = seeds
                regionLoaded = true
                return
            }
            do {
                let rows = try await BiliDirectClient.shared.regionRanking()
                guard !Task.isCancelled else { return }
                regionRows = rows
                regionLoaded = true
            } catch {
                guard !Task.isCancelled else { return }
                regionFailure = true
            }
        }
    }

    private func loadLatest(tids: UInt64) {
        latestTask?.cancel()
        latestTids = tids
        latestLoaded = false
        latestRows = []
        latestFailure = false
        latestLoading = true
        latestTask = Task {
            do {
                let rows = try await BiliDirectClient.shared.latestZone(tids: tids)
                guard !Task.isCancelled else { return }
                latestRows = rows
                latestLoaded = true
            } catch {
                guard !Task.isCancelled else { return }
                latestFailure = true
            }
            latestLoading = false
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
        guard !keyword.isEmpty, keyword != submittedQuery else {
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
        // feat 159 the page hosts its own NavigationStack (feat 157's
        // lesson: every presentation site is a bare sheet, so a page-owned
        // stack is the only host that keeps the toolbar alive at every
        // call site with zero call-site changes).
        NavigationStack {
        List {
            Section {
                // feat 127 合集批量动作：分P页 (PagesDetailView) 同款
                // PlaylistPlaybackActions——播放全部/随机/入队/缓存
                // 一排全给。合集=专辑对应物，行 cids 在 view 响应里现成，
                // 动作面零新增网络。
                PlaylistPlaybackActions(tracks: tracks) {
                    dismiss()
                }
            }
            // feat 136 合集存为歌单：整条合集一键落成本地歌单，歌单名
            // 取合集标题、重名自动挪 " (n)"。YTM 专辑页 "保存到资料库"
            // 的对应物——本 app 的落地面是 LocalPlaylistStore。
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
            if season.sections.count > 1 {
                // feat 137 合集分节导航：≥2 个非空分节按分节拆 List
                // Section，分节名做 header；分节名缺失兜底「第 n 节」。
                // 行播放按 bvid+cid 自解析，拆分节不影响入队/播控。
                ForEach(Array(season.sections.enumerated()), id: \.offset) { index, section in
                    Section {
                        ForEach(section.items, id: \.bvid) { item in
                            RemoteTrackRow(item: item, cid: season.cids[item.bvid], album: season.title,
                                           showsPlayCount: false, afterPlay: { dismiss() })
                        }
                    } header: {
                        Text(section.title.isEmpty ? "第 \(index + 1) 节" : section.title)
                    }
                }
            } else {
                Section {
                    ForEach(season.items, id: \.bvid) { item in
                        RemoteTrackRow(item: item, cid: season.cids[item.bvid], album: season.title,
                                       showsPlayCount: false, afterPlay: { dismiss() })
                    }
                } header: {
                    Text("\(season.items.count) 集")
                }
            }
        }
        .listStyle(.plain)
        .navigationTitle(season.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                // The page-owned stack's one way out: every presentation
                // site is a sheet, so the environment dismiss closes it
                // from inside — the playlist detail's 完成 by another door.
                Button("完成") { dismiss() }
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                // feat 159 the season page's action menu, the playlist
                // detail's overflow menu reaching this page: the plain-text
                // export under an 合集 header, then the app's own deep link
                // (youtubemusic://season?bvid=) for recipients who have the
                // app installed. The anchor is one episode's bvid — decode
                // guarantees at least one playable row, so the empty case
                // is the disabled surface, not a broken link.
                Menu {
                    ShareLink(item: player.seasonShareText(season)) {
                        Label("分享", systemImage: "square.and.arrow.up")
                    }
                    ShareLink(item: AppDeepLink.season(season.items.first?.bvid ?? "")) {
                        Label("App 内链接", systemImage: "app")
                    }
                    Button {
                        player.copySeasonLink(season.items.first?.bvid ?? "")
                    } label: {
                        Label("复制链接", systemImage: "link")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("分享合集")
                .disabled(season.items.isEmpty)
            }
        }
        .appColorScheme()
        }
    }

    private var tracks: [DemoTrack] {
        season.items.map { player.searchTrack($0, cid: season.cids[$0.bvid] ?? 0, album: season.title, page: nil) }
    }
}

struct PagesSheetData {
    let bvid: String
    let title: String
    let author: String
    let pic: URL?
    let pages: [BiliPage]
}

struct PagesDetailView: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    let sheet: PagesSheetData

    var body: some View {
        let pages = sheet.pages
        let items = pages.map { page in
            BiliSearchItem(bvid: sheet.bvid, title: page.title.isEmpty ? "P\(page.page)" : page.title,
                           author: sheet.author, durationSeconds: page.seconds, pic: sheet.pic, play: 0)
        }
        let tracks = zip(pages, items).map { page, item in
            player.searchTrack(item, cid: page.cid, album: sheet.title, page: page.page)
        }
        return List {
            Section {
                PlaylistPlaybackActions(tracks: tracks) {
                    dismiss()
                }
            }
            Section("\(tracks.count) 首") {
                ForEach(Array(pages.enumerated()), id: \.element.cid) { index, page in
                    let item = items[index]
                    RemoteTrackRow(item: item, cid: page.cid, album: sheet.title, page: page.page,
                                   displayTitle: page.title.isEmpty ? item.title : "P\(page.page)  \(item.title)",
                                   showsPlayCount: false, playOverride: {
                        if tracks[index].mediaID == player.track.mediaID,
                           player.queue.map(\.mediaID) == tracks.map(\.mediaID) {
                            player.togglePlayback()
                            dismiss()
                        } else {
                            dismiss()
                            Task { await player.playTracks(tracks, startingAt: index, shuffle: false, keepCurrentItem: true) }
                        }
                    })
                }
            }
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
                                RemoteTrackRow(item: item, album: artistName, showsAuthor: knownMID != nil,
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
                        .onAppear {
                            // 138 尾窗 trigger：首个 chip onAppear 注册
                            //（同 106 关注行），probe 现场调用走真点开
                            // 路径。首胜注册——后续 chip 不覆盖。
                            if TestHarness.seasonShelfTrigger == nil {
                                TestHarness.seasonShelfTrigger = { openSeason(summary) }
                            }
                            TestHarness.seasonShelfReport?("shelf-chip \(summary.seasonId) total=\(summary.total)")
                        }
                    }
                }
            }
            .onDisappear { TestHarness.seasonShelfTrigger = nil }
        }
        .padding(.horizontal, PlayerStyle.sidePadding)
    }

    private func openSeason(_ summary: BiliSeasonSummary) {
        guard !summary.bvid.isEmpty else { return }
        Task { await openSeasonFromEntry(summary) }
    }

    /// 点开路径：CI 侧门（harnessSpaceSeason 直注整季）优先；生产走
    /// view(bvid:) 响应的 ugc_season（136/137 同一条解码通路）。空合集
    /// /抓取失败给单次回报不呈现。
    private func openSeasonFromEntry(_ summary: BiliSeasonSummary) async {
        let season: BiliSeason?
        if let seeded = TestHarness.harnessSpaceSeason {
            season = seeded
        } else {
            season = (try? await BiliDirectClient.shared.view(bvid: summary.bvid))?.season
        }
        guard let season, !season.items.isEmpty else {
            TestHarness.seasonShelfReport?("open-empty \(summary.seasonId)")
            return
        }
        seasonDetail = season
        TestHarness.seasonShelfReport?("opened \(summary.seasonId) items=\(season.items.count)")
    }

    /// 货架加载：CI 侧门种子优先；失败归空数组不挡投稿页。
    private func loadSeasonShelf(mid: UInt64) async -> [BiliSeasonSummary] {
        if let seeded = TestHarness.harnessSpaceSeasons { return seeded }
        do {
            return try await BiliDirectClient.shared.seasonsList(mid: mid)
        } catch {
            return []
        }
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
            // CI 免网络腿: 货架种子已直注时门禁失败(-403)不吞货架也不落
            // 失败页——failureDetail 分支独占 body 会盖住 else 里的货架区
            // (seasons 填了也拍不到), 种子消费与 loadSeasonShelf 同门,
            // seed 在就按成功路径渲染货架+空投稿, 失败页仅生产腿生效。
            if let seeded = TestHarness.harnessSpaceSeasons {
                seasons = seeded
            } else {
                failureDetail = PlaybackState.failureText(for: error)
                print("SPACE error: \(error)"); fflush(stdout)
            }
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
            // 106 尾窗 trigger：关注行 onAppear 注册、probe 现场调用走
            // 真提交路径（CI 无 SESSDATA，未登录分支给确定文案并单次回报）。
            .onAppear { TestHarness.followUpTrigger = { toggleFollow() } }
            .onDisappear { TestHarness.followUpTrigger = nil }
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
            TestHarness.followUpReport?(follow ? "followed" : "unfollowed")
        case .notLoggedIn:
            followHint = "未登录：在缓存设置粘贴 SESSDATA 与 bili_jct 后可关注 UP主"
            TestHarness.followUpReport?("not-logged-in hint")
        case .rejected:
            followHint = "请求被拒绝（风控或服务端），稍后再试"
            TestHarness.followUpReport?("rejected")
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
    var album = "搜索"
    var page: Int? = nil
    var displayTitle: String? = nil
    var showsAuthor = true
    var showsPlayCount = true
    var showsMenu = false
    var onPlay: (() -> Void)? = nil
    var afterPlay: (() -> Void)? = nil
    var playOverride: (() -> Void)? = nil

    @State private var pending = false

    private var title: String { displayTitle ?? item.title }

    private var subtitle: String {
        var parts = [PlaybackState.clockText(Double(item.durationSeconds))]
        if showsAuthor && !item.author.isEmpty { parts.insert(item.author, at: 0) }
        if showsPlayCount { parts.append("\(BiliVideoDetail.countText(item.play))播放") }
        return parts.joined(separator: " · ")
    }

    private func matches(_ track: DemoTrack) -> Bool {
        track.bvid == item.bvid && track.cid != 0 && (cid == nil || cid == 0 || track.cid == cid)
    }

    var body: some View {
        let isCurrent = !player.queue.isEmpty && matches(player.track)
        let isQueued = player.queue.contains(where: matches)
        HStack(spacing: 8) {
            Button {
                if let playOverride {
                    playOverride()
                    return
                }
                onPlay?()
                if isCurrent {
                    player.togglePlayback()
                    afterPlay?()
                } else {
                    perform {
                        await player.playSearchResult(item, knownCID: cid, album: album)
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
                    if pending {
                        ProgressView()
                    } else if isCurrent && player.isPlaying {
                        PlayingBarsIndicator()
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(pending)
            .accessibilityHint(isCurrent && player.isPlaying ? "暂停" : "播放")

            if showsMenu {
                Menu {
                    Button {
                        perform { await player.playSearchResultNext(item, knownCID: cid, album: album) }
                    } label: {
                        Label("下一首播放", systemImage: "text.line.first.and.arrowtriangle.forward")
                    }
                    Button(action: enqueue) {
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
                Button(action: enqueue) {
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

    private func enqueue() {
        perform { await player.appendSearchResult(item, knownCID: cid, album: album, page: page) }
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

    @Environment(\.dismiss) private var dismiss
    @State private var confirmClear = false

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
                var remaining = rows
                remaining.remove(atOffsets: offsets)
                SongMatchHistoryStore.rewrite(remaining)
            }
        }
        .navigationTitle("识曲历史")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("清空") { confirmClear = true }
                    .disabled(rows.isEmpty)
            }
        }
        .confirmationDialog("清空识曲历史？", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("清空", role: .destructive) { SongMatchHistoryStore.clearAll() }
            Button("取消", role: .cancel) {}
        }
        .overlay {
            if rows.isEmpty {
                ContentUnavailableView("还没有识曲记录", systemImage: "music.mic",
                                       description: Text("点识曲按钮识别过的歌会出现在这里"))
            }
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
                    Button("搜索") { onSearch(text) }
                        .buttonStyle(.bordered).controlSize(.small)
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
