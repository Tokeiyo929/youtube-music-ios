import SwiftUI

/// 56-nerdstats 播放诊断 (YTM ⋮ → Stats for nerds): 等宽行列表渲染
/// model 组装好的引擎状态行 (源挂载/音质/缓冲健康/时钟/开关), 数值随
/// 呈现时刻实时读——组装态留 model, 本视图零本地状态。
struct NerdStatsSheet: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(Array(player.nerdDiagnosticLines.enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(.system(.footnote, design: .monospaced))
                        .padding(.vertical, 6)
                }
            }
            .settingsList()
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

struct LibraryStatsPage: View {
    var embedded = false
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        let report = player.listeningReport
        LibraryPageStack(embedded: embedded) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if report.allRows.isEmpty {
                        Text("还没有播放记录")
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 32)
                    }
                    ForEach(report.allRows, id: \.bvid) { row in
                        VStack(alignment: .leading, spacing: 5) {
                            Text(row.title)
                                .font(PlayerStyle.songTitle)
                                .lineLimit(2)
                            Text("播放 \(row.count) 次  ·  累计时长 \(row.durationText)")
                                .font(PlayerStyle.songSubtitle.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 12)
                        .accessibilityElement(children: .combine)
                        if row.bvid != report.allRows.last?.bvid { Divider() }
                    }
                }
                .padding(.horizontal, PlayerStyle.margin)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
            .background(Color(uiColor: .systemBackground).ignoresSafeArea())
            .navigationTitle("统计")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: report.csv) {
                        Label("导出 CSV", systemImage: "square.and.arrow.up")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    // feat 334: 重置收听统计——284 族 pending 闸, 文案走
                    // StatsResetPrompt 纯函数单源; 空表无重置对象禁用。
                    Button("重置") { player.beginStatsReset() }
                        .disabled(report.allRows.isEmpty)
                }
            }
            .confirmationDialog(
                Text(PlaybackState.StatsResetPrompt.confirmTitle()),
                isPresented: Binding(
                    get: { player.pendingStatsReset },
                    set: { if !$0 { player.cancelStatsReset() } }
                ),
                titleVisibility: .visible
            ) {
                Button(PlaybackState.StatsResetPrompt.actionLabel(), role: .destructive) {
                    player.confirmStatsReset()
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text(PlaybackState.StatsResetPrompt.confirmMessage(count: report.allRows.count))
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let undo = player.statsResetUndoOffer() {
                    UndoBanner(message: undo.message) { player.undoStatsReset() }
                }
            }
        }
        .appColorScheme()
    }
}
