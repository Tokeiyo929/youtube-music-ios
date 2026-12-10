import SwiftUI
import UniformTypeIdentifiers

/// Downloads management (YouTube Music's downloads page): every cached
/// track with its combined bytes, delete per row, plus the clear-all the
/// overflow menu already offered. Track titles come from this session's
/// queue; a cache row whose track left the queue falls back to the raw
/// bvid, since the client can't resolve titles for anything else.
struct CacheView: View {
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    @State private var entries: [StreamCache.Entry] = []
    @State private var backupURL: URL?
    /// feat 74 m3u: one temp .m3u per non-empty playlist, rebuilt on
    /// appear beside the JSON backup; empty until the player carries a
    /// playlist with catalog rows.
    @State private var m3uURLs: [URL] = []
    @State private var isImporting = false
    /// feat 75 m3u: the import half of the export row above — its own
    /// importer because the picked type differs (.m3u has no dedicated
    /// UTType; plain text or data is the route).
    @State private var isM3UImporting = false
    @State private var importNote: String?
    @State private var cloudToken = ""
    @AppStorage(CloudBackupKey.devicePlaySyncKey) private var syncPlaybackOnThisDevice = false
    @State private var cloudNote: String?
    /// feat 100: B站 SESSDATA cookie 值，CC/AI 字幕歌词的登录墙钥匙。
    @State private var sessdata = ""
    /// feat 59 切片C: bvid → 测得 LUFS, 徽标一次 load, 删除/onAppear 刷新。
    @State private var lufsByBvid: [String: Double] = [:]

    private var summaries: [(bvid: String, bytes: Int)] {
        StreamCache.groupedSummaries(entries)
    }

