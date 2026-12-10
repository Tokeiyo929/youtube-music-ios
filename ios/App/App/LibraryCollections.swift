import SwiftUI

/// The full History page (YouTube Music's History): every play-history
/// entry bucketed 今天/昨天/周X/日期 through the same `LocalPlayHistory
/// .groups` the queue sheet's 最近播放 block reads. Unlike those
/// queue-backed sections, entries whose bvid left the queue still render —
/// the page records plays, not queue state — falling back to the raw bvid,
/// and a row still in the queue reuses QueueRow (tap plays it, 删除 swipe
/// shares the queue sheet's LocalPlayHistory.remove path). The paused
/// banner explains a frozen timeline, mirroring YTM's paused-history note.
struct HistoryPage: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    var body: some View {
        @Bindable var player = player
        let historyGroups = groups
        let queryIsBlank = query.trimmingCharacters(in: .whitespaces).isEmpty
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(Color.secondary)
                        TextField("搜索播放历史", text: $query)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        if !query.isEmpty {
                            Button { query = "" } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(Color.secondary)
                            }
                        }
                    }
                    .listRowBackground(Color.clear)
                }
                if player.isWatchHistoryPaused {
                    Section {
                        Label("历史记录已暂停，新播放不会保存", systemImage: "pause.circle")
                            .font(.footnote)
                            .foregroundStyle(Color.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .listRowBackground(Color.clear)
                    }
                }
                if historyGroups.isEmpty {
                    Section {
                        Label("还没有播放记录", systemImage: "clock")
                            .foregroundStyle(Color.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .listRowBackground(Color.clear)
                    }
                }
                ForEach(historyGroups, id: \.label) { group in
                    // The dedicated page speaks YTM's own header language
                    // (今天 / 昨天 / 周六 / 10月15日) — no 最近播放 prefix,
                    // that qualifier belongs to the queue sheet's block.
                    // The blank-query bucketed mode only: a typed query
                    // swaps the buckets for YTM's flat 结果 list.
                    if queryIsBlank {
                        Section(group.label) {
                            ForEach(group.bvids, id: \.self) { bvid in
                                historyRow(bvid)
                            }
                        }
                    }
                }
                if !queryIsBlank {
                    if filteredBvids.isEmpty {
                        Section {
                            Label("无匹配的播放记录", systemImage: "questionmark.circle")
                                .foregroundStyle(Color.secondary)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .listRowBackground(Color.clear)
                        }
                    } else {
                        Section("结果") {
                            ForEach(filteredBvids, id: \.self) { bvid in
                                historyRow(bvid)
                            }
                        }
                    }
                }
            }
            .navigationTitle("播放历史")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                // The harness seeds the query before presenting (the
                // 06-queue-filter pattern); production users type into
                // the field above instead.
                if let seeded = player.harnessHistorySearchQuery { query = seeded }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    // YTM's History overflow: pause and clear live right on
                    // the page, same actions as the queue sheet's menu.
                    Menu {
                        Button(player.isWatchHistoryPaused ? "暂停记录最近播放 ✓" : "暂停记录最近播放") {
                            player.setWatchHistoryPaused(!player.isWatchHistoryPaused)
                        }
                        Button("清除最近播放", role: .destructive) { player.clearPlayHistory() }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    /// The section model, derived per body pass — but the body must touch
    /// the observable `recentBvids` mirror for a swipe-delete's write to
    /// invalidate this page: the store itself lives in defaults (not
    /// @Observable), so unlike the queue sheet (re-rendered constantly by
    /// playback ticks) this standalone page would freeze after a deletion
    /// unless the mirror drives it. The mirror's keys stay in sync with
    /// the store (record/remove/seed all refresh it), so intersecting the
    /// store's timestamps with the mirror's key set both buckets the same
    /// entries and gives the re-render a reason.
    private var groups: [PlayHistoryGroup] {
        let mirror = player.recentBvids
        let tally = player.historyTally()
        let synced = Dictionary(uniqueKeysWithValues: mirror.compactMap { bvid in
            tally[bvid].map { (bvid, $0) }
        })
        return LocalPlayHistory.groups(from: synced)
    }

    /// The flat 结果 list for a typed query: rows in recency order (the
    /// buckets' within-day order is per-day, so the flat list re-sorts the
    /// synced store newest-first), matched through the same effective
    /// titles historyRow renders. Pure-local — filtering never touches
    /// the store or the mirror.
    private var filteredBvids: [String] {
        let mirror = player.recentBvids
        let tally = player.historyTally()
        let synced = Dictionary(uniqueKeysWithValues: mirror.compactMap { bvid in
            tally[bvid].map { (bvid, $0) }
        })
        let ordered = synced.sorted { $0.value > $1.value }.map { $0.key }
        let titles = Dictionary(uniqueKeysWithValues: ordered.map { bvid in
            (bvid, effectiveTitle(bvid))
        })
        // The artist arm: queue-resolved rows match on their queue item's
        // artist (搜歌手名翻出听过的歌); orphans have no artist anywhere
        // (the snapshot only stores a title), so they stay title-only.
        let artists = Dictionary(uniqueKeysWithValues: ordered.compactMap { bvid in
            player.libraryTrack(bvid: bvid).map { (bvid, $0.artist) }
        })
        return LocalPlayHistory.filtering(bvids: ordered, titles: titles, artists: artists, query: query)
    }

    /// The title a history row renders: queue-resolved bvids show the
    /// queue item's title, orphans fall back to the record-time snapshot
    /// and then the raw id — the filter must see exactly what the row
    /// shows, so a query that matches the visible text matches the row.
    private func effectiveTitle(_ bvid: String) -> String {
        // feat 67 别名在阶梯最外层: alias wins over the queue item's
        // title, the record-time snapshot, and the raw id alike, so the
        // filter sees exactly what the row shows.
        if let track = player.libraryTrack(bvid: bvid) {
            return player.displayName(for: bvid, fallback: track.title)
        }
        return player.displayName(for: bvid, fallback: LocalPlayHistory.title(for: bvid) ?? bvid)
    }

    /// One history row: a queue-resolved bvid reuses QueueRow verbatim
    /// (tap plays it; the icon marks it as history). An orphaned bvid is
    /// still tappable (YouTube Music's history rows all play): the tap
    /// goes through acceptSpotlight, whose queue-miss path resolves the
    /// bvid over the pagelist chain and plays it — the row then re-renders
    /// queue-resolved. The orphan shows its record-time title snapshot
    /// (record 落的存储, the radio seeds' pattern) with a note icon,
    /// falling back to the raw id plus a question mark only when neither
    /// the queue nor the snapshot knows it. Both keep the 删除 swipe so
    /// either path can clear the entry.
    @ViewBuilder
    private func historyRow(_ bvid: String) -> some View {
        if let index = player.libraryIndex(bvid: bvid) {
            QueueRow(
                index: index,
                icon: "clock.arrow.circlepath",
                highlightsPlaying: false,
                isLibraryTrack: true,
                removeFromHistory: { player.removePlayHistory(bvid: bvid) }
            )
        } else if let snapshot = LocalPlayHistory.title(for: bvid) {
            Button {
                Task { await player.acceptSpotlight(bvid: bvid, title: snapshot) }
            } label: {
                HStack(spacing: 10) {
                    if let picURL = LocalPlayHistory.pic(for: bvid).flatMap(URL.init(string:)) {
                        // The record-time cover snapshot makes the orphan
                        // row a real thumbnail row like YTM's history (and
                        // like the search/chart rows): placeholder keeps
                        // the old note icon when the URL is dead or
                        // offline.
                        AsyncImage(url: picURL) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            Image(systemName: "music.note")
                                .foregroundStyle(Color.secondary)
                        }
                        .frame(width: 32, height: 32)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    } else {
                        Image(systemName: "music.note")
                            .foregroundStyle(Color.secondary)
                    }
                    Text(player.displayName(for: bvid, fallback: snapshot))
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                        .lineLimit(1)
                }
            }
            .swipeActions(edge: .trailing) {
                Button(role: .destructive) {
                    player.removePlayHistory(bvid: bvid)
                } label: {
                    Label("删除", systemImage: "trash")
                }
            }
        } else {
            Button {
                Task { await player.acceptSpotlight(bvid: bvid, title: "") }
            } label: {
                HStack {
                    Image(systemName: "questionmark.circle")
                        .foregroundStyle(Color.secondary)
                    Text(bvid)
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                        .lineLimit(1)
                }
            }
            .swipeActions(edge: .trailing) {
                Button(role: .destructive) {
                    player.removePlayHistory(bvid: bvid)
                } label: {
                    Label("删除", systemImage: "trash")
                }
            }
        }
    }
}

