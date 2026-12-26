import SwiftUI
import UIKit

private struct SearchTermRow: View {
    let term: String
    let recent: Bool
    let submit: (String) -> Void
    let fill: (String) -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button { submit(term) } label: {
                Label(term, systemImage: recent ? "clock.arrow.circlepath" : "magnifyingglass")
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            Button { fill(term) } label: {
                Image(systemName: "arrow.up.left")
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("将\(term)填入搜索框")
        }
        .buttonStyle(.plain)
    }
}

private struct RecentSearchRows: View {
    @Environment(SearchHistory.self) private var history
    let terms: [String]
    let submit: (String) -> Void
    let fill: (String) -> Void

    var body: some View {
        ForEach(terms, id: \.self) { term in
            SearchTermRow(term: term, recent: true, submit: submit, fill: fill)
                .swipeActions(edge: .trailing) {
                    Button("删除", role: .destructive) { history.removeTerm(term) }
                }
        }
    }
}

private struct SearchSuggestions: View {
    @Environment(SearchHistory.self) private var history
    let term: String
    let submit: (String) -> Void
    let fill: (String) -> Void
    @State private var suggestions: [String]?

    var body: some View {
        let recent = Array(history.terms.filter { $0.localizedCaseInsensitiveContains(term) }.prefix(3))
        let online = suggestions?.filter { !recent.contains($0) } ?? []
        List {
            if !recent.isEmpty {
                Section("最近搜索") {
                    RecentSearchRows(terms: recent, submit: submit, fill: fill)
                }
            }
            if !online.isEmpty {
                Section("搜索联想") {
                    ForEach(online, id: \.self) { suggestion in
                        SearchTermRow(term: suggestion, recent: false, submit: submit, fill: fill)
                    }
                }
            } else if recent.isEmpty, suggestions != nil {
                Button { submit(term) } label: {
                    Label(term, systemImage: "magnifyingglass")
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
            }
        }
        .task {
            guard SearchVideoLink(term) == nil, BiliShortCodeProbe.detect(term) == nil else {
                suggestions = []
                return
            }
            do {
                try await Task.sleep(for: .milliseconds(250))
                let items = try await BiliDirectClient.shared.suggestions(term: term)
                try Task.checkCancellation()
                suggestions = items
            } catch {
                if !Task.isCancelled { suggestions = [] }
            }
        }
    }
}

struct MusicSearchView: View {
    @Environment(MusicPlayerModel.self) private var player
    @State private var videoLookup = VideoLookup()
    @State private var query = ""
    @State private var results = MusicSearchSession()
    @State private var sort: MusicSearchSort = .comprehensive
    @Environment(SearchHistory.self) private var history
    @FocusState private var fieldFocused: Bool
    @Environment(\.scenePhase) private var scenePhase
    @State private var capture = SearchCapture()
    @State private var showSongMatchHistory = false

    private func resetSearchResults(_ term: String = "") {
        results.cancel()
        videoLookup.cancel()
        results = MusicSearchSession(term: term, sort: sort)
    }

    private func fillSearch(_ term: String) {
        query = term
        fieldFocused = true
    }

    private func runSearch(_ term: String) {
        let keyword = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !keyword.isEmpty else { return }
        capture.stop()
        capture.match = nil
        query = keyword
        fieldFocused = false
        videoLookup.cancel()
        if results.term == keyword, results.sort == sort, !results.isLink, results.phase != .failed {
            history.record(keyword)
            return
        }
        resetSearchResults(keyword)
        if let link = SearchVideoLink(keyword) {
            results.openLink(using: player) { link }
        } else if let code = BiliShortCodeProbe.detect(keyword) {
            results.openLink(using: player) { try await SearchVideoLink.resolve(code) }
        } else {
            history.record(keyword)
            // 350 查询面持久化: plain keyword 路径是唯一写点——
            // link/shortcode 执行不是查询面,还原时也不该重跑。
            LocalSearchFaceStore.save(term: keyword)
            results.loadPage(using: player)
        }
    }

