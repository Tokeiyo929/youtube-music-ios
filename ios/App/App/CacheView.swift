import SwiftUI

struct CacheView: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let summaries = player.cachedTracks
        let loudness = LocalLoudnessStore.lufs()
        // feat 224 孤儿标记: 管理页一次性算孤儿集, 行级只做查集——
        // 与菜单计数同一真源 (cacheOrphanBvids), 不逐行重算 keep 并。
        let orphanBvids = Set(player.cacheOrphanBvids)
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
                if summaries.isEmpty {
                    ContentUnavailableView("还没有缓存", systemImage: "arrow.down.circle")
                        .listRowSeparator(.hidden)
                } else {
                    Section {
                        ForEach(summaries) { summary in
                            let id = summary.id
                            let track = player.libraryTrack(bvid: id.bvid, cid: id.cid)
                            let measured = loudness[LocalLoudnessStore.key(bvid: id.bvid, cid: id.cid)]
                            cacheRow(summary, track: track, loudness: measured,
                                     isOrphan: orphanBvids.contains(id.bvid))
                        }
                    } header: {
                        HStack {
                            Text("\(summaries.count) 首")
                            Spacer()
                            Text(StreamCache.formattedSize(player.cacheBytesUsed))
                                .monospacedDigit()
                        }
                    }
                }
                // feat 275 下载队列管理: 智能下载待下队列的查看/取消/暂停/清空面。
                // 队列空时不渲染整节, 已在途下载不在此列(isDownloading 面)。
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
                // feat 291 下载失败清单与重试: 排水腿/批下载真实失败的落账面。
                // 重试是建设性动作 (回队重下), 与清空/取消的破坏面不同, 不走
                // 确认闸; 已有着落 (排队/落盘/在途) 的条目重试时一并摘出清单。
                // feat 293 手动清除收口: 死链等不想再重试的条目可单条摘出或
                // 一键清空, 清除只动会话级账面, 下次真实失败仍会重新落账。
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
                Section {
                    Picker("缓存上限", selection: Binding(
                        get: { player.cacheQuotaChoice },
                        set: { player.setCacheQuota($0) }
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
            .listStyle(.plain)
            .navigationTitle("离线缓存")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        // feat 284 破坏性倒挂修复: 菜单项只挂起确认闸, 真正
                        // 的清理在确认键触发 (confirmCacheWipe)。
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
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .onAppear { player.refreshCacheStats() }
            // feat 284 二次确认弹窗: 标题/文案走 CacheWipePrompt 纯函数,
            // 计数与大小同菜单口径 (全部=曲库行数+总字节, 孤儿=孤儿集)。
            // isPresented 绑 pendingCacheWipe != nil, 取消经 cancelCacheWipe
            // 回 nil, 不动任何文件。
            .confirmationDialog(
                Text(player.pendingCacheWipe.map {
                    PlaybackState.CacheWipePrompt.confirmTitle(
                        kind: $0,
                        count: $0 == .all ? summaries.count : orphanBvids.count)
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
                        count: kind == .all ? summaries.count : orphanBvids.count))
                }
            }
            // feat 290 清空下载队列二次确认弹窗: 标题/文案走
            // DownloadQueueClearPrompt 纯函数, 计数同菜单口径 (整段排队数)。
            // isPresented 绑 pendingDownloadQueueClear, 取消经
            // cancelDownloadQueueClear 回 false, 不动任何排队条目。
            .confirmationDialog(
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
        .appColorScheme()
    }

    private func cacheRow(_ summary: StreamCache.TrackSummary, track: DemoTrack?, loudness: Double?, isOrphan: Bool) -> some View {
        let id = summary.id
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
            Text(StreamCache.formattedSize(summary.bytes))
                .font(.footnote.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .frame(minHeight: 44)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            removeAction(id)
        }
        .contextMenu {
            removeAction(id)
        }
    }

    private func removeAction(_ id: StreamCache.TrackID) -> some View {
        Button(role: .destructive) {
            player.removeCachedTrack(id)
        } label: {
            Label("删除缓存", systemImage: "trash")
        }
    }
}
