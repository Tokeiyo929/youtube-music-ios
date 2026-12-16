import SwiftUI

/// 56-nerdstats 播放诊断 (YTM ⋮ → Stats for nerds): 等宽行列表渲染
/// model 组装好的引擎状态行 (源挂载/音质/缓冲健康/时钟/开关), 数值随
/// 呈现时刻实时读——组装态留 model, 本视图零本地状态。
struct NerdStatsSheet: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    ForEach(Array(player.nerdDiagnosticLines.enumerated()), id: \.offset) { _, line in
                        Text(line)
                            .font(.system(.footnote, design: .monospaced))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .foregroundStyle(PlayerStyle.muted)
                            .padding(.vertical, 9)
                            .padding(.horizontal, 14)
                            .background(PlayerStyle.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }
                .padding(18)
            }
            .background(PlayerStyle.background.ignoresSafeArea())
            .navigationTitle("播放诊断")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .appColorScheme()
    }
}

/// The recap sheet (YouTube Music's Recap): the three stat cards (total
/// plays, estimated listening minutes, active days inside the trailing
/// week) over the top-played tracks resolved to titles. Extracted as its
/// own struct so the settings List and this body stay outside each
/// other's type-check cliff; all the numbers come from the pure
/// `ListenStats` layer the core tests pin.

