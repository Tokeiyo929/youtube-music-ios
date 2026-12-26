import Foundation

/// One song per video. Keep the individual parts for offline playback and old playlists.
struct MusicLibrary {
    private(set) var parts: [DemoTrack] = []
    private(set) var songs: [DemoTrack] = []
    private var partIndex: [DemoTrack.MediaID: Int] = [:]
    private var songIndex: [String: Int] = [:]
    private var firstPart: [String: Int] = [:]

    func index(of bvid: String) -> Int? { songIndex[bvid] }

    func track(_ bvid: String, cid: UInt64? = nil) -> DemoTrack? {
        if let cid {
            return partIndex[.init(bvid: bvid, cid: cid)].map { parts[$0] }
        }
        return songIndex[bvid].map { songs[$0] }
    }

    @discardableResult
    mutating func remember(_ rows: [DemoTrack], recent: [String: UInt64]) -> Bool {
        var changed = Set<String>()
        for var row in rows {
            row.continuesVideo = nil
            if let index = partIndex[row.mediaID] {
                if parts[index].bilibiliURL != row.bilibiliURL, TrackLink.page(in: row.bilibiliURL) != nil {
                    parts[index].bilibiliURL = row.bilibiliURL
                    changed.insert(row.bvid)
                }
                if let title = row.videoTitle, parts[index].videoTitle != title {
                    parts[index].videoTitle = title
                    changed.insert(row.bvid)
                }
                continue
            }
            if songIndex[row.bvid] == nil {
                songIndex[row.bvid] = songs.count
                songs.append(row)
                firstPart[row.bvid] = parts.count
            } else if let first = firstPart[row.bvid], !parts[first].hasPlaybackSource && row.hasPlaybackSource {
                firstPart[row.bvid] = parts.count
            }
            partIndex[row.mediaID] = parts.count
            parts.append(row)
            changed.insert(row.bvid)
        }
        for id in changed { prefer(recent[id], for: id) }
        return !changed.isEmpty
    }

    mutating func prefer(_ cid: UInt64?, for bvid: String) {
        guard let index = songIndex[bvid], let first = firstPart[bvid] else { return }
        let part = cid.flatMap { track(bvid, cid: $0) } ?? parts[first]
        songs[index] = part.asVideo
    }

    func downloadedSong(_ bvid: String, cached: Set<UInt64>) -> DemoTrack? {
        if let song = track(bvid), cached.contains(song.cid) { return song }
        for cid in cached.sorted() {
            if let part = track(bvid, cid: cid) { return part.asVideo }
        }
        return nil
    }

    func nextPart(after track: DemoTrack) -> DemoTrack? {
        guard let page = TrackLink.page(in: track.bilibiliURL), page < Int.max else { return nil }
        return parts.first { $0.bvid == track.bvid && TrackLink.page(in: $0.bilibiliURL) == page + 1 }
    }
}

extension DemoTrack {
    /// A video row follows its remaining parts. Explicit part queues retain their exact order.
    var asVideo: DemoTrack {
        var row = self
        row.continuesVideo = true
        if let name = videoTitle, !name.isEmpty { row.title = name }
        return row
    }
}

/// Keep a displayed mix intact until the user refreshes it. A video may
/// arrive from several sources or parts, but gets one position per mix.
enum HomeMix {
    static func tracks(personal: [DemoTrack], discoveries: [DemoTrack],
                       fallback: [DemoTrack], limit: Int) -> [DemoTrack] {
        guard limit > 0 else { return [] }
        var seen = Set<String>()
        var result: [DemoTrack] = []
        func add(_ track: DemoTrack) {
            guard track.hasPlaybackSource, !track.bvid.isEmpty,
                  seen.insert(track.bvid).inserted else { return }
            result.append(track.asVideo)
        }
        var fresh = discoveries.makeIterator()
        for (i, track) in personal.enumerated() {
            add(track)
            if i % 2 == 1, let song = fresh.next() { add(song) }
            if result.count >= limit { break }
        }
        while result.count < limit, let song = fresh.next() { add(song) }
        for track in fallback {
            if result.count >= limit { break }
            add(track)
        }
        return Array(result.prefix(limit))
    }
}
