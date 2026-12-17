import SwiftUI

/// feat 267 播放页相关歌曲（YTM now-playing 的 related 面）：以在播曲
/// 的 bvid 拉 relatedVideos，经 playlistSuggestionAdmissions 准入漏斗
/// （130 已钉测的三面剔除+去重截断，existing 只含在播曲自身）进列表。
/// 行点击走 playSearchResult 真路径接管播放——换曲后 shelf 按新 target
/// 重拉。加载由 .task(id:) 自驱，同曲重入 target 命中即短路不重拉。
struct RelatedSongsView: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            relatedToolbar
            if player.playerRelatedRows.isEmpty {
                relatedAvailability
            } else {
                List {
                    ForEach(player.playerRelatedRows, id: \.item.bvid) { row in
                        Button {
                            Task { await player.playRelatedRow(row) }
                        } label: {
                            HStack(spacing: 12) {
                                CachedArtwork(url: row.item.pic) { image in
                                    image.resizable().aspectRatio(contentMode: .fill)
                                } placeholder: {
                                    Color(uiColor: .systemGray5)
                                }
                                .frame(width: 44, height: 44)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(row.item.title)
                                        .font(.body)
                                        .lineLimit(1)
                                    Text(row.item.author)
                                        .font(.caption)
                                        .foregroundStyle(Color(uiColor: .secondaryLabel))
                                        .lineLimit(1)
                                }
                                Spacer()
                                Image(systemName: "play.circle")
                                    .foregroundStyle(Color(uiColor: .secondaryLabel))
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
        .foregroundStyle(.white)
        .background((player.themeColor ?? PlayerStyle.background).ignoresSafeArea())
        .task(id: player.trackSelection) {
            await player.loadPlayerRelated()
        }
        .onAppear {
            player.note("related songs appeared rows=" + String(player.playerRelatedRows.count))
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

    @ViewBuilder
    private var relatedAvailability: some View {
        ContentUnavailableView("暂无相关歌曲", systemImage: "sparkles.rectangle.stack")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
