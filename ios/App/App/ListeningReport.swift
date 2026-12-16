import Foundation

// struct ListeningReport 住 CatalogModels.swift (StatsCSV 之后): 依赖
// ListenStats/DemoTrack/StatsCSV 全在那, 且 CatalogModels 在 core 车道
// swiftc 白名单里, 组合映射有钉测可锁; 本文件只留 model 侧薄封装。

extension MusicPlayerModel {
    // Looking up only counted videos avoids scanning the entire library. Changing
    // queues must not remove previously played videos from the duration estimate.
    private var countedTracks: [String: DemoTrack] {
        var result: [String: DemoTrack] = [:]
        for id in playCounts.keys { result[id] = historyTrack(bvid: id) ?? libraryTrack(bvid: id) }
        return result
    }

    var listeningReport: ListeningReport {
        ListeningReport(counts: playCounts, history: lastPlayedTable, tracks: countedTracks, now: Date())
    }

    // Recap and settings don't need the charts or full export.
    var listenStatsTotal: Int { ListenStats.totalPlays(playCounts) }
    var listenStatsTop: [(bvid: String, count: Int)] { ListenStats.topTracks(playCounts, limit: 3) }
    func listenStatsActiveDays(window: Int) -> Int {
        ListenStats.activeDays(history: lastPlayedTable, now: Date(), window: window)
    }
    var listenStatsMinutes: Int {
        ListenStats.totalMinutes(playCounts, durations: countedTracks.mapValues(\.duration))
    }
    var listenStatsTopRows: [ListeningReport.Row] {
        listenStatsTop.map { ListeningReport.row($0, track: historyTrack(bvid: $0.bvid) ?? libraryTrack(bvid: $0.bvid)) }
    }
}
