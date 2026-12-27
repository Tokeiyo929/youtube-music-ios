import SwiftUI

struct LibraryView: View {
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                header
                    .padding(.horizontal)
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("曲库").font(PlayerStyle.heading)
                            .accessibilityAddTraits(.isHeader)
                            .padding(.vertical)
                        HStack(alignment: .top, spacing: 20) {
                            collection("收藏", sleeve: "FavoriteSleeve", detail: "B 站收藏夹",
                                       ids: player.bilibiliFavBvids, sheet: .favorites)
                            collection("点赞", sleeve: "LikedSleeve", detail: "\(player.likedBvids.count) 首歌",
                                       ids: player.likedBvids, sheet: .liked)
                        }
                        .padding(.bottom, 29)
                        VStack(spacing: 8) {
                            entry("历史", icon: "clock.arrow.circlepath", detail: "\(player.recentBvids.count) 条播放记录",
                                  sheet: .history, cover: historyCover)
                            entry("统计", icon: "chart.bar", detail: "累计播放 \(ListenStats.totalPlays(player.playCounts)) 次",
                                  sheet: .stats)
                            entry("缓存", icon: "arrow.down.to.line",
                                  detail: "\(player.cachedTracks.count) 首歌 · \(StreamCache.formattedSize(player.cacheBytesUsed))",
                                  sheet: .cache)
                        }
                    }
                    .padding(.horizontal)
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
        HStack(spacing: 0) {
            Image(systemName: "play.circle")
                .font(.system(size: 18))
                .frame(width: 22, height: 22)
                .background(.red, in: Circle())
                .accessibilityHidden(true)
            Text("Music").font(.system(size: 22, weight: .heavy)).padding(.leading, 3)
            Spacer(minLength: 0)
            RoutePicker().frame(width: 44, height: 44).accessibilityLabel("隔空播放")
            Button { player.selectedTab = .search } label: {
                Image(systemName: "magnifyingglass").font(.system(size: 21))
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("搜索")
            Button { player.isAccountPresented = true } label: {
                Image(systemName: "person.crop.circle.fill").font(.system(size: 24))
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
                    .clipShape(RoundedRectangle(cornerRadius: 7))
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
            HStack(spacing: 20) {
                CachedArtwork(url: cover) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    PlayerStyle.bar.overlay { Image(systemName: icon).font(.title2) }
                }
                .frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 7))
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 7) {
                    Text(title).font(PlayerStyle.songTitle)
                    Text(detail).font(PlayerStyle.songSubtitle).foregroundStyle(Color(uiColor: .lightGray))
                        .lineLimit(1).minimumScaleFactor(0.75)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.body)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 65)
            .contentShape(Rectangle())
        }
        .accessibilityElement(children: .combine)
    }
}

/// 排序 pills 的单颗胶囊 (feat 248/249 两页同型): nil 候选显示「默认」,
/// 选中态 accent 实底白字。抽 struct 把 label 修饰链整体移出使用点 body
/// 的推断预算——49830373977 两处残崖 (拆 var+锚点常量仍超) 的终局解。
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
