import AVFoundation
import Combine

/// Observe media time so a stall, pause or background transition does not
/// advance playback rules. Each token must be removed by its original player.
@MainActor
final class PlaybackClock {
    private weak var player: AVPlayer?
    private var periodic: AnyCancellable?
    private var boundary: AnyCancellable?
    private struct Markers: Equatable {
        let loopEnd: Double?
        let firstLine: UUID?
    }
    private var markers: Markers?

    func observe(_ player: AVPlayer, loopEnd: Double?, lyrics: [LyricLine],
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
        let next = Markers(loopEnd: loopEnd, firstLine: lyrics.first?.id)
        guard markers != next else { return }
        markers = next
        boundary = Self.observeBoundaries(on: player, at: lyrics.lazy.map(\.seconds),
                                          endingAt: loopEnd, tick: tick)
    }

    static func observeBoundaries(on player: AVPlayer, at seconds: some Sequence<Double>,
                                  endingAt end: Double? = nil,
                                  tick: @escaping @MainActor () -> Void) -> AnyCancellable? {
        // Round up so a callback never samples just before a boundary.
        var times: [NSValue] = []
        var last: Int64 = 0
        func append(_ seconds: Double) {
            guard let time = Int64(exactly: (seconds * 60_000).rounded(.up)), time > last else { return }
            times.append(NSValue(time: CMTime(value: time, timescale: 60_000)))
            last = time
        }
        for time in seconds {
            if let end, time >= end { break }
            append(time)
        }
        if let end { append(end) }
        guard !times.isEmpty else { return nil }
        let token = player.addBoundaryTimeObserver(forTimes: times, queue: .main) {
            MainActor.assumeIsolated { tick() }
        }
        return AnyCancellable { player.removeTimeObserver(token) }
    }

    func stop() {
        boundary = nil
        periodic = nil
        markers = nil
        player = nil
    }
}
