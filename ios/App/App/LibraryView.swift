import SwiftUI

struct LibraryView: View {
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 29) {
                    HStack(spacing: 6) {
                        Image(systemName: "music.note.list")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 26, height: 26)
                            .background(Color.red, in: Circle())
                            .accessibilityHidden(true)
                        Text("曲库").font(PlayerStyle.heading)
                            .accessibilityAddTraits(.isHeader)
                    }
                    .frame(minHeight: 44)
                    HStack(alignment: .top, spacing: PlayerStyle.rowGap) {
                        collection("收藏", icon: "star.fill", detail: "B 站收藏夹",
                                   ids: player.bilibiliFavBvids, colors: [.orange, .red], sheet: .favorites)
                        collection("点赞", icon: "hand.thumbsup.fill", detail: "\(player.likedBvids.count) 首歌",
                                   ids: player.likedBvids, colors: [.indigo, .blue], sheet: .liked)
                    }
                    VStack(spacing: 12) {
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
                .padding(.top, 12)
                .padding(.bottom, 29)
                .frame(maxWidth: 680, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .background(alignment: .top) {
                LinearGradient(colors: [Color(uiColor: .systemMint).opacity(0.58), .clear],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: 414)
                    .ignoresSafeArea(edges: .top)
            }
            .background(PlayerStyle.background.ignoresSafeArea())
            .foregroundStyle(.white)
            .buttonStyle(.plain)
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private func collection(_ title: String, icon: String, detail: String, ids: Set<String>,
                            colors: [Color], sheet: PlayerSheet) -> some View {
        let cover = ids.isEmpty ? nil : player.libraryTracks.first { ids.contains($0.bvid) }?.artworkURL
        return Button { player.presentedSheet = sheet } label: {
            VStack(alignment: .leading, spacing: 7) {
                Color.clear.aspectRatio(1, contentMode: .fit)
                    .overlay {
                        CachedArtwork(url: cover) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                                .overlay { Image(systemName: icon).font(.system(size: 48, weight: .medium)) }
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .accessibilityHidden(true)
                Text(title).font(PlayerStyle.songTitle)
                Text(detail).font(.subheadline).foregroundStyle(PlayerStyle.muted)
            }
            .frame(maxWidth: 170, alignment: .leading)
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
            HStack(spacing: 12) {
                Image(systemName: icon).font(.system(size: 22))
                    .frame(width: 24)
                    .padding(.trailing, 17)
                    .accessibilityHidden(true)
                Text(title).font(.system(size: 18, weight: .semibold))
                Spacer(minLength: 0)
                if let cover {
                    CachedArtwork(url: cover) { image in
                        image.resizable().scaledToFill()
                            .frame(width: 30, height: 30)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                    } placeholder: { EmptyView() }
                    .accessibilityHidden(true)
                }
                Text(detail).font(.footnote).foregroundStyle(PlayerStyle.muted)
                    .multilineTextAlignment(.trailing)
                Image(systemName: "chevron.right").font(.body)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 48)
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
                .font(.caption.weight(.semibold))
                .foregroundStyle(isSelected ? Color(uiColor: .systemBackground) : Color.primary)
                .padding(.horizontal, 12)
                .frame(height: 34)
                .background(isSelected
                                ? AnyShapeStyle(Color.primary)
                                : AnyShapeStyle(.quaternary),
                            in: Capsule())
        }
    }
}