    /// 350 查询面持久化: 重进搜索面时还原上次执行的查询面。空存储与
    /// 「本次呈现已消费同词」(results.term == term, 无论用户先手还是
    /// harness 种子先跑) 都让路,两个 onAppear 到达顺序无关。
    private func restoreSearchFaceIfNeeded() {
        #if DEBUG
        // 搜索历史截图要清空上次查询，TabView 可能仍保留上次结果。
        if player.harnessSearchQuery == "" {
            player.harnessSearchQuery = nil
            query = ""
            resetSearchResults()
            return
        }
        #endif
        let term = LocalSearchFaceStore.term()
        guard !term.isEmpty, results.term != term else { return }
        query = term
        resetSearchResults(term)
        results.loadPage(using: player)
        #if DEBUG
        player.harnessSearchFaceRestored = term
        #endif
    }

    private func remoteVideoAction(_ item: BiliSearchItem) -> (VideoAction) async -> Void {
        { action in
            capture.stop()
            fieldFocused = false
            let session = results
            guard let pages = await videoLookup.pages(for: item.bvid, using: player, action: action,
                                                       cached: results.pageLists[item.bvid]) else { return }
            switch action {
            case .open, .save:
                guard session === results, player.selectedTab == .search,
                      !player.isPlayerPresented, player.presentedSheet == nil else { return }
            case .enqueue, .download:
                break
            }
            if session === results, !pages.isEmpty { results.pageLists[item.bvid] = pages }
            await player.handleVideo(item, pages: pages, fallbackCID: nil, action: action)
        }
    }

    private func searchRow(_ item: BiliSearchItem) -> some View {
        let knownPages = results.pageLists[item.bvid] ?? (player.track.bvid == item.bvid ? player.playingArchive?.pages : nil)
        return RemoteTrackRow(item: item, cid: knownPages?.first?.cid,
                              showsPlayCount: !results.isLink, showsMenu: true,
                              partCount: knownPages?.count, onCurrentTap: endVideoLookup,
                              videoAction: remoteVideoAction(item))
    }

    private func lyricMatchRow(_ match: LyricsSearch.Match) -> some View {
        let track = player.libraryTrack(bvid: match.bvid, cid: match.cid)
        let item = BiliSearchItem(bvid: match.bvid, title: track?.title ?? match.bvid,
                                  author: track?.artist ?? "",
                                  durationSeconds: track.map { Int($0.duration.rounded()) } ?? 0,
                                  pic: track?.artworkURL, play: 0)
        let snippet = LyricsSearch.snippet(line: match.line, query: results.term)
        return RemoteTrackRow(item: item, cid: match.cid, displayTitle: snippet,
                              showsPlayCount: false, showsMenu: true, partCount: 1,
                              onCurrentTap: endVideoLookup, videoAction: { action in
            endVideoLookup()
            await player.handleSong(item, cid: match.cid, action: action)
        })
    }

