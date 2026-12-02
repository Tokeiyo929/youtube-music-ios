import Foundation

/// Repeat mode mirrors Apple Music's cycle: off → all → one.
enum RepeatMode { case off, all, one }

struct PlaybackState {
    private(set) var progress: Double = 0
    private(set) var lyricIndex = 0
    private(set) var isPlaying = false
    let duration: Double
    let lyricTimes: [Double]

    init(duration: Double, lyricTimes: [Double]) {
        self.duration = max(duration, 0.001)
        self.lyricTimes = lyricTimes.sorted()
    }

    mutating func play() { isPlaying = true }
    mutating func pause() { isPlaying = false }

    mutating func seek(progress: Double) {
        self.progress = min(max(progress, 0), 1)
        updateLyricIndex()
        if progress >= 1 { isPlaying = false }
    }

    /// Adopts the player's real elapsed time so progress reflects actual playback
    /// instead of a timer's assumption — a stalled stream keeps progress still.
    mutating func sync(seconds: Double) {
        guard seconds.isFinite, seconds >= 0 else { return }
        progress = min(seconds / duration, 1)
        updateLyricIndex()
        if progress >= 1 { isPlaying = false }
    }

    mutating func advance(by seconds: Double) {
        guard isPlaying else { return }
        let next = progress + max(seconds, 0) / duration
        progress = min(next, 1)
        updateLyricIndex()
        if progress >= 1 { isPlaying = false }
    }

    private mutating func updateLyricIndex() {
        let seconds = progress * duration
        lyricIndex = lyricTimes.lastIndex(where: { $0 <= seconds }) ?? 0
    }

    /// Pure end-of-track decision: which queue index to play when the active
    /// item finishes, or nil to stop. Repeat-one answers the same index —
    /// meaning restart in place, not a full reload. Manual skips wrap
    /// regardless; only the automatic advance consults the repeat mode.
    static func repeatAdvance(mode: RepeatMode, index: Int, count: Int) -> Int? {
        switch mode {
        case .one: return count > 0 ? index : nil
        case .all: return count > 0 ? (index + 1) % count : nil
        case .off: return index + 1 < count ? index + 1 : nil
        }
    }
}
