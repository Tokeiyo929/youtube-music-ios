import SwiftUI

struct RelatedSongsView: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    @State private var failedFor: String?
    @State private var pending: (row: BiliRelatedRow, action: SearchVideoAction)?

    var body: some View {
        VStack(spacing: 0) {
            relatedToolbar
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .foregroundStyle(.white)
        .background((player.themeColor ?? PlayerStyle.background).ignoresSafeArea())
        .onChange(of: player.track.bvid) { pending = nil }
        .task(id: pending?.row.item.bvid) {
            guard let (row, action) = pending else { return }
            let pages = (try? await player.videoPages(row.item.bvid)) ?? []
            await player.handleVideo(row.item, pages: pages, fallbackCID: row.cid, action: action)
            if !Task.isCancelled { pending = nil }
        }
    }

    @ViewBuilder
    private var content: some View {
        if let rows = player.playerRelatedRows {
            if rows.isEmpty {
                ContentUnavailableView("暂无相关歌曲", systemImage: "sparkles.rectangle.stack")
            } else {
                List(rows, id: \.item.bvid) { row in
                    let opening = pending?.row.item.bvid == row.item.bvid
                    Button {
                        pending = (row, .open)
                    } label: {
                        TrackActionLabel(title: row.item.title, artist: row.item.author, artwork: row.item.pic,
                                         icon: "play.circle", pending: opening)
                    }
                    .buttonStyle(.plain)
                    .disabled(opening)
                    .contextMenu {
                        VideoMenuActions(item: row.item, track: nil, offersNext: row.item.bvid != player.track.bvid) {
                            pending = (row, $0)
                        }
                        .disabled(opening)
                    }
                    .listRowBackground(Color.clear)
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        } else if failedFor == player.track.bvid {
            VStack(spacing: 12) {
                Text("无法加载相关歌曲")
                Button("重试") { failedFor = nil }
                    .buttonStyle(.bordered)
            }
        } else {
            ProgressView("正在加载相关歌曲")
                .tint(.white)
                .task(id: player.track.bvid) {
                    do {
                        try await player.loadPlayerRelated()
                    } catch {
                        if !Task.isCancelled { failedFor = player.track.bvid }
                    }
                }
        }
    }

    private var relatedToolbar: some View {
        HStack(spacing: 8) {
            Text("相关歌曲").font(.title2.bold())
            Spacer()
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("关闭相关歌曲")
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }
}
