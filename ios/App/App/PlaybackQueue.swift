import Foundation

/// One ID per occurrence. A queue edit keeps the playing occurrence, even when
/// other rows have the same BV and CID.
struct PlaybackQueue {
    private(set) var tracks: [DemoTrack]
    private(set) var ids: [UUID]
    private(set) var order: QueueOrder

    init(_ tracks: [DemoTrack], at index: Int, shuffle: Bool = false, order: [Int]? = nil) {
        self.tracks = tracks
        ids = tracks.map { _ in UUID() }
        let shuffled = shuffle ? (order ?? Self.randomOrder(tracks.indices, startingAt: index)) : nil
        self.order = QueueOrder(count: tracks.count, current: index, shuffled: shuffled)
    }

    private static func randomOrder(_ indices: Range<Int>, startingAt index: Int) -> [Int] {
        indices.isEmpty ? [] : [index] + indices.filter { $0 != index }.shuffled()
    }

    mutating func select(_ index: Int) {
        order.select(index)
    }

    /// A refreshed stream belongs only to the selected occurrence.
    mutating func repairCID(_ cid: UInt64, for media: DemoTrack.MediaID) -> DemoTrack? {
        guard cid != 0, !tracks.isEmpty, tracks[order.current].mediaID == media else { return nil }
        tracks[order.current].cid = cid
        return tracks[order.current]
    }

    /// Advancing within a video keeps the queue row, shuffle order and cursor.
    mutating func continueVideo(with part: DemoTrack) -> Bool {
        guard !tracks.isEmpty else { return false }
        let current = tracks[order.current]
        guard current.continuesVideo == true, current.bvid == part.bvid,
              part.hasPlaybackSource, part.cid != current.cid else { return false }
        tracks[order.current] = part
        tracks[order.current].continuesVideo = true
        return true
    }

    // Preview from the actual tail, even in shuffle. Only consume a suggestion there.
    func relatedSeed(mode: RepeatMode, sleep: SleepTimer) -> DemoTrack? {
        guard mode == .off, !sleep.stopsAtTrackEnd(next: nil), let tail = order.indices.last else { return nil }
        return tracks[tail]
    }

    mutating func appendRelated(_ song: DemoTrack, from seed: String, mode: RepeatMode, sleep: SleepTimer) -> Bool {
        guard order.upcomingCount == 0, relatedSeed(mode: mode, sleep: sleep)?.bvid == seed,
              song.hasPlaybackSource, !tracks.contains(where: { $0.bvid == song.bvid }) else { return false }
        insert([song], next: false, selectInserted: false)
        return true
    }

    mutating func toggleShuffle() {
        let shuffled = order.isShuffle ? nil : Self.randomOrder(tracks.indices, startingAt: order.current)
        order = QueueOrder(count: tracks.count, current: order.current, shuffled: shuffled)
    }

    mutating func reorder(_ indices: [Int]) {
        if order.isShuffle {
            order = QueueOrder(count: tracks.count, current: order.current, shuffled: indices)
        } else {
            keep(indices)
        }
    }

    mutating func keep(_ indices: [Int]) {
        let current = indices.firstIndex(of: order.current)!
        let shuffled = order.shuffled.map { previous in
            var positions = [Int?](repeating: nil, count: tracks.count)
            for (offset, index) in indices.enumerated() { positions[index] = offset }
            return previous.compactMap { positions[$0] }
        }
        tracks = indices.map { tracks[$0] }
        ids = indices.map { ids[$0] }
        order = QueueOrder(count: tracks.count, current: current, shuffled: shuffled)
    }

    mutating func insert(_ rows: [DemoTrack], next: Bool, selectInserted: Bool) {
        guard !rows.isEmpty else { return }
        if tracks.isEmpty {
            self = PlaybackQueue(rows, at: 0, shuffle: order.isShuffle)
            return
        }
        let index = next ? PlaybackState.insertNextPosition(count: tracks.count, playing: order.current) ?? tracks.count : tracks.count
        let current = selectInserted ? index : order.current
        let shuffled = order.shuffled.map { previous in
            var shifted = previous.map { $0 < index ? $0 : $0 + rows.count }
            shifted.insert(contentsOf: index..<(index + rows.count), at: next ? order.position + 1 : previous.count)
            return shifted
        }
        tracks.insert(contentsOf: rows, at: index)
        ids.insert(contentsOf: rows.map { _ in UUID() }, at: index)
        order = QueueOrder(count: tracks.count, current: current, shuffled: shuffled)
    }

