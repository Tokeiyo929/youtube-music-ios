import Foundation

/// Explicit allowlist. Bilibili cookies, the legacy token, device IDs and media caches stay out.
enum MusicCloudState {
    typealias Object = [String: Any]
    static let keys: Set<String> = [
        LocalPlayCounter.storageKey, LocalPlayTime.storageKey, "local_liked_bvids", "local_liked_titles",
        "local_liked_synced", "song_match_history", "local_bilibili_fav_bvids",
        "local_playlist_covers", "local_playlist_sort_keys", "local_playlists",
        "local_playlist_pins", "local_playlist_groups", "local_playlist_descriptions",
        "local_video_quality_qn", "local_cache_quota_mb",
        "local_audio_quality_id", "local_subtitle_lan", "local_download_quality_id",
        "local_cellular_quality_id", "local_repeat_mode", "local_shuffle_on",
        "local_volume", "local_volume_muted", "local_precache_wifi_only",
        "local_smart_downloads_enabled", "local_cache_list_sort", "local_cache_list_query",
        "local_search_face_term",
        "local_crossfade_seconds", "local_data_saver_on", "local_video_playback_on",
        "local_lyric_scale", "local_track_video_modes", "local_color_scheme",
        "local_queue_snapshot", "local_queue_cursor", "local_queue_origin",
        "local_play_history", "local_play_history_parts", "local_play_history_titles",
        "local_play_history_pics", "local_search_history",
        "local_radio_seed_title", "local_lyrics_translation_on", "loudness_normalization_on",
        "loudness_target_lufs", "skip_silence_on", "route_resume_auto_play",
        "network_resume_auto_play", "haptics_on", "download_notify_on",
        "historyBucket", "collapsedPlaylistGroups",
        "playlistGroupOrder", "playlistPageOrder", "playlistViewModeIsGrid",
        "local_loudness_lufs", "local_silence_windows", "local_lyrics_text", "local_lyrics_payload"
    ]
    static let fields = keys.union(["library", "cover_images"])
    // 兼容旧版快照，合并和恢复时忽略已删除的设置。
    static let retired: Set<String> = [
        "local_fav_subscriptions", "favsync_auto_on", "local_search_face_duration", "local_search_face_kind",
        "video_gravity", "local_radio_on", "subtitle_cc_on"
    ]
    private static let readableFields = fields.union(retired)

    static func isTestRun(_ arguments: [String]) -> Bool {
        arguments.contains { $0.hasPrefix("-auto") }
    }

    static func cleanUp(defaults: UserDefaults = .standard) {
        for key in retired.union(["music.accountSync", "sync_device_play_counts", "music.confirmedQR", "music.activeUID"])
            where defaults.object(forKey: key) != nil {
            defaults.removeObject(forKey: key)
        }
    }

    enum Failure: Error { case invalid, stale, keychain, unavailable, size, unauthorized }

    static func data(_ value: Any) throws -> Data {
        guard JSONSerialization.isValidJSONObject(value) else { throw Failure.invalid }
        return try JSONSerialization.data(withJSONObject: value, options: [.sortedKeys, .withoutEscapingSlashes])
    }

    static func capture(tracks: [DemoTrack], defaults: UserDefaults = .standard,
                        caches: URL = .cachesDirectory) throws -> Object {
        var result = Object()
        for key in keys { result[key] = defaults.object(forKey: key) }
        result["library"] = try JSONSerialization.jsonObject(with: JSONEncoder().encode(tracks))
        if let lists = result[LocalPlaylistStore.storageKey] as? [String: [String]] {
            result[LocalPlaylistStore.storageKey] = lists.mapValues(PlaylistTrackReference.videoKeys)
        }
        if var queue = result[LocalQueueStore.snapshotKey] as? Object, let bytes = queue["tracks"] as? Data {
            queue["tracks"] = try JSONSerialization.jsonObject(with: bytes)
            result[LocalQueueStore.snapshotKey] = queue
        }
        if let bytes = result[LocalTrackVideoStore.storageKey] as? Data {
            result[LocalTrackVideoStore.storageKey] = try JSONSerialization.jsonObject(with: bytes)
        }
        if let blobs = result[SongMatchHistoryStore.storageKey] as? [Data] {
            result[SongMatchHistoryStore.storageKey] = try blobs.map { try JSONSerialization.jsonObject(with: $0) }
        }
        if var covers = result[LocalPlaylistCoverStore.storageKey] as? [String: String] {
            var images = [String: String]()
            for (name, raw) in covers {
                guard let file = URL(string: raw), file.isFileURL else { continue }
                let id = file.deletingPathExtension().lastPathComponent
                let safe = LocalPlaylistCoverStore.photoCoverFileURL(in: caches, uuid: id)
                guard UUID(uuidString: id) != nil, safe.standardizedFileURL == file.standardizedFileURL,
                      let png = try? Data(contentsOf: safe) else { covers[name] = nil; continue }
                images[id] = png.base64EncodedString()
                covers[name] = "cover://" + id
            }
            result[LocalPlaylistCoverStore.storageKey] = covers
            if !images.isEmpty { result["cover_images"] = images }
        }
        return result
    }

    static func tracks(in state: Object) throws -> [DemoTrack] {
        try JSONDecoder().decode([DemoTrack].self, from: data(state["library"] ?? []))
    }

