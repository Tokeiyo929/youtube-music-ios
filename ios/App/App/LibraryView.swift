import SwiftUI

struct LibraryView: View {
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("曲库").font(.largeTitle.bold())
                        .frame(minHeight: 64, alignment: .leading)
                        .accessibilityAddTraits(.isHeader)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        collection("收藏", icon: "star.fill", detail: "B 站收藏夹",
                                   colors: [.orange, .pink], sheet: .favorites)
                        collection("点赞", icon: "hand.thumbsup.fill", detail: "\(player.likedBvids.count) 首歌",
                                   colors: [.blue, .indigo], sheet: .liked)
                    }
                    VStack(spacing: 0) {
                        entry("历史", icon: "clock.arrow.circlepath", detail: "\(player.recentBvids.count) 条播放记录",
                              sheet: .history, cover: historyCover)
                        entry("统计", icon: "chart.bar.fill", detail: "累计播放 \(ListenStats.totalPlays(player.playCounts)) 次",
                              sheet: .stats)
                        entry("缓存", icon: "arrow.down.circle",
                              detail: "\(player.cachedTracks.count) 首歌 · \(StreamCache.formattedSize(player.cacheBytesUsed))",
                              sheet: .cache)
                    }
                }
                .padding(.horizontal, PlayerStyle.margin)
                .padding(.bottom, 24)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var historyCover: URL? {
        guard let id = player.recentBvids.first else { return nil }
        return player.historyTrack(bvid: id)?.artworkURL
    }

    private func collection(_ title: String, icon: String, detail: String,
                            colors: [Color], sheet: PlayerSheet) -> some View {
        Button { player.presentedSheet = sheet } label: {
            VStack(alignment: .leading, spacing: 14) {
                Image(systemName: icon)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .accessibilityHidden(true)
                caption(title, detail: detail)
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 108, alignment: .leading)
            .background(
                LinearGradient(colors: [colors[0].opacity(0.22), colors[1].opacity(0.10)],
                               startPoint: .topLeading, endPoint: .bottomTrailing),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .accessibilityElement(children: .combine)
    }

    private func entry(_ title: String, icon: String, detail: String,
                       sheet: PlayerSheet, cover: URL? = nil) -> some View {
        Button { player.presentedSheet = sheet } label: {
            HStack(spacing: 12) {
                CachedArtwork(url: cover) { image in
                    image.resizable().scaledToFill()
                        .overlay(Color.black.opacity(0.45))
                } placeholder: {
                    cover == nil ? Color.primary.opacity(0.09) : Color.gray
                }
                .frame(width: PlayerStyle.art, height: PlayerStyle.art)
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                .overlay {
                    Image(systemName: icon)
                        .font(.title2.weight(.medium))
                        .foregroundStyle(cover == nil ? Color.primary : Color.white)
                        .shadow(color: cover == nil ? .clear : .black.opacity(0.5), radius: 2)
                }
                .accessibilityHidden(true)
                caption(title, detail: detail)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
            }
            .frame(minHeight: 64)
            .contentShape(Rectangle())
        }
        .accessibilityElement(children: .combine)
    }

    private func caption(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.body.weight(.medium))
            Text(detail).font(.footnote).foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.leading)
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
