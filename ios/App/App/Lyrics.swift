import Foundation

struct LyricLine: Identifiable {
    let id = UUID()
    let seconds: Double
    let time: String
    let text: String

    /// Both standard LRC timestamp spellings work: `mm:ss.xx` and the colon
    /// variant `mm:ss:xx`, with fractional seconds of any length. Anything
    /// unparsable lands at zero rather than silently shifting the timeline.
    init(time: String, text: String) {
        self.time = time
        self.text = text
        let parts = time.split(whereSeparator: { $0 == ":" || $0 == "." }).compactMap { Double($0) }
        switch parts.count {
        case 2: self.seconds = parts[0] * 60 + parts[1]
        case 3: self.seconds = parts[0] * 60 + parts[1] + parts[2] / 100
        default: self.seconds = 0
        }
    }

    /// One LRC line can carry several timestamps (`[00:08.34][00:32.45]text`),
    /// each becoming its own timed line; metadata tags (`[ti:…]`,
    /// `[offset:…]`) and unbracketed text yield nothing instead of leaking
    /// brackets into the lyrics.
    static func parse(_ raw: Substring) -> [LyricLine] {
        var timestamps: [Substring] = []
        var body = raw[...]
        while body.hasPrefix("["), let close = body.firstIndex(of: "]") {
            let tag = body[body.index(after: body.startIndex)..<close]
            let parts = tag.split(whereSeparator: { $0 == ":" || $0 == "." })
            guard parts.count >= 2, parts.allSatisfy({ !$0.isEmpty && Double($0) != nil }) else { return [] }
            timestamps.append(tag)
            body = body[body.index(after: close)...]
        }
        guard let first = timestamps.first else { return [] }
        let text = String(body).trimmingCharacters(in: .whitespaces)
        return timestamps.map { LyricLine(time: String($0), text: text) }
    }
}

/// Codable for queue persistence: only the timestamp and text round-trip —
/// decoding rebuilds each line through init(time:text:), so the derived
/// seconds and the per-render UUID identity regenerate from the stored
/// spelling instead of persisting them.
extension LyricLine: Codable {
    private enum Keys: String, CodingKey { case time, text }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: Keys.self)
        self.init(time: try container.decode(String.self, forKey: .time),
                  text: try container.decode(String.self, forKey: .text))
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: Keys.self)
        try container.encode(time, forKey: .time)
        try container.encode(text, forKey: .text)
    }
}

/// Lyrics font scale (three steps, like YouTube Music's larger-lyrics
/// setting): the active line and the rest grow together from the view's
/// base sizes. Pure helpers so the core test layer can pin the cycle and
/// the point sizes.
enum LyricScale {
    static let steps: [Double] = [1.0, 1.25, 1.5]

    /// Next step in the cycle; an off-grid value snaps forward, the top
    /// wraps back to standard.
    static func next(after current: Double) -> Double {
        if let index = steps.firstIndex(where: { $0 > current + 0.001 }) { return steps[index] }
        return steps[0]
    }

    static func activeSize(for scale: Double) -> Double { 22 * scale }
    static func restSize(for scale: Double) -> Double { 20 * scale }

    static func label(for scale: Double) -> String {
        switch scale {
        case ...0.9: return "小"
        case ...1.1: return "标准"
        default: return "大"
        }
    }
}
