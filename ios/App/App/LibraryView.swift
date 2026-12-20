import SwiftUI

struct LibraryView: View {
    @Environment(MusicPlayerModel.self) private var player
    @State private var query = ""
    @State private var likedOnly = false
    @State private var downloadedOnly = false
    @State private var sort: PlaybackState.LibrarySort = .title
    @State private var isSelecting = false
    @State private var selection: Set<DemoTrack.MediaID> = []

    var body: some View {
        @Bindable var player = player
        let visible = player.visibleLibraryIndices(query: query, likedOnly: likedOnly,
                                                   downloadedOnly: downloadedOnly, sort: sort)
        let tracks = visible.map { player.libraryTracks[$0] }
        let displayTitles = tracks.map { player.displayName(for: $0) }
        // feat 211 曲库字母索引条: only in the title sort with no filters
        // and enough rows to scroll — recency/plays sorts order by other
        // keys, and a filtered or tiny list has nowhere to jump to.
        let letters = (sort == .title && query.isEmpty && !isSelecting && displayTitles.count > 1)
            ? PlaybackState.libraryIndexLetters(for: displayTitles)
            : []
        let visibleIDs = isSelecting ? Set(tracks.map(\.mediaID)) : []
        let checked = selection.intersection(visibleIDs)
        NavigationStack {
            ScrollViewReader { proxy in
            List {
                if !isSelecting && query.isEmpty {
                    collectionLinks
                }
                Section {
                    if tracks.isEmpty {
                        ContentUnavailableView("没有符合条件的歌曲", systemImage: "music.note")
                    }
                    ForEach(tracks, id: \.mediaID) { track in
                        LibraryRowButton(
                            track: track,
                            isSelecting: isSelecting,
                            isChecked: checked.contains(track.mediaID),
                            onToggle: {
                                if selection.remove(track.mediaID) == nil { selection.insert(track.mediaID) }
                            },
                            onPlay: {
                                if let start = tracks.firstIndex(where: { $0.mediaID == track.mediaID }) {
                                    Task { await player.selectListRow(at: start, in: tracks) }
                                }
                            },
                            onEnterSelection: {
                                selection = [track.mediaID]
                                isSelecting = true
                            }
                        )
                    }
                } header: {
                    // feat 256: multiselect controls left the section
                    // header for the bottom action bar, so the normal
                    // face keeps this header to itself.
                    if !isSelecting {
                        songControls(visible: visible)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .searchable(text: $query, prompt: "搜索曲库")
            // feat 256: the multiselect bottom action bar (HistoryPage's
            // bar) — batch controls stay pinned while the list scrolls.
            .safeAreaInset(edge: .bottom) {
                if isSelecting {
                    TrackSelectionBar(tracks: tracks, visibleIDs: visibleIDs, selection: $selection,
                                      origin: nil, onFinish: exitSelection) { chosen in
                        librarySelectionActions(chosen)
                    }
                }
            }
            .navigationTitle(isSelecting ? "已选 \(checked.count) 首" : "曲库")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if isSelecting {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("完成") { exitSelection() }
                    }
                }
            }
            .onChange(of: visibleIDs) { _, ids in
                if isSelecting { selection.formIntersection(ids) }
            }
            // feat 279: unified searchable picker sheet — batch finish
            // exits selection through onFinish.
            .sheet(isPresented: $player.isPlaylistPickerPresented) {
                SaveToPlaylistSheet(onFinish: exitSelection)
            }
            .onAppear {
                #if DEBUG
                if player.harnessLibrarySelectDrill && !isSelecting {
                    selection = Set(tracks.prefix(2).map(\.mediaID))
                    isSelecting = true
                }
                player.harnessLibraryIndexLettersOut = letters.joined()
                #endif
                Task { _ = await player.syncFavSubscriptions() }
            }
            // feat 211: the trailing letter rail. Letters are ASCII-only
            // (bucket function guarantees it), colors absolute — the
            // sheet-chrome lesson keeps the rail readable in dark mode.
            .overlay(alignment: .trailing) {
                if !letters.isEmpty {
                    LibraryIndexBar(letters: letters) { letter in
                        jumpWith(proxy: proxy, letter: letter, titles: displayTitles, tracks: tracks)
                    }
                }
            }
            #if DEBUG
            // Smoke 211-library-index: the probe can't tap the rail, so it
            // fires a jump letter through the model (201 move-fire 同构);
            // the view consumes it through the same jump path a real tap
            // takes and reports the landed title back.
            .onChange(of: player.harnessLibraryIndexFire) { _, letter in
                guard !letter.isEmpty else { return }
                player.harnessLibraryIndexFire = ""
                jumpWith(proxy: proxy, letter: letter, titles: displayTitles, tracks: tracks)
            }
            .onChange(of: letters) { _, current in
                player.harnessLibraryIndexLettersOut = current.joined()
            }
            // feat 255 fire pair: the harness can't force a Menu open, so
            // the probe arms the flag on the 60 drill's frozen selection
            // and this consumer runs the batch like through the same
            // only-add path the 点赞 button takes (245 同门).
            .onChange(of: player.harnessLibraryLikeFire) { _, fire in
                if fire, isSelecting {
                    player.likeTrackRows(tracks.filter { checked.contains($0.mediaID) })
                    player.harnessLibraryLikeFire = false
                }
            }
            .onChange(of: player.harnessLibDlFire) { _, fire in
                // 223 火种同门: 「on」/「off」置 downloadedOnly 本地旗(曲库
                // 菜单「已下载」Toggle 同一状态位),再按当前筛选重算可见行数
                // 写 Out=行数。Fired 回显后同刻清空防重复。
                guard fire == "on" || fire == "off" else { return }
                downloadedOnly = fire == "on"
                let count = player.visibleLibraryIndices(query: query, likedOnly: likedOnly,
                                                         downloadedOnly: downloadedOnly, sort: sort).count
                player.harnessLibDlOut = String(count)
                player.harnessLibDlFired = fire
                player.harnessLibDlFire = ""
            }
            #endif
            }
        }
    }

    /// feat 211: scrolls the list to `letter`'s first row and reports the
    /// landed title back to the smoke harness (the probe can't observe the
    /// scroll offset, so the landed row title is the jump's evidence).
    private func jumpWith(proxy: ScrollViewProxy, letter: String,
                          titles: [String], tracks: [DemoTrack]) {
        guard let anchor = PlaybackState.libraryIndexAnchor(for: letter, titles: titles),
              tracks.indices.contains(anchor) else { return }
        #if DEBUG
        player.harnessLibraryIndexJumpedTo = titles[anchor]
        #endif
        withAnimation { proxy.scrollTo(tracks[anchor].mediaID, anchor: .top) }
    }

    private var collectionLinks: some View {
        Section {
            HStack {
                Button { player.presentedSheet = .cache } label: { Label("缓存", systemImage: "arrow.down.circle") }
                Spacer()
                Button { player.presentedSheet = .stats } label: { Label("统计", systemImage: "chart.bar") }
            }
            .labelStyle(.titleOnly)
            .buttonStyle(.borderless)
            .frame(minHeight: 44)

            NavigationLink {
                PlaylistsView()
            } label: {
                Label("歌单", systemImage: "music.note.list")
            }
            Button {
                player.presentedSheet = .history
            } label: {
                Label("播放历史", systemImage: "clock.arrow.circlepath")
            }
            Button {
                player.presentedSheet = .liked
            } label: {
                Label(player.likedBvids.isEmpty ? "喜欢的歌曲" : "喜欢的歌曲 · \(player.likedBvids.count)",
                      systemImage: "heart")
            }
            Button {
                player.presentedSheet = .favoritesImport
            } label: {
                Label("绑定收藏夹", systemImage: "square.and.arrow.down")
            }
            // feat 216 单曲别名管理页: 别名 store 的列举面,标题同源
            // (空裸题/有数带计数)。此前改名只能等队列再出现该曲目。
            Button {
                player.presentedSheet = .aliases
            } label: {
                Label(PlaybackState.aliasesTitle(count: player.trackAliases.count),
                      systemImage: "character.textbox")
            }
            // feat 218 收藏夹订阅同步管理页: 绑定 store 的列举面,标题同
            // 源。绑定无模型镜像(菜单行直读 store,行轻)。
            Button {
                player.presentedSheet = .favSyncs
            } label: {
                Label(PlaybackState.favSyncsTitle(count: LocalFavSubStore.all().count),
                      systemImage: "arrow.triangle.2.circlepath")
            }
        }
        .foregroundStyle(Color.primary)
    }

    private func songControls(visible: [Int]) -> some View {
        HStack {
            Menu {
                Picker("排序", selection: $sort) {
                    ForEach(PlaybackState.LibrarySort.allCases, id: \.self) { candidate in
                        Text(candidate.label).tag(candidate)
                    }
                }
                Toggle("仅点赞", isOn: $likedOnly)
                Toggle("已下载", isOn: $downloadedOnly)
            } label: {
                Label(sort.label, systemImage: likedOnly || downloadedOnly
                      ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                    .frame(minHeight: 44)
            }
            .accessibilityLabel("排序和筛选，\(sort.label)")
            Spacer()
            Button {
                Task { await player.playLibraryShuffled(indices: visible) }
            } label: {
                Label("随机播放", systemImage: "shuffle")
                    .labelStyle(.iconOnly)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("随机播放当前列表")
            .disabled(visible.isEmpty)
        }
        .buttonStyle(.borderless)
    }

    @ViewBuilder
    private func librarySelectionActions(_ chosen: [DemoTrack]) -> some View {
        Button {
            player.downloadTracks(chosen)
        } label: {
            Label("下载", systemImage: "arrow.down.circle")
        }
        // feat 279: batch face rides the unified searchable picker sheet —
        // the picker's finishPick owns the toast and the selection exit
        // (onFinish = exitSelection); payload carries the chosen tracks.
        Button {
            player.presentPlaylistPicker(.libraryTracks(chosen))
        } label: {
            Label("加入歌单", systemImage: "music.note.list")
        }
        .disabled(player.playlists.isEmpty)
        Button(role: .destructive) {
            player.removeLibraryTracksFromQueue(chosen)
            exitSelection()
        } label: {
            Label("移出队列", systemImage: "trash")
        }
    }

    private func exitSelection() {
        isSelecting = false
        selection.removeAll()
    }
}

private struct LibraryRowButton: View {
    @Environment(MusicPlayerModel.self) private var player
    let track: DemoTrack
    let isSelecting: Bool
    let isChecked: Bool
    let onToggle: () -> Void
    let onPlay: () -> Void
    let onEnterSelection: () -> Void

    var body: some View {
        let isCurrent = player.track.mediaID == track.mediaID
        Button(action: isSelecting ? onToggle : onPlay) {
            HStack(spacing: 10) {
                if isSelecting {
                    Image(systemName: isChecked ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isChecked ? Color.primary : Color.secondary)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(player.displayName(for: track))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    Text("\(track.artist) · \(PlaybackState.clockText(track.duration)) · \(player.playCount(for: track.bvid)) 次")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if !isSelecting && isCurrent { CurrentTrackIndicator() }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits((isSelecting ? isChecked : isCurrent) ? [.isSelected] : [])
        .contextMenu {
            if !isSelecting {
                Button(action: onEnterSelection) {
                    Label("多选", systemImage: "checkmark.circle")
                }
                Button {
                    player.copyTrackLink(track.bilibiliURL)
                } label: {
                    Label("复制链接", systemImage: "link")
                }
            }
        }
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

/// One row of the 歌单 detail: tap plays that track, long-press folds it
/// out of the list (YTM's remove from playlist).
/// feat 216 单曲别名管理页：别名 store 的列举面。此前别名唯一出口
/// 在队列行菜单（改名 prompt / 恢复原名），一旦改名、别名对应的曲目
/// 没进队列就看不到也改不回——本页把列举、改名（行点击）与恢复原
/// 名（行侧滑）变成随时可及的动作，全部走 setTrackAlias 真路径。
struct AliasesPage: View {
    @Environment(MusicPlayerModel.self) private var player
    @State private var renameTarget: PlaybackState.AliasRow?
    @State private var renameDraft = ""

    private var rows: [PlaybackState.AliasRow] {
        PlaybackState.aliasRows(aliases: player.trackAliases) { id in
            player.libraryTrack(bvid: id.bvid, cid: id.cid)?.title
        }
    }

    #if DEBUG
    private var rowsOut: String { rows.map(\.alias).joined(separator: "|") }
    #endif

    /// feat 324 单条删除别名撤销条 (251/309 pill 同族样式): 门在 model
    /// (真删除才亮), 这里只渲染。
    @ViewBuilder
    private var aliasDeleteUndoPill: some View {
        if let undo = player.aliasDeleteUndoOffer() {
            HStack(spacing: 12) {
                Text(undo.message)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(2)
                Spacer(minLength: 8)
                Button("撤销") {
                    player.undoAliasDelete()
                }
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
        let rows = self.rows
        return NavigationStack {
            List {
                ForEach(rows) { row in
                    HStack {
                        Image(systemName: "character.textbox")
                            .foregroundStyle(.secondary)
                        Button {
                            renameTarget = row
                            renameDraft = row.alias
                        } label: {
                            VStack(alignment: .leading) {
                                Text(row.alias)
                                if !row.originalTitle.isEmpty {
                                    Text(row.originalTitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        Spacer()
                    }
                    .swipeActions {
                        Button(role: .destructive) {
                            player.setTrackAlias("", for: row.id, original: row.originalTitle)
                        } label: {
                            Label("恢复原名", systemImage: "arrow.uturn.backward")
                        }
                    }
                }
            }
            .alert("重命名", isPresented: Binding(
                get: { renameTarget != nil },
                set: { if !$0 { renameTarget = nil } })) {
                TextField("别名", text: $renameDraft)
                Button("保存") {
                    if let target = renameTarget {
                        // 真路径: trim 后为空或等于原名 → 净零移除(store 语义)。
                        player.setTrackAlias(renameDraft, for: target.id, original: target.originalTitle)
                    }
                    renameTarget = nil
                }
                Button("取消", role: .cancel) { renameTarget = nil }
            }
            .overlay {
                if rows.isEmpty {
                    ContentUnavailableView("没有别名", systemImage: "character.textbox",
                                           description: Text("在队列行菜单改名的单曲会出现在这里"))
                }
            }
            .navigationTitle("单曲别名")
            .navigationBarTitleDisplayMode(.inline)
            // feat 324 单条删除别名撤销条: 左滑恢复原名后页底 5 秒窗口,
            // 撤销走 undoAliasDelete (直写镜像绕 normalized 等名比较)。
            .safeAreaInset(edge: .bottom, spacing: 0) { aliasDeleteUndoPill }
            #if DEBUG
            .onAppear {
                // 216 Out 回写: 行清单进 note 链的观察面(烟窗拍1判据)。
                if player.harnessAliasOut.isEmpty {
                    player.harnessAliasOut = rowsOut
                }
            }
            .onChange(of: player.harnessAliasFire) { fire in
                // 211/212 火种同门: 视图消费火种走真回调路径,回报后同刻清空。
                guard !fire.isEmpty else { return }
                let parts = fire.split(separator: "|", maxSplits: 1).map(String.init)
                if let target = rows.first(where: { $0.id.bvid == parts[0] }) {
                    let newName = parts.count > 1 ? parts[1] : target.alias
                    player.setTrackAlias(newName, for: target.id, original: target.originalTitle)
                }
                player.harnessAliasFired = fire
                player.harnessAliasOut = rowsOut
                player.harnessAliasFire = ""
            }
            #endif
            .appColorScheme()
        }
    }
}

/// feat 218 收藏夹订阅同步管理页：绑定 store 的列举面。此前订阅绑定
/// 唯一出口在歌单菜单（取消订阅行），绑定本身（哪个 fid、多久没同步）
/// 没有列举面——本页把列举与取消订阅（行侧滑挂 301 pending 闸，真路径
/// removeFavSubscription 由确认键消费）变成随时可及的动作；歌单菜单的
/// 取消订阅行同闸（306 归族）。行面 = 歌单名 + 相对同步时间小字，消失
/// 的歌单仍列出（flag 提示）。
struct FavSyncsPage: View {
    @Environment(MusicPlayerModel.self) private var player

    private var rows: [PlaybackState.FavSyncRow] {
        PlaybackState.favSyncRows(bindings: LocalFavSubStore.all().map { ($0.fid, $0.playlistName, $0.syncedAt) },
                                  playlistNames: player.playlists.map(\.name),
                                  now: Date())
    }

    private var rowsOut: String {
        rows.map { "\($0.playlistName):\($0.syncedText):\($0.listExists ? 1 : 0)" }.joined(separator: "|")
    }

    /// feat 313 退订撤销条 (251/303/307/308/309/310/311/312 pill 同族
    /// 样式): 门在 model (快照非空才亮), 这里只渲染; 恢复走
    /// undoFavUnsubscribe (record 重绑原语义)。
    @ViewBuilder
    private var favUnsubscribeUndoPill: some View {
        if let undo = player.favUnsubscribeUndoOffer() {
            HStack(spacing: 12) {
                Text(undo.message)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(2)
                Spacer(minLength: 8)
                Button("撤销") {
                    player.undoFavUnsubscribe()
                }
                    .font(.footnote.weight(.bold))
                    .padding(.vertical, 8)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 6)
            .background(.black.opacity(0.8), in: RoundedRectangle(cornerRadius: 18))
            .padding(.horizontal, 18)
            .padding(.bottom, 12)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(rows, id: \.fid) { row in
                    HStack {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .foregroundStyle(.secondary)
                        VStack(alignment: .leading) {
                            Text(row.playlistName)
                            Text(row.listExists ? row.syncedText : "\(row.syncedText) · 歌单已消失")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .swipeActions {
                        Button(role: .destructive) {
                            // feat 301 退订挂闸: 侧滑只挂起闸, 真退订在确认
                            // 键触发 (284 范式——同族删歌单/删分组早已挂闸,
                            // 级联瓦解的退订摩擦必须≥它们)。
                            player.beginFavUnsubscribe(fid: row.fid, playlistName: row.playlistName)
                        } label: {
                            Label("取消订阅", systemImage: "xmark.circle")
                        }
                    }
                }
            }
            .overlay {
                if rows.isEmpty {
                    ContentUnavailableView("没有订阅", systemImage: "arrow.triangle.2.circlepath",
                                           description: Text("从收藏夹导入的歌单会自动出现在这里"))
                }
            }
            .navigationTitle("收藏夹订阅")
            .navigationBarTitleDisplayMode(.inline)
            // feat 301 退订弹窗: isPresented 绑 pendingFavUnsubscribe (286
            // 弹窗同构), 取消经 cancelFavUnsubscribe 回 nil; 确认键真退订。
            .confirmationDialog(
                Text(PlaybackState.FavUnsubscribePrompt.confirmTitle(
                    name: player.pendingFavUnsubscribe?.playlistName ?? "")),
                isPresented: Binding(
                    get: { player.pendingFavUnsubscribe != nil },
                    set: { if !$0 { player.cancelFavUnsubscribe() } }
                ),
                titleVisibility: .visible
            ) {
                Button(role: .destructive) {
                    player.confirmFavUnsubscribe()
                } label: {
                    Text(PlaybackState.FavUnsubscribePrompt.actionLabel())
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text(PlaybackState.FavUnsubscribePrompt.confirmMessage())
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { favUnsubscribeUndoPill }
            #if DEBUG
            .onAppear {
                // 218 Out 回写: 行清单进 note 链的观察面(烟窗拍1判据)。
                if player.harnessFavSyncOut.isEmpty {
                    player.harnessFavSyncOut = rowsOut
                }
            }
            .onChange(of: player.harnessFavSyncFire) { fire in
                // 211/212 火种同门: 视图消费火种走真回调路径,回报后同刻清空。
                // feat 301: 直驱腿走真闸 (begin+confirm 同刻)——退订本体
                // 只经闸门执行, 烟测与生产同门。
                guard !fire.isEmpty else { return }
                if let target = rows.first(where: { $0.fid == fire }) {
                    player.beginFavUnsubscribe(fid: target.fid, playlistName: target.playlistName)
                    player.confirmFavUnsubscribe()
                }
                player.harnessFavSyncFired = fire
                player.harnessFavSyncOut = rowsOut
                player.harnessFavSyncFire = ""
            }
            #endif
            .appColorScheme()
        }
    }
}

/// feat 211 曲库字母索引条: a trailing A–Z jump rail over the library list
/// (YTM's section-index bar). A tap or drag highlights the letter under the
/// finger and jumps the list to that letter's first row as it scrubs. Every
/// letter is ASCII (the bucket function guarantees it) and colors are
/// absolute system colors — the sheet-chrome lesson keeps the rail's look
/// independent of any tint environment.
struct LibraryIndexBar: View {
    let letters: [String]
    let onJump: (String) -> Void

    @State private var active: String?

    private var barHeight: Double { Double(letters.count) * 16 }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(letters, id: \.self) { letter in
                Text(letter)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(active == letter
                        ? Color(uiColor: .label)
                        : Color(uiColor: .secondaryLabel))
                    .frame(width: 22, height: 16)
                    .background(
                        Capsule()
                            .fill(active == letter ? Color(uiColor: .secondarySystemFill) : .clear)
                    )
            }
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .gesture(drag)
        .padding(.trailing, 2)
    }

    /// Live scrub: each new letter under the finger jumps immediately
    /// (minimumDistance 0 makes a plain tap work through the same path).
    /// Row frames are fixed-height, so the bar's rendered height is exactly
    /// count * 16 and the pure y-mapping stays honest.
    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let letter = PlaybackState.libraryIndexLetter(
                    atY: value.location.y, height: barHeight, letters: letters)
                if letter != active {
                    active = letter
                    if let letter { onJump(letter) }
                }
            }
            .onEnded { _ in active = nil }
    }
}
