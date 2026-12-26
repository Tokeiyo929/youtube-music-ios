import SwiftUI

struct LibraryView: View {
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    HStack(alignment: .top, spacing: 12) {
                        collection("收藏", icon: "star.fill", detail: "B 站收藏夹",
                                   colors: [Color(red: 1, green: 0.62, blue: 0.35), .pink,
                                            Color(red: 0.56, green: 0.05, blue: 0.25)],
                                   sheet: .favorites)
                        collection("点赞", icon: "hand.thumbsup.fill", detail: "\(player.likedBvids.count) 首歌",
                                   colors: [Color(red: 0.36, green: 0.8, blue: 0.99), .indigo,
                                            Color(red: 0.29, green: 0.1, blue: 0.57)],
                                   sheet: .liked)
                    }
                    VStack(spacing: 16) {
                        entry("历史", icon: "clock.arrow.circlepath", detail: "\(player.recentBvids.count) 条播放记录",
                              sheet: .history, cover: historyCover)
                        entry("统计", icon: "chart.bar.fill", detail: "累计播放 \(ListenStats.totalPlays(player.playCounts)) 次",
                              sheet: .stats)
                        entry("缓存", icon: "arrow.down.circle",
                              detail: "\(player.cachedTracks.count) 首歌 · \(StreamCache.formattedSize(player.cacheBytesUsed))",
                              sheet: .cache)
                    }
                }
                .frame(maxWidth: 520)
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
            .background(alignment: .top) {
                LinearGradient(colors: [.pink.opacity(0.12), .clear],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: 310)
                    .ignoresSafeArea(edges: .top)
            }
            .navigationTitle("曲库")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var historyCover: URL? {
        guard let id = player.recentBvids.first else { return nil }
        return player.historyTrack(bvid: id)?.artworkURL
    }

    private func collection(_ title: String, icon: String, detail: String,
                            colors: [Color], sheet: PlayerSheet) -> some View {
        Button { player.presentedSheet = sheet } label: {
            VStack(alignment: .leading, spacing: 10) {
                LibraryCover(icon: icon, colors: colors)
                caption(title, detail: detail)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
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
                .frame(width: 56, height: 56)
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
            }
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

private struct LibraryCover: View {
    let icon: String
    let colors: [Color]

    var body: some View {
        LinearGradient(colors: colors, startPoint: .topTrailing, endPoint: .bottomLeading)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                GeometryReader { proxy in
                    let side = proxy.size.width
                    ZStack {
                        ForEach(0..<7, id: \.self) { i in
                            let scale = 0.64 + 0.1 * CGFloat(i)
                            Circle()
                                .stroke(.white.opacity(0.14), lineWidth: 0.75)
                                .frame(width: side * scale, height: side * scale)
                        }
                        Image(systemName: icon)
                            .font(.system(size: side * 0.32, weight: .semibold))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.12), radius: 6, y: 3)
                    }
                    .frame(width: side, height: side)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .accessibilityHidden(true)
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
                .foregroundStyle(isSelected ? Color.white : Color.primary)
                .padding(.horizontal, 12)
                .frame(height: 28)
                .background(isSelected
                                ? AnyShapeStyle(Color.accentColor)
                                : AnyShapeStyle(.quaternary),
                            in: Capsule())
        }
    }
}
