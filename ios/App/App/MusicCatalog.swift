import Foundation

@MainActor final class MusicCatalog {
    static let playsEndpoint = URL(string: "https://myfood.tuqingyu.xyz/api/music/plays")!
    private let endpoint = URL(string: "https://myfood.tuqingyu.xyz/api/music/tracks")!
    static let playlistsBackupEndpoint = URL(string: "https://myfood.tuqingyu.xyz/api/music/playlists/backup")!
    func load(note: @escaping (String) -> Void = { _ in }) async -> [DemoTrack] {
        var request = URLRequest(url: endpoint)
        request.timeoutInterval = 8
        guard let (data, response) = try? await URLSession.shared.data(for: request) else {
            note("catalog transport failed")
            return []
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? -1
        guard status == 200 else {
            note("catalog http \(status)")
            return []
        }
        guard let payload = try? JSONDecoder().decode(MusicCatalogResponse.self, from: data) else {
            note("catalog decode failed, bytes=\(data.count)")
            return []
        }
        note("catalog loaded \(payload.items.count)")
        return payload.items.map { $0.demoTrack() }
    }

    /// Calls Bilibili's playurl API directly from the device: the API rejects
    /// datacenter IPs, so the worker cannot resolve media on the app's behalf.
    /// Progressive MP4 (platform=html5) is tried first because AVPlayer plays
    /// it far more reliably than fMP4 DASH segments; DASH stays as fallback.
    /// `note` reports each attempt's outcome so a failing build can be
    /// diagnosed straight from the screen.
    func resolveStream(bvid: String, cid: UInt64, preferredVideoID: Int? = nil, preferredAudioID: Int? = nil, note: @escaping (String) -> Void = { _ in }) async -> BilibiliStream? {
        // A remembered quality choice can only come from the DASH payload's
        // tier list (the progressive request always serves 720P), so a
        // preference flips the order to DASH-first with progressive as the
        // last-resort fallback.
        let progressiveFirst = preferredVideoID == nil
        if progressiveFirst,
           let html5 = BilibiliStreamResolver.html5RequestURL(bvid: bvid, cid: cid),
           let stream = await playurl(html5, note: note), stream.audioURL != nil {
            return stream
        }
        if let dash = BilibiliStreamResolver.requestURL(bvid: bvid, cid: cid),
           let stream = await playurl(dash, preferredVideoID: preferredVideoID, preferredAudioID: preferredAudioID, note: note) {
            return stream
        }
        if !progressiveFirst,
           let html5 = BilibiliStreamResolver.html5RequestURL(bvid: bvid, cid: cid),
           let stream = await playurl(html5, note: note), stream.audioURL != nil {
            return stream
        }
        return nil
    }

    private func playurl(_ url: URL, preferredVideoID: Int? = nil, preferredAudioID: Int? = nil, note: @escaping (String) -> Void) async -> BilibiliStream? {
        var request = URLRequest(url: url)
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
    /// archive is static per video, so one per-session cache avoids
    /// re-fetching on every replay.
    private var danmakuCache: [UInt64: [Danmaku]] = [:]
    func loadDanmaku(cid: UInt64, note: @escaping (String) -> Void = { _ in }) async -> [Danmaku] {
        if let cached = danmakuCache[cid] { return cached }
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
        danmakuCache[cid] = parsed
        note("danmaku http=\(status) count=\(parsed.count)")
        return parsed
    }

    /// feat 57 CC 字幕: delegates to the direct client's signed → unsigned
    /// double leg (YTM parity: captions ride the player report). An archive
    /// with no CC or any failure returns [] — silent emptiness is the
    /// legitimate state — while `note` keeps the distinction for diagnosis.
    func loadSubtitles(bvid: String, note: @escaping (String) -> Void = { _ in }) async -> [SubtitleCue] {
        do {
            let cues = try await BiliDirectClient.shared.subtitles(bvid: bvid, cid: 0)
            if cues.isEmpty {
                note("subtitles archive empty")
            } else {
                note("subtitles count=\(cues.count)")
            }
            return PlaybackState.sanitizedSubtitles(cues)
        } catch {
            note("subtitles failed \(String(describing: error))")
            return []
        }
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
        var request = URLRequest(url: MusicCatalog.playlistsBackupEndpoint)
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
        var request = URLRequest(url: MusicCatalog.playlistsBackupEndpoint)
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
