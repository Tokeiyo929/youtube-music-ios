import SwiftUI

struct HomeFeedView: View {
    @Environment(MusicPlayerModel.self) private var player
    @State private var daily: [DemoTrack] = []
    @State private var supermix: [DemoTrack] = []
    @State private var discoveries: [DemoTrack] = []
    @State private var randomLibrary: [DemoTrack] = []
    @State private var loading = false
    @State private var loadedSeed: String?
    @State private var loadedDay: Int?
    @State private var requestID = UUID()

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 26) {
                    if !daily.isEmpty {
                        HomeShelf(title: "每日混合", tracks: daily, compact: true) {
                            player.reshuffleDailyMix()
                        }
                    }
                    if supermix.count > 1 {
                        HomeShelf(title: "超级混合", tracks: supermix) {
                            player.rerollSupermix()
                        }
                    }
                    if daily.count < 4 && discoveries.isEmpty {
                        if loading {
                            ProgressView("正在加载推荐…").padding(.horizontal)
                        } else {
                            Button { Task { await loadRecommendations(force: true) } } label: {
                                Label("重新加载推荐", systemImage: "arrow.clockwise")
                                    .frame(minHeight: 44)
                            }
                            .padding(.horizontal)
                        }
                    }
                    let hot = songs(player.hotChartBvids)
                    if hot.count > 1 {
                        HomeShelf(title: "热门歌曲", tracks: hot, compact: true)
                    }
                    if randomLibrary.count > 1 {
                        HomeShelf(title: "曲库随机", tracks: randomLibrary) {
                            randomLibrary.shuffle()
                        }
                    }
                    let forgotten = forgottenTracks
                    if !forgotten.isEmpty {
                        HomeShelf(title: "久未听的点赞", tracks: forgotten)
                    }
                    if !player.playlists.isEmpty { playlistShelf.padding(.horizontal, 16) }
                }
                .padding(.bottom, 24)
            }
            .background(alignment: .top) {
                LinearGradient(colors: [.pink.opacity(0.12), .clear],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: 310)
                    .ignoresSafeArea(edges: .top)
            }
            .navigationTitle("首页")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { player.showTab(.search) } label: { Image(systemName: "magnifyingglass") }
                        .accessibilityLabel("搜索")
                }
            }
            .task { await loadRecommendations(force: false) }
            .refreshable {
                player.refreshHomeFeed()
                await loadRecommendations(force: true)
            }
            .onChange(of: player.mixReshuffles) { _, _ in rebuildDaily() }
            .onChange(of: player.supermixRolls) { _, _ in rebuildSupermix() }
        }
    }

    private func songs(_ ids: [String]) -> [DemoTrack] {
        ids.compactMap { player.libraryTrack(bvid: $0) }.filter(\.hasPlaybackSource)
    }

    private func rebuildDaily() {
        let step = discoveries.count > 3 ? 3 : 1
        let offset = (player.mixReshuffles * step) % max(1, discoveries.count)
        let rotated = Array(discoveries.dropFirst(offset)) + Array(discoveries.prefix(offset))
        daily = HomeMix.tracks(personal: songs(player.dailyMixBvids), discoveries: rotated,
                               fallback: player.mixReshuffles == 0 ? player.libraryTracks : randomLibrary, limit: 25)
    }

    private func rebuildSupermix() {
        let picks = HomeMix.tracks(personal: songs(player.supermixBvids), discoveries: discoveries,
                                   fallback: randomLibrary, limit: 30)
        let order = PlaybackState.libraryShuffleOrder(indices: Array(picks.indices),
                                                       seed: UInt64(player.supermixRolls) &+ 1)
        let firstPage = Set(daily.prefix(3).map(\.bvid))
        let shuffled = order.map { picks[$0] }
        var rows = shuffled.filter { !firstPage.contains($0.bvid) }
        rows += shuffled.filter { firstPage.contains($0.bvid) }
        if rows.count > 1, rows.first?.bvid == supermix.first?.bvid {
            let first = rows.removeFirst()
            rows.append(first)
        }
        supermix = rows
    }

    private func loadRecommendations(force: Bool) async {
        let seed = player.orderedLikedBvids.first ?? player.recentBvids.first ?? player.track.bvid
        let day = Int(Date().timeIntervalSince1970 / 86_400)
        if !force, loadedSeed == seed, loadedDay == day, !discoveries.isEmpty,
           randomLibrary.count == player.libraryTracks.count { return }
        randomLibrary = player.libraryTracks.filter(\.hasPlaybackSource).shuffled()
        let id = UUID()
        requestID = id
        loading = true
        defer { if requestID == id { loading = false } }
        rebuildDaily()
        rebuildSupermix()
        let rows = await player.homeRecommendations(seed: seed)
        guard !Task.isCancelled, requestID == id, !rows.isEmpty else { return }
        loadedSeed = seed
        loadedDay = day
        discoveries = rows
        rebuildDaily()
        rebuildSupermix()
    }

    private var forgottenTracks: [DemoTrack] {
        let bvids = ForgottenFavoritesPlan.forgottenBvids(
            liked: player.likedBvids,
            lastPlayed: player.lastPlayedTable,
            now: Date().timeIntervalSince1970)
        return Array(bvids.lazy.compactMap { player.historyTrack(bvid: $0) }.prefix(12))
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
                                Text("\(PlaylistTrackReference.videoKeys(playlist.bvids).count) 首")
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

private struct HomeShelf: View {
    @Environment(MusicPlayerModel.self) private var player
    let title: String
    let tracks: [DemoTrack]
    var compact = false
    var refresh: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Text(title)
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                if tracks.count > 1, let refresh {
                    Button(action: refresh) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.subheadline.weight(.semibold))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("换一批\(title)")
                }
                Button {
                    Task { await player.playTracks(tracks, keepCurrentItem: true, origin: title) }
                } label: {
                    Label("播放全部", systemImage: "play.fill")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 12)
                        .frame(height: 32)
                        .background(.primary.opacity(0.09), in: Capsule())
                        .frame(minHeight: 44)
                }
                .accessibilityLabel("播放全部\(title)")
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 16)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: compact ? 20 : 12) {
                    if compact {
                        ForEach(0..<((tracks.count + 2) / 3), id: \.self) { group in
                            VStack(spacing: 12) {
                                ForEach(group * 3..<min(group * 3 + 3, tracks.count), id: \.self) { index in
                                    song(index)
                                }
                            }
                            .containerRelativeFrame(.horizontal) { width, _ in
                                min(width - (tracks.count > 3 ? 52 : 32), 360)
                            }
                        }
                    } else {
                        ForEach(tracks.indices, id: \.self) { index in
                            song(index)
                        }
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, 16, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .id(tracks.first?.bvid)
        }
    }

    private func song(_ index: Int) -> some View {
        let track = tracks[index]
        let current = player.track.bvid == track.bvid && !player.queue.isEmpty
        return Button {
            Task { await player.selectListRow(at: index, in: tracks, origin: title) }
        } label: {
            if compact {
                HStack(spacing: 12) {
                    artwork(track, current: current, size: 56)
                    description(track, current: current)
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    artwork(track, current: current, size: 152)
                    description(track, current: current)
                }
                .frame(width: 152, alignment: .leading)
            }
        }
        .buttonStyle(.plain)
        .contextMenu { TrackMenuActions(track: track) }
        .accessibilityHint("从这首开始播放\(title)")
    }

    private func description(_ track: DemoTrack, current: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(track.title)
                .font(compact ? .body.weight(.medium) : .subheadline.weight(.medium))
                .foregroundStyle(current ? Color.pink : Color.primary)
                .lineLimit(compact ? 1 : 2)
            if !track.artist.isEmpty {
                Text(track.artist)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .multilineTextAlignment(.leading)
    }

    private func artwork(_ track: DemoTrack, current: Bool, size: CGFloat) -> some View {
        CachedArtwork(url: track.artworkURL) { image in
            image.resizable().scaledToFill()
        } placeholder: {
            let code = track.bvid.utf8.reduce(0) { ($0 * 31 + Int($1)) % 360 }
            let hue = Double((code * 137) % 360) / 360
            LinearGradient(colors: [Color(hue: hue, saturation: 0.48, brightness: 0.8),
                                    Color(hue: hue, saturation: 0.75, brightness: 0.34)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .overlay {
                    Image(systemName: "music.note").font(.title2).foregroundStyle(.white.opacity(0.8))
                }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: compact ? 7 : 10, style: .continuous))
        .overlay(alignment: .bottomTrailing) {
            if !compact || current {
                Image(systemName: current && player.isPlaying ? "waveform" : "play.fill")
                    .font(.caption.bold())
                    .foregroundStyle(.white)
                    .frame(width: 30, height: 30)
                    .background(.black.opacity(0.6), in: Circle())
                    .padding(compact ? 3 : 8)
            }
        }
        .accessibilityHidden(true)
    }
}
