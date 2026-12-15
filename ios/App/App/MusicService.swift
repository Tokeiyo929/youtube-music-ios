import Foundation
import AVFoundation

@MainActor final class MusicService {
    private let playsEndpoint = URL(string: "https://myfood.tuqingyu.xyz/api/music/device-plays")!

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
        let progressiveFirst = !audioOnly && preferredVideoID == nil && preferredAudioID == nil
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

}

extension MusicService {
    struct PlaybackSource {
        let item: AVPlayerItem
        let stream: BilibiliStream
        let backups: [URL]
    }

    /// Only prepare the requested mode. DASH video already contains its own
    /// audio track, so probing a second audio player first delays video startup.
    func preparePlayback(for track: DemoTrack, video: Bool, videoQuality: Int?,
                         audioQuality: Int?, note: @escaping (String) -> Void) async -> PlaybackSource? {
        guard !Task.isCancelled else { return nil }
        await StreamProxyServer.shared.start()
        guard !Task.isCancelled,
              let stream = await resolveStream(bvid: track.bvid, cid: track.cid,
                                               preferredVideoID: videoQuality, preferredAudioID: audioQuality,
                                               audioOnly: !video, note: note),
              !Task.isCancelled else { return nil }

        if stream.isMuxed { return progressiveSource(stream) }
        if video {
            if let item = await makeVideoItem(from: stream) {
                return PlaybackSource(item: item, stream: stream, backups: [])
            }
        } else if let primary = stream.audioURL {
            let candidates = [primary] + stream.audioBackups.filter { $0 != primary }
            for (index, url) in candidates.enumerated() {
                guard !Task.isCancelled else { return nil }
                if let item = await makeAudioItem(for: url) {
                    return PlaybackSource(item: item, stream: stream, backups: Array(candidates.dropFirst(index + 1)))
                }
            }
        }
        // With default video settings resolveStream already attempted MP4.
        guard !video || videoQuality != nil || audioQuality != nil, !Task.isCancelled,
              var fallback = await resolveProgressive(bvid: track.bvid, cid: track.cid, note: note),
              !Task.isCancelled else { return nil }
        fallback.videoTiers = stream.videoTiers
        fallback.audioTiers = stream.audioTiers
        return progressiveSource(fallback)
    }

    private func progressiveSource(_ stream: BilibiliStream) -> PlaybackSource? {
        guard let url = stream.videoURL, stream.isMuxed else { return nil }
        return PlaybackSource(item: mediaItem(for: url), stream: stream,
                              backups: stream.videoBackups.filter { $0 != url })
    }

    func mediaItem(for remote: URL) -> AVPlayerItem {
        AVPlayerItem(asset: mediaAsset(for: remote))
    }

    private func mediaAsset(for remote: URL) -> AVURLAsset {
        if let local = StreamProxyServer.shared.proxyURL(for: remote) { return AVURLAsset(url: local) }
        let options: [String: Any] = ["AVURLAssetHTTPHeaderFieldsKey": StreamProxyServer.injectedHeaders]
        return AVURLAsset(url: remote, options: options)
    }

    private func makeAudioItem(for remote: URL) async -> AVPlayerItem? {
        let asset = mediaAsset(for: remote)
        do {
            let tracks = try await asset.loadTracks(withMediaType: .audio)
            guard !tracks.isEmpty else { return nil }
            return AVPlayerItem(asset: asset)
        } catch {
            return nil
        }
    }

    private func makeVideoItem(from stream: BilibiliStream) async -> AVPlayerItem? {
        guard let video = stream.videoURL else { return nil }
        guard let audio = stream.audioURL else { return nil }
        let videoAsset = mediaAsset(for: video)
        let audioAsset = mediaAsset(for: audio)
        do {
            async let videoTracks = videoAsset.loadTracks(withMediaType: .video)
            async let audioTracks = audioAsset.loadTracks(withMediaType: .audio)
            guard let picture = try await videoTracks.first, let sound = try await audioTracks.first,
                  !Task.isCancelled else { return nil }
            let composition = AVMutableComposition()
            guard let pictureTrack = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid),
                  let soundTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else { return nil }
            let pictureRange = try await picture.load(.timeRange)
            let soundRange = try await sound.load(.timeRange)
            try pictureTrack.insertTimeRange(pictureRange, of: picture, at: .zero)
            try soundTrack.insertTimeRange(soundRange, of: sound, at: .zero)
            pictureTrack.preferredTransform = try await picture.load(.preferredTransform)
            return AVPlayerItem(asset: composition)
        } catch {
            return nil
        }
    }
}
