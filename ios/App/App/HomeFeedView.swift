import SwiftUI

struct HomeFeedView: View {
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    speedDialShelf
                    startTiles
                    let resume = player.resumeCandidates()
                    if !resume.isEmpty { resumeShelf(resume) }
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
        let action: () -> Void
    }

    // MARK: - Speed dial (feat 153, YTM's home Speed dial)

    /// The pinned playlists as quick-launch tiles above the Start radio
    /// row — YTM's Speed dial sits at the top of home. The strip reads
    /// SpeedDialPlan so every rule (pinned only, empty out, caller order,
    /// eight-tile cap) stays pinned in the core test layer, and hides
    /// entirely when nothing qualifies so an unpinned home keeps the
    /// pre-existing surface byte for byte. A tile taps through to the
    /// shortcut playlist entry — the same one CarPlay and Siri use — so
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
                      enabled: !player.libraryTracks.isEmpty) {
                Task { await player.playLibraryShuffled(indices: player.visibleLibraryIndices()) }
            },
        ] + PlaybackState.CuratedStation.allCases.map { station in
            RadioTile(id: "station-\(station.rawValue)", title: station.title,
                      colors: stationTileColors(station),
                      enabled: stationEnabled(station)) {
                Task { await player.playCuratedStation(station) }
            }
        }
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

    // MARK: - 精选电台 tile 支持 (148)

    /// 站点 tile 的可用性:圈池函数以 limit 1 探测——池非空才可点,与
    /// 曲库随机 tile 的空曲库禁用同一契约。
    private func stationEnabled(_ station: PlaybackState.CuratedStation) -> Bool {
        let tracks = player.libraryTracks
        return !PlaybackState.curatedStationPool(
            station: station,
            bvids: tracks.map(\.bvid),
            durations: tracks.map(\.duration),
            counts: player.playCounts,
            seed: 0,
            limit: 1
        ).isEmpty
    }

    /// 站点主题色:UI 侧映射,不进 core(PlaybackState 在 Foundation-only
    /// 测试层编译,拿不到 SwiftUI 的 Color)。
    private func stationTileColors(_ station: PlaybackState.CuratedStation) -> [Color] {
        switch station {
        case .longform: return [Color(red: 0.10, green: 0.45, blue: 0.55), Color(red: 0.16, green: 0.30, blue: 0.68)]
        case .onRepeat: return [Color(red: 0.82, green: 0.62, blue: 0.16), Color(red: 0.88, green: 0.45, blue: 0.10)]
        case .discovery: return [Color(red: 0.58, green: 0.22, blue: 0.66), Color(red: 0.80, green: 0.30, blue: 0.50)]
        }
    }

    // MARK: - 继续播放 shelf (YTM's Continue watching row)

    private func resumeShelf(_ candidates: [(DemoTrack, Double)]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("继续播放")
                .font(.title3.weight(.bold))
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(candidates, id: \.0.bvid) { candidate in
                        Button {
                            Task { await player.playLibraryTrack(candidate.0) }
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                AsyncImage(url: candidate.0.artworkURL) { image in
                                    image.resizable().scaledToFill()
                                } placeholder: {
                                    Color.gray.opacity(0.3)
                                }
                                .frame(width: 132, height: 132)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                .overlay(alignment: .bottomLeading) {
                                    Text("上次播到 \(PlaybackState.clockText(candidate.1))")
                                        .font(.caption2.weight(.semibold))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 3)
                                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 6))
                                        .padding(6)
                                }
                                Text(candidate.0.title)
                                    .font(.footnote.weight(.medium))
                                    .foregroundStyle(Color.primary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                                Text(candidate.0.artist)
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
        .accessibilityLabel("继续播放")
    }

    // MARK: - 最近播放 shelf

    private var recentTracks: [DemoTrack] {
        Array(player.recentBvids.lazy.compactMap { player.libraryTrack(bvid: $0) }.prefix(12))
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
                LazyHStack(spacing: 12) {
                    ForEach(player.playlists, id: \.name) { playlist in
                        NavigationLink {
                            PlaylistDetailView(name: playlist.name)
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
