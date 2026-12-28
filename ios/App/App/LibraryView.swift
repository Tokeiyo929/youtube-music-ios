import SwiftUI

private enum LibraryPage: Hashable {
    case favorites, liked, history, stats, cache
}

/// A library destination uses the tab's navigation stack. Standalone sheets
/// (for example the folder picker) still own their navigation stack.
struct LibraryPageStack<Content: View>: View {
    let embedded: Bool
    let content: Content

    init(embedded: Bool, @ViewBuilder content: () -> Content) {
        self.embedded = embedded
        self.content = content()
    }

    @ViewBuilder var body: some View {
        if embedded {
            content.toolbar(.visible, for: .navigationBar)
        } else {
            NavigationStack { content }
        }
    }
}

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
                                       ids: player.bilibiliFavBvids, page: .favorites)
                            collection("点赞", sleeve: "LikedSleeve", detail: "\(player.likedBvids.count) 首歌",
                                       ids: player.likedBvids, page: .liked)
                        }
                        .padding(.bottom, 29)
                        VStack(spacing: 4) {
                            entry("历史", icon: "clock.arrow.circlepath", detail: "\(player.recentBvids.count) 条播放记录",
                                  page: .history, cover: historyCover)
                            entry("统计", icon: "chart.bar", detail: "累计播放 \(ListenStats.totalPlays(player.playCounts)) 次",
                                  page: .stats)
                            entry("缓存", icon: "arrow.down.to.line",
                                  detail: "\(player.cachedTracks.count) 首歌 · \(StreamCache.formattedSize(player.cacheBytesUsed))",
                                  page: .cache)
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
            .navigationDestination(for: LibraryPage.self) { page in
                switch page {
                case .favorites: FavFoldersPage(title: "收藏", embedded: true)
                case .liked: SavedTracksPage(embedded: true)
                case .history: HistoryPage(embedded: true)
                case .stats: LibraryStatsPage(embedded: true)
                case .cache: CacheView(embedded: true)
                }
            }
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
                            page: LibraryPage) -> some View {
        let cover = ids.isEmpty ? nil : player.libraryTracks.first { ids.contains($0.bvid) }?.artworkURL
        return NavigationLink(value: page) {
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

    private func entry(_ title: String, icon: String, detail: String, page: LibraryPage,
                       cover: URL? = nil) -> some View {
        NavigationLink(value: page) {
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
