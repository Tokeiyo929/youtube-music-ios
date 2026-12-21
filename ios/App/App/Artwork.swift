import ImageIO
import SwiftUI
import UIKit

extension ArtworkColor {
    var color: Color {
        Color(red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255)
    }

    static func sample(_ image: UIImage) async -> Self? {
        guard let cgImage = image.cgImage else { return nil }
        let size = 16
        var pixels = [UInt8](repeating: 0, count: size * size * 4)
        let rendered = pixels.withUnsafeMutableBytes { bytes in
            guard let context = CGContext(
                data: bytes.baseAddress, width: size, height: size, bitsPerComponent: 8,
                bytesPerRow: size * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: size, height: size))
            return true
        }
        return rendered ? sample(pixels) : nil
    }
}

@MainActor
enum ArtworkImageLoader {
    private static let cache: NSCache<NSURL, UIImage> = {
        let cache = NSCache<NSURL, UIImage>()
        cache.totalCostLimit = 64 * 1024 * 1024
        return cache
    }()

    @MainActor private final class Load {
        let task: Task<UIImage?, Never>
        var readers = 0

        init(url: URL) {
            task = Task { await ArtworkImageLoader.fetch(url) }
        }
    }
    private static var loads: [URL: Load] = [:]

    static func cached(_ url: URL) -> UIImage? {
        cache.object(forKey: url as NSURL)
    }

    static func image(for url: URL) async -> UIImage? {
        if let image = cached(url) { return image }
        let load = loads[url] ?? Load(url: url)
        loads[url] = load
        load.readers += 1
        return await withTaskCancellationHandler {
            let image = await load.task.value
            if loads[url] === load {
                loads[url] = nil
                if let image, let bitmap = image.cgImage {
                    cache.setObject(image, forKey: url as NSURL, cost: bitmap.bytesPerRow * bitmap.height)
                }
            }
            return image
        } onCancel: {
            // Rows, the player and the lock screen may still need the same image.
            Task { @MainActor in
                load.readers -= 1
                if load.readers == 0, loads[url] === load {
                    loads[url] = nil
                    load.task.cancel()
                }
            }
        }
    }

    private nonisolated static func fetch(_ url: URL) async -> UIImage? {
        let data: Data
        if url.isFileURL {
            guard let local = try? Data(contentsOf: url, options: .mappedIfSafe) else { return nil }
            data = local
        } else {
            guard url.scheme == "https" || url.scheme == "http",
                  let (remote, _) = try? await URLSession.shared.data(from: url) else { return nil }
            data = remote
        }
        guard !Task.isCancelled, let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: 2048
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: image)
    }
}

@MainActor
struct CachedArtwork<Content: View, Placeholder: View>: View {
    private let url: URL?
    private let content: (Image) -> Content
    private let placeholder: () -> Placeholder
    @State private var loaded: (url: URL, image: UIImage)?

    init(url: URL?,
         @ViewBuilder content: @escaping (Image) -> Content,
         @ViewBuilder placeholder: @escaping () -> Placeholder) {
        self.url = url
        self.content = content
        self.placeholder = placeholder
    }

    private var currentImage: UIImage? {
        guard let url else { return nil }
        if let loaded, loaded.url == url { return loaded.image }
        return ArtworkImageLoader.cached(url)
    }

    var body: some View {
        Group {
            if let image = currentImage {
                content(Image(uiImage: image))
            } else {
                placeholder()
            }
        }
        .task(id: url) {
            guard loaded?.url != url else { return }
            loaded = nil
            guard let url, let image = await ArtworkImageLoader.image(for: url),
                  !Task.isCancelled else { return }
            loaded = (url, image)
        }
    }
}
