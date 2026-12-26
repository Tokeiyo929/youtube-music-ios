import AVFoundation
import Combine

/// Observe media time so a stall, pause or background transition does not
/// advance playback rules. Each token must be removed by its original player.
@MainActor
final class PlaybackClock {
    private weak var player: AVPlayer?
    private var periodic: AnyCancellable?
    private var boundary: AnyCancellable?
    private var firstLyricID: UUID?

    func observe(_ player: AVPlayer, lyrics: [LyricLine],
                 tick: @escaping @MainActor () -> Void) {
        if self.player !== player {
            stop()
            self.player = player
            let interval = CMTime(value: 1, timescale: 2)
            let token = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { _ in
                MainActor.assumeIsolated { tick() }
            }
            periodic = AnyCancellable { player.removeTimeObserver(token) }
        }
        guard firstLyricID != lyrics.first?.id else { return }
        firstLyricID = lyrics.first?.id
        boundary = Self.observeBoundaries(on: player, at: lyrics.lazy.map(\.seconds), tick: tick)
    }

    static func observeBoundaries(on player: AVPlayer, at seconds: some Sequence<Double>,
                                  tick: @escaping @MainActor () -> Void) -> AnyCancellable? {
        // Round up so a callback never samples just before a boundary.
        var times: [NSValue] = []
        var last: Int64 = 0
        for second in seconds {
            guard let time = Int64(exactly: (second * 60_000).rounded(.up)), time > last else { continue }
            times.append(NSValue(time: CMTime(value: time, timescale: 60_000)))
            last = time
        }
        guard !times.isEmpty else { return nil }
        let token = player.addBoundaryTimeObserver(forTimes: times, queue: .main) {
            MainActor.assumeIsolated { tick() }
        }
        return AnyCancellable { player.removeTimeObserver(token) }
    }

    func stop() {
        boundary = nil
        periodic = nil
        firstLyricID = nil
        player = nil
    }
}
