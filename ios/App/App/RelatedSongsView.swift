import SwiftUI

/// These rows continue the existing queue. They are committed only on
/// selection or when playback advances beyond the last queued track.
struct RelatedSongsView: View {
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        if let rows = player.playerRelatedRows {
            if rows.isEmpty {
                HStack {
                    Text("暂无可自动续播的歌曲").foregroundStyle(.secondary)
                    Spacer()
                    Button("重试") { Task { await player.loadPlayerRelated(retry: true) } }
                        .buttonStyle(.borderless)
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            } else {
                ForEach(rows, id: \.item.bvid) { row in
                    QueueRow(item: MusicPlayerModel.searchTrack(row.item, cid: row.cid),
                             icon: "music.note", interaction: .related)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
            }
        } else {
            ProgressView()
                .frame(maxWidth: .infinity)
                .accessibilityLabel("正在加载续播歌曲")
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .task(id: player.relatedSeed?.bvid) { await player.loadPlayerRelated() }
        }
    }
}
