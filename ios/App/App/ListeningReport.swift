import Foundation

/// Counts span the device's lifetime. History holds only the latest timestamp per video.
struct ListeningReport {
    typealias Row = (bvid: String, count: Int, title: String, artist: String, duration: Int?)
    let total: Int
    let minutes: Int
    let activeDays: Int
    let hourBins: [Int]
    let dayTrend: [Int]
    let streakDays: Int
    let weekdayBins: [Int]
    let monthBins: [Int]
    let busiestDay: (day: Date, count: Int)?
    let busiestMonth: (monthStart: Date, count: Int)?
    let firstListen: Date?
    let lastListen: Date?
    let longestGap: Int?
    let longestStreak: Int?
    let listeningDays: Int?
    let uniqueTracks: Int
    let artists: [(name: String, count: Int)]
    let albums: [(name: String, count: Int)]
    let countBuckets: [Int]
    let allRows: [Row]

    var peakHour: Int? { ListenStats.peakHour(hourBins) }
    var peakWeekday: Int? { ListenStats.peakWeekday(weekdayBins) }
    var peakMonth: Int? { ListenStats.peakMonth(monthBins) }
    var dailyAverage: Int { ListenStats.dailyAverage(total: total, days: listeningDays ?? 0) }
    var csv: String {
        StatsCSV.document(rows: allRows.map {
            StatsCSV.Row(title: $0.title, artist: $0.artist, plays: $0.count, bvid: $0.bvid)
        })
    }

    init(counts: [String: Int], history: [String: Double], tracks: [String: DemoTrack], now: Date) {
        total = ListenStats.totalPlays(counts)
        minutes = ListenStats.totalMinutes(counts, durations: tracks.mapValues(\.duration))
        activeDays = ListenStats.activeDays(history: history, now: now, window: 7)
        hourBins = ListenStats.hourHistogram(history: history)
        dayTrend = ListenStats.dayTrend(history: history, today: now, days: 14)
        streakDays = ListenStats.streakDays(history: history, today: now)
        weekdayBins = ListenStats.weekdayHistogram(history: history)
        monthBins = ListenStats.monthTrend(history: history, today: now)
        busiestDay = ListenStats.busiestDay(history: history)
        busiestMonth = ListenStats.busiestMonth(history: history)
        firstListen = ListenStats.firstListen(history: history)
        lastListen = ListenStats.lastListen(history: history)
        longestGap = ListenStats.longestGapDays(history: history, today: now)
        longestStreak = ListenStats.longestStreakDays(history: history)
        listeningDays = ListenStats.listeningDays(history: history, today: now)
        uniqueTracks = ListenStats.uniqueTracks(counts)
        artists = ListenStats.topArtists(counts, artists: tracks.mapValues(\.artist))
        albums = ListenStats.topAlbums(counts, albums: tracks.mapValues(\.album))
        countBuckets = ListenStats.countBuckets(counts)
        allRows = ListenStats.topTracks(counts, limit: counts.count).map {
            Self.row($0, track: tracks[$0.bvid])
        }
    }

    static func row(_ entry: (bvid: String, count: Int), track: DemoTrack?) -> Row {
        let duration = track.flatMap { Int(exactly: $0.duration.rounded(.down)) }
        return (entry.bvid, entry.count, track?.title ?? String(entry.bvid.prefix(12)),
                track?.artist ?? "", duration)
    }
}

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
