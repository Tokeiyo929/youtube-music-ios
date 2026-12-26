import Foundation
import Observation

@MainActor @Observable
final class MusicSearchSession {
    enum Phase { case loading, failed, more, loadingMore, moreFailed, complete }

    let term: String
    let sort: MusicSearchSort
    private(set) var phase = Phase.complete
    private(set) var isLink = false
    var pageLists: [String: [BiliPage]] = [:]
    @ObservationIgnored private var request: Task<Void, Never>?
    @ObservationIgnored private var page = 0
    @ObservationIgnored var autoOpenLink = false

    init(term: String = "", sort: MusicSearchSort = .comprehensive) {
        self.term = term
        self.sort = sort
    }

    func cancel() {
        request?.cancel()
        request = nil
    }

    func loadPage(using player: MusicPlayerModel) {
        guard page == 0 || phase == .more || phase == .moreFailed else { return }
        let next = page + 1
        phase = next == 1 ? .loading : .loadingMore
        request = Task {
            do {
                let hits = try await BiliDirectClient.shared.search(keyword: term, page: next, order: sort.rawValue)
                try Task.checkCancellation()
                let more = appendVideos(hits)
                #if DEBUG
                if next == 1 { player.harnessSearchResults = hits }
                #endif
                page = next
                phase = more ? .more : .complete
            } catch {
                if !Task.isCancelled { phase = next == 1 ? .failed : .moreFailed }
            }
        }
    }

    func openLink(using player: MusicPlayerModel, resolve: @escaping () async throws -> SearchVideoLink) {
        isLink = true
        autoOpenLink = true
        phase = .loading
        let command = player.beginPlaybackCommand()
        request = Task {
            do {
                let link = try await resolve()
                try Task.checkCancellation()
                let pages = try await player.videoPages(link.bvid)
                try Task.checkCancellation()
                guard let first = pages.first else { throw BiliDirectError.badPageListResponse }
                let title = pages.count > 1 || first.title.isEmpty ? link.bvid : first.title
                let item = BiliSearchItem(bvid: link.bvid, title: title, author: "站外视频",
                                          durationSeconds: pages.reduce(0) { $0 + $1.seconds }, pic: nil, play: 0)
                videos = [item]
                pageLists[item.bvid] = pages
                phase = .complete
                guard autoOpenLink, player.playbackCommand == command, player.selectedTab == .search,
                      !player.isPlayerPresented, player.presentedSheet == nil else { return }
                await player.handleVideo(item, pages: pages, fallbackCID: nil, action: .open, link: link)
            } catch {
                if !Task.isCancelled { phase = .failed }
            }
        }
    }

    private(set) var videos: [BiliSearchItem] = []
    private(set) var bestMatch: BiliSearchItem?
    private(set) var lyrics: [LyricsSearch.Match] = []
    @ObservationIgnored private var videoIDs: Set<String> = []

    func appendVideos(_ hits: [BiliSearchItem]) -> Bool {
        let firstPage = videoIDs.isEmpty
        var fresh = hits.filter { videoIDs.insert($0.bvid).inserted }
        if fresh.isEmpty {
            if firstPage {
                lyrics = LyricsSearch.matches(query: term, entries: LocalLyricsStore.entries())
            }
            return false
        }
        if firstPage, let best = BiliSearch.BestMatchPlan.topCard(items: fresh, query: term) {
            bestMatch = best
            fresh.removeAll { $0.bvid == best.bvid }
        }
        videos += fresh
        return true
    }
}
