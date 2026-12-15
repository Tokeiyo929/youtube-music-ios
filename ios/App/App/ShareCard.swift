import SwiftUI
import Photos

/// feat 189: 把渲好的卡片图落进相册 (仅添加权限 NSPhotoLibraryAddUsageDescription)。
/// 用 PHPhotoLibrary.performChanges 而非 UIImageWriteToSavedPhotosAlbum——后者
/// 的失败回调要走 delegate, 收不到人话错误; 这里完成回呼直接带错误描述。
enum ShareCardSaver {
    /// 主线程回呼: nil=已保存, 非空=失败原因。
    static func save(_ image: UIImage, completion: @escaping (String?) -> Void) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { _ in
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            }, completionHandler: { ok, error in
                DispatchQueue.main.async {
                    completion(ok ? nil : (error?.localizedDescription ?? "保存失败"))
                }
            })
        }
    }
}

/// 三张分享卡共用的「保存到相册」按钮: 四态标签 (待存/保存中/已保存/失败),
/// 失败后可原位重试; 保存成功是用户相册里看得见的物证, 不再额外弹 toast。
struct SaveToPhotosButton: View {
    let image: UIImage
    @State private var status: Status = .idle

    enum Status: Equatable {
        case idle
        case saving
        case saved
        case failed(String)

        var labelText: String {
            switch self {
            case .idle: "保存到相册"
            case .saving: "保存中…"
            case .saved: "已保存到相册"
            case .failed: "保存失败，再试一次"
            }
        }

        var icon: String {
            switch self {
            case .saved: "checkmark"
            default: "square.and.arrow.down"
            }
        }
    }

    var body: some View {
        Button {
            guard status != .saving else { return }
            status = .saving
            ShareCardSaver.save(image) { failureText in
                status = failureText == nil ? .saved : .failed(failureText!)
            }
        } label: {
            Label(status.labelText, systemImage: status.icon)
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Capsule().fill(.white.opacity(0.10)))
        }
        .disabled(status == .saving)
    }
}

/// 歌曲分享卡片 (Apple Music/YTM 的封面图卡分享): SwiftUI 视图本体交给
/// ImageRenderer 离屏渲成 UIImage, 再由系统分享面板发出去。刻意做成纯
/// 静态布局 (UIImage 直入, 无 AsyncImage/环境依赖)——ImageRenderer 不跑
/// 网络也不带环境, 异步内容只会渲成占位符。
struct ShareCardView: View {
    let title: String
    let artist: String
    let album: String
    let duration: String
    let artwork: UIImage?
    let theme: Color

    /// 390×520 pt; sheet 里 ImageRenderer scale 3 出 1170×1560 px 的分享图。
    static let size = CGSize(width: 390, height: 520)

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [theme, PlayerStyle.background],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            VStack(spacing: 20) {
                if let artwork {
                    Image(uiImage: artwork)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 292, height: 292)
                        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                        .shadow(color: .black.opacity(0.45), radius: 24, y: 12)
                } else {
                    // 封面未加载时的占位: 与播放页同款音符, 卡片仍然成立。
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(.white.opacity(0.12))
                        .frame(width: 292, height: 292)
                        .overlay(
                            Image(systemName: "music.note")
                                .font(.system(size: 64))
                                .foregroundStyle(.white.opacity(0.5))
                        )
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(title)
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                    Text("\(artist) · \(album)")
                        .font(.system(size: 15))
                        .foregroundStyle(.white.opacity(0.72))
                        .lineLimit(1)
                }
                .frame(width: 292, alignment: .leading)
                Spacer(minLength: 0)
                HStack {
                    Text("YTM iOS")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.55))
                    Spacer()
                    Text(duration)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.45))
                }
                .frame(width: 292)
            }
            .padding(.top, 52)
            .padding(.bottom, 26)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .clipped()
    }
}

/// 回顾分享卡片 (YTM Recap 的 share-your-recap): 与歌曲卡片同一渲染契约
/// —— 纯静态布局 + ImageRenderer 离屏渲图, 数据在渲染时刻从 player 的
/// listenStats 派生读出 (本地镜像, 零网络), 所以同步渲染一拍就能拿到
/// 完整图。Top 行沿用 listenStatsTopRows 的降级约定: 未入队 bvid 显示
/// 原始 id 而非空行。
struct RecapShareCardView: View {
    let total: Int
    let minutes: Int
    let activeDays: Int
    let top: [(title: String, count: Int)]
    let theme: Color

    /// 390×520 pt, 与 ShareCardView 同尺寸; scale 3 出 1170×1560 分享图。
    static let size = CGSize(width: 390, height: 520)

