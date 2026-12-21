import SwiftUI

/// Each presentation level owns its sheet. A batch captures the visible songs at tap time.
@MainActor @Observable
final class PlaylistPicker {
    struct Transfer {
        enum Action: String {
            case move = "移动"
            case copy = "添加"
        }

        let action: Action
        let source: String
        let tracks: [DemoTrack]
        let onFinish: () -> Void
    }

    enum Mode {
        case toggle(item: DemoTrack)
        case add([DemoTrack], onFinish: () -> Void)
        case transfer(Transfer)
    }

    @Observable
    final class Request: Identifiable {
        let id = UUID()
        let mode: Mode
        var query = ""

        init(_ mode: Mode) { self.mode = mode }
    }

    var request: Request?

    func present(_ mode: Mode) {
        request = Request(mode)
    }
}

extension View {
    @MainActor
    func playlistPickerHost(_ picker: PlaylistPicker) -> some View {
        @Bindable var picker = picker
        return environment(picker)
            .sheet(item: $picker.request) { request in
                SaveToPlaylistSheet(request: request)
            }
    }
}

private struct SaveToPlaylistSheet: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    @Bindable var request: PlaylistPicker.Request
    @State private var target: String?
    @State private var isNewPlaylistPromptPresented = false
    @State private var newPlaylistName = ""

    private var transfer: PlaylistPicker.Transfer? {
        if case .transfer(let transfer) = request.mode { return transfer }
        return nil
    }

    var body: some View {
        let query = request.query.trimmingCharacters(in: .whitespacesAndNewlines)
        let names = player.playlists.map(\.name).filter {
            $0 != transfer?.source && PlaybackState.playlistPickerPasses(name: $0, query: query)
        }
        NavigationStack {
            Form {
                TextField("搜索歌单", text: $request.query)
                Section(transfer.map { "将 \($0.tracks.count) 首\($0.action.rawValue)到" } ?? "加入歌单") {
                    ForEach(names, id: \.self) { name in
                        Button { choose(name) } label: {
                            HStack {
                                Text(name).foregroundStyle(.primary)
                                Spacer()
                                if isChecked(name) {
                                    Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                    }
                    if names.isEmpty && !query.isEmpty {
                        Text("没有匹配的歌单").foregroundStyle(.secondary)
                    }
                    if transfer == nil {
                        Button("新建歌单…") { isNewPlaylistPromptPresented = true }
                    }
                }
            }
            .navigationTitle(transfer.map { "\($0.action.rawValue)歌曲" } ?? "加入歌单")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if let transfer {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("取消") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(transfer.action.rawValue) { confirm(transfer) }
                            .disabled(target == nil)
                    }
                } else {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("完成") { dismiss() }
                    }
                }
            }
            .onChange(of: names) { _, visible in
                if let target, !visible.contains(target) { self.target = nil }
            }
            .alert("新建歌单", isPresented: $isNewPlaylistPromptPresented) {
                TextField("歌单名称", text: $newPlaylistName)
                Button("创建") {
                    switch request.mode {
                    case .toggle(let item):
                        player.createPlaylist(named: newPlaylistName, item: item)
                        request.query = ""
                    case .add(let tracks, let onFinish):
                        player.createPlaylist(named: newPlaylistName, tracks: tracks)
                        onFinish()
                        dismiss()
                    case .transfer:
                        break
                    }
                    newPlaylistName = ""
                }
                .disabled(newPlaylistName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Button("取消", role: .cancel) { newPlaylistName = "" }
            } message: {
                Text("将所选歌曲加入新歌单")
            }
            #if DEBUG
            .onAppear {
                guard let transfer else { return }
                if transfer.action == .move {
                    target = player.harnessPlaylistMoveTarget
                    player.harnessPlaylistMoveTarget = ""
                } else {
                    target = player.harnessPlaylistCopyTarget
                    player.harnessPlaylistCopyTarget = ""
                }
                if target == "" { target = nil }
            }
            .onChange(of: player.harnessPlaylistMoveFire || player.harnessPlaylistCopyFire) { _, fired in
                guard fired, let transfer else { return }
                player.harnessPlaylistMoveFire = false
                player.harnessPlaylistCopyFire = false
                confirm(transfer)
            }
            #endif
        }
    }

    private func isChecked(_ name: String) -> Bool {
        if case .toggle(let item) = request.mode {
            return player.isInPlaylist(name, trackID: item.mediaID)
        }
        return target == name
    }

    private func choose(_ name: String) {
        switch request.mode {
        case .toggle(let item):
            player.togglePlaylist(name, item: item)
        case .add(let tracks, let onFinish):
            add(tracks, to: name)
            onFinish()
            dismiss()
        case .transfer:
            target = name
        }
    }

    private func add(_ tracks: [DemoTrack], to name: String) {
        let added = player.addTracksToPlaylist(name, tracks: tracks)
        player.showAppendToast(added > 0 ? "已加入 \(added) 首到「\(name)」" : "已在「\(name)」中")
    }

    private func confirm(_ transfer: PlaylistPicker.Transfer) {
        guard let target else { return }
        switch transfer.action {
        case .move:
            player.addTracksToPlaylist(target, tracks: transfer.tracks)
            player.removePlaylistTracks(name: transfer.source, ids: Set(transfer.tracks.map(\.mediaID)))
        case .copy:
            add(transfer.tracks, to: target)
        }
        transfer.onFinish()
        dismiss()
    }
}
