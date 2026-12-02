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
