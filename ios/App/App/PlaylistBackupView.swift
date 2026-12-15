import SwiftUI
import UniformTypeIdentifiers

struct PlaylistBackupView: View {
    private enum ImportKind {
        case backup, m3u

        var contentTypes: [UTType] {
            switch self {
            case .backup: [.json, .data]
            case .m3u: [.plainText, .data]
            }
        }
    }

    @Environment(MusicPlayerModel.self) private var player
    @AppStorage(CloudBackupKey.devicePlaySyncKey) private var syncPlaybackOnThisDevice = true
    @State private var cloudToken = CloudBackupKey.token() ?? ""
    @State private var cloudStatus: String?
    @State private var cloudBusy = false
    @State private var importKind = ImportKind.backup
    @State private var isImporting = false
    @State private var importStatus: String?
    @State private var backupURL: URL?
    @State private var m3uURLs: [URL] = []

    var body: some View {
        Form {
            localFiles
            playCountSync
            if let cloudStatus {
                Text(cloudStatus)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("歌单备份")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: updateExports)
        .fileImporter(isPresented: $isImporting, allowedContentTypes: importKind.contentTypes) { result in
            switch result {
            case let .success(url): importFile(url)
            case let .failure(error): importStatus = "选择文件失败：\(error.localizedDescription)"
            }
        }
    }

    private var localFiles: some View {
        Section("本地文件") {
            if let backupURL {
                ShareLink(item: backupURL) {
                    Label("导出歌单备份", systemImage: "square.and.arrow.up")
                }
            }
            if !m3uURLs.isEmpty {
                DisclosureGroup("导出 m3u") {
                    ForEach(m3uURLs, id: \.self) { url in
                        ShareLink(item: url) {
                            Text(url.deletingPathExtension().lastPathComponent)
                        }
                    }
                }
            }
            Button("导入歌单备份", systemImage: "square.and.arrow.down") {
                importKind = .backup
                isImporting = true
            }
            Button("导入歌单 m3u", systemImage: "square.and.arrow.down") {
                importKind = .m3u
                isImporting = true
            }
            if let importStatus {
                Text(importStatus)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var playCountSync: some View {
        Section("本机播放次数") {
            SecureField("同步口令", text: $cloudToken)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .disabled(cloudBusy)
                .onChange(of: cloudToken) { _, newValue in
                    // 口令只在开关联动/手动同步时落盘曾导致「默认开启却从未写过键」:
                    // token() 恒 nil,schedulePlayCountSync 每次播放都静默 no-op。
                    guard !newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                    guard saveCloudToken() else { return }
                    player.schedulePlayCountSync()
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
            Button("立即同步播放次数", systemImage: "arrow.clockwise") {
                guard !cloudBusy, saveCloudToken() else { return }
                cloudBusy = true
                cloudStatus = "同步中…"
                Task {
                    defer { cloudBusy = false }
                    let synced = await player.syncDevicePlayCounts(refresh: true)
                    cloudStatus = synced ? "已同步本机播放次数" : "同步时出现问题，请稍后重试"
                }
            }
            .disabled(!syncPlaybackOnThisDevice || cloudBusy)
        }
    }

    private func saveCloudToken() -> Bool {
        let trimmed = cloudToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            cloudStatus = "请填写同步口令"
            return false
        }
        CloudBackupKey.save(trimmed)
        return true
    }

    private func updateExports() {
        backupURL = nil
        m3uURLs = player.playlistM3UFiles()
        guard let text = PlaylistBackup.exportJSON() else { return }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("bilibili-music-playlists.json")
        do {
            try Data(text.utf8).write(to: url, options: .atomic)
            backupURL = url
        } catch {
            importStatus = "无法生成歌单备份"
        }
    }

    private func importFile(_ url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let text = try? String(contentsOf: url, encoding: .utf8) else {
            importStatus = "无法读取文件"
            return
        }
        switch importKind {
        case .backup:
            guard let outcome = player.importPlaylistBackup(text) else {
                importStatus = "无法识别的备份文件"
                return
            }
            importStatus = "新建 \(outcome.listsCreated) 个歌单，并入 \(outcome.listsMerged) 个，新增 \(outcome.tracksAdded) 首歌"
        case .m3u:
            guard let outcome = player.importM3U(text: text, fallbackName: url.deletingPathExtension().lastPathComponent) else {
                importStatus = "没有匹配到曲库中的歌曲"
                return
            }
            importStatus = "\(outcome.matched) 首匹配，\(outcome.skipped) 首跳过，歌单新增 \(outcome.joined) 首"
        }
        updateExports()
    }
}
