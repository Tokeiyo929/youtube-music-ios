import Foundation

/// Track model, the sample queue entry, and the remote catalog payload.
/// Kept in its own Foundation-only file so the swiftc core test layer can
/// compile and exercise the decoding logic (see tests/CorePlaybackTests.swift).
struct DemoTrack {
    let title: String
    let artist: String
    let album: String
    let artworkURL: URL
    let audioURL: URL
    let videoURL: URL
    let lyrics: [LyricLine]
    let bilibiliURL: URL
    let bvid: String
    let cid: UInt64
    let duration: Double
    /// Server-side mirror of the play tally (POST /api/music/plays); the
    /// displayed count prefers the local tally and falls back to this when
    /// this device has never played the track.
    let playCount: Int

    /// Queue search (mirrors YouTube Music's magnifier in the Up Next
    /// sheet): an empty or whitespace query matches every track, otherwise
    /// the query must appear in the title or the artist, case- and
    /// diacritic-insensitively. Kept here so the core test layer can pin
    /// the matching rules.
    func matches(_ query: String) -> Bool {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return true }
        return title.localizedCaseInsensitiveContains(trimmed)
            || artist.localizedCaseInsensitiveContains(trimmed)
    }

    static let bilibiliSample = DemoTrack(
        title: "金玉良缘 DJ 降调版",
        artist: "守家老锤石",
        album: "国风大慢摇",
        artworkURL: URL(string: "https://images.unsplash.com/photo-1519608487953-e999c86e7455?w=1200&q=80")!,
        audioURL: URL(string: "https://www.soundhelix.com/examples/mp3/SoundHelix-Song-1.mp3")!,
        videoURL: URL(string: "https://www.bilibili.com/video/BV1d6Et6WE8E")!,
        lyrics: [
            LyricLine(time: "0:00", text: "就算是天定的良缘"),
            LyricLine(time: "0:08", text: "也会有辛苦"),
            LyricLine(time: "0:16", text: "和错"),
            LyricLine(time: "0:24", text: "都不必太在乎"),
            LyricLine(time: "0:32", text: "为爱退让并不是输"),
            LyricLine(time: "0:40", text: "抓紧你的手走过"),
            LyricLine(time: "0:48", text: "我的朝朝暮暮")
        ],
        bilibiliURL: URL(string: "https://www.bilibili.com/video/BV1d6Et6WE8E")!,
        bvid: "BV1d6Et6WE8E",
        cid: 38935396652,
        duration: 181,
        playCount: 0
    )
}

struct MusicCatalogResponse: Decodable { let items: [RemoteTrack] }
struct RemoteTrack: Decodable {
    private enum Keys: String, CodingKey { case title, artist, album, bilibili_url, bvid, cover_url, audio_url, video_url, lyrics_url, subtitle_url, lyrics_text, duration_seconds, cid, play_count }
    let title: String; let artist: String; let album: String; let bilibili_url: String; let bvid: String; let cover_url: String; let audio_url: String; let video_url: String; let lyrics_url: String; let subtitle_url: String; let lyrics_text: String; let duration_seconds: Int?; let cid: UInt64?; let play_count: Int

