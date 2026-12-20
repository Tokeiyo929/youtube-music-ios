import SwiftUI
import UIKit
import PhotosUI

struct PlaylistsView: View {
    @Environment(MusicPlayerModel.self) private var player
    @State private var openedPlaylist: String?
    // feat 217 拖动重排的显式模式 (QueueView reorder 同门): 分组区沿用
    // 分组菜单的上移/下移,行拖动只开放给未分组区,按钮切 editMode。
    @State private var isReordering = false

    /// 未分组区当前渲染的行名清单 (置顶锁顶 + 自定义页序收尾),harness
    /// Out 回写与重排按钮的禁用门共用同一投影。
    private var pageRowNames: [String] {
        let partition = PlaybackState.playlistGroupsPartition(
            playlists: player.playlists,
            groups: player.playlistGroups,
            collapsed: player.collapsedPlaylistGroups,
            order: player.playlistGroupOrder)
        return PlaybackState.playlistPageDisplayOrder(
            names: partition.ungrouped,
            pinned: Set(PinnedPlaylistStore.pinnedNames()),
            order: player.playlistPageOrder)
    }

    /// feat 308 删除歌单撤销条 (251/303/307 pill 同族样式): 门在 model
    /// (被删名缺席才亮), 这里只渲染。
    @ViewBuilder
    private var playlistDeleteUndoPill: some View {
        if let undo = player.playlistDeleteUndoOffer() {
            HStack(spacing: 12) {
                Text(undo.message)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(2)
                Spacer(minLength: 8)
                Button("撤销") { player.undoPlaylistDeletion() }
                    .font(.footnote.weight(.bold))
                    .padding(.vertical, 8)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 6)
            .background(.black.opacity(0.8), in: RoundedRectangle(cornerRadius: 18))
            .padding(.horizontal, PlayerStyle.sidePadding)
            .padding(.bottom, 12)
        }
    }

    /// feat 310 删除分组撤销条: 308 pill 逐字同构, 门在 model (被删组名
    /// 缺席才亮——窗口内重建同名分组即静默失效), 撤销只折回仍存活且仍
    /// 未分组的成员, 块序位从快照插回。
    @ViewBuilder
    private var groupDeleteUndoPill: some View {
        if let undo = player.groupDeleteUndoOffer() {
            HStack(spacing: 12) {
                Text(undo.message)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(2)
                Spacer(minLength: 8)
                Button("撤销") { player.undoGroupDeletion() }
                    .font(.footnote.weight(.bold))
                    .padding(.vertical, 8)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 6)
            .background(.black.opacity(0.8), in: RoundedRectangle(cornerRadius: 18))
            .padding(.horizontal, PlayerStyle.sidePadding)
            .padding(.bottom, 12)
        }
    }

    /// feat 325 歌单自定义封面移除撤销条: 310 pill 逐字同构, 门在 model
    /// (镜像里同名又有封面就不亮——窗口内重设新封面, 恢复不覆盖新写
    /// 法), 撤销走 setPlaylistCover 把快照串原样写回。
    @ViewBuilder
    private var playlistCoverUndoPill: some View {
        if let undo = player.playlistCoverUndoOffer() {
            HStack(spacing: 12) {
                Text(undo.message)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(2)
                Spacer(minLength: 8)
                Button("撤销") { player.undoPlaylistCoverChange() }
                    .font(.footnote.weight(.bold))
                    .padding(.vertical, 8)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 6)
            .background(.black.opacity(0.8), in: RoundedRectangle(cornerRadius: 18))
            .padding(.horizontal, PlayerStyle.sidePadding)
            .padding(.bottom, 12)
        }
    }

    var body: some View {
        // feat 219 网格列数要真实容器宽:GeometryReader 喂
        // playlistGridColumns(width:) 纯函数,首帧零宽回落两列 (钉测
        // nil/哨兵同门),第二帧摆到真实列数。
        GeometryReader { proxy in
            List {
                PlaylistsSection(isReordering: isReordering,
                                 isGrid: player.playlistViewModeIsGrid,
                                 containerWidth: proxy.size.width) { openedPlaylist = $0 }
            }
            .listStyle(.plain)
            .overlay {
                if player.playlists.isEmpty {
                    ContentUnavailableView("暂无歌单", systemImage: "music.note.list")
                }
            }
        }
        // feat 308 删除歌单撤销条: 287 确认删除后页底 5 秒窗口, 同 251
        // pill 族样式, 撤销走 undoPlaylistDeletion (五面快照回填+页序位
        // 插回)。挂列表页 (删除动作的宿主页), 不是详情页。
        .safeAreaInset(edge: .bottom, spacing: 0) { playlistDeleteUndoPill }
        // feat 310 删除分组撤销条: 同页同族第二入口——分组菜单删除分组
        // 的 288 确认闸后 5 秒窗口, 撤销走 undoGroupDeletion (成员折回
        // +块序位插回)。
        .safeAreaInset(edge: .bottom, spacing: 0) { groupDeleteUndoPill }
        // feat 325 封面移除撤销条: 同页同族第三入口——行菜单「恢复默认
        // 封面」的 5 秒窗口, 撤销走 undoPlaylistCoverChange (快照串原样
        // 写回 store)。feat 331 起同一根条兼挂更换撤销, 按快照种类分门。
        .safeAreaInset(edge: .bottom, spacing: 0) { playlistCoverUndoPill }
        .navigationTitle("歌单")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    PlaylistBackupView()
                } label: {
                    Label("备份与导入", systemImage: "arrow.up.arrow.down.circle")
                }
                .labelStyle(.iconOnly)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    isReordering.toggle()
                } label: {
                    Label(isReordering ? "完成" : "重新排序",
                          systemImage: isReordering ? "checkmark" : "arrow.up.arrow.down")
                }
                .disabled(pageRowNames.count < 2)
            }
            // feat 219 显示模式切换:网格里拖不动行,切模式时顺手退出
            // 重排,免得 editMode 空转挂着。
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    if isReordering { isReordering = false }
                    player.togglePlaylistViewMode()
                } label: {
                    Label(player.playlistViewModeIsGrid ? "列表视图" : "网格视图",
                          systemImage: player.playlistViewModeIsGrid ? "list.bullet" : "square.grid.2x2")
                }
                .labelStyle(.iconOnly)
            }
        }
        .environment(\.editMode, .constant(isReordering ? EditMode.active : EditMode.inactive))
        #if DEBUG
        .onAppear {
            // 214 同门:Out 只在空时 onAppear 首写,fire 后无条件重写,
            // 重呈现不翻旧账。
            if player.harnessReorderOut.isEmpty {
                player.harnessReorderOut = pageRowNames.joined(separator: "|")
            }
            if player.harnessGridOut.isEmpty {
                player.harnessGridOut = player.playlistViewModeIsGrid ? "grid" : "list"
            }
        }
        .onChange(of: player.harnessGridFire) { _, fire in
            // 211 火种同门:「toggle」消费走 togglePlaylistViewMode 真路径
            // (工具栏切换钮同门),回显 Fired=fire 串、Out 重写反映切换后
            // 的模式,同刻清空防重复。
            guard !fire.isEmpty else { return }
            player.togglePlaylistViewMode()
            player.harnessGridFired = fire
            player.harnessGridOut = player.playlistViewModeIsGrid ? "grid" : "list"
            player.harnessGridFire = ""
        }
        .onChange(of: player.harnessReorderFire) { _, fire in
            // 211 火种同门:「from|to」行索引消费走 reorderPlaylistPage
            // 真回调路径 (onMove 同门),回显 Fired=fire 串、Out 重写反映
            // 拖动后的行面,同刻清空防重复。
            guard !fire.isEmpty else { return }
            let parts = fire.split(separator: "|").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
            guard parts.count == 2 else { return }
            player.reorderPlaylistPage(from: parts[0], to: parts[1])
            player.harnessReorderFired = fire
            player.harnessReorderOut = pageRowNames.joined(separator: "|")
            player.harnessReorderFire = ""
        }
        #endif
        .navigationDestination(item: $openedPlaylist) { name in
            PlaylistDetailView(name: name)
        }
    }
}

