import SwiftUI

struct LibraryView: View {
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                header
                    .frame(maxWidth: 600)
                    .frame(maxWidth: .infinity)
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(alignment: .top, spacing: 14) {
                            collection("收藏", sleeve: "FavoriteSleeve", detail: "B 站收藏夹",
                                       ids: player.bilibiliFavBvids, sheet: .favorites)
                            collection("点赞", sleeve: "LikedSleeve", detail: "\(player.likedBvids.count) 首歌",
                                       ids: player.likedBvids, sheet: .liked)
                        }
                        .padding(.bottom, 29)
                        VStack(spacing: 4) {
                            entry("历史", icon: "clock.arrow.circlepath", detail: "\(player.recentBvids.count) 条播放记录",
                                  sheet: .history, cover: historyCover)
                            entry("统计", icon: "chart.bar", detail: "累计播放 \(ListenStats.totalPlays(player.playCounts)) 次",
                                  sheet: .stats)
                            entry("缓存", icon: "arrow.down.to.line",
                                  detail: "\(player.cachedTracks.count) 首歌 · \(StreamCache.formattedSize(player.cacheBytesUsed))",
                                  sheet: .cache)
                        }
                    }
                    .padding(.horizontal, PlayerStyle.margin)
                    .padding(.top, PlayerStyle.margin)
                    .padding(.bottom, 24)
                    .frame(maxWidth: 600, alignment: .leading)
                    .frame(maxWidth: .infinity)
                }
            }
            .musicPageBackground()
            .foregroundStyle(.white)
            .buttonStyle(.plain)
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var header: some View {
        MusicPageHeader {
            Text("曲库").font(PlayerStyle.heading).accessibilityAddTraits(.isHeader)
        } actions: {
            RoutePicker().frame(width: 44, height: 44).accessibilityLabel("隔空播放")
            Button { player.selectedTab = .search } label: {
                Image(systemName: "magnifyingglass")
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("搜索")
            Button { player.isAccountPresented = true } label: {
                Image(systemName: "person.crop.circle.fill").font(.system(size: 20))
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("账号")
        }
    }

    private func collection(_ title: String, sleeve: String, detail: String, ids: Set<String>,
                            sheet: PlayerSheet) -> some View {
        let cover = ids.isEmpty ? nil : player.libraryTracks.first { ids.contains($0.bvid) }?.artworkURL
        return Button { player.presentedSheet = sheet } label: {
            VStack(alignment: .leading, spacing: 7) {
                Color.clear.frame(width: 120, height: 120)
                    .overlay {
                        CachedArtwork(url: cover) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            Image(sleeve).resizable().scaledToFill()
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .accessibilityHidden(true)
                Text(title).font(PlayerStyle.songTitle).lineLimit(1)
                Text(detail).font(.subheadline).foregroundStyle(PlayerStyle.muted).lineLimit(1)
            }
            .frame(width: 120, alignment: .leading)
            .contentShape(Rectangle())
        }
        .accessibilityElement(children: .combine)
    }

    private var historyCover: URL? {
        guard let id = player.recentBvids.first else { return nil }
        return player.historyTrack(bvid: id)?.artworkURL
    }

    private func entry(_ title: String, icon: String, detail: String, sheet: PlayerSheet,
                       cover: URL? = nil) -> some View {
        Button { player.presentedSheet = sheet } label: {
            MusicEntryLabel(title: title, detail: detail) {
                CachedArtwork(url: cover) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Image(systemName: icon).resizable().scaledToFit()
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Library sorting shares the selection treatment with search and playback.
struct LibrarySortPill: View {
    let candidate: PlaybackState.LibrarySort?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(candidate.map { $0.label } ?? "默认")
                .musicFilter(selected: isSelected)
        }
    }
}
