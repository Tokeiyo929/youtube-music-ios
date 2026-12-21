import Foundation
import Observation

enum MusicSearchKind: Hashable, CaseIterable {
    case videos
    case users

    var label: String { self == .videos ? "视频" : "UP主" }
}

struct MusicSearchFilters: Equatable {
    var kind: MusicSearchKind = .videos
    var sort: MusicSearchSort = .comprehensive
    var duration: MusicSearchDuration = .all
}

@MainActor @Observable
final class MusicSearchSession {
    enum Phase { case loading, failed, more, loadingMore, moreFailed, complete }

    let term: String
    let filters: MusicSearchFilters
    private(set) var phase = Phase.complete
    private(set) var isLink = false
    var pageLists: [String: [BiliPage]] = [:]
    @ObservationIgnored private var request: Task<Void, Never>?
    @ObservationIgnored private var page = 0
    @ObservationIgnored var autoOpenLink = false

    init(term: String = "", filters: MusicSearchFilters = .init()) {
        self.term = term
        self.filters = filters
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
                let more: Bool
                switch filters.kind {
                case .videos:
                    let hits = try await BiliDirectClient.shared.search(keyword: term, page: next,
                        order: filters.sort.rawValue, duration: filters.duration.rawValue)
                    try Task.checkCancellation()
                    more = appendVideos(hits)
                    #if DEBUG
                    if next == 1 { player.harnessSearchResults = hits }
                    #endif
                case .users:
                    let hits = try await BiliDirectClient.shared.searchUsers(keyword: term, page: next)
                    try Task.checkCancellation()
                    more = appendUsers(hits)
                }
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
    private(set) var users: [BiliSearchUser] = []
    private(set) var bestMatch: BiliSearchItem?
    private(set) var lyrics: [LyricsSearch.Match] = []
    @ObservationIgnored private var videoIDs: Set<String> = []
    @ObservationIgnored private var userIDs: Set<UInt64> = []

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

    private func appendUsers(_ hits: [BiliSearchUser]) -> Bool {
        let fresh = hits.filter { userIDs.insert($0.mid).inserted }
        users += fresh
        return !fresh.isEmpty
    }
}