private struct PlaylistRow: View {
    @Environment(MusicPlayerModel.self) private var player
    let name: String
    let onOpen: () -> Void
    @State private var isRenaming = false
    @State private var renameDraft = ""
    @State private var isEditingCover = false
    @State private var coverDraft = ""
    // feat 316 相册封面: PhotosPicker 呈现旗 + 选中项, 同行本地族。
    @State private var isPhotoPicking = false
    @State private var photoItem: PhotosPickerItem?
    @State private var isMerging = false
    // feat 80's row-local group prompt: 新建分组 uses the same alert
    // shape as the rename prompt so the queue List carries zero extra
    // type-check load.
    @State private var isCreatingGroup = false
    @State private var groupDraft = ""

    var body: some View {
        let tracks = player.playlistTracks(name: name)
        let count = tracks.count
        // 自定义封面优先 (feat 68): a single-element array makes the
        // collage component fill all four quadrants with the one image.
        let covers = player.playlistCoverURL(for: name).map { [$0] }
            ?? tracks.prefix(4).map(\.artworkURL)
        Button {
            onOpen()
        } label: {
            HStack(spacing: 14) {
                PlaylistCover(covers: covers)
                VStack(alignment: .leading, spacing: 2) {
                    // 置顶徽标 (feat 70): a small pin rides the title so a
                    // pinned list is recognizable without reading order.
                    HStack(spacing: 5) {
                        Text(name)
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .lineLimit(1)
                        if player.isPlaylistPinned(name) {
                            Image(systemName: "pin.fill")
                                .font(.caption2)
                                .foregroundStyle(Color.secondary)
                        }
                    }
                    Text("\(count) 首")
                        .font(.caption)
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
            }
            .padding(.vertical, 4)
        }
        .contextMenu {
            // 置顶 (feat 70, YTM's pin to top): the label flips with the
            // state; the mirror re-sorts so pinned lists lead the section.
            Button {
                player.togglePlaylistPin(name)
            } label: {
                Label(player.isPlaylistPinned(name) ? "取消置顶" : "置顶歌单",
                      systemImage: player.isPlaylistPinned(name) ? "pin.slash" : "pin")
            }
            Button("重命名歌单") {
                renameDraft = name
                isRenaming = true
            }
            // 自定义封面 (feat 68): same row-local alert shape as the
            // rename prompt; 恢复默认封面 only shows when a custom URL
            // exists, like 67's 恢复原名.
            Button("自定义封面") {
                coverDraft = player.playlistCovers[name] ?? ""
                isEditingCover = true
            }
            // feat 316: 相册图源走同一封面管道, 与 URL 版并列为姊妹行。
            Button("从相册选封面") { isPhotoPicking = true }
            if player.playlistCovers[name] != nil {
                Button("恢复默认封面") { player.removePlaylistCover(for: name) }
            }
            // 合并 (feat 69): only worth a menu entry when another list
            // exists to merge into; the picker lives in a row-local sheet.
            if player.playlists.count >= 2 {
                Button("合并到其他歌单…") { isMerging = true }
            }
            // 去重 (feat 98, YTM's playlist edit dedupe): keeps the first
            // occurrence of every track, reports the drop count in a
            // toast; an empty list folds to zero and the toast still
            // lands.
            Button {
                let removed = player.deduplicatePlaylist(name)
                player.showAppendToast("去重完成：移除 \(removed) 首重复")
            } label: {
                Label("移除重复歌曲", systemImage: "square.on.square.intersection.dashed")
            }
            // 收藏夹订阅 (feat 76): a bound list gets its manual sync row
            // (the toast says what landed) plus the unsubscribe row — both
            // ride the model's store wrappers, the sync reusing the import
            // funnel's write chain.
            if let sub = player.favSubscription(for: name) {
                Button {
                    Task {
                        if let summary = await player.syncFavSubscriptions() {
                            player.showAppendToast(summary)
                        }
                    }
                } label: {
                    Label("同步收藏夹新增", systemImage: "arrow.triangle.2.circlepath")
                }
                Button(role: .destructive) {
                    // feat 306 菜单面同闸归族: 301 只闸了 FavSyncsPage 侧滑,
                    // 歌单菜单这行还裸呼真路径; 与 287 删歌单行同形改挂闸。
                    player.beginFavUnsubscribe(fid: sub.fid, playlistName: name)
                } label: {
                    Label("取消订阅收藏夹", systemImage: "bell.slash")
                }
            }
            // 分组 (feat 80, YTM's playlist folders): the Move-to-group
            // submenu lists every live group plus a 新建分组… row-local
            // prompt; the current group reads a ✓. One group per list —
            // re-assigning moves it, and a bound list also gets the
            // 移出分组 row.
            Menu {
                ForEach(player.playlistGroupNames, id: \.self) { group in
                    Button {
                        player.assignPlaylist(name, to: group)
                    } label: {
                        if player.playlistGroup(for: name) == group {
                            Label(group, systemImage: "checkmark")
                        } else {
                            Text(group)
                        }
                    }
                }
                Button("新建分组…") {
                    groupDraft = ""
                    isCreatingGroup = true
                }
            } label: {
                if let current = player.playlistGroup(for: name) {
                    Label(current, systemImage: "folder")
                } else {
                    Label("移入分组", systemImage: "folder.badge.plus")
                }
            }
            if player.playlistGroup(for: name) != nil {
                Button("移出分组") { player.unassignPlaylist(name) }
            }
            // feat 287: 只挂起确认闸, 真删除在确认键 confirmPlaylistDelete。
            Button("删除歌单", role: .destructive) { player.beginPlaylistDelete(name) }
        }
        .alert("新建分组", isPresented: $isCreatingGroup) {
            TextField("分组名称", text: $groupDraft)
            Button("保存") {
                let trimmed = groupDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { return }
                player.assignPlaylist(name, to: trimmed)
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("新建分组并把这份歌单移进去")
        }
        .alert("重命名歌单", isPresented: $isRenaming) {
            TextField("歌单名称", text: $renameDraft)
            Button("保存") {
                player.renamePlaylist(name, to: renameDraft)
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("重命名不改歌单里的曲目")
        }
        .alert("自定义封面", isPresented: $isEditingCover) {
            TextField("封面图片 URL", text: $coverDraft)
            Button("保存") {
                player.replacePlaylistCover(coverDraft, for: name)
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("粘贴图片链接；留空恢复自动拼贴")
        }
        .sheet(isPresented: $isMerging) {
            MergePlaylistSheet(source: name)
        }
        // feat 287 删除歌单二次确认 (284 pending 闸同范式): 破坏性倒挂
        // 修复——一键毁整个歌单+全部曲目的动作此前零确认, 弹窗挂 pending
        // 闸, cancel 只落闸, confirm 才走真删除。
        .confirmationDialog(
            Text(player.pendingPlaylistDelete.map {
                PlaybackState.PlaylistDeletePrompt.confirmTitle(name: $0)
            } ?? ""),
            isPresented: Binding(
                get: { player.pendingPlaylistDelete != nil },
                set: { if !$0 { player.cancelPlaylistDelete() } }
            ),
            titleVisibility: .visible
        ) {
            Button(PlaybackState.PlaylistDeletePrompt.actionLabel(), role: .destructive) {
                player.confirmPlaylistDelete()
            }
        } message: {
            Text(PlaybackState.PlaylistDeletePrompt.confirmMessage())
        }
        // feat 306 菜单面退订闸弹窗: 与 287 弹窗同挂本 row, isPresented 绑
        // pendingFavUnsubscribe (301 FavSyncsPage 侧滑同构), cancel 只落闸。
        .confirmationDialog(
            Text(player.pendingFavUnsubscribe.map {
                PlaybackState.FavUnsubscribePrompt.confirmTitle(name: $0.playlistName)
            } ?? ""),
            isPresented: Binding(
                get: { player.pendingFavUnsubscribe != nil },
                set: { if !$0 { player.cancelFavUnsubscribe() } }
            ),
            titleVisibility: .visible
        ) {
            Button(PlaybackState.FavUnsubscribePrompt.actionLabel(), role: .destructive) {
                player.confirmFavUnsubscribe()
            }
        } message: {
            Text(PlaybackState.FavUnsubscribePrompt.confirmMessage())
        }
        // feat 316 相册封面: PhotosPicker 选图 → PNG 落 Caches → 复用 68
        // 的 file:// 封面管道 (ArtworkImageLoader isFileURL 腿既有)。
        .photosPicker(isPresented: $isPhotoPicking, selection: $photoItem, matching: .images)
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            photoItem = nil
            Task { await applyPhotoCover(item) }
        }
    }

    /// feat 316: 相册图 → PNG 落 Caches/playlist-covers/<uuid>.png →
    /// 复用 68 的 setPlaylistCover file:// 管道。读图/写盘失败给人话
    /// toast, 不落半张封面。
    private func applyPhotoCover(_ item: PhotosPickerItem) async {
        guard let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data),
              let png = image.pngData() else {
            player.showAppendToast("相册封面读取失败")
            return
        }
        let file = LocalPlaylistCoverStore.photoCoverFileURL(
            in: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0],
            uuid: UUID().uuidString)
        do {
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try png.write(to: file)
        } catch {
            player.showAppendToast("相册封面读取失败")
            return
        }
        player.replacePlaylistCover("file://" + file.path, for: name)
        player.showAppendToast("已设置相册封面")
    }
}

private struct PlaylistsSection: View {
    @Environment(MusicPlayerModel.self) private var player
    // feat 217: reorder mode rides editMode on the host List; only the
    // ungrouped section's rows are draggable (groups keep their menu's
    // up/down moves), so the gate lives on this one ForEach.
    let isReordering: Bool
    // feat 219: 网格模式下分组块与未分组区都换 tile 面,拖动 (onMove)
    // 只挂在列表分支上,网格分支天然不可拖。
    let isGrid: Bool
    let containerWidth: Double?
    let onOpen: (String) -> Void
    @State private var renamingGroup = ""
    @State private var renameDraft = ""
    @State private var isRenamingGroup = false