    static func restore(_ state: Object, defaults: UserDefaults = .standard,
                        caches: URL = .cachesDirectory) throws {
        guard Set(state.keys).isSubset(of: readableFields) else { throw Failure.invalid }
        var values = state
        if var queue = values[LocalQueueStore.snapshotKey] as? Object {
            guard let rows = queue["tracks"] else { throw Failure.invalid }
            let bytes = try data(rows)
            let tracks = try JSONDecoder().decode([DemoTrack].self, from: bytes)
            guard let index = queue["index"] as? Int, tracks.indices.contains(index) else { throw Failure.invalid }
            queue["tracks"] = bytes
            values[LocalQueueStore.snapshotKey] = queue
        }
        if let modes = values[LocalTrackVideoStore.storageKey] {
            values[LocalTrackVideoStore.storageKey] = try data(modes)
        }
        if let rows = values[SongMatchHistoryStore.storageKey] as? [Any] {
            values[SongMatchHistoryStore.storageKey] = try rows.map { try data($0) }
        }
        if var covers = values[LocalPlaylistCoverStore.storageKey] as? [String: String] {
            let images = values["cover_images"] as? [String: String] ?? [:]
            for (name, raw) in covers {
                guard raw.hasPrefix("cover://") else {
                    guard URL(string: raw)?.scheme == "https" else { covers[name] = nil; continue }
                    continue
                }
                let id = String(raw.dropFirst(8))
                guard UUID(uuidString: id) != nil, let text = images[id], let png = Data(base64Encoded: text),
                      png.starts(with: [137, 80, 78, 71, 13, 10, 26, 10]) else { throw Failure.invalid }
                let file = LocalPlaylistCoverStore.photoCoverFileURL(in: caches, uuid: id)
                try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                try png.write(to: file, options: .atomic)
                covers[name] = file.absoluteString
            }
            values[LocalPlaylistCoverStore.storageKey] = covers
        }
        let saved = values.filter { keys.contains($0.key) }
        guard PropertyListSerialization.propertyList(saved, isValidFor: .binary) else { throw Failure.invalid }
        cleanUp(defaults: defaults)
        for key in keys {
            if let value = saved[key] { defaults.set(value, forKey: key) }
            else { defaults.removeObject(forKey: key) }
        }
    }

    static func equal(_ a: Any?, _ b: Any?) -> Bool {
        if a == nil || b == nil { return a == nil && b == nil }
        return (a as? NSObject)?.isEqual(b) == true
    }

    /// Compare with the last acknowledged state, including deletions. On first use union the
    /// two libraries and playlists. A remote-only edit (including a manual Neon edit) wins.
    static func merged(local: Object, remote: Object, base: Object) throws -> Object {
        guard Set(remote.keys).isSubset(of: readableFields) else { throw Failure.invalid }
        if !remote.isEmpty { _ = try tracks(in: remote) }
        var result = Object()
        for key in fields {
            let a = local[key], b = remote[key], old = base[key]
            if equal(a, old) { result[key] = b; continue }
            if equal(b, old) || equal(a, b) { result[key] = a; continue }
            if key == "library" {
                let here = try tracks(in: local), there = try tracks(in: remote)
                let joined = DemoTrack.mergingCatalog(there, into: here, addingNewTracks: true)
                result[key] = try JSONSerialization.jsonObject(with: JSONEncoder().encode(joined))
            } else if let x = a as? Object, let y = b as? Object, key != LocalQueueStore.snapshotKey,
                      key != LocalQueueStore.cursorKey {
                let previous = old as? Object ?? [:]
                var combined = Object()
                for id in Set(x.keys).union(y.keys) {
                    if equal(x[id], previous[id]) { combined[id] = y[id] }
                    else if equal(y[id], previous[id]) { combined[id] = x[id] }
                    else if key == LocalPlaylistStore.storageKey, let rows = x[id] as? [String], let more = y[id] as? [String] {
                        let prior = Set((previous[id] as? [String] ?? []).map(PlaylistTrackReference.videoID))
                        let shared = Set(rows.map(PlaylistTrackReference.videoID)).intersection(more.map(PlaylistTrackReference.videoID))
                        combined[id] = PlaylistTrackReference.videoKeys(rows + more).filter {
                            let video = PlaylistTrackReference.videoID($0)
                            return !prior.contains(video) || shared.contains(video)
                        }
                    } else if key == LocalPlayCounter.storageKey, let l = x[id] as? Int, let r = y[id] as? Int {
                        combined[id] = max(l, r)
                } else if key == LocalPlayTime.storageKey, let l = x[id] as? NSNumber, let r = y[id] as? NSNumber {
                    combined[id] = max(l.doubleValue, r.doubleValue)
                    } else { combined[id] = x[id] }
                }
                result[key] = combined
            } else if key == LocalTrackVideoStore.storageKey, let x = a as? [[String]], let y = b as? [[String]] {
                var modes = y
                for pair in x where pair.count == 2 {
                    modes = PlaybackState.applyTrackVideoMode(pairs: modes, key: pair[0], mode: pair[1],
                                                             cap: PlaybackState.trackVideoModeCap)
                }
                result[key] = modes
            } else if key == SongMatchHistoryStore.storageKey, let x = a as? [Object], let y = b as? [Object] {
                var seen = Set<Data>()
                let rows = try (x + y).filter { seen.insert(try data($0)).inserted }
                let sorted = rows.sorted { ($0["timestamp"] as? Double ?? 0) > ($1["timestamp"] as? Double ?? 0) }
                result[key] = Array(sorted.prefix(SongMatchHistoryStore.maxEntries))
            } else if let x = a as? [String], let y = b as? [String] {
                let previous = Set(old as? [String] ?? [])
                var seen = Set<String>()
                let shared = Set(x).intersection(y)
                let rows = (x + y).filter { (!previous.contains($0) || shared.contains($0)) && seen.insert($0).inserted }
                result[key] = key == LocalSearchHistory.storageKey ? Array(rows.prefix(LocalSearchHistory.limit)) : rows
            } else { result[key] = a }
        }
        return result
    }
}
