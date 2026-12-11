import SwiftUI

struct CacheView: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let summaries = player.cachedTracks
        let metadata = Dictionary(player.libraryTracks.map { ($0.mediaID, $0) }, uniquingKeysWith: { first, _ in first })
        let loudness = LocalLoudnessStore.lufs()
        NavigationStack {
            List {
                if !summaries.isEmpty {
                    Section {
                        ForEach(summaries) { summary in
                            let id = summary.id
                            let track = metadata[DemoTrack.MediaID(bvid: id.bvid, cid: id.cid)]
                            let measured = loudness[LocalLoudnessStore.key(bvid: id.bvid, cid: id.cid)]
                            cacheRow(summary, track: track, loudness: measured)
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
            .overlay {
                if summaries.isEmpty {
                    ContentUnavailableView("还没有缓存", systemImage: "arrow.down.circle")
                }
            }
            .navigationTitle("离线缓存")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button(role: .destructive) {
                            player.clearStreamCache()
                        } label: {
                            Label("清除缓存", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .disabled(player.cacheBytesUsed == 0)
                    .accessibilityLabel("缓存操作")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .onAppear { player.refreshCacheStats() }
        }
        .appColorScheme()
    }

    private func cacheRow(_ summary: StreamCache.TrackSummary, track: DemoTrack?, loudness: Double?) -> some View {
        let id = summary.id
        let title = player.displayName(for: id.bvid, fallback: track?.title ?? id.bvid)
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
