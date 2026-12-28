import SwiftUI

extension View {
    func selectTrackOnHold(_ select: @escaping () -> Void) -> some View {
        highPriorityGesture(LongPressGesture().onEnded { _ in
            Haptics.tap()
            select()
        })
    }
}

struct SelectableTrackRow: View {
    @Environment(MusicPlayerModel.self) private var player
    let track: DemoTrack
    let tracks: [DemoTrack]
    @Binding var selection: Set<String>
    let isSelecting: Bool
    var isReordering = false
    var playlist: String?
    var dismissKeyboard: () -> Void = {}
    let enterSelection: () -> Void

    private var current: Bool { player.track.bvid == track.bvid }
    private var checked: Bool { selection.contains(track.bvid) }

    var body: some View {
        HStack(spacing: 4) {
            if isReordering {
                label
            } else if isSelecting {
                Button {
                    if !selection.insert(track.bvid).inserted { selection.remove(track.bvid) }
                } label: { label }
                .buttonStyle(.plain)
                .accessibilityAddTraits(checked ? .isSelected : [])
            } else {
                Button {
                    dismissKeyboard()
                    if let index = tracks.firstIndex(where: { $0.bvid == track.bvid }) {
                        Task { await player.selectListRow(at: index, in: tracks, origin: playlist) }
                    }
                } label: { label }
                .buttonStyle(.plain)
                .accessibilityAddTraits(current ? .isSelected : [])
                .accessibilityHint(current && player.isPlaying ? "暂停" : "播放")
                .selectTrackOnHold(select)

                Menu {
                    Button("多选", systemImage: "checkmark.circle", action: select)
                    TrackMenuActions(track: track)
                    if let playlist {
                        Button(role: .destructive) {
                            player.removePlaylistTracks(name: playlist, ids: [track.bvid])
                        } label: {
                            Label("从歌单移除", systemImage: "minus.circle")
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis").rotationEffect(.degrees(90))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("\(track.title)的更多操作")
            }
        }
        .songRow()
    }

    private func select() {
        dismissKeyboard()
        selection = [track.bvid]
        enterSelection()
    }

    private var label: some View {
        HStack(spacing: PlayerStyle.rowGap) {
            if isSelecting {
                Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(checked ? Color.primary : Color.secondary)
            }
            SongThumbnail(url: track.artworkURL)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(track.title)
                        .font(PlayerStyle.songTitle)
                        .lineLimit(1)
                    if playlist != nil, let badge = TrackVersion(raw: track.version) {
                        Text(badge.label).font(.caption2).foregroundStyle(.secondary)
                    }
                }
                Text(subtitle)
                    .font(PlayerStyle.songSubtitle)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if playlist != nil && player.isAudioCached(track) {
                Image(systemName: "arrow.down.circle.fill").font(.footnote).foregroundStyle(.secondary)
            }
            if current && !isSelecting && !isReordering { CurrentTrackIndicator() }
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var subtitle: String {
        if playlist != nil { return track.artist }
        return "\(track.artist) · \(PlaybackState.clockText(track.duration)) · \(player.playCount(for: track.bvid)) 次"
    }
}

struct TrackSelectionBar<Extra: View>: View {
    @Environment(MusicPlayerModel.self) private var player
    let tracks: [DemoTrack]
    let visibleIDs: Set<String>
    @Binding var selection: Set<String>
    let origin: String?
    let onFinish: () -> Void
    @ViewBuilder var extra: ([DemoTrack]) -> Extra

    var body: some View {
        let checked = selection.intersection(visibleIDs)
        let allSelected = !visibleIDs.isEmpty && checked == visibleIDs
        HStack {
            Text("已选 \(checked.count)")
                .font(.subheadline.weight(.medium))
                .monospacedDigit()
            Spacer()
            Button(allSelected ? "取消全选" : "全选") {
                selection = allSelected ? [] : visibleIDs
            }
            .disabled(visibleIDs.isEmpty)
            Menu {
                let chosen = tracks.filter { checked.contains($0.bvid) }
                Button {
                    if !chosen.isEmpty { player.revealSelectedTrack() }
                    Task { await player.playTracks(chosen, origin: origin) }
                    onFinish()
                } label: {
                    Label("播放选中", systemImage: "play.circle")
                }
                Button {
                    player.appendToQueue(chosen)
                    onFinish()
                } label: {
                    Label("加入队列", systemImage: "text.badge.plus")
                }
                Button {
                    player.appendToQueue(chosen, next: true)
                    onFinish()
                } label: {
                    Label("下一首播放", systemImage: "text.line.first.and.arrowtriangle.forward")
                }
                Button {
                    player.likeTrackRows(chosen)
                    onFinish()
                } label: {
                    Label("点赞", systemImage: "hand.thumbsup")
                }
                extra(chosen)
            } label: {
                Label("批量操作", systemImage: "ellipsis.circle")
            }
            .disabled(checked.isEmpty)
        }
        .buttonStyle(.bordered)
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
    }
}
