import SwiftUI

struct MusicTabBackground: View {
    var body: some View {
        LinearGradient(colors: [.pink.opacity(0.12), .clear],
                       startPoint: .top, endPoint: .bottom)
            .frame(height: 310)
            .ignoresSafeArea(edges: .top)
    }
}

struct HomeFeedView: View {
    @Environment(MusicPlayerModel.self) private var player
    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 26) {
                    HomeShelf(title: "曲库随机", tracks: player.homeLibrary, ranked: false)
                    HomeShelf(title: "网络热门", tracks: player.homeTrending, ranked: true)
                }
                .padding(.bottom, 24)
            }
            .background(alignment: .top) { MusicTabBackground() }
            .navigationTitle("首页")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { player.showTab(.search) } label: { Image(systemName: "magnifyingglass") }
                        .accessibilityLabel("搜索")
                }
            }
            .task { await player.loadHomeFeed() }
            .refreshable { await player.loadHomeFeed(refresh: true) }
        }
    }
}

private struct HomeShelf: View {
    @Environment(MusicPlayerModel.self) private var player
    let title: String
    let tracks: [DemoTrack]
    let ranked: Bool

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 4) {
                Text(title)
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                if !ranked && tracks.count > 1 {
                    Button { player.reshuffleHomeLibrary() } label: {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.subheadline.weight(.semibold))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("曲库换一批")
                }
                if !tracks.isEmpty {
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
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 16)

            if ranked {
                if player.homeTrendingFailed {
                    HStack {
                        Text(tracks.isEmpty ? "暂时无法加载热门歌曲" : "更新失败，已保留上次结果")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("重试") { Task { await player.reloadHomeTrending() } }
                            .frame(minHeight: 44)
                    }
                    .font(.subheadline)
                    .padding(.horizontal, 16)
                } else if tracks.isEmpty {
                    ProgressView("正在加载热门歌曲…").frame(maxWidth: .infinity)
                }
                ForEach(tracks.indices, id: \.self) { index in
                    song(index).padding(.horizontal, 16)
                }
            } else if tracks.isEmpty {
                Text("曲库里还没有可播放的歌曲")
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 16)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 12) {
                        ForEach(tracks.indices, id: \.self) { index in
                            song(index)
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, 16, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .id(tracks.first?.bvid)
            }
        }
    }

    private func song(_ index: Int) -> some View {
        let track = tracks[index]
        let current = player.track.bvid == track.bvid && !player.queue.isEmpty
        return Button {
            Task { await player.selectListRow(at: index, in: tracks, origin: title) }
        } label: {
            if ranked {
                HStack(spacing: 12) {
                    Text(String(index + 1))
                        .font(.subheadline.bold().monospacedDigit())
                        .foregroundStyle(index < 3 ? Color.pink : Color.secondary)
                        .frame(width: 24)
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
                .font(ranked ? .body.weight(.medium) : .subheadline.weight(.medium))
                .foregroundStyle(current ? Color.pink : Color.primary)
                .lineLimit(ranked ? 1 : 2)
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
        .clipShape(RoundedRectangle(cornerRadius: ranked ? 7 : 10, style: .continuous))
        .overlay(alignment: .bottomTrailing) {
            if !ranked || current {
                Image(systemName: current && player.isPlaying ? "waveform" : "play.fill")
                    .font(.caption.bold())
                    .foregroundStyle(.white)
                    .frame(width: 30, height: 30)
                    .background(.black.opacity(0.6), in: Circle())
                    .padding(ranked ? 3 : 8)
            }
        }
        .accessibilityHidden(true)
    }
}