    private func endVideoLookup() {
        results.autoOpenLink = false
        capture.stop()
        fieldFocused = false
        videoLookup.cancel()
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                searchField
                if capture.mode != nil || capture.failure != nil {
                    captureStatus
                } else if let outcome = capture.match {
                    songMatchCard(outcome)
                }
                searchContent
            }
            .toolbar(.hidden, for: .navigationBar)
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: 0) { HistoryUndoBanner(window: history.termUndo) }
        }
        .appColorScheme()
        .sheet(isPresented: $showSongMatchHistory) {
            // 内层 sheet 显式包 NavigationStack（sheet 裸呈现工具栏死
            // 接线铁律）；历史行点「搜索」回调进主查询链。
            NavigationStack {
                SongMatchHistoryView { text in
                    showSongMatchHistory = false
                    runSearch(text)
                } onPlay: { text in
                    // feat 335: sheet 先关再直放（sheet-and-cover 铁律：
                    // 重呈现前先清旗）；Task 包 async 直放链。
                    showSongMatchHistory = false
                    Task { await player.playShazamHistoryText(text) }
                }
            }
        }
        .onChange(of: player.selectedTab == .search ? player.pendingSearchSeed : nil, initial: true) { _, seed in
            guard let seed else { return }
            player.pendingSearchSeed = nil
            runSearch(seed)
        }
        .onChange(of: player.isPlayerPresented || player.presentedSheet != nil) { _, covered in
            if covered { endVideoLookup() }
        }
        .onChange(of: fieldFocused) { _, focused in
            if focused {
                capture.stop()
                capture.match = nil
                results.autoOpenLink = false
                videoLookup.cancel()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { endVideoLookup() }
        }
        .onDisappear { endVideoLookup() }
        .onAppear { restoreSearchFaceIfNeeded() }
        #if DEBUG
        .onAppear {
            // feat 156 最佳匹配置顶卡: harness 侧门直注行集+query
            // (harnessSearchQuery 契约), 免网络腿直接落结果列表——CI gaia
            // 降级下真搜索恒空, 置顶卡渲染必走种子。评分本身在
            // BiliSearch.BestMatchPlan (core 域) 钉死, 这里只负责喂行。
            if let rows = player.harnessBestMatchRows, let seed = player.harnessBestMatchQuery {
                player.harnessBestMatchRows = nil
                player.harnessBestMatchQuery = nil
                query = seed
                resetSearchResults(seed)
                _ = results.appendVideos(rows)
            }
            // Harness seed (the QueueView's harnessQueueFilter contract:
            // state exists before presentation, consumed exactly once at
            // onAppear), so the seventh smoke capture shows the real
            // wbi-signed result list instead of the empty state.
            if let seed = player.harnessSearchQuery, !seed.isEmpty {
                player.harnessSearchQuery = nil
                runSearch(seed)
            }
            if let seed = player.harnessLyricsQuery {
                player.harnessLyricsQuery = nil
                query = seed
                resetSearchResults(seed)
                _ = results.appendVideos([])
                player.harnessLyricsOut = "hits:\(results.lyrics.count)"
            }
            // feat 147 语音搜索：mic 钮入口注册给尾窗 probe（106-follow-up
            // 同构），probe 经此触发与真点麦克风完全同径的种子消费。
            TestHarness.voiceSearchTrigger = { toggleCapture(.voice) }
        }
        #endif
    }

    private var captureStatus: some View {
        HStack(spacing: 8) {
            if let failure = capture.failure {
                Label(failure, systemImage: "exclamationmark.triangle")
            } else if capture.mode == .song {
                Label("正在聆听环境音…", systemImage: "music.mic")
            } else {
                Label(capture.transcript.isEmpty ? "正在聆听…" : capture.transcript, systemImage: "waveform")
                    .lineLimit(1)
            }
            Spacer()
            Button(capture.mode == nil ? "关闭" : "停止") { capture.stop() }
                .frame(minHeight: 44)
                .foregroundStyle(Color.accentColor)
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 16)
    }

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
                if let text = SongMatchPlan.searchText(outcome) {
                    Button("搜索这首歌") { runSearch(text) }
                        .buttonStyle(.borderedProminent).controlSize(.small)
                }
                Button("关闭") { capture.match = nil }
                    .buttonStyle(.bordered).controlSize(.small)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(12)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private var editing: Bool { fieldFocused || query != results.term }

    private var searchField: some View {
        HStack(spacing: 8) {
            HStack(spacing: 0) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .padding(.trailing, 8)
                TextField("搜索歌曲", text: $query)
                    .focused($fieldFocused)
                    .submitLabel(.search)
                    .onSubmit { runSearch(query) }
                    .autocorrectionDisabled()
                if !editing {
                    captureButtons
                }
                if !query.isEmpty {
                    Button {
                        resetSearchResults()
                        query = ""
                        fieldFocused = true
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("清空搜索")
                }
            }
            .frame(minHeight: 44)
            .padding(.leading, 14)
            .background(.quaternary, in: Capsule())
            if editing {
                Button("取消") {
                    fieldFocused = false
                    query = results.term
                }
                .frame(minWidth: 44, minHeight: 44)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    @ViewBuilder private var captureButtons: some View {
        Button { toggleCapture(.voice) } label: {
            Image(systemName: capture.mode == .voice ? "waveform.circle.fill" : "mic.circle")
                .foregroundStyle(capture.mode == .voice ? Color.accentColor : .secondary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(capture.mode == .voice ? "停止语音搜索" : "语音搜索")
        Button { toggleCapture(.song) } label: {
            Image(systemName: "music.mic")
                .foregroundStyle(capture.mode == .song ? Color.accentColor : .secondary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(capture.mode == .song ? "停止听歌识曲" : "听歌识曲")
        Button {
            endVideoLookup()
            showSongMatchHistory = true
        } label: {
            Image(systemName: "clock.arrow.circlepath")
                .foregroundStyle(.secondary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("识曲历史")
    }

    private var searchContent: some View {
        let draft = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let showDraft = draft != results.term || (fieldFocused && !draft.isEmpty)
        return ZStack {
            VStack(spacing: 0) {
                if !results.term.isEmpty && !results.isLink {
                    searchSort
                }
                resultsList
            }
            .opacity(showDraft ? 0 : 1)
            .allowsHitTesting(!showDraft)
            .accessibilityHidden(showDraft)
            if showDraft {
                if draft.isEmpty {
                    historyList
                } else {
                    SearchSuggestions(term: draft, submit: runSearch, fill: fillSearch)
                        .id(draft)
                }
            }
        }
    }

    private func toggleCapture(_ mode: SearchCapture.Mode) {
        if capture.mode == mode {
            capture.stop()
            return
        }
        fieldFocused = false
        results.autoOpenLink = false
        videoLookup.cancel()
        #if DEBUG
        if mode == .voice, let seed = player.harnessVoiceTranscript {
            player.harnessVoiceTranscript = nil
            runSearch(VoiceQuery.cleanup(seed))
            return
        }
        if mode == .song, let seed = player.harnessSongMatch {
            player.harnessSongMatch = nil
            capture.finishMatch(SongMatchPlan.parseSeed(seed), history: history)
            return
        }
        #endif
        capture.start(mode, history: history, onTranscript: runSearch)
    }

    @ViewBuilder private var resultsList: some View {
        if results.phase == .loading {
            ProgressView("正在搜索")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if results.phase == .failed {
            ContentUnavailableView {
                Label(results.isLink ? "打不开这条链接" : "搜索失败", systemImage: "wifi.exclamationmark")
            } actions: {
                Button("重试") { runSearch(query) }
                    .buttonStyle(.bordered)
            }
        } else if results.term.isEmpty {
            historyList
        } else if results.isLink, let item = results.videos.first {
            List { searchRow(item) }
                .listStyle(.plain)
        } else if results.bestMatch != nil || !results.videos.isEmpty {
            List {
                if let top = results.bestMatch {
                    Section("最佳匹配") {
                        searchRow(top)
                    }
                }
                ForEach(results.videos, id: \.bvid) { item in
                    searchRow(item)
                }
                moreFooter
            }
            .listStyle(.plain)
        } else if !results.lyrics.isEmpty {
            List {
                Section {
                    ForEach(results.lyrics) { match in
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
            ContentUnavailableView.search(text: results.term)
        }
    }

    @ViewBuilder private var moreFooter: some View {
        switch results.phase {
        case .more, .loadingMore, .moreFailed:
            HStack {
                Spacer()
                if results.phase == .loadingMore {
                    ProgressView()
                } else {
                    Button(results.phase == .moreFailed ? "重试加载更多" : "加载更多") {
                        results.loadPage(using: player)
                    }
                }
                Spacer()
            }
            .listRowBackground(Color.clear)
            .onAppear {
                if results.phase == .more { results.loadPage(using: player) }
            }
        default:
            EmptyView()
        }
    }

    private var historyList: some View {
        @Bindable var history = history
        return List {
            if !history.terms.isEmpty {
                Section("最近搜索") {
                    RecentSearchRows(terms: history.terms, submit: runSearch, fill: fillSearch)
                    Button("清除搜索记录", role: .destructive) {
                        history.confirmingTerms = true
                    }
                    .confirmationDialog(
                        PlaybackState.SearchHistoryClearPrompt.confirmTitle(),
                        isPresented: $history.confirmingTerms,
                        titleVisibility: .visible
                    ) {
                        Button(PlaybackState.SearchHistoryClearPrompt.actionLabel(), role: .destructive) {
                            history.clearTerms()
                        }
                        Button("取消", role: .cancel) {}
                    } message: {
                        Text(PlaybackState.SearchHistoryClearPrompt.confirmMessage(count: history.terms.count))
                    }
                }
            } else {
                Text("搜一首歌试试")
                    .foregroundStyle(Color.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .listRowBackground(Color.clear)
            }
        }
    }

    private var searchSort: some View {
        Menu {
            Picker("排序", selection: $sort) {
                ForEach(MusicSearchSort.allCases, id: \.self) { candidate in
                    Text(candidate.label).tag(candidate)
                }
            }
        } label: {
            Label(sort.label, systemImage: "arrow.up.arrow.down")
                .font(.subheadline)
                .frame(minHeight: 44)
        }
        .accessibilityLabel("搜索结果排序，\(sort.label)")
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.horizontal, PlayerStyle.sidePadding)
        .onChange(of: sort) { _, _ in runSearch(results.term) }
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

struct RemoteTrackRow: View {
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
    var videoAction: ((VideoAction) async -> Void)? = nil
    var playlistRow: (isCurrent: Bool, isQueued: Bool, play: () -> Void)? = nil

    @State private var pending = false

    private var title: String { displayTitle ?? item.title }

    private var subtitle: String {
        var parts = [PlaybackState.clockText(Double(item.durationSeconds))]
        if showsAuthor && !item.author.isEmpty { parts.insert(item.author, at: 0) }
        if let partCount, partCount > 1 { parts.insert("\(partCount) 个分 P", at: 0) }
        if showsPlayCount { parts.append("\(BiliVideoDetail.countText(item.play))播放") }
        return parts.joined(separator: " · ")
    }

    private func matches(_ track: DemoTrack) -> Bool {
        track.bvid == item.bvid && track.cid != 0 && (cid == nil || cid == 0 || track.cid == cid)
    }

    var body: some View {
        let single = playlistRow != nil || partCount == 1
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
                    player.toggleCurrentTrack()
                } else {
                    perform(.open)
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
            .accessibilityHint((partCount ?? 0) > 1 ? (player.recentParts[item.bvid] == nil ? "打开分 P 播放列表" : "从上次播放的分 P 开始") : (isCurrent && player.isPlaying ? "暂停" : "播放"))
            .contextMenu {
                menu(isCurrent: isCurrent, isQueued: isQueued)
            }

            if showsMenu {
                Menu {
                    menu(isCurrent: isCurrent, isQueued: isQueued)
                } label: {
                    controlIcon("ellipsis")
                }
                .buttonStyle(.borderless)
                .disabled(pending)
                .accessibilityLabel("\(title)的更多操作")
            } else {
                Button(action: { perform(.enqueue(next: false)) }) {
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

    private func menu(isCurrent: Bool, isQueued: Bool) -> some View {
        let exact = playlistRow != nil || partCount == 1
        let track = exact ? cid.map { player.searchTrack(item, cid: $0, page: page) } : nil
        return VideoMenuActions(item: item, track: track, offersNext: !isCurrent,
                                isQueued: isQueued, perform: perform)
            .disabled(pending)
    }

    private func perform(_ action: VideoAction) {
        guard !pending else { return }
        pending = true
        Task {
            defer { pending = false }
            if let videoAction {
                await videoAction(action)
            } else if let cid {
                await player.handleSong(item, cid: cid, page: page, action: action)
            }
        }
    }
}

struct SongMatchHistoryView: View {
    /// 可搜行的「搜索」动作：父层收口到主查询链（sheet 先关再喂词）。
    let onSearch: (String) -> Void

    /// feat 335 可搜行的「播放」动作：父层先关 sheet 再直放——识别词
    /// 在 model 侧搜索+playPick 选行（335 纯函数），不回写搜索页状态。
    let onPlay: (String) -> Void

    @Environment(SearchHistory.self) private var history

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MM-dd HH:mm"
        return f
    }()

    var body: some View {
        @Bindable var history = history
        let rows = history.matches
        List {
            ForEach(rows, id: \.self) { entry in
                historyRow(entry)
            }
            .onDelete(perform: history.removeMatches)
        }
        .navigationTitle("识曲历史")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("清空") { history.confirmingMatches = true }
                    .disabled(rows.isEmpty)
            }
        }
        .confirmationDialog(
            Text(PlaybackState.ShazamHistoryClearPrompt.confirmTitle()),
            isPresented: $history.confirmingMatches,
            titleVisibility: .visible
        ) {
            Button(PlaybackState.ShazamHistoryClearPrompt.actionLabel(), role: .destructive) {
                history.clearMatches()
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
        .safeAreaInset(edge: .bottom, spacing: 0) { HistoryUndoBanner(window: history.matchUndo) }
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

private struct HistoryUndoBanner: View {
    let window: UndoWindow<SearchHistory.Undo>

    var body: some View {
        if let action = window.snapshot {
            UndoBanner(message: action.message) {
                window.snapshot = nil
                action.restore()
            }
        }
    }
}