/// The 稍后听 page (YTM's Listen Later, feat 64): a non-deletable system
/// collection rendered as one flat list in stored order — new adds sit on
/// top. A queued row taps through in place; an orphan (its track left the
/// queue) rides the same playSearchResult lane the radio-seed row uses,
/// bootstrapping from the record-time title snapshot. The mirror
/// (listenLaterBvids) drives the list so a row-menu removal re-renders:
/// the store lives in defaults, not @Observable.
struct ListenLaterPage: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var player = player
        let entries = player.listenLaterBvids
        NavigationStack {
            List {
                if entries.isEmpty {
                    Section {
                        Label("还没有稍后听曲目", systemImage: "bookmark")
                            .foregroundStyle(Color.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .listRowBackground(Color.clear)
                    }
                }
                Section {
                    ForEach(entries, id: \.self) { bvid in
                        listenLaterRow(bvid)
                    }
                }
            }
            .navigationTitle("稍后听")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // YTM's page menu: play all (the queue takeover) and the
                // whole-list clear live right here.
                if !entries.isEmpty {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            Task { await player.playListenLater() }
                        } label: {
                            Image(systemName: "play.circle")
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Button("清空稍后听", role: .destructive) { player.clearListenLater() }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    @ViewBuilder
    private func listenLaterRow(_ bvid: String) -> some View {
        // Queue-resolved rows render the live item; orphans fall back to
        // the record-time snapshot, then the raw id — the History page's
        // effectiveTitle ladder, minus the search layer.
        let libraryIndex = player.libraryIndex(bvid: bvid)
        let title = libraryIndex.map { player.libraryTracks[$0].title }
            ?? LocalListenLater.title(for: bvid)
            ?? bvid
        Button {
            if let index = libraryIndex {
                Task { await player.playLibrary(indices: player.libraryIndices(for: player.listenLaterBvids), startingAt: index) }
            } else {
                Task {
                    await player.playSearchResult(
                        BiliSearchItem(bvid: bvid, title: title, author: "",
                                       durationSeconds: 0, pic: nil, play: 0),
                        album: "稍后听")
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(player.displayName(for: bvid, fallback: title))
                    .font(.body)
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
                if libraryIndex == nil {
                    Text("播放时获取曲目信息")
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                        .lineLimit(1)
                }
                // 播放中标记：队列头就是这条时点亮（the radio-seed
                // row's same-source condition）。
                if player.queue.first?.bvid == bvid {
                    HStack(spacing: 4) {
                        Image(systemName: "play.circle.fill")
                            .font(.caption2)
                            .foregroundStyle(Color.secondary)
                        Text("播放中")
                            .font(.footnote)
                            .foregroundStyle(Color.secondary)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                player.removeListenLater(bvid: bvid)
            } label: {
                Label("从稍后听移出", systemImage: "bookmark.slash")
            }
        }
    }
}

/// The 喜欢的歌曲 page (YTM's Likes playlist, feat 66): a non-deletable
/// system collection rendered as one flat list in like order — newest like
/// on top. A queued row taps through in place; an orphan rides the same
/// playSearchResult lane as the listen-later row, bootstrapping from the
/// like-time title snapshot. The mirror (likedBvids) drives re-renders —
/// a row-menu unlike flips the same toggleLike(bvid:) the queue row menu
/// uses, so both surfaces stay in step.
struct LikedSongsPage: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var player = player
        // Like-ordered projection of the mirror: the store keeps the order,
        // the mirror keeps the @Observable re-render trigger. Filtering by
        // the mirror tolerates a transient store/mirror race.
        let entries = LocalLikeStore.ordered().filter { player.likedBvids.contains($0) }
        NavigationStack {
            List {
                if entries.isEmpty {
                    Section {
                        Label("还没有喜欢的歌曲", systemImage: "heart")
                            .foregroundStyle(Color.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .listRowBackground(Color.clear)
                    }
                }
                Section {
                    ForEach(entries, id: \.self) { bvid in
                        likedRow(bvid)
                    }
                }
            }
            .navigationTitle("喜欢的歌曲")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // YTM's page menu: play all (the queue takeover). No
                // whole-list clear — YTM's likes playlist has none.
                if !entries.isEmpty {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            Task { await player.playLikedSongs() }
                        } label: {
                            Image(systemName: "play.circle")
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    @ViewBuilder
    private func likedRow(_ bvid: String) -> some View {
        // Same row ladder as the listen-later page: queue-resolved live
        // item, orphan falls back to the like-time snapshot, then the raw
        // id (LocalLikeStore.title(for:) already ends at the raw bvid).
        let libraryIndex = player.libraryIndex(bvid: bvid)
        let title = libraryIndex.map { player.libraryTracks[$0].title }
            ?? LocalLikeStore.title(for: bvid)
        Button {
            if let index = libraryIndex {
                Task { await player.playLibrary(indices: player.libraryIndices(for: LocalLikeStore.ordered()), startingAt: index) }
            } else {
                Task {
                    await player.playSearchResult(
                        BiliSearchItem(bvid: bvid, title: title, author: "",
                                       durationSeconds: 0, pic: nil, play: 0),
                        album: "喜欢的歌曲")
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(player.displayName(for: bvid, fallback: title))
                    .font(.body)
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
                if libraryIndex == nil {
                    Text("播放时获取曲目信息")
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                        .lineLimit(1)
                }
                // 播放中标记：队列头就是这条时点亮（the listen-later
                // row's same-source condition）。
                if player.queue.first?.bvid == bvid {
                    HStack(spacing: 4) {
                        Image(systemName: "play.circle.fill")
                            .font(.caption2)
                            .foregroundStyle(Color.secondary)
                        Text("播放中")
                            .font(.footnote)
                            .foregroundStyle(Color.secondary)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                player.toggleLike(bvid: bvid)
            } label: {
                Label("从喜欢的歌曲移出", systemImage: "heart.slash")
            }
        }
    }
}

/// The 收藏夹导入 sheet (feat 65, no YTM counterpart — B 站's shared
/// favorites folder): one link/fid field, an import button, and the live
/// status line. The import runs the model's two halves — the page pull
/// (network) then applyFavImport (catalog+playlist writes) — and the
/// sheet reports the one-line outcome; failures surface as the same line
/// instead of a toast so a failed pull stays readable.
struct FavImportPage: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    /// The field holds a shared link (…favlist?media_id=…) or bare digits;
    /// BiliFav.parseFid sorts the shapes out.
    @State private var input = ""
    /// The import's outcome line, nil while a run is in flight or before
    /// the first attempt. favImportStatus (the model's own) carries the
    /// in-flight progress.
    @State private var outcome: String?
    @State private var isImporting = false
    /// feat 76 订阅: the folder the last successful import landed, plus
    /// the toggle's rendered state — captured from the funnel's
    /// lastFavImport once the import returns, since the sheet itself only
    /// sees the outcome line.
    @State private var lastSub: (fid: String, title: String)?
    @State private var subscribedNow = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("收藏夹链接或 fid", text: $input)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .disabled(isImporting)
                } footer: {
                    Text("粘贴 B 站收藏夹分享链接（含 media_id=…）或纯数字 fid；导入的曲目会保存到曲库和歌单，同名歌单只补缺少的曲目。")
                }
                Section {
                    Button {
                        isImporting = true
                        outcome = nil
                        Task {
                            let result = await player.importBiliFavorites(input: input)
                            outcome = result ?? "导入失败：检查链接或网络"
                            if result != nil, let last = player.lastFavImport {
                                lastSub = last
                                subscribedNow = LocalFavSubStore.isSubscribed(last.fid)
                            }
                            isImporting = false
                        }
                    } label: {
                        Label("导入", systemImage: "square.and.arrow.down")
                    }
                    .disabled(isImporting || input.trimmingCharacters(in: .whitespaces).isEmpty)
                    // Progress (第 N 页…) and the finished outcome share
                    // one line — both are transient, both read best in place.
                    if isImporting, let status = player.favImportStatus {
                        Text(status)
                            .font(.footnote)
                            .foregroundStyle(Color.secondary)
                    } else if let outcome {
                        Text(outcome)
                            .font(.footnote)
                            .foregroundStyle(Color.secondary)
                    }
                    // 收藏夹订阅 (feat 76): offered only after a successful
                    // import, over the funnel's lastFavImport binding; the
                    // label flips so the row is its own confirmation.
                    if let last = lastSub {
                        Button {
                            if subscribedNow {
                                player.removeFavSubscription(fid: last.fid)
                            } else {
                                player.recordFavSubscription(fid: last.fid, title: last.title)
                            }
                            subscribedNow.toggle()
                        } label: {
                            Label(subscribedNow ? "已订阅（点按取消）" : "订阅此收藏夹，自动同步新增",
                                  systemImage: subscribedNow ? "bell.fill" : "bell")
                        }
                    }
                }
            }
            .navigationTitle("导入收藏夹")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}

/// One ranked row of the 热门 50 chart: the place number in front of the
/// generic queue row. Standalone view, same type-check-cliff rule as
/// PlaylistRow.
struct HotChartRow: View {
    @Environment(MusicPlayerModel.self) private var player
    let rank: Int
    let index: Int

    var body: some View {
        HStack(spacing: 8) {
            Text("\(rank)")
                .font(.footnote.monospacedDigit().weight(.bold))
                .foregroundStyle(rank <= 3 ? Color.primary : Color.secondary)
                .frame(width: 24)
            QueueRow(index: index, icon: "flame", highlightsPlaying: true, isLibraryTrack: true)
        }
    }
}

/// One row of the 艺人/专辑 sections (YTM's library artists and albums
/// tabs): the icon hero, the group's name and its catalog count; the tap
/// callback opens the matching page. Standalone view, same
/// type-check-cliff rule as PlaylistRow.
struct LibraryGroupRow: View {
    let icon: String
    let name: String
    let count: Int
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .foregroundStyle(Color.primary)
                    .frame(width: 44, height: 44)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    Text("\(count) 首")
                        .font(.caption)
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
            }
            .padding(.vertical, 4)
        }
    }
}
