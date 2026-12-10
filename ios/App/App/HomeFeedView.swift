import SwiftUI

/// feat 99 (YTM's real home): the 首页 tab's feed surface. Shelves over
/// the model's own collections — 快乐开始 radio tiles, 最近播放, 我的歌单 —
/// every action reusing the model's takeover entry points. The feed holds
/// no playback state of its own; the player column stays mounted behind
/// the tab's ZStack while the feed shows.
struct HomeFeedView: View {
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    startTiles
                    if !recentIndices.isEmpty { recentShelf }
                    if !player.playlists.isEmpty { playlistShelf }
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 24)
            }
            .navigationTitle("首页")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        player.selectedTab = .search
                    } label: { Image(systemName: "magnifyingglass") }
                        .accessibilityLabel("搜索")
                }
            }
        }
    }

    // MARK: - 快乐开始 (YTM's Start radio tiles)

    /// The library's canonical default ordering — the same pure composite
    /// the 曲库 tab's 全部随机播放 rides, with every filter off, so the
    /// feed tile and the library button shuffle one identical sequence.
    private var libraryIndices: [Int] {
        PlaybackState.libraryVisibleIndices(
            rows: player.queue.enumerated().map { row in
                (index: row.offset,
                 title: row.element.title,
                 artist: row.element.artist,
                 duration: row.element.duration)
            },
            bvids: player.queue.map(\.bvid),
            counts: player.playCounts,
            recentBvids: player.recentBvids,
            likedBvids: player.likedBvids,
            followedArtists: player.followedArtists,
            query: "",
            likedOnly: false,
            followedOnly: false,
            sort: .title)
    }

    private struct RadioTile: Identifiable {
        let id: String
        let title: String
        let colors: [Color]
        let enabled: Bool
        let action: () -> Void
    }

    private var startTiles: some View {
        let tiles = [
            RadioTile(id: "daily", title: "每日混合",
                      colors: [Color(red: 0.29, green: 0.36, blue: 0.85), Color(red: 0.55, green: 0.28, blue: 0.78)],
                      enabled: true) {
                Task { await player.playDailyMix() }
            },
            RadioTile(id: "supermix", title: "超级混合",
                      colors: [Color(red: 0.76, green: 0.22, blue: 0.35), Color(red: 0.86, green: 0.44, blue: 0.16)],
                      enabled: true) {
                Task { await player.playSupermix() }
            },
            RadioTile(id: "hot", title: "热门歌曲",
                      colors: [Color(red: 0.13, green: 0.55, blue: 0.43), Color(red: 0.20, green: 0.68, blue: 0.34)],
                      enabled: true) {
                Task { await player.playHotChart() }
            },
            RadioTile(id: "shuffled", title: "曲库随机",
                      colors: [Color(red: 0.18, green: 0.42, blue: 0.74), Color(red: 0.11, green: 0.62, blue: 0.75)],
                      enabled: !libraryIndices.isEmpty) {
                Task { await player.playLibraryShuffled(indices: libraryIndices) }
            },
        ]
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 12),
                                   GridItem(.flexible(), spacing: 12)],
                         spacing: 12) {
            ForEach(tiles) { tile in
                Button {
                    tile.action()
                } label: {
                    VStack(alignment: .leading, spacing: 0) {
                        Spacer()
                        HStack(spacing: 6) {
                            Text(tile.title)
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Spacer()
                            Image(systemName: "play.circle.fill")
                                .font(.system(size: 20))
                                .foregroundStyle(.white.opacity(0.9))
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, minHeight: 112, alignment: .bottom)
                    .background(LinearGradient(colors: tile.colors,
                                               startPoint: .topLeading,
                                               endPoint: .bottomTrailing),
                                in: RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .disabled(!tile.enabled)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("快乐开始")
    }

    // MARK: - 最近播放 shelf

    /// Queue indices in most-recent-first order, capped to one shelf row
    /// worth of cards. bvids already in queue order → `play(at:)` rides
    /// the same takeover path every other surface uses.
    private var recentIndices: [Int] {
        player.recentBvids.compactMap { bvid in
            player.queue.firstIndex(where: { $0.bvid == bvid })
        }
        .prefix(12)
        .map { $0 }
    }

    private var recentShelf: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("最近播放")
                .font(.title3.weight(.bold))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(recentIndices, id: \.self) { index in
                        let track = player.queue[index]
                        Button {
                            Task { await player.play(at: index) }
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                AsyncImage(url: track.artworkURL) { image in
                                    image.resizable().scaledToFill()
                                } placeholder: {
                                    Color.gray.opacity(0.3)
                                }
                                .frame(width: 132, height: 132)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                Text(track.title)
                                    .font(.footnote.weight(.medium))
                                    .foregroundStyle(Color.primary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                                Text(track.artist)
                                    .font(.caption)
                                    .foregroundStyle(Color.secondary)
                                    .lineLimit(1)
                            }
                            .frame(width: 132)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("最近播放")
    }

    // MARK: - 我的歌单 shelf

    private var playlistShelf: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("我的歌单")
                .font(.title3.weight(.bold))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(player.playlists, id: \.name) { playlist in
                        Button {
                            Task { await player.playPlaylist(playlist.name) }
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                AsyncImage(url: player.playlistCoverURL(for: playlist.name)) { image in
                                    image.resizable().scaledToFill()
                                } placeholder: {
                                    ZStack {
                                        LinearGradient(colors: [Color(red: 0.29, green: 0.36, blue: 0.85),
                                                                Color(red: 0.55, green: 0.28, blue: 0.78)],
                                                       startPoint: .topLeading,
                                                       endPoint: .bottomTrailing)
                                        Image(systemName: "music.note.list")
                                            .font(.system(size: 26))
                                            .foregroundStyle(.white.opacity(0.85))
                                    }
                                }
                                .frame(width: 132, height: 132)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                Text(playlist.name)
                                    .font(.footnote.weight(.medium))
                                    .foregroundStyle(Color.primary)
                                    .lineLimit(1)
                                Text("\(playlist.bvids.count) 首")
                                    .font(.caption)
                                    .foregroundStyle(Color.secondary)
                            }
                            .frame(width: 132)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("我的歌单")
    }
}
