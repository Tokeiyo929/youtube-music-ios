import SwiftUI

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

enum VideoAction {
    case open, download
    case enqueue(next: Bool)
    case save(@MainActor ([DemoTrack]) -> Void)
}

/// Each page owns one pending navigation. Explicit queue and download
/// commands run independently of subsequent taps.
@MainActor
final class VideoLookup {
    private var request: Task<[BiliPage], Never>?

    func cancel() {
        request?.cancel()
        request = nil
    }

    func pages(for bvid: String, using player: MusicPlayerModel, action: VideoAction,
               cached: [BiliPage]? = nil) async -> [BiliPage]? {
        switch action {
        case .enqueue, .download:
            if let cached { return cached }
            return (try? await player.videoPages(bvid)) ?? []
        case .open, .save:
            cancel()
            if let cached {
                if case .open = action { player.beginPlaybackCommand() }
                return cached
            }
            let task = Task { (try? await player.videoPages(bvid)) ?? [] }
            request = task
            let command: Int?
            if case .open = action {
                command = player.beginPlaybackCommand { task.cancel() }
            } else {
                command = nil
            }
            let pages = await task.value
            let current = command.map { player.finishPlaybackLookup($0) } ?? true
            guard request == task else { return nil }
            request = nil
            return current && !task.isCancelled ? pages : nil
        }
    }

    func resolve(_ item: BiliSearchItem, using player: MusicPlayerModel, action: VideoAction,
                 fallbackCID: UInt64? = nil, showPages: ((PagesSheetData) -> Void)? = nil) async {
        guard let pages = await pages(for: item.bvid, using: player, action: action) else { return }
        await player.handleVideo(item, pages: pages, fallbackCID: fallbackCID, action: action, showPages: showPages)
    }
}

extension MusicPlayerModel {
    static func searchTrack(_ item: BiliSearchItem, cid: UInt64) -> DemoTrack {
        let sample = DemoTrack.bilibiliSample
        return DemoTrack(
            title: item.title,
            artist: item.author,
            artworkURL: item.pic ?? sample.artworkURL,
            lyrics: [],
            bilibiliURL: TrackLink.url(for: item.bvid),
            bvid: item.bvid,
            cid: cid,
            duration: Double(item.durationSeconds),
            version: "",
            lyricsTranslation: []
        )
    }

