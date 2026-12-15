import AVFoundation
import CoreImage
import UIKit

/// Keep a pixel output primed only while fullscreen video is visible.
/// A new player item needs its own output even when it plays the same track.
@MainActor
final class VideoFrameCapture {
    private weak var item: AVPlayerItem?
    private var output: AVPlayerItemVideoOutput?
    private lazy var context = CIContext(options: [.workingColorSpace: NSNull()])

    func bind(_ next: AVPlayerItem?) {
        guard next !== item else { return }
        if let item, let output { item.remove(output) }
        output = nil
        item = next
        guard let next else { return }
        let sink = AVPlayerItemVideoOutput(pixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ])
        next.add(sink)
        output = sink
    }

    func image() -> UIImage? {
        guard let item, item.status == .readyToPlay, let output,
              let buffer = output.copyPixelBuffer(forItemTime: item.currentTime(), itemTimeForDisplay: nil)
        else { return nil }
        let image = CIImage(cvPixelBuffer: buffer)
        guard let rendered = context.createCGImage(image, from: image.extent) else { return nil }
        return UIImage(cgImage: rendered)
    }
}
