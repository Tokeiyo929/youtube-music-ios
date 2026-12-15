import ActivityKit
import Foundation

/// Transport events may start a card. Changes to lyrics and queue controls
/// only refresh an existing one. Keep at most one update waiting for iOS.
@MainActor
final class PlaybackActivityPublisher {
    typealias State = PlaybackActivityAttributes.ContentState
    private typealias Card = Activity<PlaybackActivityAttributes>
    private var pending: (card: Card, state: State)?
    private var updating = false

    func publish(allowStart: Bool, makeState: () -> State) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        if let card = Card.activities.first {
            pending = (card, makeState())
            guard !updating else { return }
            updating = true
            Task {
                while let next = pending {
                    pending = nil
                    await next.card.update(ActivityContent(state: next.state, staleDate: nil))
                }
                updating = false
            }
        } else if allowStart {
            pending = nil
            do {
                _ = try Card.request(attributes: PlaybackActivityAttributes(),
                                     content: ActivityContent(state: makeState(), staleDate: nil))
            } catch {
                print("Live Activity unavailable: \(error)")
            }
        }
    }
}
