import Foundation
import ActivityKit

/// Live Activity payload crossing the app ⇄ widget-extension process
/// boundary: the app starts/updates it from MusicPlayerModel, the widget
/// extension renders it on the Lock Screen and Dynamic Island. One file in
/// both targets so the Swift types match exactly.
struct PlaybackActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        let title: String
        let artist: String
        let artworkURL: URL?
        let isVideo: Bool
        /// The clock stops while buffering, but the action is still Pause.
        let isPlaying: Bool
        let canSkipForward: Bool
        let rateStart: Date
        let elapsed: TimeInterval
        let rate: Double
        let duration: TimeInterval
        /// feat 180 锁屏歌词: the current lyric line, or nil when the
        /// toggle is off, the track has no lyrics, or the line is blank.
        /// `decodeIfPresent` keeps a card started by the previous build
        /// decodable until the app's first update rewrites it.
        let lyricLine: String?

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            title = try c.decode(String.self, forKey: .title)
            artist = try c.decode(String.self, forKey: .artist)
            artworkURL = try c.decodeIfPresent(URL.self, forKey: .artworkURL)
            isVideo = try c.decode(Bool.self, forKey: .isVideo)
            rateStart = try c.decode(Date.self, forKey: .rateStart)
            elapsed = try c.decode(TimeInterval.self, forKey: .elapsed)
            let decodedRate = try c.decode(Double.self, forKey: .rate)
            rate = decodedRate
            isPlaying = try c.decodeIfPresent(Bool.self, forKey: .isPlaying) ?? (decodedRate > 0)
            canSkipForward = try c.decodeIfPresent(Bool.self, forKey: .canSkipForward) ?? true
            duration = try c.decode(TimeInterval.self, forKey: .duration)
            lyricLine = try c.decodeIfPresent(String.self, forKey: .lyricLine)
        }
    }
}

extension PlaybackActivityAttributes.ContentState {
    init(title: String, artist: String, artworkURL: URL?, isVideo: Bool,
         rateStart: Date, elapsed: TimeInterval, rate: Double, duration: TimeInterval,
         isPlaying: Bool, canSkipForward: Bool, lyricLine: String?) {
        self.title = title
        self.artist = artist
        self.artworkURL = artworkURL
        self.isVideo = isVideo
        self.rateStart = rateStart
        self.elapsed = elapsed
        self.rate = rate
        self.isPlaying = isPlaying
        self.canSkipForward = canSkipForward
        self.duration = duration
        self.lyricLine = lyricLine
    }
}