struct RecapSheet: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var player = player
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    HStack(spacing: 14) {
                        recapCard(value: player.listenStatsTotal, label: "累计播放")
                        recapCard(value: player.listenStatsMinutes, label: "收听分钟")
                        recapCard(value: player.listenStatsActiveDays(window: 7), label: "7 天活跃")
                    }
                    let top = player.listenStatsTopRows
                    if top.isEmpty {
                        Text("还没有收听记录")
                            .foregroundStyle(PlayerStyle.muted)
                            .padding(.top, 32)
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(top.enumerated()), id: \.element.bvid) { rank, row in
                                RecapRow(rank: rank + 1, row: row)
                                if rank < top.count - 1 {
                                    Divider().padding(.leading, 44)
                                }
                            }
                        }
                        .background(PlayerStyle.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                }
                .padding(18)
            }
            .background(PlayerStyle.background.ignoresSafeArea())
            .navigationTitle("我的回顾")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        player.isRecapSharePresented = true
                    } label: {
                        Label("分享回顾卡片", systemImage: "square.and.arrow.up")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
            // 回顾分享卡片锚在本 sheet 内部: 项目呈现契约里 sheet 叠
            // sheet 必须挂在被呈现层上 (跨上下文唤起会静默失效), 挂载
            // 在播放器节点的话还要赌与 recap sheet 的呈现次序。
            .sheet(isPresented: $player.isRecapSharePresented) {
                RecapShareCardSheet(player: player)
            }
        }
        .appColorScheme()
    }

    /// One stat card: the number speaks, the caption labels it. `.gauge`
    /// keeps the three cards visually distinct from rows.
    private func recapCard(value: Int, label: String) -> some View {
        VStack(spacing: 6) {
            Text("\(value)")
                .font(.system(size: 30, weight: .bold).monospacedDigit())
                .foregroundStyle(.white)
            Text(label)
                .font(.caption)
                .foregroundStyle(PlayerStyle.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(PlayerStyle.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

/// One recap rank row: the rank chip, the resolved title/artist (a bvid
/// that never queued renders as its raw id), and the play-count badge.
private struct RecapRow: View {
    let rank: Int
    let row: (bvid: String, count: Int, title: String, artist: String, duration: Int?)

    var body: some View {
        HStack(spacing: 12) {
            Text("\(rank)")
                .font(.headline.monospacedDigit())
                .foregroundStyle(rank <= 3 ? .white : PlayerStyle.muted)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(row.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                if !row.artist.isEmpty {
                    Text(row.artist)
                        .font(.caption)
                        .foregroundStyle(PlayerStyle.muted)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            if let duration = row.duration {
                Text("\(duration / 60):\(String(format: "%02d", duration % 60))")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(PlayerStyle.muted)
            }
            Text("\(row.count) 次")
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(PlayerStyle.surface)
                .clipShape(Capsule())
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }
}

/// The library stats page (the account-level statistics surface YTM keeps
/// behind its account sheet, this app keeps beside the library's cache/
/// albums/artists row): the same three recap hero cards, then the
/// top-artists ranking and the uncapped top-tracks list. All numbers come
/// from the pure `ListenStats` layer; rows reuse RecapRow so the rank
/// chip and count badge stay one visual family with the recap sheet.
struct LibraryStatsPage: View {
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    HStack(spacing: 14) {
                        statsCard(value: player.listenStatsTotal, label: "累计播放")
                        statsCard(value: player.listenStatsMinutes, label: "收听分钟")
                        statsCard(value: player.listenStatsActiveDays(window: 7), label: "7 天活跃")
                    }
                    let hourBins = player.listenStatsHourBins
                    if hourBins.contains(where: { $0 > 0 }) {
                        // feat 227 收听时段热力图: 24 格小时条 + 最常听时段
                        // 头行, 数据与 activeDays 同源 (最近播放时间戳)。
                        StatsHourHeatCard(bins: hourBins, peak: player.listenStatsPeakHour ?? 0)
                    }
                    let trendBins = player.listenStatsDayTrend
                    if trendBins.contains(where: { $0 > 0 }) {
                        // feat 228 收听趋势: 14 日竖条 + 连听徽章, 数据与
                        // hourHistogram 同源 (最近播放时间戳)。
                        StatsTrendCard(bins: trendBins, streak: player.listenStatsStreakDays)
                    }
                    let weekdayBins = player.listenStatsWeekdayBins
                    if weekdayBins.contains(where: { $0 > 0 }) {
                        // feat 229 收听星期分布: 7 格周一开头条 + 最常听星
                        // 期几头行, 数据与 hourHistogram 同源 (最近播放时间
                        // 戳)。
                        StatsWeekdayCard(bins: weekdayBins, peak: player.listenStatsPeakWeekday ?? 0)
                    }
                    let monthBins = player.listenStatsMonthBins
                    if monthBins.contains(where: { $0 > 0 }) {
                        // feat 230 收听月度趋势: 12 月竖条 + 最常听月份头行,
                        // 数据与 hourHistogram 同源 (最近播放时间戳)。
                        StatsMonthTrendCard(bins: monthBins, peak: player.listenStatsPeakMonth ?? 0)
                    }
                    // feat 231 收听纪录: 全史最高单日/单月双行, 无窗口截
                    // 断——与 trend 家族(只看今天往前)的差别就是这条。233
                    // 补首听第三行, 236 补末听第四行 (镜像面)。
                    if let record = player.listenStatsBusiestDay {
                        StatsRecordCard(
                            dayText: recordText(record.day, unit: .day),
                            dayCount: record.count,
                            monthText: player.listenStatsBusiestMonth.map { recordText($0.monthStart, unit: .month) } ?? "",
                            monthCount: player.listenStatsBusiestMonth?.count ?? 0,
                            firstText: player.listenStatsFirstListen.map { recordText($0, unit: .year) },
                            lastText: player.listenStatsLastListen.map { recordText($0, unit: .year) },
                            gapDays: player.listenStatsLongestGap,
                            streakDays: player.listenStatsLongestStreak)
                    }
                    // feat 232 收听概览: 跨度/曲种/日均三格全景——跨度全
                    // 史不截断 (空洞不裁, 与 228 streakDays 的连续相对),
                    // 曲种走全史 play 计数, 日均=总次数÷跨度取整。
                    if player.listenStatsListeningDays != nil || player.listenStatsUniqueTracks > 0 {
                        StatsOverviewCard(
                            spanDays: player.listenStatsListeningDays,
                            uniqueTracks: player.listenStatsUniqueTracks,
                            dailyAverage: player.listenStatsDailyAverage)
                    }
                    let artists = player.listenStatsArtists
                    if !artists.isEmpty {
                        VStack(spacing: 0) {
                            ForEach(Array(artists.enumerated()), id: \.element.name) { rank, row in
                                StatsArtistRow(rank: rank + 1, row: row)
                                if rank < artists.count - 1 {
                                    Divider().padding(.leading, 44)
                                }
                            }
                        }
                        .background(PlayerStyle.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                    // feat 234 最常听专辑: 与艺人榜同门同契约的折叠榜——
                    // bvid→专辑名解析后每张专辑一个桶, 同专辑多首的播放
                    // 次数加总 (纯函数 ListenStats.topAlbums)。
                    let albums = player.listenStatsAlbums
                    if !albums.isEmpty {
                        VStack(spacing: 0) {
                            ForEach(Array(albums.enumerated()), id: \.element.name) { rank, row in
                                StatsAlbumRow(rank: rank + 1, row: row)
                                if rank < albums.count - 1 {
                                    Divider().padding(.leading, 44)
                                }
                            }
                        }
                        .background(PlayerStyle.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                    // feat 235 收听次数分布: 四桶深浅分布卡——恰 1 次 / 恰
                    // 2 次 / 3–5 次 / 6 次以上各几首曲子听过 (纯函数
                    // ListenStats.countBuckets), 与概览卡同族的格状卡。
                    let buckets = player.listenStatsCountBuckets
                    if buckets.contains(where: { $0 > 0 }) {
                        StatsCountBucketsCard(buckets: buckets)
                    }
                    let top = player.listenStatsAllRows
                    if top.isEmpty {
                        Text("还没有收听记录")
                            .foregroundStyle(PlayerStyle.muted)
                            .padding(.top, 32)
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(top.enumerated()), id: \.element.bvid) { rank, row in
                                RecapRow(rank: rank + 1, row: row)
                                if rank < top.count - 1 {
                                    Divider().padding(.leading, 44)
                                }
                            }
                        }
                        .background(PlayerStyle.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                }
                .padding(18)
            }
            .background(PlayerStyle.background.ignoresSafeArea())
            .navigationTitle("统计")
            .navigationBarTitleDisplayMode(.inline)
            // feat 226 统计 CSV 导出: 文本经系统分享面板出去, 与艺人/
            // 专辑分享卡同门; 内容真源 statsCSVText (listenStatsAllRows
            // 同链), 空记录也有表头一行。
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: player.statsCSVText) {
                        Label("导出 CSV", systemImage: "square.and.arrow.up")
                    }
                }
            }
        }
        .appColorScheme()
    }

    /// Same stat-card family as RecapSheet's recapCard; kept local because
    /// that one is private to its struct.
    private func statsCard(value: Int, label: String) -> some View {
        VStack(spacing: 6) {
            Text("\(value)")
                .font(.system(size: 30, weight: .bold).monospacedDigit())
                .foregroundStyle(.white)
            Text(label)
                .font(.caption)
                .foregroundStyle(PlayerStyle.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(PlayerStyle.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

/// feat 227 收听时段热力图卡片: 24 根小时条按计数占比铺高度(空小时留
/// 4pt 底座, 峰值小时提亮), 头行「收听时段」+「最常听 N 点」。小时刻度
/// 行用 Spacer 均布五档字标, 不走 minimumScaleFactor——CJK 压缩字形
/// 会直接消失(CI 实证), 刻度行宽度充裕无需缩放。
private struct StatsHourHeatCard: View {
    let bins: [Int]
    let peak: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("收听时段")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Spacer()
                Text("最常听 \(peak) 点")
                    .font(.caption)
                    .foregroundStyle(PlayerStyle.muted)
            }
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(0..<24, id: \.self) { hour in
                    RoundedRectangle(cornerRadius: 1)
                        .fill(hour == peak ? Color.white : Color.white.opacity(0.35))
                        .frame(height: barHeight(hour))
                }
            }
            .frame(height: 56, alignment: .bottom)
            HStack(spacing: 0) {
                Text("0点").font(.caption2).foregroundStyle(PlayerStyle.muted)
                Spacer()
                Text("6点").font(.caption2).foregroundStyle(PlayerStyle.muted)
                Spacer()
                Text("12点").font(.caption2).foregroundStyle(PlayerStyle.muted)
                Spacer()
                Text("18点").font(.caption2).foregroundStyle(PlayerStyle.muted)
                Spacer()
                Text("23点").font(.caption2).foregroundStyle(PlayerStyle.muted)
            }
        }
        .padding(14)
        .background(PlayerStyle.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func barHeight(_ hour: Int) -> CGFloat {
        let count = bins.indices.contains(hour) ? bins[hour] : 0
        guard count > 0 else { return 4 }
        let maxCount = max(bins.max() ?? 1, 1)
        return 10 + 46 * CGFloat(count) / CGFloat(maxCount)
    }
}

/// feat 228 收听趋势卡: 14 根日竖条 (旧→新) 加连听天数头行, 数据与
/// 24 格小时热力图同真源——LocalPlayHistory 的最近播放时间戳。
private struct StatsTrendCard: View {
    let bins: [Int]
    let streak: Int

    private var dayLabels: [String] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        return (0..<(bins.count)).map { offset in
            let day = cal.date(byAdding: .day, value: offset - (bins.count - 1), to: today) ?? today
            return String(cal.component(.day, from: day))
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Text("收听趋势")
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
                if streak > 0 {
                    Text("连续 \(streak) 天")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.yellow)
                        .clipShape(Capsule())
                }
            }
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(Array(bins.enumerated()), id: \.offset) { index, count in
                    VStack(spacing: 4) {
                        Capsule()
                            .fill(count > 0 ? Color.yellow : PlayerStyle.surface)
                            .frame(width: 10, height: barHeight(index))
                        Text("\(dayLabels[index])")
                            .font(.system(size: 9).monospacedDigit())
                            .foregroundStyle(PlayerStyle.muted)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(16)
        .background(PlayerStyle.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func barHeight(_ index: Int) -> CGFloat {
        let count = bins.indices.contains(index) ? bins[index] : 0
        guard count > 0 else { return 4 }
        let maxCount = max(bins.max() ?? 1, 1)
        return 10 + 40 * CGFloat(count) / CGFloat(maxCount)
    }
}

/// feat 229 收听星期分布卡: 7 根星期竖条 (周一开头) 加最常听星期几头行,
/// 数据与小时热力图同真源——LocalPlayHistory 的最近播放时间戳。
private struct StatsWeekdayCard: View {
    let bins: [Int]
    let peak: Int

    private static let labels = ["一", "二", "三", "四", "五", "六", "日"]

    private var headline: String {
        let name = Self.labels.indices.contains(peak) ? Self.labels[peak] : ""
        return "最常听星期\(name)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(headline)
                .font(.headline)
                .foregroundStyle(.white)
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(Array(bins.enumerated()), id: \.offset) { index, count in
                    VStack(spacing: 4) {
                        Capsule()
                            .fill(index == peak && count > 0 ? Color.yellow : PlayerStyle.surface)
                            .frame(width: 18, height: barHeight(index))
                        Text(Self.labels.indices.contains(index) ? Self.labels[index] : "?")
                            .font(.system(size: 10))
                            .foregroundStyle(PlayerStyle.muted)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(16)
        .background(PlayerStyle.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func barHeight(_ index: Int) -> CGFloat {
        let count = bins.indices.contains(index) ? bins[index] : 0
        guard count > 0 else { return 4 }
        let maxCount = max(bins.max() ?? 1, 1)
        return 10 + 40 * CGFloat(count) / CGFloat(maxCount)
    }
}

/// feat 230 收听月度趋势: 12 根逐月竖条 + 最常听月份头行, 与
/// StatsWeekdayCard 同视觉族; 月标签按日历回算槽位所属月份 (最后一格=
/// 今天所在月), 与纯函数槽序同义。
private struct StatsMonthTrendCard: View {
    let bins: [Int]
    let peak: Int

    private var monthLabels: [String] {
        let cal = Calendar.current
        let anchor = cal.date(from: cal.dateComponents([.year, .month], from: Date()))
            ?? Date()
        return (0..<bins.count).map { offset in
            let d = cal.date(byAdding: .month, value: offset - (bins.count - 1), to: anchor) ?? anchor
            return "\(cal.component(.month, from: d))月"
        }
    }

    private var headline: String {
        let name = bins.indices.contains(peak) ? monthLabels[peak] : ""
        return "最常听月份\(name)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(headline)
                .font(.headline)
                .foregroundStyle(.white)
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(Array(bins.enumerated()), id: \.offset) { index, count in
                    VStack(spacing: 4) {
                        Capsule()
                            .fill(index == peak && count > 0 ? Color.yellow : PlayerStyle.surface)
                            .frame(width: 16, height: barHeight(index))
                        Text(bins.indices.contains(index) ? monthLabels[index] : "?")
                            .font(.system(size: 10))
                            .foregroundStyle(PlayerStyle.muted)
                            .minimumScaleFactor(0.6)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(16)
        .background(PlayerStyle.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func barHeight(_ index: Int) -> CGFloat {
        let count = bins.indices.contains(index) ? bins[index] : 0
        guard count > 0 else { return 4 }
        let maxCount = max(bins.max() ?? 1, 1)
        return 10 + 40 * CGFloat(count) / CGFloat(maxCount)
    }
}

/// feat 231 收听纪录卡: 全史最忙单日/单月两行, 无窗口截断。233 补首听
/// 第三行, 236 补末听第四行 (firstListen 的镜像——起点之后回答终点)。
/// 237 补最长空窗第五行 (streakDays 的负像——回答「最久断了几天」)。
/// 格式走 Calendar 组件反推 (无 DateFormatter), 与月份标签同门。
private struct StatsRecordCard: View {
    let dayText: String
    let dayCount: Int
    let monthText: String
    let monthCount: Int
    let firstText: String?
    let lastText: String?
    let gapDays: Int?
    let streakDays: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("收听纪录")
                .font(.headline)
                .foregroundStyle(.white)
            HStack(spacing: 12) {
                Image(systemName: "sun.max")
                    .font(.system(size: 18))
                    .foregroundStyle(PlayerStyle.muted)
                    .frame(width: 32)
                VStack(alignment: .leading, spacing: 3) {
                    Text("最忙一天")
                        .font(.system(size: 12))
                        .foregroundStyle(PlayerStyle.muted)
                    Text(dayText)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                Spacer()
                Text("\(dayCount) 次")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.yellow)
            }
            Divider()
            HStack(spacing: 12) {
                Image(systemName: "calendar")
                    .font(.system(size: 18))
                    .foregroundStyle(PlayerStyle.muted)
                    .frame(width: 32)
                VStack(alignment: .leading, spacing: 3) {
                    Text("最忙一月")
                        .font(.system(size: 12))
                        .foregroundStyle(PlayerStyle.muted)
                    Text(monthText)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                Spacer()
                Text("\(monthCount) 次")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.yellow)
            }
            if let first = firstText {
                // feat 233 首听行: 与最忙两行同骨架, 无计数徽章——首听
                // 只回答「哪一天开始」, 不回答「多少次」。
                Divider()
                HStack(spacing: 12) {
                    Image(systemName: "flag")
                        .font(.system(size: 18))
                        .foregroundStyle(PlayerStyle.muted)
                        .frame(width: 32)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("首听于")
                            .font(.system(size: 12))
                            .foregroundStyle(PlayerStyle.muted)
                        Text(first)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                    Spacer()
                }
            }
            if let last = lastText {
                // feat 236 末听行: 首听行的镜像面——回答「最近哪天还听」,
                // 同无计数徽章。
                Divider()
                HStack(spacing: 12) {
                    Image(systemName: "waveform")
                        .font(.system(size: 18))
                        .foregroundStyle(PlayerStyle.muted)
                        .frame(width: 32)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("末听于")
                            .font(.system(size: 12))
                            .foregroundStyle(PlayerStyle.muted)
                        Text(last)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                    Spacer()
                }
            }
            if let gap = gapDays {
                // feat 237 最长空窗行: 日期行同骨架, 值是「N 天」非日期——
                // 回答「最久连续断了几天」(streakDays 的负像)。
                Divider()
                HStack(spacing: 12) {
                    Image(systemName: "hourglass")
                        .font(.system(size: 18))
                        .foregroundStyle(PlayerStyle.muted)
                        .frame(width: 32)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("最长空窗")
                            .font(.system(size: 12))
                            .foregroundStyle(PlayerStyle.muted)
                        Text("\(gap) 天")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                    Spacer()
                }
            }
            if let streak = streakDays {
                // feat 238 最长连听行: 日期行同骨架, 值是「N 天」非日期——
                // 回答「最久连续听了几天」(237 空窗的负像, 全史极值不随
                // today 衰减故无 today 注入)。
                Divider()
                HStack(spacing: 12) {
                    Image(systemName: "flame")
                        .font(.system(size: 18))
                        .foregroundStyle(PlayerStyle.muted)
                        .frame(width: 32)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("最长连听")
                            .font(.system(size: 12))
                            .foregroundStyle(PlayerStyle.muted)
                        Text("\(streak) 天")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                    Spacer()
                }
            }
        }
        .padding(16)
        .background(PlayerStyle.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

/// Record card date spellings from Calendar components: 「M月d日」 for the
/// day row, 「yyyy年M月」 for the month row and 「yyyy年M月d日」 for the
/// first-listen (feat 233) and last-listen (feat 236) rows.
private func recordText(_ date: Date, unit: Calendar.Component) -> String {
    let cal = Calendar.current
    if unit == .day {
        return "\(cal.component(.month, from: date))月\(cal.component(.day, from: date))日"
    }
    if unit == .year {
        return "\(cal.component(.year, from: date))年\(cal.component(.month, from: date))月\(cal.component(.day, from: date))日"
    }
    return "\(cal.component(.year, from: date))年\(cal.component(.month, from: date))月"
}

/// feat 232 收听概览卡: 跨度/曲种/日均三格一行 (YTM 概览骨架)。跨度空
/// 集显示「暂无」; 曲种与日均恒有数值 (零集给 0 种/0 次, 与累计播放
/// hero 卡同语义)。
private struct StatsOverviewCard: View {
    let spanDays: Int?
    let uniqueTracks: Int
    let dailyAverage: Int

    var body: some View {
        HStack(spacing: 0) {
            overviewCell(title: "收听跨度", value: spanDays.map { "\($0) 天" } ?? "暂无")
            overviewCell(title: "听过曲种", value: "\(uniqueTracks) 种")
            overviewCell(title: "日均播放", value: "\(dailyAverage) 次")
        }
        .padding(.vertical, 14)
        .background(PlayerStyle.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func overviewCell(title: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(PlayerStyle.muted)
            Text(value)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
    }
}

/// One stats rank row for an artist: the rank chip, the name, and the
/// aggregated play-count badge — the artists sibling of RecapRow.
/// feat 234 最常听专辑的行: 与艺人榜行同骨架——名次片 + 专辑名 + 计数
/// 胶囊, 视觉上与艺人榜同族。
private struct StatsAlbumRow: View {
    let rank: Int
    let row: (name: String, count: Int)

    var body: some View {
        HStack(spacing: 12) {
            Text("\(rank)")
                .font(.headline.monospacedDigit())
                .foregroundStyle(rank <= 3 ? .white : PlayerStyle.muted)
                .frame(width: 24)
            Text(row.name)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
            Spacer(minLength: 8)
            Text("\(row.count) 次")
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(PlayerStyle.surface)
                .clipShape(Capsule())
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }
}

/// feat 235 收听次数分布: 四桶并列卡——每格「曲种数」对应一个播放
/// 次数区间 (恰 1 / 恰 2 / 3–5 / 6+), 与概览卡同族的格状卡。
private struct StatsCountBucketsCard: View {
    let buckets: [Int]

    private static let titles = ["1 次", "2 次", "3–5 次", "6 次以上"]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(buckets.indices, id: \.self) { i in
                bucketCell(title: Self.titles[i], value: "\(buckets[i])")
            }
        }
        .padding(.vertical, 14)
        .background(PlayerStyle.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func bucketCell(title: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(PlayerStyle.muted)
            Text(value)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct StatsArtistRow: View {
    let rank: Int
    let row: (name: String, count: Int)

    var body: some View {
        HStack(spacing: 12) {
            Text("\(rank)")
                .font(.headline.monospacedDigit())
                .foregroundStyle(rank <= 3 ? .white : PlayerStyle.muted)
                .frame(width: 24)
            Text(row.name)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
            Spacer(minLength: 8)
            Text("\(row.count) 次")
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(PlayerStyle.surface)
                .clipShape(Capsule())
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }
}