    /// 列数走 playlistGridColumns 纯函数,GeometryReader 首帧零宽
    /// (非正) 回落两列,第二帧摆正。
    private var gridColumns: Int {
        PlaybackState.playlistGridColumns(width: containerWidth)
    }

    var body: some View {
        let partition = PlaybackState.playlistGroupsPartition(
            playlists: player.playlists,
            groups: player.playlistGroups,
            collapsed: player.collapsedPlaylistGroups,
            order: player.playlistGroupOrder)
        Group {
            ForEach(partition.grouped, id: \.group) { block in
                Section {
                    if isGrid {
                        PlaylistGridTiles(names: block.names, columns: gridColumns)
                    } else {
                        ForEach(block.names, id: \.self) { name in
                            PlaylistRow(name: name) { onOpen(name) }
                        }
                    }
                } header: {
                    Text(block.group)
                        .contextMenu {
                            Button {
                                Task { await player.playPlaylistGroup(block.group) }
                            } label: {
                                Label("播放分组", systemImage: "play.fill")
                            }
                            Button {
                                Task { await player.appendPlaylistGroup(block.group) }
                            } label: {
                                Label("加入队列", systemImage: "text.badge.plus")
                            }
                            Button {
                                renamingGroup = block.group
                                renameDraft = block.group
                                isRenamingGroup = true
                            } label: {
                                Label("重命名分组", systemImage: "pencil")
                            }
                            Button {
                                player.togglePlaylistGroupCollapsed(block.group)
                            } label: {
                                Label(player.collapsedPlaylistGroups.contains(block.group) ? "展开分组" : "折叠分组",
                                      systemImage: player.collapsedPlaylistGroups.contains(block.group) ? "chevron.up" : "chevron.down")
                            }
                            Button {
                                player.movePlaylistGroup(block.group, up: true)
                            } label: {
                                Label("上移分组", systemImage: "arrow.up.to.line")
                            }
                            Button {
                                player.movePlaylistGroup(block.group, up: false)
                            } label: {
                                Label("下移分组", systemImage: "arrow.down.to.line")
                            }
                            // feat 259: 自定义序非空才浮现——默认排布下无序可还
                            // 原, 与 84 的持久化键同门 (movePlaylistGroup 落盘,
                            // resetPlaylistGroupOrder 清回空序)。
                            if !player.playlistGroupOrder.isEmpty {
                                Button {
                                    player.resetPlaylistGroupOrder()
                                } label: {
                                    Label("恢复默认顺序", systemImage: "arrow.uturn.backward")
                                }
                            }
                            Divider()
                            // feat 288: 只挂起确认闸, 真删除在确认键 confirmGroupDelete。
                            Button(role: .destructive) {
                                player.beginGroupDelete(block.group)
                            } label: {
                                Label("删除分组", systemImage: "folder.badge.minus")
                            }
                        }
                }
            }
            if !partition.ungrouped.isEmpty {
                Section("歌单") {
                    // feat 217 拖动重排的渲染序:纯函数把置顶行锁在段首、
                    // 自定义页序收尾补齐 (delete/rename 由 model 侧清理),
                    // 拖动回调也是 display 空间索引,与纯函数同门。
                    let display = PlaybackState.playlistPageDisplayOrder(
                        names: partition.ungrouped,
                        pinned: Set(PinnedPlaylistStore.pinnedNames()),
                        order: player.playlistPageOrder)
                    if isGrid {
                        PlaylistGridTiles(names: display, columns: gridColumns)
                    } else {
                        ForEach(display, id: \.self) { name in
                            PlaylistRow(name: name) { onOpen(name) }
                        }
                        .onMove(perform: isReordering ? { offsets, destination in
                            guard let from = offsets.first else { return }
                            player.reorderPlaylistPage(from: from, to: destination)
                        } : nil)
                    }
                }
            }
        }
        .alert("重命名分组", isPresented: $isRenamingGroup) {
            TextField("分组名称", text: $renameDraft)
            Button("保存") {
                player.renamePlaylistGroup(renamingGroup, to: renameDraft)
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("重命名不改分组里的歌单")
        }
        // feat 288 删除分组二次确认 (284 pending 闸同范式): 破坏性倒挂
        // 修复——一键散掉整组成员绑定的动作此前零确认, 弹窗挂 pending 闸,
        // cancel 只落闸, confirm 才走真删除。
        .confirmationDialog(
            Text(player.pendingGroupDelete.map {
                PlaybackState.GroupDeletePrompt.confirmTitle(name: $0)
            } ?? ""),
            isPresented: Binding(
                get: { player.pendingGroupDelete != nil },
                set: { if !$0 { player.cancelGroupDelete() } }
            ),
            titleVisibility: .visible
        ) {
            Button(PlaybackState.GroupDeletePrompt.actionLabel(), role: .destructive) {
                player.confirmGroupDelete()
            }
        } message: {
            Text(PlaybackState.GroupDeletePrompt.confirmMessage())
        }
    }
}

private struct MergePlaylistSheet: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    let source: String
    @State private var target: String?
    @State private var deleteSource = false

