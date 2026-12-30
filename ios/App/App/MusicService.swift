import Foundation
import AVFoundation

@MainActor final class MusicService {
    private let proxy = StreamProxyServer()
    #if DEBUG
    var fixtureSource: (@MainActor (DemoTrack) async -> PlaybackSource?)?
    #endif

    func cancelMediaRequests() { proxy.cancelMediaRequests() }

    func resolveStream(bvid: String, cid: UInt64, preferredVideoID: Int? = nil, preferredAudioID: Int? = nil,
                       audioOnly: Bool = false, replacingMuxed: Bool? = nil, recoverFor track: DemoTrack? = nil,
                       note: @escaping (String) -> Void = { _ in }) async -> BilibiliStream? {
        let defaultMP4 = !audioOnly && preferredVideoID == nil && preferredAudioID == nil
        return await BiliDirectClient.shared.playbackStream(
            bvid: bvid, cid: cid, video: !audioOnly, videoQuality: preferredVideoID, audioQuality: preferredAudioID,
            progressiveFirst: replacingMuxed.map { !$0 } ?? defaultMP4, recoverFor: track, note: note)
    }

    func subtitleEntries(for media: DemoTrack.MediaID) async throws -> [BiliDirectClient.SubtitleEntry] {
        try await BiliDirectClient.shared.subtitleEntries(bvid: media.bvid, cid: media.cid)
    }

    func subtitleCues(at url: String) async throws -> [SubtitleCue] {
        let cues = try await BiliDirectClient.shared.subtitleBody(urlString: url)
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

    /// DASH needs separate audio and video tracks only in video mode.
    func preparePlayback(for track: DemoTrack, video: Bool, videoQuality: Int?,
                         audioQuality: Int?, replacingMuxed: Bool?, canRepairCID: Bool,
                         note: @escaping (String) -> Void) async -> PlaybackSource? {
        guard !Task.isCancelled else { return nil }
        #if DEBUG
        if let fixtureSource { return await fixtureSource(track) }
        #endif
        await proxy.start()
        guard !Task.isCancelled,
              let stream = await resolveStream(bvid: track.bvid, cid: track.cid,
                                               preferredVideoID: videoQuality, preferredAudioID: audioQuality,
                                               audioOnly: !video, replacingMuxed: replacingMuxed,
                                               recoverFor: canRepairCID ? track : nil, note: note),
              !Task.isCancelled else { return nil }

        if stream.isMuxed { return progressiveSource(stream) }
        if !video, let primary = stream.audioURL {
            // Mount immediately so the player's buffering deadline also covers track discovery.
            return PlaybackSource(item: mediaItem(for: primary, dashAudio: true), stream: stream, backups: stream.audioBackups)
        }
        if let item = await makeVideoItem(from: stream) {
            return PlaybackSource(item: item, stream: stream, backups: [])
        }
        let alreadyTriedMP4 = replacingMuxed.map { !$0 } ?? (videoQuality == nil && audioQuality == nil)
        guard !alreadyTriedMP4, !Task.isCancelled,
              var fallback = await BiliDirectClient.shared.playbackStream(
                  bvid: track.bvid, cid: stream.correctedCID ?? track.cid, video: true,
                  videoQuality: nil, audioQuality: nil,
                  progressiveFirst: true, progressiveOnly: true, note: note),
              !Task.isCancelled else { return nil }
        fallback.correctedCID = stream.correctedCID
        fallback.videoTiers = stream.videoTiers
        fallback.audioTiers = stream.audioTiers
        return progressiveSource(fallback)
    }

    /// A manual switch gives MP4 and DASH separate time budgets. Reuse
    /// the audio response's video URLs when it already has the desired tier.
    func videoCandidate(for track: DemoTrack, progressive: Bool, existing: BilibiliStream?,
                        videoQuality: Int?, audioQuality: Int?) async -> PlaybackSource? {
        await proxy.start()
        guard !Task.isCancelled else { return nil }
        if progressive {
            guard let mp4 = await BiliDirectClient.shared.playbackStream(
                bvid: track.bvid, cid: track.cid, video: true, videoQuality: nil, audioQuality: nil,
                progressiveFirst: true, progressiveOnly: true, note: { _ in }),
                  !Task.isCancelled else { return nil }
            return progressiveSource(mp4)
        }
        let stream: BilibiliStream
        if let existing, !existing.isMuxed, existing.videoURL != nil,
           videoQuality == nil || videoQuality == existing.qualityID,
           audioQuality == nil || audioQuality == existing.audioQualityID {
            stream = existing
        } else {
            guard let resolved = await resolveStream(bvid: track.bvid, cid: track.cid,
                preferredVideoID: videoQuality, preferredAudioID: audioQuality, replacingMuxed: true),
                  !Task.isCancelled else { return nil }
            stream = resolved
        }
        if stream.isMuxed { return progressiveSource(stream) }
        guard let item = await makeVideoItem(from: stream) else { return nil }
        return PlaybackSource(item: item, stream: stream, backups: [])
    }

    private func progressiveSource(_ stream: BilibiliStream) -> PlaybackSource? {
        guard let url = stream.videoURL, stream.isMuxed else { return nil }
        return PlaybackSource(item: mediaItem(for: url), stream: stream,
                              backups: stream.videoBackups.filter { $0 != url })
    }

    func mediaItem(for remote: URL, dashAudio: Bool = false) -> AVPlayerItem {
        AVPlayerItem(asset: mediaAsset(for: remote, dashAudio: dashAudio))
    }

    private func mediaAsset(for remote: URL, dashAudio: Bool = false) -> AVURLAsset {
        if remote.isFileURL { return AVURLAsset(url: remote) }
        if let local = proxy.proxyURL(for: remote, dashAudio: dashAudio) { return AVURLAsset(url: local) }
        let options: [String: Any] = ["AVURLAssetHTTPHeaderFieldsKey": StreamProxyServer.injectedHeaders]
        return AVURLAsset(url: remote, options: options)
    }

    private func loadTrack(_ type: AVMediaType, urls: [URL]) async -> (AVURLAsset, AVAssetTrack)? {
        for url in urls {
            guard !Task.isCancelled else { return nil }
            let asset = mediaAsset(for: url, dashAudio: type == .audio)
            let track = await withTaskCancellationHandler {
                try? await asset.loadTracks(withMediaType: type).first
            } onCancel: {
                asset.cancelLoading()
            }
            if let track { return (asset, track) }
        }
        return nil
    }

    func makeVideoItem(from stream: BilibiliStream) async -> AVPlayerItem? {
        guard let video = stream.videoURL else { return nil }
        guard let audio = stream.audioURL else { return nil }
        do {
            async let videoTrack = loadTrack(.video, urls: [video] + stream.videoBackups)
            async let audioTrack = loadTrack(.audio, urls: [audio] + stream.audioBackups)
            guard let (videoAsset, picture) = await videoTrack, let (audioAsset, sound) = await audioTrack,
                  !Task.isCancelled else { return nil }
            defer { withExtendedLifetime((videoAsset, audioAsset)) {} }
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
