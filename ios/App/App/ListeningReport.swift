import Foundation

extension MusicPlayerModel {
    var listeningReport: ListeningReport {
        var titles = LocalPlayHistory.titleSnapshots()
        for id in Set(playCounts.keys).union(playSeconds.keys) {
            if let video = libraryTrack(bvid: id) {
                titles[id] = video.videoTitle ?? video.title
            }
        }
        return ListeningReport(counts: playCounts, seconds: playSeconds, titles: titles)
    }

    #if DEBUG
    var historyProbeReport: HistoryProbeReport {
        HistoryProbeReport(counts: playCounts, history: lastPlayedTable, tracks: [:], now: Date())
    }

    var listenStatsTotal: Int { ListenStats.totalPlays(playCounts) }
    #endif
}