    private var candidates: [String] {
        player.playlists.map(\.name).filter { $0 != source }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("把「\(source)」合并到") {
                    ForEach(candidates, id: \.self) { name in
                        Button {
                            target = name
                        } label: {
                            HStack {
                                Text(name)
                                    .foregroundStyle(Color.primary)
                                Spacer()
                                if target == name {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(Color.accentColor)
                                }
                            }
                        }
                    }
                    if target != nil {
                        Toggle("合并后删除本歌单", isOn: $deleteSource)
                    }
                }
            }
            .navigationTitle("合并歌单")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("合并") {
                        guard let target else { return }
                        if deleteSource {
                            // feat 292: 勾了「合并后删除本歌单」= 确认即毁
                            // 源歌单本体, 破坏面挂 284 pending 闸, 弹窗确认
                            // 才真做。不勾的合并是纯建设性动作, 直接执行。
                            player.beginMergeDelete(from: source, into: target)
                        } else {
                            player.mergePlaylist(from: source, into: target, deleteSource: false)
                            dismiss()
                        }
                    }
                    .disabled(target == nil)
                }
            }
            // feat 292 合并删除确认闸: isPresented 绑 pendingMergeDelete,
            // 取消边经 cancel 回 nil; 确认键走 confirmMergeDelete 摘闸后再
            // 真合并 (284 判例)。文案三面全走 MergeDeletePrompt 单源。
            .confirmationDialog(
                PlaybackState.MergeDeletePrompt.confirmTitle(name: source),
                isPresented: Binding(
                    get: { player.pendingMergeDelete != nil },
                    set: { if !$0 { player.cancelMergeDelete() } }
                ),
                titleVisibility: .visible
            ) {
                Button(PlaybackState.MergeDeletePrompt.actionLabel(), role: .destructive) {
                    player.confirmMergeDelete()
                    // feat 314: 合并删源后收掉 sheet 回歌单页, 露出底部
                    // 撤销条 (不勾删除的建设性路径同款 dismiss)。
                    dismiss()
                }
            } message: {
                Text(PlaybackState.MergeDeletePrompt.confirmMessage())
            }
        }
    }
}

// feat 201 歌单多选移动的目标 picker：与合并 sheet 同构，候选排除源
// 歌单自身。移动语义 = 先 addTracksToPlaylist 再 removePlaylistTracks；
// 若目标已有同曲（add 去重跳过），remove 照常收尾，仍是移动不复制。
private struct MoveToPlaylistSheet: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    let source: String
    let mediaIDs: Set<DemoTrack.MediaID>
    var onMoved: () -> Void = {}
    @State private var target: String?
    // feat 279 选歌单面板统一搜索：移动 picker 同一张过滤谓词。query 走
    // sheet 本地 @State（本面没有 probe 打字面，201 drill 按名注入目标）。
    @State private var query = ""

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var candidates: [String] {
        player.playlists.map(\.name).filter { $0 != source }
            .filter { PlaybackState.playlistPickerPasses(name: $0, query: trimmedQuery) }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("搜索歌单", text: $query)
                }
                Section("把 \(mediaIDs.count) 首移到") {
                    ForEach(candidates, id: \.self) { name in
                        Button {
                            target = name
                        } label: {
                            HStack {
                                Text(name)
                                    .foregroundStyle(Color.primary)
                                Spacer()
                                if target == name {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(Color.accentColor)
                                }
                            }
                        }
                    }
                    if candidates.isEmpty && !trimmedQuery.isEmpty {
                        Text("没有匹配的歌单")
                            .foregroundStyle(Color.secondary)
                    }
                }
            }
            .navigationTitle("移动歌曲")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("移动") { performMove() }
                        .disabled(target == nil)
                }
            }
            #if DEBUG
            .onAppear {
                // 201 的烟测 drill: 目标名经 model 旗注入 (probe 够不到
                // sheet 本地 @State), 读到即预选并消费, 防跨窗残留。
                if !player.harnessPlaylistMoveTarget.isEmpty {
                    target = player.harnessPlaylistMoveTarget
                    player.harnessPlaylistMoveTarget = ""
                    player.note("move sheet planted target")
                }
            }
            .onChange(of: player.harnessPlaylistMoveFire) { _, fired in
                // 201 的烟测 fire: 与移动按钮同一 performMove path, 消费
                // 后复位 (复位触发的 false 分支被 if 跳过)。
                if fired {
                    player.harnessPlaylistMoveFire = false
                    performMove()
                }
            }
            #endif
        }
    }

    private func performMove() {
        guard let target else { return }
        let chosen = player.playlistTracks(name: source)
            .filter { mediaIDs.contains($0.mediaID) }
        player.addTracksToPlaylist(target, tracks: chosen)
        player.removePlaylistTracks(name: source, ids: mediaIDs)
        onMoved()
        dismiss()
    }
}