    var body: some View {
        NavigationStack {
            List {
                // 歌单备份 (换机往返): the export row is a ShareLink over a
                // JSON file rebuilt on appear, the import row feeds the
                // picked file through PlaylistBackup's merge, so a stale
                // backup can never wipe newer local edits.
                Section {
                    if let backupURL {
                        ShareLink(item: backupURL) {
                            Label("导出歌单备份", systemImage: "square.and.arrow.up")
                        }
                    }
                    // m3u 互通导出 (feat 74): one .m3u per playlist so
                    // outside readers (VLC, foobar2000) can rebuild the
                    // lists; the JSON backup stays the app's own format.
                    // Per-URL rows — [URL] does not conform to
                    // Transferable on this SDK (runner probe dab187f s3:
                    // ShareLink(item: [URL]) is the sole trigger of the
                    // 39:17 V-inference failure; s2 without it compiles),
                    // so the share is one ShareLink per file.
                    ForEach(m3uURLs, id: \.self) { url in
                        ShareLink(item: url, preview: SharePreview(url.deletingPathExtension().lastPathComponent)) {
                            Label("导出歌单 m3u · \(url.lastPathComponent)", systemImage: "list.bullet.rectangle")
                        }
                    }
                    Button {
                        isImporting = true
                    } label: {
                        Label("导入歌单备份", systemImage: "square.and.arrow.down")
                    }
                    // m3u 互通导入 (feat 75): scans the picked document
                    // back to bvids and merges them into the named list;
                    // anything outside the current queue folds out and
                    // the note reports the split.
                    Button {
                        isM3UImporting = true
                    } label: {
                        Label("导入歌单 m3u", systemImage: "square.and.arrow.down")
                    }
                    if let importNote {
                        Text(importNote)
                            .font(.footnote)
                            .foregroundStyle(Color.secondary)
                    }
                }
                // 歌单云备份 (myfood-worker 的 backup 路由): one passcode
                // per device gates it — the token rides the x-backup-token
                // header. Upload stores the current export text; restore
                // runs the same merge import as the file path. The field
                // saves on either button press, so editing and acting is
                // one tap.
                Section("云端备份") {
                    SecureField("云端口令", text: $cloudToken)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button {
                        guard saveCloudToken() else { return }
                        cloudNote = "上传中…"
                        Task { cloudNote = await player.uploadCloudBackup() ?? "上传失败" }
                    } label: {
                        Label("上传到云端", systemImage: "icloud.and.arrow.up")
                    }
                    Button {
                        guard saveCloudToken() else { return }
                        cloudNote = "恢复中…"
                        Task { cloudNote = await player.restoreCloudBackup() ?? "恢复失败" }
                    } label: {
                        Label("从云端恢复", systemImage: "icloud.and.arrow.down")
                    }
                    Toggle("同步此设备的播放次数", isOn: $syncPlaybackOnThisDevice)
                        .onChange(of: syncPlaybackOnThisDevice) { _, enabled in
                            guard enabled else { return }
                            guard saveCloudToken() else {
                                syncPlaybackOnThisDevice = false
                                return
                            }
                            player.schedulePlayCountSync()
                        }
                    Button {
                        guard saveCloudToken() else { return }
                        cloudNote = "同步中…"
                        Task {
                            cloudNote = await player.syncDevicePlayCounts() ? "已同步本机播放次数" : "同步失败"
                        }
                    } label: {
                        Label("立即同步播放次数", systemImage: "arrow.clockwise")
                    }
                    .disabled(!syncPlaybackOnThisDevice)
                    if let cloudNote {
                        Text(cloudNote)
                            .font(.footnote)
                            .foregroundStyle(Color.secondary)
                    }
                }
                // feat 100 (B站 CC 字幕歌词): player/v2 的字幕清单对未登录
                // 请求回 need_login_subtitle=true 且 subtitles 恒空；粘贴
                // 登录 cookie 里的 SESSDATA 值即解锁。回车或离开本页时落盘
                // ——没有按钮，字段即开关。
                Section("B 站字幕登录") {
                    TextField("SESSDATA", text: $sessdata)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onSubmit { BiliSessdataKey.save(sessdata) }
                    Text("从浏览器登录 cookie 粘贴 SESSDATA 值，用于拉取 B 站 CC/AI 字幕歌词；留空时仍可显示已有的本地歌词。")
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                }
                // Total usage (YTM's downloads page totals): count and byte
                // sum over the same grouped rows.
                if !summaries.isEmpty {
                    HStack {
                        Text("共 \(summaries.count) 首")
                        Spacer()
                        Text(StreamCache.formattedSize(summaries.map(\.bytes).reduce(0, +)))
                            .font(.footnote.monospacedDigit())
                    }
                    .font(.footnote)
                    .foregroundStyle(Color.secondary)
                }
                if summaries.isEmpty {
                    Label("还没有缓存", systemImage: "arrow.down.circle")
                        .foregroundStyle(Color.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 24)
                        .listRowBackground(Color.clear)
                }
                ForEach(summaries, id: \.bvid) { summary in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(title(for: summary.bvid)).lineLimit(1)
                            Text(summary.bvid)
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(Color.secondary)
                            if let value = lufsByBvid[summary.bvid] {
                                // 仅测得才显示 (避免"未测"噪音), 档位换算即时反映。
                                Text(lufsBadge(value))
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(Color.secondary)
                            }
                        }
                        Spacer()
                        Text(StreamCache.formattedSize(summary.bytes))
                            .font(.footnote.monospacedDigit())
                            .foregroundStyle(Color.secondary)
                    }
                    .swipeActions {
                        Button(role: .destructive) {
                            removeTrack(summary.bvid)
                        } label: {
                            Label("删除", systemImage: "trash")
                        }
                    }
                }
            }
            .navigationTitle("离线缓存")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
            .fileImporter(
                isPresented: $isImporting,
                allowedContentTypes: [.json, .data],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    if let url = urls.first { importBackup(from: url) }
                case .failure(let error):
                    importNote = "选择文件失败：\(error.localizedDescription)"
                }
            }
            .fileImporter(
                isPresented: $isM3UImporting,
                allowedContentTypes: [.plainText, .data],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    if let url = urls.first { importM3U(from: url) }
                case .failure(let error):
                    importNote = "选择文件失败：\(error.localizedDescription)"
                }
            }
            .onAppear {
                player.refreshCacheStats()
                entries = StreamCache.directoryEntries()
                lufsByBvid = LocalLoudnessStore.lufsByBvid()
                rebuildBackupFile()
                rebuildM3UFiles()
                cloudToken = CloudBackupKey.token() ?? ""
                sessdata = BiliSessdataKey.value() ?? ""
            }
            .onDisappear {
                // 粘贴后不点回车直接离开也落盘——字段即开关，无独立保存钮。
                BiliSessdataKey.save(sessdata)
            }
        }
        .appColorScheme()
    }

    private func title(for bvid: String) -> String {
        player.libraryTrack(bvid: bvid)?.title ?? bvid
    }

    /// feat 59 徽标: `<测得 LUFS> LU → <当前档位增益> dB`, 换算走
    /// LoudnessMath 钳制语义, 与播放时实际乘入的 amp 同源。
    private func lufsBadge(_ value: Double) -> String {
        let gain = LoudnessMath.normalizationGain(measured: value)
        return String(format: "%.1f LU → %+.1f dB", value, gain)
    }

    /// Persists the field's trimmed value before a cloud action; false when
    /// it is blank, which steers the note instead of a silent request.
    private func saveCloudToken() -> Bool {
        let trimmed = cloudToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            cloudNote = "先填云端口令"
            return false
        }
        CloudBackupKey.save(trimmed)
        return true
    }

    /// Writes the export JSON to a share-ready temp file; an empty store
    /// (nil from exportJSON) hides the export row instead of sharing an
    /// empty backup.
    private func rebuildBackupFile() {
        backupURL = nil
        guard let text = PlaylistBackup.exportJSON() else { return }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("bilibili-music-playlists.json")
        guard let data = text.data(using: .utf8) else { return }
        do {
            try data.write(to: url, options: .atomic)
            backupURL = url
        } catch {
            player.note("playlist backup write failed: \(error.localizedDescription)")
        }
    }

    /// feat 74 m3u: mirror of rebuildBackupFile — the player owns the
    /// per-playlist temp writes; this only refreshes the ShareLink's
    /// item list on appear (and hides the row when nothing exports).
    private func rebuildM3UFiles() {
        m3uURLs = player.playlistM3UFiles()
    }

    /// Feeds one picked file through the merge import; scoped access is
    /// required because fileImporter hands out security-scoped URLs.
    private func importBackup(from url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let text = try? String(contentsOf: url, encoding: .utf8),
              let outcome = PlaylistBackup.importJSON(text) else {
            importNote = "无法识别的备份文件"
            player.note("playlist import unrecognized")
            return
        }
        importNote = "导入完成：新建 \(outcome.listsCreated) 个歌单，并入 \(outcome.listsMerged) 个，新增 \(outcome.tracksAdded) 首歌"
        player.note("playlist import +\(outcome.tracksAdded) tracks")
        rebuildBackupFile()
        rebuildM3UFiles()
    }

    /// Feeds one picked .m3u through the bvid-scan import (feat 75);
    /// scoped access mirrors importBackup because fileImporter hands out
    /// security-scoped URLs. Unreadable bytes and a zero-match document
    /// each get their own note; a match imports through the model's
    /// merge and refreshes the export list so the new list shows.
    private func importM3U(from url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let text = try? String(contentsOf: url, encoding: .utf8) else {
            importNote = "无法读取的 m3u 文件"
            player.note("m3u import unreadable")
            return
        }
        guard let outcome = player.importM3U(
            text: text,
            fallbackName: url.deletingPathExtension().lastPathComponent
        ) else {
            importNote = "导入 m3u：没有匹配到曲库中的歌曲"
            return
        }
        importNote = "导入完成：\(outcome.matched) 首匹配，\(outcome.skipped) 首不在曲库被跳过，歌单新增 \(outcome.joined) 首"
        rebuildM3UFiles()
    }

    private func removeTrack(_ bvid: String) {
        for entry in entries where StreamCache.parsed(entry.name)?.bvid == bvid {
            // LUFS 属音频流测量: 只删 .audio 文件才清条目, 视频删除不动。
            if let parsed = StreamCache.parsed(entry.name), parsed.kind == "audio" {
                LocalLoudnessStore.remove(bvid: parsed.bvid, cid: parsed.cid)
            }
            StreamCache.remove(entry.name)
        }
        entries = StreamCache.directoryEntries()
        lufsByBvid = LocalLoudnessStore.lufsByBvid()
        player.refreshCacheStats()
        player.note("cache row removed")
    }
}