    func searchTrack(_ item: BiliSearchItem, cid: UInt64, page: Int?) -> DemoTrack {
        var track = libraryTrack(bvid: item.bvid, cid: cid) ?? Self.searchTrack(item, cid: cid)
        if let page, page > 0 { track.bilibiliURL = TrackLink.url(for: item.bvid, page: page) }
        return track
    }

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
            let client = BiliDirectClient.shared
            if let list = try? await client.pageList(bvid: bvid), !list.isEmpty {
                pages = list
            } else {
                try Task.checkCancellation()
                pages = try await client.view(bvid: bvid).pages
                guard !pages.isEmpty else { throw BiliDirectError.badPageListResponse }
            }
        }
        return MusicService.PlayingArchive(detail: nil, pages: pages).pages
    }

    /// Resolve a small batch at a time while preserving the folder's video and part order.
    func favoriteTracks(_ videos: [BiliFav.Video]) async -> [DemoTrack] {
        await withTaskGroup(of: (Int, [DemoTrack]).self) { group in
            var tracks = Array(repeating: [DemoTrack](), count: videos.count)
            for (index, video) in videos.enumerated() {
                if index >= 4, let (slot, rows) = await group.next() { tracks[slot] = rows }
                if Task.isCancelled { break }
                group.addTask { (index, await self.tracksForFavorite(video)) }
            }
            for await (slot, rows) in group { tracks[slot] = rows }
            return tracks.flatMap { $0 }
        }
    }

    private func tracksForFavorite(_ video: BiliFav.Video) async -> [DemoTrack] {
        let item = video.item
        if video.pageCount == 1, let cid = video.firstCID, cid != 0 {
            return [searchTrack(item, cid: cid, page: nil)]
        }
        guard let pages = try? await videoPages(item.bvid), let first = pages.first else { return [] }
        if pages.count == 1 { return [searchTrack(item, cid: first.cid, page: nil)] }
        return PagesSheetData(item: item, pages: pages).tracks(using: self)
    }

    func appendVideo(_ item: BiliSearchItem) async {
        let pages = (try? await videoPages(item.bvid)) ?? []
        await handleVideo(item, pages: pages, fallbackCID: nil, action: .enqueue(next: false))
    }

    func handleVideo(_ item: BiliSearchItem, pages: [BiliPage], fallbackCID: UInt64?,
                     action: VideoAction, link: SearchVideoLink? = nil,
                     showPages: ((PagesSheetData) -> Void)? = nil) async {
        guard !Task.isCancelled else { return }
        if pages.count > 1 {
            let sheet = PagesSheetData(item: item, pages: pages)
            switch action {
            case .open:
                if let page = link?.page, let index = pages.firstIndex(where: { $0.page == page }) {
                    await playTracks(sheet.tracks(using: self), startingAt: index,
                                    keepCurrentItem: true, origin: sheet.title, startAt: link?.startAt)
                } else if link == nil, let last = recentParts[item.bvid],
                          let index = pages.firstIndex(where: { $0.cid == last }) {
                    await playTracks(sheet.tracks(using: self), startingAt: index,
                                     keepCurrentItem: true, origin: sheet.title)
                } else if let showPages {
                    showPages(sheet)
                } else {
                    presentedSheet = .pages(sheet)
                }
            case .enqueue(let next):
                appendToQueue(sheet.tracks(using: self), next: next)
            case .save(let save):
                let parts = sheet.tracks(using: self)
                let selected = parts.first { $0.cid == recentParts[item.bvid] } ?? parts.first
                if let selected { save([selected]) }
            case .download:
                downloadTracks(sheet.tracks(using: self))
            }
            return
        }

        var resolved = pages.first?.cid ?? fallbackCID
        if resolved == nil, case .open = action {
            resolved = libraryTrack(bvid: item.bvid)?.cid ?? queue.first { $0.bvid == item.bvid }?.cid
        }
        guard let cid = resolved, cid != 0 else {
            showAppendToast("无法加载这首歌")
            return
        }
        await handleSong(item, cid: cid, action: action, link: link)
    }

    func handleSong(_ item: BiliSearchItem, cid: UInt64, page: Int? = nil,
                    action: VideoAction, link: SearchVideoLink? = nil) async {
        switch action {
        case .open:
            if track.bvid == item.bvid, track.cid == cid {
                if let link {
                    if let seconds = link.startAt { seek(to: seconds) }
                    if !isPlaying { toggleCurrentTrack() }
                } else {
                    toggleCurrentTrack()
                }
            } else {
                await playSearchResult(item, knownCID: cid, startAt: link?.startAt)
            }
        case .enqueue(let next):
            queueSearchResult(item, cid: cid, page: page, next: next)
        case .save(let save):
            save([searchTrack(item, cid: cid, page: page)])
        case .download:
            downloadTracks([searchTrack(item, cid: cid, page: page)])
        }
    }
}

struct PagesSheetData: Hashable {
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
        player.playlistTracks(entries).map { part in
            var row = part
            row.videoTitle = title
            return row
        }
    }
}

extension PagesSheetData {
    init(item: BiliSearchItem, pages: [BiliPage]) {
        self.init(bvid: item.bvid, title: item.title, author: item.author, pic: item.pic, pages: pages)
    }
}

struct VideoMenuActions: View {
    @Environment(PlaylistPicker.self) private var picker
    let item: BiliSearchItem
    let track: DemoTrack?
    let offersNext: Bool
    var isQueued = false
    let perform: (VideoAction) -> Void

    var body: some View {
        if offersNext {
            Button { perform(.enqueue(next: true)) } label: {
                Label("下一首播放", systemImage: "text.line.first.and.arrowtriangle.forward")
            }
        }
        Button {
            perform(.save { tracks in
                if tracks.count == 1, let song = tracks.first {
                    picker.present(.toggle(item: song))
                } else {
                    picker.present(.add(tracks, onFinish: {}))
                }
            })
        } label: {
            Label("加入歌单", systemImage: "music.note.list")
        }
        Button { perform(.enqueue(next: false)) } label: {
            Label(isQueued ? "已在队列" : "加入队列", systemImage: isQueued ? "checkmark" : "text.badge.plus")
        }
        .disabled(isQueued)
        TrackFeedbackActions(bvid: item.bvid, track: track, title: item.title)
        TrackDownloadButton(track: track) { perform(.download) }
        TrackLinkActions(url: track?.bilibiliURL ?? TrackLink.url(for: item.bvid))
    }
}
