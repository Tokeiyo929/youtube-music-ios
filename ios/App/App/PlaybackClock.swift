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
        let lyricOffset: Double
    }
    private var markers: Markers?

    func observe(_ player: AVPlayer, loopEnd: Double?, lyrics: [LyricLine], lyricOffset: Double,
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
        let next = Markers(loopEnd: loopEnd, firstLine: lyrics.first?.id, lyricOffset: lyricOffset)
        guard markers != next else { return }
        markers = next
        boundary = nil

        // Queue one observer for the sorted line starts and B.
        // Round up so a callback never samples just before a boundary.
        var times: [NSValue] = []
        var last: Int64 = 0
        func append(_ seconds: Double) {
            guard let time = Int64(exactly: (seconds * 60_000).rounded(.up)), time > last else { return }
            times.append(NSValue(time: CMTime(value: time, timescale: 60_000)))
            last = time
        }
        for line in lyrics {
            let start = line.seconds - lyricOffset
            if let loopEnd, start >= loopEnd { break }
            append(start)
        }
        if let loopEnd { append(loopEnd) }
        guard !times.isEmpty else { return }
        let token = player.addBoundaryTimeObserver(forTimes: times, queue: .main) {
            MainActor.assumeIsolated { tick() }
        }
        boundary = AnyCancellable { player.removeTimeObserver(token) }
    }

    func stop() {
        boundary = nil
        periodic = nil
        markers = nil
        player = nil
    }
}
