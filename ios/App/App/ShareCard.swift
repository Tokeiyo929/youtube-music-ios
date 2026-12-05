import SwiftUI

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