// feat 202 歌单多选添加到另一歌单：MoveToPlaylistSheet 的添加同构面——
// 只 addTracksToPlaylist（同 bvid+cid 复合 key 由 store 去重跳过），
// 不 remove 源歌单（添加不移动）；回执走 appendToast（库多选「加入歌
// 单」同款文案，源详情页没有就地可见的镜像），勾选退出交给 onAdded。
private struct CopyToPlaylistSheet: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    let source: String
    let mediaIDs: Set<DemoTrack.MediaID>
    var onAdded: () -> Void = {}
    @State private var target: String?
    // feat 279 选歌单面板统一搜索：添加 picker 同一张过滤谓词（query 走
    // sheet 本地 @State，同 MoveToPlaylistSheet）。
    @State private var query = ""

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var candidates: [String] {
        player.playlists.map(\.name).filter { $0 != source }
            .filter { PlaybackState.playlistPickerPasses(name: $0, query: trimmedQuery) }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("搜索歌单", text: $query)
                }
                Section("把 \(mediaIDs.count) 首添加到") {
                    ForEach(candidates, id: \.self) { name in
                        Button {
                            target = name
                        } label: {
                            HStack {
                                Text(name)
                                    .foregroundStyle(Color.primary)
                                Spacer()
                                if target == name {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(Color.accentColor)
                                }
                            }
                        }
                    }
                    if candidates.isEmpty && !trimmedQuery.isEmpty {
                        Text("没有匹配的歌单")
                            .foregroundStyle(Color.secondary)
                    }
                }
            }
            .navigationTitle("添加歌曲")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("添加") { performAdd() }
                        .disabled(target == nil)
                }
            }
            #if DEBUG
            .onAppear {
                // 202 的烟测 drill: 目标名经 model 旗注入 (probe 够不到
                // sheet 本地 @State), 读到即预选并消费, 防跨窗残留。
                if !player.harnessPlaylistCopyTarget.isEmpty {
                    target = player.harnessPlaylistCopyTarget
                    player.harnessPlaylistCopyTarget = ""
                    player.note("copy sheet planted target")
                }
            }
            .onChange(of: player.harnessPlaylistCopyFire) { _, fired in
                // 202 的烟测 fire: 与添加按钮同一 performAdd path, 消费
                // 后复位 (复位触发的 false 分支被 if 跳过)。
                if fired {
                    player.harnessPlaylistCopyFire = false
                    performAdd()
                }
            }
            #endif
        }
    }

    private func performAdd() {
        guard let target else { return }
        let chosen = player.playlistTracks(name: source)
            .filter { mediaIDs.contains($0.mediaID) }
        let added = player.addTracksToPlaylist(target, tracks: chosen)
        if added > 0 {
            player.showAppendToast("已加入 \(added) 首到「\(target)」")
        }
        onAdded()
        dismiss()
    }
}

// feat 279 选歌单面板统一搜索：每个「加入歌单」入口（队列行菜单、队列
// 多选、曲库多选）落进同一张可搜索的 picker sheet——YTM「Save to
// playlist」同构面。载荷与搜索词住 model（probe 够不到 Menu→sheet 的
// 呈现闭包，也够不到 view 本地 @State，201/202 drill 同理）；toggle 面
// 保持打开、✓ 行内实时更新（YTM 语义），batch 面点行即加、toast 回执、
// 收尾交给宿主 onFinish（勾选退出是宿主自己的多选状态）。
struct SaveToPlaylistSheet: View {
    @Environment(MusicPlayerModel.self) private var player
    var onFinish: () -> Void = {}

    @State private var isNewPlaylistPromptPresented = false
    @State private var newPlaylistName = ""

    private var trimmedQuery: String {
        player.pickerSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var candidates: [String] {
        player.playlists.map(\.name).filter {
            PlaybackState.playlistPickerPasses(name: $0, query: trimmedQuery)
        }
    }

    var body: some View {
        @Bindable var player = player
        let mode = player.playlistPickerMode
        NavigationStack {
            Form {
                Section {
                    TextField("搜索歌单", text: $player.pickerSearchQuery)
                }
                Section("加入歌单") {
                    switch mode {
                    case .toggle(let item):
                        ForEach(candidates, id: \.self) { name in
                            Button {
                                player.togglePlaylist(name, item: item)
                            } label: {
                                HStack {
                                    Text(name)
                                        .foregroundStyle(Color.primary)
                                    Spacer()
                                    if player.isInPlaylist(name, trackID: item.mediaID) {
                                        Image(systemName: "checkmark")
                                            .foregroundStyle(Color.accentColor)
                                    }
                                }
                            }
                        }
                        Button {
                            isNewPlaylistPromptPresented = true
                        } label: {
                            Label("新建歌单…", systemImage: "plus")
                        }
                    case .queueIndices(let indices):
                        ForEach(candidates, id: \.self) { name in
                            Button {
                                finishPick(name, added: player.addIndicesToPlaylist(name, indices: indices))
                            } label: {
                                Text(name)
                                    .foregroundStyle(Color.primary)
                            }
                        }
                    case .libraryTracks(let tracks):
                        ForEach(candidates, id: \.self) { name in
                            Button {
                                finishPick(name, added: player.addTracksToPlaylist(name, tracks: tracks))
                            } label: {
                                Text(name)
                                    .foregroundStyle(Color.primary)
                            }
                        }
                    case nil:
                        EmptyView()
                    }
                    if candidates.isEmpty && !trimmedQuery.isEmpty {
                        Text("没有匹配的歌单")
                            .foregroundStyle(Color.secondary)
                    }
                }
            }
            .navigationTitle("加入歌单")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { player.dismissPlaylistPicker() }
                }
            }
            .alert("新建歌单", isPresented: $isNewPlaylistPromptPresented) {
                TextField("歌单名称", text: $newPlaylistName)
                Button("创建") {
                    let name = newPlaylistName.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !name.isEmpty, case .toggle(let item) = player.playlistPickerMode {
                        player.createPlaylist(named: name, item: item)
                        // 新歌单名不一定过得了当前查询，清掉让新行立即可见。
                        player.pickerSearchQuery = ""
                    }
                    newPlaylistName = ""
                }
                Button("取消", role: .cancel) { newPlaylistName = "" }
            } message: {
                Text("将该曲目加入新歌单")
            }
        }
    }

    /// Batch 面单拍收尾：加数>0 才 toast（零净增静默，库多选同款），
    /// 宿主先退出勾选再关 sheet（sheet 关闭顺序无依赖）。
    private func finishPick(_ name: String, added: Int) {
        if added > 0 {
            player.showAppendToast("已加入 \(added) 首到「\(name)」")
        }
        onFinish()
        player.dismissPlaylistPicker()
    }
}

private struct PlaylistCover: View {
    let covers: [URL]
    /// Rows wear the compact 34pt tile; the detail header scales the same
    /// collage up (YTM's playlist page hero).
    var size: CGFloat = 34
    /// feat 219 网格 tile: 占满列宽的方形 (aspectRatio 撑) 而非定宽,
    /// 圆角定死 12 (stretch 态没有 size 可乘);既有行调用默认不变。
    var stretch = false

