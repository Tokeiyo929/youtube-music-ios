import Foundation

@MainActor final class MusicService {
    private let playsEndpoint = URL(string: "https://myfood.tuqingyu.xyz/api/music/device-plays")!
    private let playlistsBackupEndpoint = URL(string: "https://myfood.tuqingyu.xyz/api/music/playlists/backup")!

    func syncPlayCounts(_ counts: [(key: String, value: Int)], token: String) async -> Bool {
        struct Count: Encodable {
            let video_id: String
            let play_count: Int
        }

        let items = counts.map { Count(video_id: $0.key, play_count: $0.value) }
        var request = URLRequest(url: playsEndpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 8
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(token, forHTTPHeaderField: "x-backup-token")
        guard let body = try? JSONEncoder().encode(["items": items]) else { return false }
        request.httpBody = body
        guard let (_, response) = try? await URLSession.shared.data(for: request) else { return false }
        return (response as? HTTPURLResponse)?.statusCode == 200
    }

    /// Fetches the worker's cross-device max-merged play tally (the pull
    /// leg the upload POST never had). nil on any transport/status/decode
    /// problem — the caller treats that as "nothing to merge", never as
    /// "the server says zero".
    func fetchPlayCounts(token: String, note: @escaping (String) -> Void = { _ in }) async -> [String: Int]? {
        var request = URLRequest(url: playsEndpoint)
        request.timeoutInterval = 8
        request.setValue(token, forHTTPHeaderField: "x-backup-token")
        guard let (data, response) = try? await URLSession.shared.data(for: request) else {
            note("play counts pull transport failed")
            return nil
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? -1
        guard status == 200, let counts = LocalPlayCounter.remoteCounts(from: data) else {
            note("play counts pull http=\(status) bytes=\(data.count)")
            return nil
        }
        note("play counts pulled rows=\(counts.count)")
        return counts
    }

    /// Prefer one muxed file in Video mode and the audio rendition in Song mode.
    func resolveStream(bvid: String, cid: UInt64, preferredVideoID: Int? = nil, preferredAudioID: Int? = nil,
                       audioOnly: Bool = false, note: @escaping (String) -> Void = { _ in }) async -> BilibiliStream? {
        let progressiveFirst = !audioOnly && preferredVideoID == nil
        if progressiveFirst, let stream = await resolveProgressive(bvid: bvid, cid: cid, note: note) {
            return stream
        }
        guard !Task.isCancelled else { return nil }
        if let dash = BilibiliStreamResolver.requestURL(bvid: bvid, cid: cid),
           let stream = await playurl(dash, preferredVideoID: preferredVideoID, preferredAudioID: preferredAudioID, note: note),
           stream.audioURL != nil, audioOnly || stream.videoURL != nil {
            return stream
        }
        guard !progressiveFirst, !Task.isCancelled else { return nil }
        return await resolveProgressive(bvid: bvid, cid: cid, note: note)
    }

    func resolveProgressive(bvid: String, cid: UInt64, note: @escaping (String) -> Void) async -> BilibiliStream? {
        guard let url = BilibiliStreamResolver.html5RequestURL(bvid: bvid, cid: cid),
              let stream = await playurl(url, note: note), stream.isMuxed else { return nil }
        return stream
    }

    private func playurl(_ url: URL, preferredVideoID: Int? = nil, preferredAudioID: Int? = nil, note: @escaping (String) -> Void) async -> BilibiliStream? {
        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        request.setValue("youtube-music-ios/1.0", forHTTPHeaderField: "User-Agent")
        request.setValue("https://www.bilibili.com/", forHTTPHeaderField: "Referer")
        guard let (data, response) = try? await URLSession.shared.data(for: request) else {
            note("playurl transport failed: \(url.query?.suffix(60) ?? "")")
            return nil
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 200, let stream = BilibiliStreamResolver.resolve(data, preferredVideoID: preferredVideoID, preferredAudioID: preferredAudioID) {
            note("playurl http=200 code=0 bytes=\(data.count)")
            return stream
        }
        let code = (try? JSONSerialization.jsonObject(with: data))
            .flatMap { ($0 as? [String: Any])?["code"] as? Int }
        note("playurl http=\(status) code=\(code.map(String.init) ?? "?") bytes=\(data.count)")
        return nil
    }

    /// Bilibili's danmaku archive for one cid. The list.so body arrives
    /// deflate-compressed with a declared Content-Encoding, so URLSession
    /// inflates it transparently and the parser only ever sees plain XML.
    /// Same failure doctrine as load: any transport/parse problem returns
    /// [] (an archive with zero comments is a legitimate result too) while
    /// `note` keeps the distinction on screen for diagnosis. A comment
    /// archive is static per video, so caching the last archive avoids
    /// re-fetching on every replay.
    private var danmakuCache: (cid: UInt64, comments: [Danmaku])?
    func loadDanmaku(cid: UInt64, note: @escaping (String) -> Void = { _ in }) async -> [Danmaku] {
        if let cached = danmakuCache, cached.cid == cid { return cached.comments }
        var components = URLComponents(string: "https://api.bilibili.com/x/v1/dm/list.so")
        components?.queryItems = [URLQueryItem(name: "oid", value: String(cid))]
        guard let url = components?.url else { return [] }
        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        request.setValue("youtube-music-ios/1.0", forHTTPHeaderField: "User-Agent")
        request.setValue("https://www.bilibili.com/", forHTTPHeaderField: "Referer")
        guard let (data, response) = try? await URLSession.shared.data(for: request) else {
            note("danmaku transport failed")
            return []
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else { return [] }
        let parsed = DanmakuParser.parse(data)
        danmakuCache = (cid, parsed)
        note("danmaku http=\(status) count=\(parsed.count)")
        return parsed
    }

    func loadSubtitles(bvid: String, cid: UInt64) async throws -> [SubtitleCue] {
        let cues = try await BiliDirectClient.shared.subtitles(bvid: bvid, cid: cid)
        return PlaybackState.sanitizedSubtitles(cues)
    }

    struct PlayingArchive {
        let detail: BiliVideoDetail?
        let pages: [BiliPage]

        init(detail: BiliVideoDetail?, pages: [BiliPage]) {
            self.detail = detail
            var seen = Set<UInt64>()
            self.pages = pages.sorted { $0.page < $1.page }.filter { seen.insert($0.cid).inserted }
        }
    }

    func loadPlayingArchive(for track: DemoTrack) async -> PlayingArchive? {
        let client = BiliDirectClient.shared
        if let detail = try? await client.view(bvid: track.bvid) {
            if !detail.pages.isEmpty { return PlayingArchive(detail: detail, pages: detail.pages) }
            guard !Task.isCancelled else { return nil }
            let pages = (try? await client.pageList(bvid: track.bvid)) ?? []
            return PlayingArchive(detail: detail, pages: pages)
        }
        guard !Task.isCancelled else { return nil }

        async let stats = try? client.archiveStat(bvid: track.bvid)
        async let pages = try? client.pageList(bvid: track.bvid)
        let (counts, pageList) = await (stats, pages)
        let detail = counts.map {
            BiliVideoDetail(title: track.title, pic: track.artworkURL, ownerName: track.artist,
                            view: $0.view, like: $0.like, reply: $0.reply)
        }
        guard detail != nil || pageList?.isEmpty == false else { return nil }
        return PlayingArchive(detail: detail, pages: pageList ?? [])
    }

    /// Uploads one backup text to the worker's playlist backup route (the
    /// token rides the x-backup-token header, the payload as JSON body).
    /// Same failure doctrine as load: nil on any transport/status/decode
    /// problem with `note` carrying the distinction for the screen.
    func uploadBackup(token: String, payload: String, note: @escaping (String) -> Void = { _ in }) async -> PlaylistCloudBackup.UploadResult? {
        guard let body = PlaylistCloudBackup.uploadBody(payload: payload) else {
            note("backup upload body failed")
            return nil
        }
        var request = URLRequest(url: playlistsBackupEndpoint)
        request.timeoutInterval = 8
        request.httpMethod = "POST"
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(token, forHTTPHeaderField: "x-backup-token")
        guard let (data, response) = try? await URLSession.shared.data(for: request) else {
            note("backup upload transport failed")
            return nil
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? -1
        guard status == 200, let result = PlaylistCloudBackup.uploadResult(from: data) else {
            note("backup upload http=\(status) bytes=\(data.count)")
            return nil
        }
        note("backup uploaded lists=\(result.lists) tracks=\(result.tracks)")
        return result
    }

    /// Fetches the stored backup text. notFound is the worker's 404 — the
    /// token has no cloud copy yet, a legitimate first-run state the UI
    /// words differently from a transport failure.
    enum BackupRestoreOutcome {
        case stored(PlaylistCloudBackup.StoredBackup)
        case notFound
        case failed
    }

    func restoreBackup(token: String, note: @escaping (String) -> Void = { _ in }) async -> BackupRestoreOutcome {
        var request = URLRequest(url: playlistsBackupEndpoint)
        request.timeoutInterval = 8
        request.setValue(token, forHTTPHeaderField: "x-backup-token")
        guard let (data, response) = try? await URLSession.shared.data(for: request) else {
            note("backup restore transport failed")
            return .failed
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? -1
        if status == 404 {
            note("backup restore: 云端还没有备份")
            return .notFound
        }
        guard status == 200, let stored = PlaylistCloudBackup.storedBackup(from: data) else {
            note("backup restore http=\(status)")
            return .failed
        }
        note("backup restore http=200 bytes=\(data.count)")
        return .stored(stored)
    }
}
