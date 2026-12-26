import SwiftUI

struct RelatedSongsView: View {
    @Environment(MusicPlayerModel.self) private var player
    @State private var videoLookup = VideoLookup()
    @State private var pending: Set<String> = []

    var body: some View {
        Section {
            if let rows = player.playerRelatedRows {
                if rows.isEmpty {
                    HStack {
                        Text("暂无可播放的相关歌曲").foregroundStyle(.secondary)
                        Spacer()
                        Button("重试") { Task { await player.loadPlayerRelated(retry: true) } }
                            .buttonStyle(.borderless)
                    }
                } else {
                    ForEach(rows, id: \.item.bvid) { row in
                        relatedRow(row)
                    }
                }
            } else {
                ProgressView("正在加载相关歌曲")
                    .frame(maxWidth: .infinity)
                    .task(id: player.relatedSeed?.bvid) { await player.loadPlayerRelated() }
            }
        } header: {
            Text("自动续播 · 相关歌曲")
        }
        .onChange(of: player.relatedSeed?.bvid) { videoLookup.cancel() }
        .onDisappear { videoLookup.cancel() }
    }

    private func perform(_ action: VideoAction, on row: BiliRelatedRow) {
        let bvid = row.item.bvid
        pending.insert(bvid)
        Task {
            defer { pending.remove(bvid) }
            await videoLookup.resolve(row.item, using: player, action: action, fallbackCID: row.cid)
        }
    }

    private func relatedRow(_ row: BiliRelatedRow) -> some View {
        let opening = pending.contains(row.item.bvid)
        return Button {
            perform(.open, on: row)
        } label: {
            TrackActionLabel(title: row.item.title, artist: row.item.author, artwork: row.item.pic,
                             icon: "play.circle", pending: opening)
        }
        .buttonStyle(.plain)
        .disabled(opening)
        .contextMenu {
            VideoMenuActions(item: row.item, track: nil, offersNext: row.item.bvid != player.track.bvid) {
                perform($0, on: row)
            }
            .disabled(opening)
        }
    }
}