    var body: some View {
        let base = Group {
            if covers.isEmpty {
                Image(systemName: "music.note.list")
                    .font(size >= 64 ? .largeTitle : .body)
                    .foregroundStyle(Color.primary)
            } else {
                let slots = (0..<4).map { covers[$0 % covers.count] }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 1), GridItem(.flexible(), spacing: 1)], spacing: 1) {
                    ForEach(slots.indices, id: \.self) { index in
                        CachedArtwork(url: slots[index]) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            Color(uiColor: .tertiarySystemFill)
                        }
                    }
                }
            }
        }
        if stretch {
            base
                .aspectRatio(1, contentMode: .fit)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
                .clipShape(RoundedRectangle(cornerRadius: 12))
        } else {
            base
                .frame(width: size, height: size)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: size * 0.18))
                .clipShape(RoundedRectangle(cornerRadius: size * 0.18))
        }
    }
}

/// feat 219 歌单页网格 tile 面: 与行视图同门——PlaylistCover 拼贴 +
/// 标题 + 首数,行点击 onOpen 打开详情;网格分支没有 onMove,重排钮在
/// 网格态本就拖不动 (视图切回列表才可拖)。tile 伪装成列表行的翻版:
/// cover 拉满列宽,标题两行封顶,首数 caption 小字。
private struct PlaylistGridTiles: View {
    @Environment(MusicPlayerModel.self) private var player
    let names: [String]
    let columns: Int

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14),
                                 count: max(columns, 1)),
                  spacing: 18) {
            ForEach(names, id: \.self) { name in
                PlaylistGridTile(name: name)
            }
        }
        .padding(.vertical, 6)
    }
}

private struct PlaylistGridTile: View {
    @Environment(MusicPlayerModel.self) private var player
    let name: String

    var body: some View {
        let tracks = player.playlistTracks(name: name)
        let covers = player.playlistCoverURL(for: name).map { [$0] }
            ?? tracks.prefix(4).map(\.artworkURL)
        // 行点击走同一 openedPlaylist 通道,详情页复用;
        // YTM 网格卡无菜单,长按面留给列表视图。
        NavigationLink {
            PlaylistDetailView(name: name)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                PlaylistCover(covers: covers, stretch: true)
                HStack(spacing: 5) {
                    Text(name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .lineLimit(2)
                    if player.isPlaylistPinned(name) {
                        Image(systemName: "pin.fill")
                            .font(.caption2)
                            .foregroundStyle(Color.secondary)
                    }
                }
                Text("\(tracks.count) 首")
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
            }
        }
        .buttonStyle(.plain)
    }
}

struct PlaylistDetailView: View {
    @Environment(MusicPlayerModel.self) private var player
    let name: String
    @State private var isReordering = false
    @State private var isSearching = false
    @State private var query = ""
    @FocusState private var searchFocused: Bool
    @State private var isSelecting = false
    @State private var selection: Set<DemoTrack.MediaID> = []
    @State private var isMoving = false
    @State private var isAdding = false
    @State private var isEditingDescription = false
    @State private var descriptionDraft = ""

