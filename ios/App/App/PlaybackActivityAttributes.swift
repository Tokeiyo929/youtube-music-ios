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
        /// Sampled playback clock: the Lock Screen's timer-driven progress
        /// bar advances from (rateStart - elapsed) at `rate`, so the app
        /// only pushes an update on play/pause/seek/track change — never
        /// on the 0.5 s UI tick.
        let rateStart: Date
        let elapsed: TimeInterval
        let rate: Double
        let duration: TimeInterval
    }
}
