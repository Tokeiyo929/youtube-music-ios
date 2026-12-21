import SwiftUI

struct RelatedSongsView: View {
    @Environment(PlaylistPicker.self) private var picker
    @Environment(MusicPlayerModel.self) private var player
    @Environment(\.dismiss) private var dismiss
    @State private var failedFor: String?
    @State private var pending: BiliRelatedRow?

    var body: some View {
        VStack(spacing: 0) {
            relatedToolbar
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .foregroundStyle(.white)
        .background((player.themeColor ?? PlayerStyle.background).ignoresSafeArea())
        .onChange(of: player.track.bvid) { pending = nil }
        .task(id: pending?.item.bvid) {
            guard let row = pending else { return }
            let pages = (try? await player.videoPages(row.item.bvid)) ?? []
            guard !Task.isCancelled else { return }
            await player.handleVideo(row.item, pages: pages, fallbackCID: row.cid, action: .open)
            if !Task.isCancelled { pending = nil }
        }
    }

    @ViewBuilder
    private var content: some View {
        if let rows = player.playerRelatedRows {
            if rows.isEmpty {
                ContentUnavailableView("暂无相关歌曲", systemImage: "sparkles.rectangle.stack")
            } else {
                List(rows, id: \.item.bvid) { row in
                    let opening = pending?.item.bvid == row.item.bvid
                    Button {
                        pending = row
                    } label: {
                        TrackActionLabel(title: row.item.title, artist: row.item.author, artwork: row.item.pic,
                                         icon: "play.circle", pending: opening)
                    }
                    .buttonStyle(.plain)
                    .disabled(opening)
                    // feat 341 行菜单八项: 338 搜索结果行同构 (cid 精确,
                    // 队列动作走 handleVideo pages 空数组+fallbackCID 直传,
                    // Smoke:10233 判例)。从头播放/复制进度链接/睡眠定时器
                    // 挂播放位置语义不搬。
                    .contextMenu {
                        if row.item.bvid != player.track.bvid {
                            Button {
                                Task { await player.handleVideo(row.item, pages: [], fallbackCID: row.cid, action: .next) }
                            } label: {
                                Label("下一首播放", systemImage: "text.line.first.and.arrowtriangle.forward")
                            }
                        }
                        Button {
                            picker.present(.toggle(item: player.searchTrack(row.item, cid: row.cid, page: nil)))
                        } label: {
                            Label("加入歌单", systemImage: "music.note.list")
                        }
                        Button {
                            Task { await player.handleVideo(row.item, pages: [], fallbackCID: row.cid, action: .append) }
                        } label: {
                            Label("加入队列", systemImage: "text.badge.plus")
                        }
                        Button {
                            player.toggleLike(bvid: row.item.bvid, item: player.searchTrack(row.item, cid: row.cid, page: nil))
                        } label: {
                            Label(player.likedBvids.contains(row.item.bvid) ? "取消点赞" : "点赞",
                                  systemImage: player.likedBvids.contains(row.item.bvid) ? "hand.thumbsup.fill" : "hand.thumbsup")
                        }
                        Button {
                            player.favToBilibili(bvid: row.item.bvid)
                        } label: {
                            Label(player.bilibiliFavBvids.contains(row.item.bvid) ? "已收进 B 站收藏夹" : "收进 B 站收藏夹",
                                  systemImage: player.bilibiliFavBvids.contains(row.item.bvid) ? "star.fill" : "star")
                        }
                        let cacheTrack = player.searchTrack(row.item, cid: row.cid, page: nil)
                        let cached = player.isAudioCached(cacheTrack)
                        let downloading = player.isDownloading(cacheTrack)
                        Button {
                            Task { await player.downloadSearchResult(row.item, cid: row.cid, page: nil) }
                        } label: {
                            Label(cached ? "已缓存" : (downloading ? "缓存中" : "立即缓存"),
                                  systemImage: cached ? "checkmark.circle" : "arrow.down.circle")
                        }
                        .disabled(cached || downloading)
                        Button {
                            player.copyTrackLink(TrackLink.url(for: row.item.bvid, page: nil))
                        } label: {
                            Label("复制链接", systemImage: "link")
                        }
                        Button {
                            UIApplication.shared.open(TrackLink.url(for: row.item.bvid, page: nil))
                        } label: {
                            Label("在B站打开", systemImage: "safari")
                        }
                    }
                    .listRowBackground(Color.clear)
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        } else if failedFor == player.track.bvid {
            VStack(spacing: 12) {
                Text("无法加载相关歌曲")
                Button("重试") { failedFor = nil }
                    .buttonStyle(.bordered)
            }
        } else {
            ProgressView("正在加载相关歌曲")
                .tint(.white)
                .task(id: player.track.bvid) {
                    do {
                        try await player.loadPlayerRelated()
                    } catch {
                        if !Task.isCancelled { failedFor = player.track.bvid }
                    }
                }
        }
    }

    private var relatedToolbar: some View {
        HStack(spacing: 8) {
            Text("相关歌曲").font(.title2.bold())
            Spacer()
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("关闭相关歌曲")
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }
}