    var body: some View {
        // 340 行菜单宿主 sheet 的 $player 投影需要本地 @Bindable 遮蔽
        // (@Environment 直接 $player 不可用, MusicSearchView 395 同款)。
        @Bindable var player = player
        let storedTracks = player.playlistTracks(name: name)
        let tracks = sortedTracks(storedTracks)
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let visible = needle.isEmpty ? tracks : tracks.filter {
            PlaybackState.searchPasses(scope: .all, title: player.displayName(for: $0), artist: $0.artist, query: needle)
        }
        let visibleIDs = isSelecting ? Set(visible.map(\.mediaID)) : []
        let checked = selection.intersection(visibleIDs)
        List {
            if !isSelecting && !isSearching && !isReordering {
                Section {
                    playlistHeader(tracks: storedTracks)
                    PlaylistPlaybackActions(tracks: tracks, origin: name)
                }
            }
            if isSearching && !isSelecting {
                TextField("搜索此歌单", text: $query)
                    .focused($searchFocused)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
            }
            Section {
                if visible.isEmpty {
                    ContentUnavailableView(query.isEmpty ? "歌单暂无歌曲" : "没有匹配的歌曲", systemImage: "music.note")
                }
                ForEach(visible, id: \.mediaID) { item in
                    trackRow(item, tracks: tracks, checked: checked)
                }
                .onMove(perform: isReordering ? moveTracks : nil)
            }
            // feat 256: multiselect controls left the section header for
            // the bottom action bar (HistoryPage's bar).
            // feat 130 歌单推荐补全（YTM 的 "Suggest songs for this
            // playlist"）：详情尾部的猜你想加入 shelf。行点击逐条入单
            // 并从 shelf 消失，「全部加入」一次收完；漏斗已在 core 钉测
            // （三面剔除+去重截断），加载由 .task(id:) 自驱。
            if !isSelecting && !isSearching && !isReordering {
                let suggestions = player.suggestions(for: name)
                if !suggestions.isEmpty {
                    Section {
                        ForEach(suggestions, id: \.item.bvid) { row in
                            Button {
                                player.addSuggestionToPlaylist(name, row: row)
                            } label: {
                                HStack(spacing: 12) {
                                    CachedArtwork(url: row.item.pic) { image in
                                        image.resizable().aspectRatio(contentMode: .fill)
                                    } placeholder: {
                                        Color(uiColor: .systemGray5)
                                    }
                                    .frame(width: 44, height: 44)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(row.item.title)
                                            .font(.body)
                                            .lineLimit(1)
                                        Text(row.item.author)
                                            .font(.caption)
                                            .foregroundStyle(Color(uiColor: .secondaryLabel))
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    Image(systemName: "plus.circle")
                                        .foregroundStyle(Color(uiColor: .secondaryLabel))
                                }
                            }
                            .buttonStyle(.plain)
                        }
                        Button("全部加入") {
                            player.addAllSuggestionsToPlaylist(name)
                        }
                    } header: {
                        Text("猜你想加入")
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(isSelecting ? "已选 \(checked.count) 首" : name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar(hasTracks: !tracks.isEmpty) }
        .environment(\.editMode, .constant(isReordering ? EditMode.active : EditMode.inactive))
        .appColorScheme()
        // feat 256: the multiselect bottom action bar rides the same
        // bottom inset as the undo pill — bar first, pill under it.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                if isSelecting {
                    TrackSelectionBar(tracks: visible, visibleIDs: visibleIDs, selection: $selection,
                                      origin: name, onFinish: exitSelection) { _ in
                        Group {
                            Button { isAdding = true } label: {
                                Label("添加到另一歌单", systemImage: "text.badge.plus")
                            }
                            Button { isMoving = true } label: {
                                Label("移动到另一歌单", systemImage: "rectangle.stack.badge.plus")
                            }
                        }
                        .disabled(!player.playlists.contains { $0.name != name })
                        Button(role: .destructive) {
                            player.removePlaylistTracks(name: name, ids: checked)
                            exitSelection()
                        } label: {
                            Label("从歌单移除", systemImage: "minus.circle")
                        }
                    }
                }
                playlistUndoPill
            }
        }
        .task(id: name) {
            await player.loadPlaylistSuggestions(for: name)
        }
        .alert("编辑描述", isPresented: $isEditingDescription) {
            TextField("描述", text: $descriptionDraft)
            Button("保存") { player.setPlaylistDescription(descriptionDraft, for: name) }
            Button("取消", role: .cancel) {}
        } message: {
            Text("留空则清除描述")
        }
        // feat 201 歌单多选移动：批量选中后整批搬到另一歌单。sheet 内
        // 完成移动才 exitSelection（取消则保留勾选），源歌单就地消失的
        // 行即回执，不再弹 toast（有本地镜像的写操作两级原则）。
        .sheet(isPresented: $isMoving) {
            MoveToPlaylistSheet(source: name, mediaIDs: checked, onMoved: { exitSelection() })
        }
        // feat 202 歌单多选添加：同一批次复制进另一歌单（源歌单行不动，
        // 目标去重跳过同曲），回执走 appendToast，sheet 返回即退出勾选
        // （库多选「加入歌单」同款收尾）。
        .sheet(isPresented: $isAdding) {
            CopyToPlaylistSheet(source: name, mediaIDs: checked, onAdded: { exitSelection() })
        }
        // feat 340: 行菜单「加入歌单」的呈现宿主 (死接线门族第七处,
        // 336/337/338 补挂同款)。picker 旗在 player, 菜单只点火。
        .sheet(isPresented: $player.isPlaylistPickerPresented) {
            SaveToPlaylistSheet()
        }
        .onChange(of: visibleIDs) { _, ids in
            if isSelecting { selection.formIntersection(ids) }
        }
        #if DEBUG
        // feat 245 fire pair: rides the 60 drill's preselection and runs
        // the batch 下一首播放 / 批量点赞 through the same paths as the
        // selectionControls menu buttons (the Menu itself can't be forced
        // open from the probe).
        .onChange(of: player.harnessPlaylistBatchNextFire) { _, fire in
            if fire, isSelecting {
                let chosen = visible.filter { checked.contains($0.mediaID) }
                player.appendToQueue(chosen, next: true)
                player.harnessPlaylistBatchNextFire = false
            }
        }
        .onChange(of: player.harnessPlaylistBatchLikeFire) { _, fire in
            if fire, isSelecting {
                let chosen = visible.filter { checked.contains($0.mediaID) }
                player.likeTrackRows(chosen)
                player.harnessPlaylistBatchLikeFire = false
            }
        }
        .onAppear {
            if player.harnessPlaylistSelectDrill {
                player.harnessPlaylistSelectDrill = false
                selection = Set(visible.prefix(2).map(\.mediaID))
                isSelecting = true
                player.note("select drill armed")
            }
            if player.harnessPlaylistMoveDrill {
                // 201 的烟测 drill: 与 selectDrill 同构进多选 (前 2 行勾
                // 选), 再延迟升起移动 sheet——窗1 拍批次 pills 的 3s 截图
                // 预算盖住这 900ms, 窗2 才见 sheet。
                player.harnessPlaylistMoveDrill = false
                selection = Set(visible.prefix(2).map(\.mediaID))
                isSelecting = true
                player.note("move drill armed")
                Task {
                    try? await Task.sleep(for: .milliseconds(900))
                    isMoving = true
                }
            }
            if player.harnessPlaylistCopyDrill {
                // 202 的烟测 drill: 与 move drill 同构进多选 (前 2 行勾
                // 选), 再延迟升起添加 sheet。
                player.harnessPlaylistCopyDrill = false
                selection = Set(visible.prefix(2).map(\.mediaID))
                isSelecting = true
                player.note("copy drill armed")
                Task {
                    try? await Task.sleep(for: .milliseconds(900))
                    isAdding = true
                }
            }
            if player.harnessPlaylistDescriptionDrill {
                player.harnessPlaylistDescriptionDrill = false
                descriptionDraft = player.playlistDescription(for: name)
                player.note("description drill armed")
                Task {
                    try? await Task.sleep(for: .milliseconds(900))
                    isEditingDescription = true
                }
            }
        }
        #endif
    }

    /// feat 257 排序键持久化: the key lives in the model's per-name dict
    /// (LocalPlaylistSortStore mirror) instead of view-local @State, so the
    /// menu choice survives leaving and reopening the page — YTM 的歌单
    /// 「排序方式」记忆语义。缺席/写坏回落自定义。
    private var sortKey: PlaylistSortKey { player.playlistSortKey(for: name) }
    private var sortKeyBinding: Binding<PlaylistSortKey> {
        Binding(
            get: { player.playlistSortKey(for: name) },
            set: { player.setPlaylistSort($0, for: name) }
        )
    }

    private func sortedTracks(_ tracks: [DemoTrack]) -> [DemoTrack] {
        guard sortKey != .custom else { return tracks }
        let rows = tracks.enumerated().map { index, item in
            (index: index, title: player.displayName(for: item), artist: item.artist, duration: item.duration)
        }
        // 278 的统计键需要每行的 bvid 与统计面: bvids 与行序平行,统计面只
        // 在对应键被选中时供给(模型 1275 库排序同构,避免无关统计写入
        // 重排显示面)。
        return PlaybackState.playlistSorted(
            rows, key: sortKey,
            bvids: tracks.map(\.bvid),
            counts: sortKey == .plays ? player.playCounts : [:],
            recentBvids: sortKey == .recent ? player.recentBvids : []
        ).map { tracks[$0] }
    }

    private func playlistHeader(tracks: [DemoTrack]) -> some View {
        let covers = player.playlistCoverURL(for: name).map { [$0] } ?? tracks.prefix(4).map(\.artworkURL)
        let description = player.playlistDescription(for: name)
        return HStack(alignment: .top, spacing: 16) {
            PlaylistCover(covers: covers, size: 92)
            VStack(alignment: .leading, spacing: 6) {
                Text(name)
                    .font(.title3.bold())
                Text(PlaybackState.playlistDurationLabel(count: tracks.count, durations: tracks.map(\.duration)))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                if !description.isEmpty {
                    Text(description)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
            Button {
                descriptionDraft = description
                isEditingDescription = true
            } label: {
                Image(systemName: "square.and.pencil")
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("编辑描述")
        }
        .padding(.vertical, 4)
    }

    @ToolbarContentBuilder
    private func toolbar(hasTracks: Bool) -> some ToolbarContent {
        if isSelecting || isReordering || isSearching {
            ToolbarItem(placement: .topBarTrailing) {
                Button("完成") {
                    if isSelecting {
                        exitSelection()
                    } else if isReordering {
                        isReordering = false
                    } else {
                        searchFocused = false
                        isSearching = false
                        query = ""
                    }
                }
            }
        } else {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    isSearching = true
                    searchFocused = true
                } label: {
                    Image(systemName: "magnifyingglass")
                }
                .accessibilityLabel("搜索此歌单")
                .disabled(!hasTracks)
                Menu {
                    Picker("排序方式", selection: sortKeyBinding) {
                        Text("自定义顺序").tag(PlaylistSortKey.custom)
                        Text("标题").tag(PlaylistSortKey.title)
                        Text("艺人").tag(PlaylistSortKey.artist)
                        Text("时长").tag(PlaylistSortKey.duration)
                        Text("最近播放").tag(PlaylistSortKey.recent)
                        Text("播放次数").tag(PlaylistSortKey.plays)
                    }
                    Button("编辑顺序", systemImage: "line.3.horizontal") {
                        sortKeyBinding.wrappedValue = .custom
                        isReordering = true
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("排序和编辑")
                .disabled(!hasTracks)
            }
        }
    }

    private func trackRow(_ item: DemoTrack, tracks: [DemoTrack], checked: Set<DemoTrack.MediaID>) -> some View {
        let isCurrent = item.mediaID == player.track.mediaID && !player.queue.isEmpty
        let isChecked = checked.contains(item.mediaID)
        return Button {
            if isSelecting {
                if selection.remove(item.mediaID) == nil { selection.insert(item.mediaID) }
                return
            }
            searchFocused = false
            if let start = tracks.firstIndex(where: { $0.mediaID == item.mediaID }) {
                Task { await player.selectListRow(at: start, in: tracks, origin: name) }
            }
        } label: {
            HStack(spacing: 12) {
                if isSelecting {
                    Image(systemName: isChecked ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isChecked ? Color.primary : Color.secondary)
                } else if isCurrent {
                    CurrentTrackIndicator()
                } else {
                    Image(systemName: "music.note").foregroundStyle(.secondary).frame(width: 20)
                }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(player.displayName(for: item))
                            .font(isCurrent ? .body.bold() : .body)
                            .lineLimit(1)
                        if let badge = TrackVersion(raw: item.version) {
                            Text(badge.label)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Text(item.artist)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                if player.isAudioCached(item) {
                    Image(systemName: "arrow.down.circle.fill")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isReordering)
        .accessibilityAddTraits((isSelecting ? isChecked : isCurrent) ? [.isSelected] : [])
        .contextMenu {
            if !isSelecting && !isReordering {
                // feat 340 行菜单补全: 队列行精选面对齐 (336 家族第九成员,
                // 337 缓存行/338 搜索行/339 曲库行之后)。从头播放/复制进度
                // 链接/睡眠定时器挂播放位置或播放器级语义不搬, 同族逐页判例。
                if !isCurrent {
                    Button {
                        player.enqueueNext(item)
                    } label: {
                        Label("下一首播放", systemImage: "text.line.first.and.arrowtriangle.forward")
                    }
                }
                Button {
                    player.presentPlaylistPicker(.toggle(item: item))
                } label: {
                    Label("加入歌单", systemImage: "music.note.list")
                }
                Button {
                    player.appendToQueue([item])
                } label: {
                    Label("加入队列", systemImage: "text.badge.plus")
                }
                Button {
                    player.toggleLike(bvid: item.bvid, item: item)
                } label: {
                    Label(player.likedBvids.contains(item.bvid) ? "取消点赞" : "点赞",
                          systemImage: player.likedBvids.contains(item.bvid) ? "hand.thumbsup.fill" : "hand.thumbsup")
                }
                Button {
                    player.favToBilibili(bvid: item.bvid)
                } label: {
                    Label(player.bilibiliFavBvids.contains(item.bvid) ? "已收进 B 站收藏夹" : "收进 B 站收藏夹",
                          systemImage: player.bilibiliFavBvids.contains(item.bvid) ? "star.fill" : "star")
                }
                let cached = player.isAudioCached(item)
                let downloading = player.isDownloading(item)
                Button {
                    player.downloadTracks([item])
                } label: {
                    Label(cached ? "已缓存" : (downloading ? "缓存中" : "立即缓存"),
                          systemImage: cached ? "checkmark.circle" : "arrow.down.circle")
                }
                .disabled(cached || downloading)
                Button {
                    player.copyTrackLink(item.bilibiliURL)
                } label: {
                    Label("复制链接", systemImage: "link")
                }
                // feat 304's outbound hop: the same TrackLink face the
                // link-building side already uses — bvid URL, no cid, the
                // web player picks the page itself.
                Button {
                    UIApplication.shared.open(item.bilibiliURL)
                } label: {
                    Label("在B站打开", systemImage: "safari")
                }
                Button {
                    searchFocused = false
                    selection = [item.mediaID]
                    isSelecting = true
                } label: {
                    Label("多选", systemImage: "checkmark.circle")
                }
                Button(role: .destructive) {
                    player.removePlaylistTracks(name: name, ids: [item.mediaID])
                } label: {
                    Label("从歌单移除", systemImage: "minus.circle")
                }
            }
        }
    }

    private func moveTracks(from source: IndexSet, to destination: Int) {
        guard isReordering else { return }
        player.reorderPlaylist(name: name, from: source, to: destination)
    }

    /// feat 251's removal undo pill: the queue sheet's removalUndoPill
    /// face, hung on the playlist detail so the offer is armed wherever
    /// the removal fired (multi-select menu or the row context menu).
    @ViewBuilder
    private var playlistUndoPill: some View {
        if let undo = player.playlistUndoOffer(for: name) {
            HStack(spacing: 12) {
                Text(undo.message)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(2)
                Spacer(minLength: 8)
                Button("撤销") { player.undoPlaylistChange(in: name) }
                    .font(.footnote.weight(.bold))
                    .padding(.vertical, 8)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 6)
            .background(.black.opacity(0.8), in: RoundedRectangle(cornerRadius: 18))
            .padding(.horizontal, PlayerStyle.sidePadding)
            .padding(.bottom, 12)
        }
    }

    private func exitSelection() {
        isSelecting = false
        selection.removeAll()
    }
}

/// Keep membership by media ID, but always play and enqueue in the displayed order.
struct TrackSelectionBar<Extra: View>: View {
    @Environment(MusicPlayerModel.self) private var player
    let tracks: [DemoTrack]
    let visibleIDs: Set<DemoTrack.MediaID>
    @Binding var selection: Set<DemoTrack.MediaID>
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
                let chosen = tracks.filter { checked.contains($0.mediaID) }
                Button {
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

struct PlaylistPlaybackActions: View {
    @Environment(MusicPlayerModel.self) private var player
    @State private var isCachingAll = false
    let tracks: [DemoTrack]
    var origin: String? = nil

    var body: some View {
        HStack {
            Button {
                start(shuffle: false)
            } label: {
                Label("播放全部", systemImage: "play.fill")
                    .frame(minHeight: 44)
            }
            .disabled(tracks.isEmpty)
            Spacer()
            Button {
                start(shuffle: true)
            } label: {
                Image(systemName: "shuffle")
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("随机播放")
            .disabled(tracks.isEmpty)
            Menu {
                Button {
                    player.appendToQueue(tracks)
                } label: {
                    Label("加入队列", systemImage: "text.badge.plus")
                }
                Button {
                    isCachingAll = true
                    player.downloadTracks(tracks) { isCachingAll = false }
                } label: {
                    Label("缓存全部", systemImage: "arrow.down.circle")
                }
                .disabled(isCachingAll)
            } label: {
                if isCachingAll {
                    ProgressView().frame(width: 44, height: 44)
                } else {
                    Image(systemName: "ellipsis").frame(width: 44, height: 44)
                }
            }
            .accessibilityLabel("歌单操作")
            .disabled(tracks.isEmpty)
        }
        .buttonStyle(.borderless)
    }

    private func start(shuffle: Bool) {
        Task { await player.playTracks(tracks, shuffle: shuffle, keepCurrentItem: true, origin: origin) }
    }
}
