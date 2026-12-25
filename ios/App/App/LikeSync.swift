import Foundation

/// Bilibili likes belong to a video, even when the queue contains several parts.
@MainActor
final class LikeSync {
    private var order: [String] = []
    private var desired: [String: Bool] = [:]
    private var writing = false
    private var unconfirmedRemovals: Set<String> = []
    private var changesDuringRefresh: Set<String>?
    private var refreshID = UUID()

    private var cancelled = false

    func cancel() {
        cancelled = true
        refreshID = UUID()
        order.removeAll()
        desired.removeAll()
    }

    private var enabled: Bool {
        guard !cancelled else { return false }
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        return !args.contains("-autoSmoke") && !args.contains("-autoTest")
        #else
        return true
        #endif
    }

    func enqueue(_ videos: [String], liked: Bool) {
        guard enabled, !videos.isEmpty else { return }
        for id in videos.reversed() {
            if desired[id] == nil { order.append(id) }
            desired[id] = liked
            changesDuringRefresh?.insert(id)
            if liked { unconfirmedRemovals.remove(id) }
        }
        guard !writing else { return }
        writing = true
        Task { await drain() }
    }

    private func drain() async {
        defer { writing = false }
        while let id = order.popLast() {
            guard let liked = desired[id] else { continue }
            let result = try? await BiliDirectClient.shared.likeVideo(bvid: id, like: liked)
            guard !cancelled else { return }
            // A tap during the request supersedes its receipt. Send only the final state.
            if desired[id] != liked {
                order.append(id)
            } else {
                desired[id] = nil
                if liked && result == .ok {
                    LocalLikeStore.markSynced([id])
                } else if !liked && result != .ok {
                    unconfirmedRemovals.insert(id)
                }
            }
            if !order.isEmpty { try? await Task.sleep(for: .milliseconds(250)) }
        }
    }

    func refresh() async throws -> Set<String>? {
        guard enabled else { return nil }
        let token = UUID()
        refreshID = token
        changesDuringRefresh = Set(desired.keys)
        defer { if refreshID == token { changesDuringRefresh = nil } }

        let client = BiliDirectClient.shared
        let mid = try await client.accountMid()
        var rows: [BiliLiked.Row] = []
        var seen: Set<String> = []
        var total = 0
        for page in 1...10 {
            guard !Task.isCancelled, refreshID == token else { return nil }
            let result = try await client.likedVideos(mid: mid, page: page)
            rows.append(contentsOf: result.rows.filter { seen.insert($0.bvid).inserted })
            total = result.total
            if PlaybackState.likedPageDone(accumulated: rows.count, total: total, pageRows: result.rows.count) { break }
        }
        guard !Task.isCancelled, refreshID == token, let changed = changesDuringRefresh else { return nil }

        // Partial pages may add songs but never justify removing a local like.
        let complete = total > 0 && rows.count >= total
        if complete { unconfirmedRemovals.formIntersection(seen) }
        let remote = rows.filter { !changed.contains($0.bvid) && !unconfirmedRemovals.contains($0.bvid) }
        let ids = remote.map(\.bvid)
        if complete {
            LocalLikeStore.reconcileRemote(ids, protecting: changed)
        } else {
            LocalLikeStore.mergeRemote(ids)
        }
        LocalLikeStore.upgradeTitles(remote.map { ($0.bvid, $0.title) })
        return LocalLikeStore.liked()
    }
}
