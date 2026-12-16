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

/// One stats rank row for an artist: the rank chip, the name, and the
/// aggregated play-count badge — the artists sibling of RecapRow.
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
