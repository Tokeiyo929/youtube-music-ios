import SwiftUI

struct CacheView: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss

    // feat 295 缓存页多选 (275 下载多选 / 294 喜欢页多选同族): 行级
    // 选择集合住视图本地, 批量删除的破坏面走 284 pending-gate 闸
    // (beginCacheSelectionDelete→确认键→confirmCacheSelectionDelete)。
    @State private var isSelecting = false
    @State private var selection = Set<StreamCache.TrackID>()

    /// 多选统一退场: 清选择再收旗, 确认删除后也走这里 (294 判例)。
    private func exitSelection() {
        selection = []
        isSelecting = false
    }

    /// 行标题真源 (296 判例): 曲库命中 displayName, 未收录行回退 bvid。
    /// 行构造与播放成队共用同一解析门。
    private func cacheRowTitle(_ summary: StreamCache.TrackSummary) -> String {
        player.libraryTrack(bvid: summary.id.bvid, cid: summary.id.cid).map { player.displayName(for: $0) } ?? summary.id.bvid
    }

    /// feat 296/297 清单投影折出面 (type-check ladder): body 的重折叠
    /// 搬独立方法——行构造 (CacheListRow 真源标题) + 搜索排序投影
    /// (cacheListPlan) + 播放成队 (cachePlaybackPlan 只收曲库可解析的
    /// 行, 孤儿/库中已删的键静默掉, 行序沿当前投影——列表看到什么顺
    /// 序就播什么顺序) 一次折完, 视图体只吃结果。296 排序实现切换改变
    /// 推断后 CacheView:19 悬崖实证, body 表达式必须瘦身。
    private func cacheProjection() -> (list: [PlaybackState.CacheListRow], queue: [DemoTrack]) {
        let rows: [PlaybackState.CacheListRow] = player.cachedTracks.map { summary in
            PlaybackState.CacheListRow(
                id: summary.id,
                title: cacheRowTitle(summary),
                bytes: summary.bytes,
                modified: summary.modified
            )
        }
        let list = PlaybackState.cacheListPlan(rows, query: player.cacheSearchQuery, sort: player.cacheSortMode)
        let playableSet = Set(rows.compactMap { row -> StreamCache.TrackID? in
            player.libraryTrack(bvid: row.id.bvid, cid: row.id.cid).map { _ in row.id }
        })
        let queue: [DemoTrack] = PlaybackState.cachePlaybackPlan(list, playable: playableSet).compactMap { trackID in
            player.libraryTrack(bvid: trackID.bvid, cid: trackID.cid)
        }
        return (list, queue)
    }

    var body: some View {
        @Bindable var player = player
        let summaries = player.cachedTracks
        let loudness = LocalLoudnessStore.lufs()
        // feat 224 孤儿标记: 管理页一次性算孤儿集, 行级只做查集——
        // 与菜单计数同一真源 (cacheOrphanBvids), 不逐行重算 keep 并。
        let orphanBvids = Set(player.cacheOrphanBvids)
        // 批量删除计划在视图侧先折出确认口径: 只收在盘的选中键, 弹窗
        // 标题/按钮讲的都是真实删除面 (计划为空时按钮退化为禁用)。
        let cachedIDs = Set(summaries.map(\.id))
        let checked = PlaybackState.batchCacheRemovePlan(summaries.map(\.id), cached: cachedIDs).filter { selection.contains($0) }
        // feat 296/297 清单投影: 行标题真源+搜索排序投影+播放成队一次
        // 折完 (cacheProjection), 视图体只吃结果——body 重折叠搬独立
        // 方法 (296 排序实现切换改变推断后 CacheView:19 type-check 悬崖
        // 实证, 重折叠独立方法即 struct ladder 判例)。
        let projection = cacheProjection()
        let listPlan = projection.list
        let queueTracks = projection.queue
        NavigationStack {
            List {
                // feat 283 缓存用量仪表: YTM Downloads 页的用量面——「已用
                // X / 上限 Y」文案加比例条。不限档没有可视上限,只读文案不
                // 画条;文案与比例都走核心纯函数,字节标签单一真源。
                Section {
                    let quota = player.cacheQuotaChoice
                    let usedLabel = StreamCache.formattedSize(player.cacheBytesUsed)
                    let quotaLabel: String? = quota.rawValue == 0 ? nil : quota.label
                    VStack(alignment: .leading, spacing: 8) {
                        Text(PlaybackState.CacheUsageMeter.caption(usedLabel: usedLabel, quotaLabel: quotaLabel))
                            .font(.subheadline.monospacedDigit())
                        if let ratio = PlaybackState.CacheUsageMeter.fillRatio(usedBytes: player.cacheBytesUsed, quotaBytes: quota.bytes) {
                            ProgressView(value: ratio)
                        }
                    }
                } header: {
                    Text("用量")
                }
                // feat 296 搜索+排序: 查询框与排序菜单一行两半, 绑定走模型
                // 字段 (缓存清单投影单一真源)。空清单不渲染此节 (295 判例:
                // 面只挂在有数据的形状上)。
                if !summaries.isEmpty {
                    Section {
                        HStack(spacing: 10) {
                            Image(systemName: "magnifyingglass")
                                .foregroundStyle(.secondary)
                            TextField("搜索缓存", text: $player.cacheSearchQuery)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)
                            if !player.cacheSearchQuery.isEmpty {
                                Button {
                                    player.cacheSearchQuery = ""
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Menu {
                                Picker("排序", selection: $player.cacheSortMode) {
                                    ForEach(PlaybackState.CacheListSort.allCases, id: \.self) { mode in
                                        Text(mode.label).tag(mode)
                                    }
                                }
                            } label: {
                                Label("排序", systemImage: "arrow.up.arrow.down")
                            }
                        }
                    }
                }
                cacheListSection(listPlan: listPlan, loudness: loudness,
                                 orphanBvids: orphanBvids, checked: checked,
                                 queueTracks: queueTracks)
                downloadQueueSection
                downloadFailuresSection
                settingsSections
            }
            .listStyle(.plain)
            .navigationTitle("离线缓存")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // feat 295 多选入口/退场: 与行左滑删除同族的批量面入口。
                ToolbarItem(placement: .topBarLeading) {
                    selectionToolbarButton
                }
                ToolbarItem(placement: .topBarTrailing) {
                    cachePlaybackMenu(queueTracks)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    cacheWipeMenu(orphanBvids)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .onAppear {
                player.refreshCacheStats()
                #if DEBUG
                // 295-cache-batch-delete 的测试驱动面 (60/294 同构): 探针
                // 呈现前布旗, 本处一次吃下 (多选 + 前两行预选), 吃完清旗
                // 防重呈现二次消费。DEBUG 门控对齐全族样板 (LibraryCollections
                // onAppear): 成员本体住 MusicPlayerModel #if DEBUG 块, Release
                // 里成员蒸发, 消费侧不包裹即 cannot-find-member (run
                // 50514913404 取证, 全仓唯一裸消费点)。
                if player.harnessCacheSelectDrill {
                    player.harnessCacheSelectDrill = false
                    selection = Set(player.cachedTracks.prefix(2).map(\.id))
                    isSelecting = true
                }
                #endif
            }
            // feat 284 二次确认弹窗: 标题/文案走 CacheWipePrompt 纯函数,
            // 计数与大小同菜单口径 (全部=曲库行数+总字节, 孤儿=孤儿集)。
            .cacheWipeDialog(player: player, summariesCount: summaries.count,
                             orphanBvids: orphanBvids)
            // feat 290 清空下载队列二次确认弹窗: 标题/文案走
            // DownloadQueueClearPrompt 纯函数, 计数同菜单口径 (整段排队数)。
            .downloadQueueClearDialog(player: player)
            // feat 312 清空下载队列撤销条: 290 确认清空后页底 5 秒窗口,
            // 同 pill 族样式, 撤销走 undoDownloadQueueClear (快照补缺合并)。
            .safeAreaInset(edge: .bottom, spacing: 0) { downloadQueueClearUndoPill }
            // feat 295 批量删除二次确认弹窗: 标题/文案走
            // CacheSelectionDeletePrompt 纯函数, 口径=在盘的选中键数
            // (begin 挂闸时已过计划)。
            .cacheSelectionDeleteDialog(player: player, onConfirmed: exitSelection)
            // feat 330 配额调整二次确认弹窗: picker 选到会驱逐的档先挂闸,
            // 取消经 cancelCacheQuotaChange 不动文件; 确认清快照回种撤销。
            .cacheQuotaChangeDialog(player: player)
            // feat 337: 行菜单「加入歌单」宿主补挂——336 定案的
            // 死接线门族第五成员 (HistoryPage/LibraryView/QueueView/
            // SavedTracksPage 之后), 不挂则 picker 永不呈现。
            .sheet(isPresented: $player.isPlaylistPickerPresented) {
                SaveToPlaylistSheet()
            }
        }
        .appColorScheme()
    }

    // MARK: - body 拆梯 (CacheView:49:25 type-check 悬崖实证, run
    // 50513270075): 296/297 两轮把 body 长到单表达式超时。每段独立
    // 表达式逐段过检查器; 段内只吃 player/@State/入参, 不偷看 body 局部。

    /// 主清单节: 空态两形 (无缓存 / 查询无命中) + 行列表 + 多选删除键。
    @ViewBuilder private func cacheListSection(listPlan: [PlaybackState.CacheListRow], loudness: [String: Double],
                                               orphanBvids: Set<String>, checked: [StreamCache.TrackID],
                                               queueTracks: [DemoTrack]) -> some View {
        if player.cachedTracks.isEmpty {
            ContentUnavailableView("还没有缓存", systemImage: "arrow.down.circle")
                .listRowSeparator(.hidden)
        } else if listPlan.isEmpty {
            // feat 296 查询无命中的空态 (294 喜欢页搜索同构)。
            ContentUnavailableView("没有匹配的缓存", systemImage: "magnifyingglass")
                .listRowSeparator(.hidden)
        } else {
            Section {
                ForEach(listPlan, id: \.id) { summary in
                    let id = summary.id
                    let track = player.libraryTrack(bvid: id.bvid, cid: id.cid)
                    let measured = loudness[LocalLoudnessStore.key(bvid: id.bvid, cid: id.cid)]
                    HStack {
                        if isSelecting {
                            Image(systemName: selection.contains(id) ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(selection.contains(id) ? Color.accentColor : Color.secondary)
                        }
                        cacheRow(id, bytes: summary.bytes, track: track, loudness: measured,
                                 isOrphan: orphanBvids.contains(id.bvid))
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { isSelecting ? toggleSelection(id) : playCacheRow(id, in: queueTracks) }
                }
                if isSelecting {
                    Button(role: .destructive) {
                        player.beginCacheSelectionDelete(checked)
                    } label: {
                        Label("删除所选缓存 (\(checked.count))", systemImage: "trash")
                    }
                    .disabled(checked.isEmpty)
                }
            } header: {
                HStack {
                    Text("\(player.cachedTracks.count) 首")
                    Spacer()
                    Text(StreamCache.formattedSize(player.cacheBytesUsed))
                        .monospacedDigit()
                }
            }
        }
    }

    /// feat 275 下载队列管理: 智能下载待下队列的查看/取消/暂停/清空面。
    /// 队列空时不渲染整节, 已在途下载不在此列(isDownloading 面)。
    @ViewBuilder private var downloadQueueSection: some View {
        if !player.downloadQueue.isEmpty {
            Section {
                ForEach(player.downloadQueue, id: \.mediaID) { track in
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(player.displayName(for: track))
                                .lineLimit(2)
                            Text(track.artist.isEmpty ? track.bvid : track.artist)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        Text(player.isDownloadQueuePaused ? "已暂停" : "等待中")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .frame(minHeight: 44)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            player.cancelQueuedDownload(track)
                        } label: {
                            Label("取消下载", systemImage: "xmark")
                        }
                    }
                }
                Button(role: .destructive) {
                    player.beginDownloadQueueClear()
                } label: {
                    Label("清空队列", systemImage: "trash")
                }
                Toggle(isOn: Binding(
                    get: { player.isDownloadQueuePaused },
                    set: { player.setDownloadQueuePaused($0) }
                )) {
                    Text("暂停下载")
                }
            } header: {
                Text("下载队列")
            } footer: {
                Text("左滑取消单条排队;暂停只停在队列,不影响正在下载的曲目。")
            }
        }
    }

    /// feat 291 下载失败清单与重试: 排水腿/批下载真实失败的落账面。
    /// 重试是建设性动作 (回队重下), 与清空/取消的破坏面不同, 不走
    /// 确认闸; 已有着落 (排队/落盘/在途) 的条目重试时一并摘出清单。
    /// feat 293 手动清除收口: 死链等不想再重试的条目可单条摘出或
    /// 一键清空, 清除只动会话级账面, 下次真实失败仍会重新落账。
    @ViewBuilder private var downloadFailuresSection: some View {
        if !player.downloadFailures.isEmpty {
            Section {
                ForEach(player.downloadFailures, id: \.mediaID) { track in
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(player.displayName(for: track))
                                .lineLimit(2)
                            Text(track.artist.isEmpty ? track.bvid : track.artist)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        Text("下载失败")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .frame(minHeight: 44)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button {
                            player.retryFailedDownload(track)
                        } label: {
                            Label("重新排队", systemImage: "arrow.clockwise")
                        }
                        .tint(.blue)
                        Button(role: .destructive) {
                            player.removeDownloadFailure(track)
                        } label: {
                            Label("不再重试", systemImage: "xmark")
                        }
                    }
                }
                Button {
                    player.retryFailedDownloads()
                } label: {
                    Label("重试全部", systemImage: "arrow.clockwise")
                }
                Button(role: .destructive) {
                    player.clearDownloadFailures()
                } label: {
                    Label("清空失败记录", systemImage: "trash")
                }
            } header: {
                Text("下载失败")
            } footer: {
                Text("失败条目左滑可重新排队;重试时已在队列或已缓存的条目会自动移出。「不再重试」把条目摘出清单,清空后同曲目失败会重新记录。")
            }
        }
    }

    /// 缓存上限 + 下载音质两个设置节 (283/154)。
    private var settingsSections: some View {
        Group {
            Section {
                Picker("缓存上限", selection: Binding(
                    get: { player.cacheQuotaChoice },
                    // feat 330: 调档不再直改——预演有驱逐行先挂闸弹窗确认
                    // (破坏性倒挂), 零驱逐照旧直改。闸门住 model 与烟测
                    // 探针同走一条路 (284 判例)。
                    set: {
                        guard $0 != player.cacheQuotaChoice else { return }
                        if player.quotaChangeEvictionCount($0) > 0 {
                            player.beginCacheQuotaChange($0)
                        } else {
                            player.setCacheQuota($0)
                        }
                    }
                )) {
                    ForEach(CacheQuotaChoice.allCases) { choice in
                        Text(choice.label).tag(choice)
                    }
                }
            } header: {
                Text("缓存上限")
            } footer: {
                Text("超出上限时从最旧开始自动清理。")
            }
            Section {
                // Download quality (feat 154, YTM's download quality
                // setting): an own ladder under the streaming menu.
                // nil keeps new caches riding the streaming tier, so
                // the default stays byte-identical to the old resolver.
                Picker("下载音质", selection: Binding(
                    // 镜像属性非直读 store (149 教训): setDownloadQuality
                    // 只动属性, didSet 才写 store, 直读会漏重渲染。
                    get: { player.downloadQualityTier },
                    set: { player.setDownloadQuality($0) }
                )) {
                    Text("跟随流媒体音质").tag(nil as Int?)
                    ForEach(DownloadQualityPlan.audioLadder, id: \.self) { tier in
                        Text(BilibiliStreamResolver.audioLabel(for: tier) ?? "\(tier)").tag(tier as Int?)
                    }
                }
            } header: {
                Text("下载音质")
            } footer: {
                Text("固定档位后,新缓存一律按该档下载;未固定时跟随当前流媒体音质。")
            }
        }
    }

    /// 295 多选入口/退场按钮 (leading 位)。
    private var selectionToolbarButton: some View {
        Button(isSelecting ? "退出多选" : "多选") {
            if isSelecting {
                exitSelection()
            } else {
                isSelecting = true
            }
        }
    }

    /// feat 297 缓存页播放全部/随机播放: playHistoryAll 同族, 只吃
    /// cachePlaybackPlan 折出的可解析队列, 随机档复用 playTracks 既有
    /// 随机面; 可解析队列为空时禁用 (孤儿缓存只有管理面没有播放面)。
    private func cachePlaybackMenu(_ queueTracks: [DemoTrack]) -> some View {
        Menu {
            Button {
                Task { await player.playCachedAll(queueTracks, shuffle: false) }
            } label: {
                Label("播放全部", systemImage: "play.circle")
            }
            .disabled(queueTracks.isEmpty)
            Button {
                Task { await player.playCachedAll(queueTracks, shuffle: true) }
            } label: {
                Label("随机播放全部", systemImage: "shuffle")
            }
            .disabled(queueTracks.isEmpty)
        } label: {
            Image(systemName: "play.circle")
        }
        .disabled(queueTracks.isEmpty)
        .accessibilityLabel("播放缓存")
    }

    /// 缓存操作菜单 (284 破坏性倒挂: 菜单项只挂起确认闸)。
    private func cacheWipeMenu(_ orphanBvids: Set<String>) -> some View {
        Menu {
            Button(role: .destructive) {
                player.beginCacheWipe(.orphans)
            } label: {
                Label("清理孤儿缓存", systemImage: "sparkles")
            }
            .disabled(orphanBvids.isEmpty)
            Button(role: .destructive) {
                player.beginCacheWipe(.all)
            } label: {
                Label("清除缓存", systemImage: "trash")
            }
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .disabled(!player.canClearCache)
        .accessibilityLabel("缓存操作")
    }

    // 297 取证修复 (run 50514913404): 形参收窄为消费面——id/bytes 直传,
    // 不再承担整个 TrackSummary; 调用侧从 CacheListRow 摘字段, 摘除
    // CacheListRow→TrackSummary 的跨类型转换 (cannot convert 首拍)。
    private func cacheRow(_ id: StreamCache.TrackID, bytes: Int, track: DemoTrack?, loudness: Double?, isOrphan: Bool) -> some View {
        let title = track.map { player.displayName(for: $0) } ?? id.bvid
        let artist = track?.artist ?? ""
        return HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .lineLimit(2)
                Text(artist.isEmpty ? "\(id.bvid) · \(id.cid)" : artist)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let loudness {
                    let gain = LoudnessMath.normalizationGain(measured: loudness)
                    Text(String(format: "%.1f LU → %+.1f dB", loudness, gain))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            // 孤儿标记: 该 bvid 不在任何播放面 (曲库/歌单/点赞/队列/历史),
            // 与「清理孤儿缓存」菜单项同一判定真源。
            if isOrphan {
                Text("孤儿")
                    .font(.caption2)
                    .foregroundStyle(.orange)
            }
            Text(StreamCache.formattedSize(bytes))
                .font(.footnote.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .frame(minHeight: 44)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if !isSelecting {
                removeAction(id)
            }
        }
        .contextMenu {
            // feat 337 行菜单补全: 336 喜欢页七项精选面对齐缓存行——
            // 轨级四项 (加入歌单/加入队列/点赞/收进收藏夹) 只挂有曲库锚
            // 的行 (孤儿行 track==nil, 播放面无源可挂, 与 299 行级播放
            // 同一判定真源); bvid 级两分享腿全体行都在。「立即缓存」不
            // 搬——本页即缓存管理面, 该项在此语义死循环。
            if !isSelecting {
                if let track {
                    Button {
                        player.presentPlaylistPicker(.toggle(item: track))
                    } label: {
                        Label("加入歌单", systemImage: "music.note.list")
                    }
                    Button {
                        player.appendToQueue([track])
                    } label: {
                        Label("加入队列", systemImage: "text.badge.plus")
                    }
                    Button {
                        player.toggleLike(bvid: id.bvid, item: track)
                    } label: {
                        Label(player.likedBvids.contains(id.bvid) ? "取消点赞" : "点赞",
                              systemImage: player.likedBvids.contains(id.bvid) ? "hand.thumbsup.fill" : "hand.thumbsup")
                    }
                    Button {
                        player.favToBilibili(bvid: id.bvid)
                    } label: {
                        Label(player.bilibiliFavBvids.contains(id.bvid) ? "已收进 B 站收藏夹" : "收进 B 站收藏夹",
                              systemImage: player.bilibiliFavBvids.contains(id.bvid) ? "star.fill" : "star")
                    }
                }
                let link = track?.bilibiliURL ?? TrackLink.url(for: id.bvid)
                Button {
                    player.copyTrackLink(link)
                } label: {
                    Label("复制链接", systemImage: "link")
                }
                Button {
                    UIApplication.shared.open(link)
                } label: {
                    Label("在B站打开", systemImage: "safari")
                }
                Divider()
                removeAction(id)
            }
        }
    }

    /// feat 295 多选态行点: 勾选/去勾单行 (294 喜欢页同构)。
    private func toggleSelection(_ id: StreamCache.TrackID) {
        guard isSelecting else { return }
        if selection.contains(id) {
            selection.remove(id)
        } else {
            selection.insert(id)
        }
    }

    /// feat 299 缓存页行级播放: 非多选态点行立即播该行 (曲库行
    /// `Button(action: isSelecting ? onToggle : onPlay)` 同构)。队列接管
    /// cachePlaybackPlan 折出的可解析队列 (过滤+排序后的可播清单, 与 297
    /// 播放全部同一条), origin 对齐 297 playCachedAll 的「缓存播放」——
    /// 行级与播放全部在同一清单下不互抢接管。孤儿行不在 queueTracks,
    /// firstIndex 未命中即 no-op (管理面在, 播放面无源可挂)。
    private func playCacheRow(_ id: StreamCache.TrackID, in queueTracks: [DemoTrack]) {
        guard let index = queueTracks.firstIndex(where: {
            $0.mediaID.bvid == id.bvid && $0.mediaID.cid == id.cid
        }) else { return }
        Task { await player.selectListRow(at: index, in: queueTracks, origin: "缓存播放") }
    }

    private func removeAction(_ id: StreamCache.TrackID) -> some View {
        Button(role: .destructive) {
            player.removeCachedTrackWithUndo(id)
        } label: {
            Label("删除缓存", systemImage: "trash")
        }
    }

    /// feat 312 清空下载队列撤销条 (251/303/307/308/309/310/311 pill 同族
    /// 样式): 门在 model (快照非空才亮), 这里只渲染。downloadQueue 是
    /// smartQueue 的计算投影, 撤销写回模型即重渲染, 无本地数组要刷。
    /// feat 317 起单行取消同写此槽 (307 单槽双写同构), 措辞由写入方定。
    /// feat 328 失败记录两腿 (293 单条摘出/整段清空) 同槽加入, 撤销域
    /// 按槽内 restoresFailures 分流——账面补缺回账, 不回队不踢排水腿。
    /// 住 struct 本体——曾误落 View 扩展, 扩展里无 player 且 private
    /// 对主体不可见 (run 50583008346 双错实证)。
    @ViewBuilder
    private var downloadQueueClearUndoPill: some View {
        if let undo = player.downloadQueueClearUndoOffer() {
            HStack(spacing: 12) {
                Text(undo.message)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(2)
                Spacer(minLength: 8)
                Button("撤销") {
                    player.undoDownloadQueueClear()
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
}

// MARK: - 缓存页三确认弹窗 (feat 284/290/295) —— body 拆梯搬出的
// extension helper: isPresented 绑各自 pending 闸, 取消经 cancel 回
// 空值不动任何文件。

private extension View {
    /// feat 284 清缓存二次确认弹窗: 标题/文案走 CacheWipePrompt 纯函数,
    /// 计数与大小同菜单口径 (全部=曲库行数+总字节, 孤儿=孤儿集)。
    /// isPresented 绑 pendingCacheWipe != nil, 取消经 cancelCacheWipe
    /// 回 nil, 不动任何文件。
    func cacheWipeDialog(player: MusicPlayerModel, summariesCount: Int,
                         orphanBvids: Set<String>) -> some View {
        confirmationDialog(
            Text(player.pendingCacheWipe.map {
                PlaybackState.CacheWipePrompt.confirmTitle(
                    kind: $0,
                    count: $0 == .all ? summariesCount : orphanBvids.count)
            } ?? ""),
            isPresented: Binding(
                get: { player.pendingCacheWipe != nil },
                set: { if !$0 { player.cancelCacheWipe() } }
            ),
            titleVisibility: .visible
        ) {
            if let kind = player.pendingCacheWipe {
                Button(role: .destructive) {
                    player.confirmCacheWipe()
                } label: {
                    Text(PlaybackState.CacheWipePrompt.actionLabel(kind: kind))
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            if let kind = player.pendingCacheWipe {
                Text(PlaybackState.CacheWipePrompt.confirmMessage(
                    kind: kind,
                    usedLabel: kind == .all ? StreamCache.formattedSize(player.cacheBytesUsed) : nil,
                    count: kind == .all ? summariesCount : orphanBvids.count))
            }
        }
    }

    /// feat 290 清空下载队列二次确认弹窗: isPresented 绑
    /// pendingDownloadQueueClear, 取消经 cancelDownloadQueueClear 回
    /// false, 不动任何排队条目。
    func downloadQueueClearDialog(player: MusicPlayerModel) -> some View {
        confirmationDialog(
            Text(player.pendingDownloadQueueClear
                ? PlaybackState.DownloadQueueClearPrompt.confirmTitle() : ""),
            isPresented: Binding(
                get: { player.pendingDownloadQueueClear },
                set: { if !$0 { player.cancelDownloadQueueClear() } }
            ),
            titleVisibility: .visible
        ) {
            Button(role: .destructive) {
                player.confirmDownloadQueueClear()
            } label: {
                Text(PlaybackState.DownloadQueueClearPrompt.actionLabel())
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text(PlaybackState.DownloadQueueClearPrompt.confirmMessage(
                count: player.downloadQueue.count))
        }
    }

    /// feat 295 批量删除二次确认弹窗: isPresented 绑
    /// pendingCacheSelectionDelete != nil, 取消经
    /// cancelCacheSelectionDelete 回 nil 不动任何文件。
    func cacheSelectionDeleteDialog(player: MusicPlayerModel,
                                    onConfirmed: @escaping () -> Void) -> some View {
        confirmationDialog(
            Text(player.pendingCacheSelectionDelete.map {
                PlaybackState.CacheSelectionDeletePrompt.confirmTitle(count: $0.count)
            } ?? ""),
            isPresented: Binding(
                get: { player.pendingCacheSelectionDelete != nil },
                set: { if !$0 { player.cancelCacheSelectionDelete() } }
            ),
            titleVisibility: .visible
        ) {
            Button(role: .destructive) {
                player.confirmCacheSelectionDelete()
                onConfirmed()
            } label: {
                Text(PlaybackState.CacheSelectionDeletePrompt.actionLabel())
            }
            Button("取消", role: .cancel) {}
        } message: {
            if let ids = player.pendingCacheSelectionDelete {
                Text(PlaybackState.CacheSelectionDeletePrompt.confirmMessage(count: ids.count))
            }
        }
    }

    /// feat 330 配额调整二次确认弹窗: 同 295 骨架 (isPresented 绑
    /// pendingCacheQuotaChange != nil, 取消经 cancelCacheQuotaChange)。
    /// 确认走 confirmCacheQuotaChange——摘闸、抓快照、setCacheQuota、
    /// 撤销条挂快照一条链; 弹窗自身不落任何破坏动作。
    func cacheQuotaChangeDialog(player: MusicPlayerModel) -> some View {
        confirmationDialog(
            Text(player.pendingCacheQuotaChange.map { _ in
                PlaybackState.CacheQuotaChangePrompt.confirmTitle()
            } ?? ""),
            isPresented: Binding(
                get: { player.pendingCacheQuotaChange != nil },
                set: { if !$0 { player.cancelCacheQuotaChange() } }
            ),
            titleVisibility: .visible
        ) {
            if let choice = player.pendingCacheQuotaChange {
                Button(role: .destructive) {
                    player.confirmCacheQuotaChange()
                } label: {
                    Text(PlaybackState.CacheQuotaChangePrompt.actionLabel(newLabel: choice.label))
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            if let choice = player.pendingCacheQuotaChange {
                Text(PlaybackState.CacheQuotaChangePrompt.confirmMessage(
                    newLabel: choice.label,
                    count: player.quotaChangeEvictionCount(choice)))
            }
        }
    }
}