    /// The worker serializes Postgres int8 columns (id, cid, …) as JSON
    /// strings — strict decoding of `cid: UInt64` failed the whole payload
    /// and every catalog load silently fell back to the sample. Accept the
    /// value as either a number or a numeric string so one column's
    /// representation can't sink the fetch again.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        artist = try c.decodeIfPresent(String.self, forKey: .artist) ?? ""
        album = try c.decodeIfPresent(String.self, forKey: .album) ?? ""
        bilibili_url = try c.decodeIfPresent(String.self, forKey: .bilibili_url) ?? ""
        bvid = try c.decodeIfPresent(String.self, forKey: .bvid) ?? ""
        cover_url = try c.decodeIfPresent(String.self, forKey: .cover_url) ?? ""
        audio_url = try c.decodeIfPresent(String.self, forKey: .audio_url) ?? ""
        video_url = try c.decodeIfPresent(String.self, forKey: .video_url) ?? ""
        lyrics_url = try c.decodeIfPresent(String.self, forKey: .lyrics_url) ?? ""
        subtitle_url = try c.decodeIfPresent(String.self, forKey: .subtitle_url) ?? ""
        lyrics_text = try c.decodeIfPresent(String.self, forKey: .lyrics_text) ?? ""
        cid = Self.number(c, .cid)
        duration_seconds = Self.number(c, .duration_seconds)
        // INTEGER (not int8) so Supabase sends a JSON number, but accept the
        // string spelling too for symmetry with cid; absent = zero plays.
        play_count = Self.number(c, .play_count) ?? 0
    }

    private static func number<T: FixedWidthInteger & Decodable>(_ c: KeyedDecodingContainer<Keys>, _ key: Keys) -> T? {
        if let text = try? c.decodeIfPresent(String.self, forKey: key), let value = T(text) { return value }
        return try? c.decodeIfPresent(T.self, forKey: key)
    }

    func demoTrack() -> DemoTrack {
        let base = DemoTrack.bilibiliSample
        // Sorted so display order matches PlaybackState's index lookup even
        // when the file lists lines out of order. No sample substitution: an
        // unparsable payload shows nothing rather than another song's lyrics.
        let lines = lyrics_text
            .split(separator: "\n")
            .flatMap { LyricLine.parse($0) }
            .sorted { $0.seconds < $1.seconds }
        return DemoTrack(title: title.isEmpty ? base.title : title, artist: artist.isEmpty ? base.artist : artist, album: album.isEmpty ? base.album : album, artworkURL: URL(string: cover_url) ?? base.artworkURL, audioURL: URL(string: audio_url) ?? base.audioURL, videoURL: URL(string: video_url) ?? base.videoURL, lyrics: lines, bilibiliURL: URL(string: bilibili_url) ?? base.bilibiliURL, bvid: bvid, cid: cid ?? base.cid, duration: Double(duration_seconds ?? Int(base.duration)), playCount: play_count)
    }
}

/// Local playback tally: every on-device play of a track bumps its count in
/// UserDefaults, so the number survives relaunches and works with no network.
/// This is the user's own listening count, unrelated to bilibili's view
/// count; the server copy (POST /api/music/plays) mirrors it for cross-device
/// visibility. Kept here so the Foundation-only core test layer can exercise
/// it with an isolated defaults suite.
enum LocalPlayCounter {
    static let storageKey = "local_play_counts"

    static func count(for bvid: String, defaults: UserDefaults = .standard) -> Int {
        counts(defaults: defaults)[bvid] ?? 0
    }

    @discardableResult
    static func increment(bvid: String, defaults: UserDefaults = .standard) -> Int {
        var tally = counts(defaults: defaults)
        tally[bvid, default: 0] += 1
        defaults.set(tally, forKey: storageKey)
        return tally[bvid]!
    }

    /// Reads the whole tally defensively: entries written outside this type
    /// (or an older app version) must not sink unrelated keys.
    static func counts(defaults: UserDefaults = .standard) -> [String: Int] {
        let raw = defaults.object(forKey: storageKey) as? [String: Any] ?? [:]
        var tally: [String: Int] = [:]
        for (bvid, value) in raw {
            if let n = value as? Int { tally[bvid] = n }
            else if let n = value as? NSNumber { tally[bvid] = n.intValue }
        }
        return tally
    }
}

/// Local like set: YouTube Music's thumb toggles on and stays liked across
/// launches, stored as a bvid array in UserDefaults — the device-side mirror
/// of a playlist/likes service this client doesn't have yet. Kept here so
/// the Foundation-only core test layer can exercise it with an isolated
/// defaults suite, exactly like LocalPlayCounter.
enum LocalLikeStore {
    static let storageKey = "local_liked_bvids"

    static func isLiked(_ bvid: String, defaults: UserDefaults = .standard) -> Bool {
        liked(defaults: defaults).contains(bvid)
    }

    /// Flips the like and reports the new state. Entries written outside
    /// this type must not sink the rest, so the read is defensive too.
    @discardableResult
    static func toggle(_ bvid: String, defaults: UserDefaults = .standard) -> Bool {
        var set = liked(defaults: defaults)
        if set.contains(bvid) { set.remove(bvid) } else { set.insert(bvid) }
        defaults.set(Array(set), forKey: storageKey)
        return set.contains(bvid)
    }

    static func liked(defaults: UserDefaults = .standard) -> Set<String> {
        Set(defaults.stringArray(forKey: storageKey) ?? [])
    }
}
