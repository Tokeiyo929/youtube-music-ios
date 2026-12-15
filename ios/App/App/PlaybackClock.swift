import AVFoundation
import Combine

/// Observe media time so a stall, pause or background transition does not
/// advance playback rules. Each token must be removed by its original player.
@MainActor
final class PlaybackClock {
    private weak var player: AVPlayer?
    private var periodic: AnyCancellable?
    private var boundary: AnyCancellable?
    private var loopEnd: Double?

    func observe(_ player: AVPlayer, loopEnd: Double?, tick: @escaping @MainActor () -> Void) {
        if self.player !== player {
            stop()
            self.player = player
            let interval = CMTime(value: 1, timescale: 2)
            let token = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { _ in
                MainActor.assumeIsolated { tick() }
            }
            periodic = AnyCancellable { player.removeTimeObserver(token) }
        }
        guard self.loopEnd != loopEnd else { return }
        self.loopEnd = loopEnd
        boundary = nil
        guard let loopEnd, loopEnd > 0 else { return }
        // Round up so the callback never samples a time just short of B.
        let end = NSValue(time: CMTime(value: Int64((loopEnd * 600).rounded(.up)), timescale: 600))
        let token = player.addBoundaryTimeObserver(forTimes: [end], queue: .main) {
            MainActor.assumeIsolated { tick() }
        }
        boundary = AnyCancellable { player.removeTimeObserver(token) }
    }

    func stop() {
        boundary = nil
        periodic = nil
        loopEnd = nil
        player = nil
    }
}
