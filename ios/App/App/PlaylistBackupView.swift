#if DEBUG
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
    @State private var importKind = ImportKind.backup
    @State private var isImporting = false
    @State private var importStatus: String?
    @State private var backupURL: URL?
    @State private var m3uURLs: [URL] = []

    var body: some View {
        Form {
            localFiles
            MusicSyncSection()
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

    private func updateExports() {
        backupURL = nil
        m3uURLs = player.playlistM3UFiles()
        guard let text = PlaylistBackup.exportJSON(playbackCID: { player.libraryTrack(bvid: $0)?.cid }) else { return }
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
#endif
