import SwiftUI

struct HomeFeedView: View {
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    speedDialShelf
                    startTiles
                    let forgotten = forgottenTracks
                    if !forgotten.isEmpty { forgottenShelf(forgotten) }
                    let recent = recentTracks
                    if !recent.isEmpty { recentShelf(recent) }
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
                        player.showTab(.search)
                    } label: { Image(systemName: "magnifyingglass") }
                        .accessibilityLabel("搜索")
                }
            }
        }
    }

    // MARK: - 快乐开始 (YTM's Start radio tiles)

    private struct RadioTile: Identifiable {
        let id: String
        let title: String
        let colors: [Color]
        let enabled: Bool
        /// 换一批 affordance (feat 253): non-nil renders the reroll button
        /// on the tile. `var` (not `let`) keeps it inside the memberwise
        /// init as a defaulted parameter — a defaulted `let` is excluded
        /// from the memberwise init entirely and every `shuffle:` call
        /// site fails with "extra arguments".
        var shuffle: (() -> Void)? = nil
        let action: () -> Void
    }

    // MARK: - Speed dial (feat 153, YTM's home Speed dial)

    /// The pinned playlists as quick-launch tiles above the Start radio
    /// row — YTM's Speed dial sits at the top of home. The strip reads
    /// SpeedDialPlan so every rule (pinned only, empty out, caller order,
    /// eight-tile cap) stays pinned in the core test layer, and hides
    /// entirely when nothing qualifies so an unpinned home keeps the
    /// pre-existing surface byte for byte. A tile taps through to the
    /// shortcut playlist entry — the same one Siri uses — so
    /// playback never forks into a derived queue.
    @ViewBuilder
    private var speedDialShelf: some View {
        let tiles = SpeedDialPlan.tiles(
            playlists: player.playlists,
            isPinned: { PinnedPlaylistStore.isPinned($0) })
        if !tiles.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Speed dial").font(.title3.bold())
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(tiles, id: \.name) { tile in
                            Button {
                                Task { await player.playShortcutPlaylist(tile.name) }
                            } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(tile.name)
                                        .font(.subheadline.weight(.semibold))
                                        .lineLimit(1)
                                    Text("\(tile.trackCount) 首")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .padding(12)
                                .frame(width: 148, alignment: .leading)
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(.quaternary.opacity(0.45)))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("播放歌单 \(tile.name)")
                        }
                    }
                }
            }
        }
    }

    private var startTiles: some View {
        let tiles = [
            RadioTile(id: "daily", title: "每日混合",
                      colors: [Color(red: 0.29, green: 0.36, blue: 0.85), Color(red: 0.55, green: 0.28, blue: 0.78)],
                      enabled: true,
                      shuffle: { player.reshuffleDailyMix() }) {
                Task { await player.playDailyMix() }
            },
            RadioTile(id: "supermix", title: "超级混合",
                      colors: [Color(red: 0.76, green: 0.22, blue: 0.35), Color(red: 0.86, green: 0.44, blue: 0.16)],
                      enabled: true,
                      shuffle: { player.rerollSupermix() }) {
                Task { await player.playSupermix() }
            },
            RadioTile(id: "hot", title: "热门歌曲",
                      colors: [Color(red: 0.13, green: 0.55, blue: 0.43), Color(red: 0.20, green: 0.68, blue: 0.34)],
                      enabled: true) {
                Task { await player.playHotChart() }
            },
            RadioTile(id: "shuffled", title: "曲库随机",
                      colors: [Color(red: 0.18, green: 0.42, blue: 0.74), Color(red: 0.11, green: 0.62, blue: 0.75)],
                      enabled: !player.libraryTracks.isEmpty) {
                Task { await player.playLibraryShuffled(indices: player.visibleLibraryIndices()) }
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
                            if let shuffle = tile.shuffle {
                                // 换一批 (feat 253, YTM tile 的 refresh): 内层
                                // Button 命中区独占, 外层播卡不误触。重排走
                                // model 计数器, 池内容即换。
                                Button {
                                    shuffle()
                                } label: {
                                    Image(systemName: "arrow.triangle.2.circlepath")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(.white.opacity(0.85))
                                        .padding(7)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("换一批 \(tile.title)")
                            }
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

    // MARK: - 久未听的点赞 shelf

    /// Liked tracks whose last play is older than the plan's threshold,
    /// ordered stale-first. Resolution goes through the history store —
    /// the plan only admits bvids that have a last-played timestamp, so
    /// every survivor resolves there; unplayed likes never enter.
    private var forgottenTracks: [DemoTrack] {
        let bvids = ForgottenFavoritesPlan.forgottenBvids(
            liked: player.likedBvids,
            lastPlayed: player.lastPlayedTable,
            now: Date().timeIntervalSince1970)
        return Array(bvids.lazy.compactMap { player.historyTrack(bvid: $0) }.prefix(12))
    }

    private func forgottenShelf(_ tracks: [DemoTrack]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("久未听的点赞")
                .font(.title3.weight(.bold))
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(tracks, id: \.bvid) { track in
                        Button {
                            Task { await player.playLibraryTrack(track) }
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                CachedArtwork(url: track.artworkURL) { image in
                                    image.resizable().scaledToFill()
                                } placeholder: {
                                    Color.gray.opacity(0.3)
                                }
                                .frame(width: 132, height: 132)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                Text(player.displayName(for: track))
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
        .accessibilityLabel("久未听的点赞")
    }

    // MARK: - 最近播放 shelf

    private var recentTracks: [DemoTrack] {
        Array(player.recentBvids.lazy.compactMap { player.historyTrack(bvid: $0) }.prefix(12))
    }

    private func recentShelf(_ tracks: [DemoTrack]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("最近播放")
                .font(.title3.weight(.bold))
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(tracks, id: \.bvid) { track in
                        Button {
                            Task { await player.playLibraryTrack(track) }
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                CachedArtwork(url: track.artworkURL) { image in
                                    image.resizable().scaledToFill()
                                } placeholder: {
                                    Color.gray.opacity(0.3)
                                }
                                .frame(width: 132, height: 132)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                Text(player.displayName(for: track))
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
                LazyHStack(spacing: 12) {
                    ForEach(player.playlists, id: \.name) { playlist in
                        NavigationLink {
                            PlaylistDetailView(name: playlist.name)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                CachedArtwork(url: player.playlistCoverURL(for: playlist.name)) { image in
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