    func selectedIndices(_ selection: Set<UUID>) -> [Int] {
        order.indices.filter { selection.contains(ids[$0]) }
    }

    var duplicateIndices: Set<Int> {
        let keys = order.indices.map { tracks[$0].mediaID }
        let positions = PlaybackState.queueDeduplicationPlan(keys: keys, current: order.position)
        return Set(positions.map { order.indices[$0] })
    }
}

/// Playback positions follow the visible queue. Only the resulting row index
/// may be used to access tracks or select an AVPlayer item.
struct QueueOrder {
    let indices: [Int]
    private let positions: [Int]?
    private(set) var position: Int

    init(count: Int, current: Int, shuffled: [Int]?) {
        indices = shuffled ?? Array(0..<count)
        if let shuffled {
            var inverse = Array(repeating: 0, count: count)
            for (offset, index) in shuffled.enumerated() { inverse[index] = offset }
            positions = inverse
            position = inverse.isEmpty ? 0 : inverse[current]
        } else {
            positions = nil
            position = current
        }
    }

    var isShuffle: Bool { positions != nil }
    var current: Int { indices.isEmpty ? 0 : indices[position] }
    var shuffled: [Int]? { isShuffle ? indices : nil }
    private var count: Int { indices.count }
    private func row(at offset: Int) -> Int { indices[offset] }

    func position(of index: Int) -> Int { positions?[index] ?? index }
    func isPlayed(_ index: Int) -> Bool { position(of: index) < position }

    mutating func select(_ index: Int) {
        position = position(of: index)
    }

    var played: ArraySlice<Int> { indices.prefix(position) }
    var upcomingCount: Int { max(0, count - position - 1) }
    var upcoming: ArraySlice<Int> { indices.dropFirst(position + 1) }

    enum Destination {
        case top, next, end

        var alreadyThere: String {
            switch self {
            case .top: "选中行已在队列顶部"
            case .next: "选中行已在下一首"
            case .end: "选中行已在队列末尾"
            }
        }

        func message(count: Int) -> String {
            switch self {
            case .top: PlaybackState.batchMoveTopToast(count: count)
            case .next: PlaybackState.batchPlayNextToast(count: count)
            case .end: PlaybackState.batchMoveEndToast(count: count)
            }
        }
    }

    func move(_ selection: Set<Int>, to destination: Destination) -> (order: [Int], moved: Int)? {
        Self.move(to: destination, order: indices, playing: current, selection: selection)
    }

    static func move(to destination: Destination, order: [Int], playing: Int,
                     selection: Set<Int>) -> (order: [Int], moved: Int)? {
        var moving: [Int] = []
        var remaining: [Int] = []
        var afterCurrent: Int?
        remaining.reserveCapacity(order.count)
        for index in order {
            if index != playing && selection.contains(index) {
                moving.append(index)
            } else {
                remaining.append(index)
                if index == playing { afterCurrent = remaining.count }
            }
        }
        guard let afterCurrent, !moving.isEmpty else { return nil }
        let insertion = switch destination {
        case .top: 0
        case .next: afterCurrent
        case .end: remaining.count
        }
        remaining.insert(contentsOf: moving, at: insertion)
        return (remaining, moving.count)
    }

    func automaticNext(_ mode: RepeatMode) -> Int? {
        PlaybackState.repeatAdvance(mode: mode, index: position, count: count).map(row(at:))
    }

    func manualNext(_ mode: RepeatMode) -> Int? {
        PlaybackState.manualSkipAdvance(mode: mode, index: position, count: count).map(row(at:))
    }

    func previous(_ mode: RepeatMode) -> Int? {
        if position > 0 { return row(at: position - 1) }
        return mode != .off && count > 1 ? row(at: count - 1) : nil
    }

    func nextAfterFailure(_ failures: Int) -> Int? {
        PlaybackState.failureAdvance(index: position, count: count, consecutiveFailures: failures).map(row(at:))
    }
}