    private func statCard(value: Int, label: String) -> some View {
        VStack(spacing: 6) {
            Text("\(value)")
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.65))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.white.opacity(0.1)))
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [theme, PlayerStyle.background],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 8) {
                    Image(systemName: "chart.bar.xaxis")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.85))
                    Text("我的回顾")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(.white)
                }
                HStack(spacing: 10) {
                    statCard(value: total, label: "累计播放")
                    statCard(value: minutes, label: "收听分钟")
                    statCard(value: activeDays, label: "7 天活跃")
                }
                VStack(spacing: 12) {
                    if top.isEmpty {
                        Text("还没有收听记录")
                            .font(.system(size: 15))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                    ForEach(Array(top.enumerated()), id: \.offset) { index, row in
                        HStack(spacing: 12) {
                            Text("\(index + 1)")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundStyle(.white.opacity(0.55))
                                .frame(width: 20)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.title)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                            Text("\(row.count) 次")
                                .font(.system(size: 13, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.6))
                        }
                        .padding(.vertical, 10)
                        .padding(.horizontal, 14)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.white.opacity(0.08)))
                    }
                }
                Spacer(minLength: 0)
                HStack {
                    Text("YTM iOS")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.55))
                    Spacer()
                    Text("我的收听回顾")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.45))
                }
            }
            .padding(.top, 44)
            .padding(.bottom, 30)
            .padding(.horizontal, 32)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .clipped()
    }
}

/// 回顾卡片预览 + 系统分享: 与 ShareCardSheet 同一条 ImageRenderer →
/// ShareLink 链路, 渲染数据全部来自本地镜像 (无网络、无环境依赖)。
struct RecapShareCardSheet: View {
    let player: MusicPlayerModel
    @Environment(\.dismiss) private var dismiss
    @State private var rendered: UIImage?

    var body: some View {
        VStack(spacing: 24) {
            if let rendered {
                Image(uiImage: rendered)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 420)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: .black.opacity(0.5), radius: 18, y: 8)
                ShareLink(
                    item: Image(uiImage: rendered),
                    preview: SharePreview("我的收听回顾", image: Image(uiImage: rendered))
                ) {
                    Label("分享回顾卡片", systemImage: "square.and.arrow.up")
                        .font(.body.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Capsule().fill(.white.opacity(0.14)))
                }
                .padding(.horizontal, 40)
                SaveToPhotosButton(image: rendered)
                    .padding(.horizontal, 40)
            } else {
                // 渲染失败 (理论不达) 也给得出可判读的空态。
                ProgressView()
                    .frame(maxHeight: 420)
                Text("卡片生成中")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.ignoresSafeArea())
        .onAppear(perform: render)
    }

    private func render() {
        let card = RecapShareCardView(
            total: player.listenStatsTotal,
            minutes: player.listenStatsMinutes,
            activeDays: player.listenStatsActiveDays(window: 7),
            top: player.listenStatsTopRows.map { ($0.title, $0.count) },
            theme: player.themeColor ?? PlayerStyle.background
        )
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        let image = renderer.uiImage
        print("[recapShareCard] rendered: \(image == nil ? "nil" : "\(Int(image!.size.width * 3))x\(Int(image!.size.height * 3))")")
        fflush(stdout)
        rendered = image
    }
}

/// 卡片预览 + 系统分享: sheet 出现时主线程渲染一次 (封面在此刻早已由
/// 播放页的 loadArtworkIfNeeded 拉好), ShareLink 把渲好的 UIImage 交
/// UIActivityViewController, 与现有 11-share 的分享链路同源。
struct ShareCardSheet: View {
    let player: MusicPlayerModel
    @Environment(\.dismiss) private var dismiss
    @State private var rendered: UIImage?

    var body: some View {
        VStack(spacing: 24) {
            if let rendered {
                Image(uiImage: rendered)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 420)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: .black.opacity(0.5), radius: 18, y: 8)
                ShareLink(
                    item: Image(uiImage: rendered),
                    preview: SharePreview(player.track.title, image: Image(uiImage: rendered))
                ) {
                    Label("分享卡片", systemImage: "square.and.arrow.up")
                        .font(.body.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Capsule().fill(.white.opacity(0.14)))
                }
                .padding(.horizontal, 40)
                SaveToPhotosButton(image: rendered)
                    .padding(.horizontal, 40)
            } else {
                // 渲染失败 (理论不达) 也给得出可判读的空态。
                ProgressView()
                    .frame(maxHeight: 420)
                Text("卡片生成中")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.ignoresSafeArea())
        .onAppear(perform: render)
    }

    private func render() {
        let card = ShareCardView(
            title: player.track.title,
            artist: player.track.artist,
            album: player.track.album,
            // PlaybackState.clockText rolls ≥1h into h:mm:ss — the app's own
            // clock contract (6:59:02), not total minutes (419:02).
            duration: PlaybackState.clockText(player.track.duration),
            artwork: player.ambientArtwork,
            theme: player.themeColor ?? PlayerStyle.background
        )
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        let image = renderer.uiImage
        print("[shareCard] rendered: \(image == nil ? "nil" : "\(Int(image!.size.width * 3))x\(Int(image!.size.height * 3))")")
        fflush(stdout)
        rendered = image
    }
}

/// 歌词分享卡片 (YTM 的 share-lyrics): 当前歌词行前后各 context 行的
/// 窗口, 与歌曲/回顾卡片同一渲染契约——纯静态布局 + ImageRenderer 离屏
/// 渲图, 行窗口由核心层 `LyricShareCard.window` 裁出, 译文按秒配对。
struct LyricShareCardView: View {
    /// 窗口内的 (原文, 译文) 行,译文缺行只渲原文。
    let lines: [(text: String, translated: String?)]
    /// 活动行在窗口内的下标 (窗口外的活动行已由核心层钳入)。
    let activeIndex: Int
    let title: String
    let artist: String
    let theme: Color

    /// 390×520 pt, 三卡同尺寸契约; scale 3 出 1170×1560 分享图。
    static let size = CGSize(width: 390, height: 520)

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [theme, PlayerStyle.background],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 8) {
                    Image(systemName: "text.quote")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.85))
                    Text("歌词")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(.white)
                }
                VStack(alignment: .leading, spacing: 14) {
                    if lines.isEmpty {
                        Text("暂无歌词")
                            .font(.system(size: 15))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                    ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                        let isActive = index == activeIndex
                        VStack(alignment: .leading, spacing: 4) {
                            Text(line.text)
                                .font(.system(size: isActive ? 24 : 20, weight: isActive ? .bold : .medium))
                                .foregroundStyle(isActive ? .white : .white.opacity(0.55))
                                .lineLimit(2)
                            if let translated = line.translated {
                                Text(translated)
                                    .font(.system(size: 13))
                                    .foregroundStyle(.white.opacity(0.45))
                                    .lineLimit(2)
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
                HStack {
                    Text("YTM iOS")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.55))
                    Spacer()
                    Text(LyricShareCard.headline("\(title) · \(artist)"))
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.45))
                        .lineLimit(1)
                }
            }
            .padding(.top, 44)
            .padding(.bottom, 30)
            .padding(.horizontal, 32)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .clipped()
    }
}

/// 歌词卡片预览 + 系统分享: 与 RecapShareCardSheet 同一条 ImageRenderer →
/// ShareLink 链路。窗口数据在渲染时刻从播放器的当前行派生读出 (本地镜像,
/// 零网络), 卡内活动行下标 = 钳入后的当前行 − 窗口起点。
struct LyricShareCardSheet: View {
    let player: MusicPlayerModel
    @Environment(\.dismiss) private var dismiss
    @State private var rendered: UIImage?

    /// 窗口宽度 (YTM 卡片带少量上下文行)。
    static let context = 2

    var body: some View {
        VStack(spacing: 24) {
            if let rendered {
                Image(uiImage: rendered)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 420)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: .black.opacity(0.5), radius: 18, y: 8)
                ShareLink(
                    item: Image(uiImage: rendered),
                    preview: SharePreview("歌词卡片", image: Image(uiImage: rendered))
                ) {
                    Label("分享歌词卡片", systemImage: "square.and.arrow.up")
                        .font(.body.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Capsule().fill(.white.opacity(0.14)))
                }
                .padding(.horizontal, 40)
                SaveToPhotosButton(image: rendered)
                    .padding(.horizontal, 40)
            } else {
                // 渲染失败 (理论不达) 也给得出可判读的空态。
                ProgressView()
                    .frame(maxHeight: 420)
                Text("卡片生成中")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.ignoresSafeArea())
        .onAppear(perform: render)
    }

    private func render() {
        // feat 100: 歌词面真源与歌词页同源(lyricsFace), 字幕生成的兜底行
        // 一样能进分享卡; activeIndex 走的就是同一时间轴。
        let lyrics = player.lyricsFace
        let window = LyricShareCard.window(count: lyrics.count,
                                           activeIndex: player.currentLyricIndex,
                                           context: Self.context)
        // 译文按原文行的时间戳索引, 与歌词页同一查表约定; 某行缺译只渲原文。
        let translationBySeconds = Dictionary(
            player.track.lyricsTranslation.map { ($0.seconds, $0.text) },
            uniquingKeysWith: { first, _ in first })
        let windowed = window.end > window.start
            ? lyrics[window.start..<window.end].map { line in
                  (text: line.text, translated: translationBySeconds[line.seconds])
              }
            : []
        let card = LyricShareCardView(
            lines: windowed,
            activeIndex: LyricShareCard.activeOffset(count: lyrics.count,
                                                     activeIndex: player.currentLyricIndex,
                                                     context: Self.context),
            title: player.track.title,
            artist: player.track.artist,
            theme: player.themeColor ?? PlayerStyle.background
        )
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        let image = renderer.uiImage
        print("[lyricShareCard] rendered: \(image == nil ? "nil" : "\(Int(image!.size.width * 3))x\(Int(image!.size.height * 3))")")
        fflush(stdout)
        rendered = image
    }
}
