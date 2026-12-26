import Foundation

struct LyricLine: Identifiable {
    let id = UUID()
    let seconds: Double
    let time: String
    let text: String

    init(time: String, text: String) {
        self.init(time: time, text: text, seconds: Self.timestamp(time[...]) ?? 0)
    }

    private init(time: String, text: String, seconds: Double) {
        self.time = time
        self.text = text
        self.seconds = seconds
    }

    // Clean only the displayed edges. Keep cue IDs, timing, cached source and interior text intact.
    static func displayText(_ raw: String) -> String {
        func decoration(_ c: Character) -> Bool {
            if c.isWhitespace { return true }
            switch c.unicodeScalars.first?.value {
            case 0x2669, 0x266A, 0x266B, 0x266C, 0x1F3B5, 0x1F3B6, 0x1F3BC: return true
            default: return false
            }
        }
        return raw.split(whereSeparator: \.isNewline).compactMap { row -> String? in
            var content = row.drop(while: decoration)
            while let last = content.last, decoration(last) { content.removeLast() }
            return content.isEmpty ? nil : String(content)
        }.joined(separator: "\n")
    }

    private static func timestamp(_ time: Substring) -> Double? {
        let parts = time.split(omittingEmptySubsequences: false) { $0 == ":" || $0 == "." }
        guard (2...3).contains(parts.count),
              parts.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy { (48...57).contains($0) } }),
              let minutes = Double(parts[0]), let seconds = Double(parts[1]) else { return nil }
        let fraction = parts.count == 3 ? Double("0.\(parts[2])") ?? 0 : 0
        let value = minutes * 60 + seconds + fraction
        return value.isFinite ? value : nil
    }

    /// One LRC line can carry several timestamps (`[00:08.34][00:32.45]text`),
    /// each becoming its own timed line; metadata tags (`[ti:…]`,
    /// `[offset:…]`) and unbracketed text yield nothing instead of leaking
    /// brackets into the lyrics.
    static func parse(_ raw: Substring) -> [LyricLine] {
        var timestamps: [(tag: Substring, seconds: Double)] = []
        var body = raw[...]
        while body.hasPrefix("["), let close = body.firstIndex(of: "]") {
            let tag = body[body.index(after: body.startIndex)..<close]
            guard let seconds = timestamp(tag) else { return [] }
            timestamps.append((tag, seconds))
            body = body[body.index(after: close)...]
        }
        guard !timestamps.isEmpty else { return [] }
        let text = String(body).trimmingCharacters(in: .whitespaces)
        return timestamps.map { LyricLine(time: String($0.tag), text: text, seconds: $0.seconds) }
    }

    /// feat 100 (B站 CC/AI 字幕当歌词): converts subtitle cues into timed
    /// lyric lines, mirroring the worker `lyrics_text` path. Each cue's
    /// start time is spelled in the same `[mm:ss.xx]` LRC format the
    /// timestamp parser accepts, so the resulting line re-parses to its
    /// own cue start exactly (pure math on integer hundredths — no float
    /// formatting drift). Blank cues were already dropped upstream by
    /// PlaybackState.sanitizedSubtitles.
    static func lines(fromSubtitleCues cues: [SubtitleCue]) -> [LyricLine] {
        cues.compactMap { cue -> LyricLine? in
            guard let total = Int(exactly: (cue.from * 100).rounded()), total >= 0 else { return nil }
            let time = String(format: "%02d:%02d.%02d", total / 6000, (total % 6000) / 100, total % 100)
            return LyricLine(time: time, text: cue.text, seconds: cue.lyricSeconds)
        }.sorted { $0.seconds < $1.seconds }
    }

    /// feat 210 (CC 双语对照): binds each translation line to the primary
    /// line it overlays — the closest primary line within the strict 0.5s
    /// window (|delta| < 0.5, so exactly-at-threshold pairs stay unbound
    /// and drop). Two cue tracks rarely share identical start times
    /// (millisecond drift between separately-authored streams), while the
    /// lyrics view looks translations up by the primary line's exact
    /// seconds, so unbinding by rewriting seconds onto the primary line's
    /// value is what makes the dictionary lookup hit. Unmatched
    /// translation lines (interludes, timing disagreements) are dropped —
    /// the render layer treats a missing key as "no translation for this
    /// line". Pure function, core-test fixture walks the same entry.
    static func alignTranslationLines(primary: [LyricLine], translation: [LyricLine]) -> [LyricLine] {
        guard !primary.isEmpty else { return [] }
        // Both cue arrays are in timestamp order. Keep the earlier line on ties.
        var index = 0
        return translation.compactMap { line in
            while index + 1 < primary.count,
                  primary[index + 1].seconds == primary[index].seconds ||
                    abs(primary[index + 1].seconds - line.seconds) < abs(primary[index].seconds - line.seconds) {
                index += 1
            }
            let nearest = primary[index]
            guard abs(nearest.seconds - line.seconds) < 0.5 else { return nil }
            return LyricLine(time: nearest.time, text: line.text, seconds: nearest.seconds)
        }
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

enum LyricScale {
    static let steps: [Double] = [1.0, 1.25, 1.5]

    // A change of active line must not change wrapping or move the rows around it.
    static func fontSize(for scale: Double) -> Double { 27 * scale }
    static func translationSize(for scale: Double) -> Double { 16 * scale }

    static func label(for scale: Double) -> String {
        switch scale {
        case 1.25: return "大"
        case 1.5: return "特大"
        default: return "标准"
        }
    }

    static func opacity(distance: Int) -> Double {
        switch distance {
        case 0: return 1.0
        case 1: return 0.58
        case 2: return 0.46
        default: return 0.38
        }
    }
}

/// feat 184 逐字歌词卡拉OK扫光: the immersive active line lights up
/// character by character as the playhead moves through it (two-layer
/// Text, the lit prefix drawn over the full dimmed line — same font, same
/// layout, so the overlay is pixel-aligned). Pure helpers so the core
/// test layer pins the interpolation and the boundary semantics.
enum KaraokeSweep {
    /// When a line stops being "current": the next line's start (LRC/CC
    /// semantics — a line ends exactly when the next one begins). The last
    /// line, and any line whose neighbor is not strictly later (disordered
    /// or duplicate timestamps), gets a fixed 10s coverage window instead,
    /// so the sweep never hangs on a degenerate interval.
    static func lineEnd(in lines: [LyricLine], at index: Int) -> Double {
        guard lines.indices.contains(index) else { return 0 }
        let start = lines[index].seconds
        if lines.indices.contains(index + 1) {
            let next = lines[index + 1].seconds
            if next > start { return next }
        }
        return start + 10
    }

    /// How many characters (code points, matching `text.count` so the
    /// prefix slicing and the count share one definition) are lit at `now`.
    /// Before the start nothing is lit; past the end — and on zero/negative
    /// duration lines once they have begun — everything is; inside the
    /// line the progress is linear, floored to whole characters and
    /// clamped. The exact-equality endpoints are deliberate semantics:
    /// at `start` nothing has swept yet, at `end` the line is complete.
    static func highlightedCount(length count: Int, start: Double, end: Double, now: Double) -> Int {
        guard count > 0 else { return 0 }
        guard now >= start else { return 0 }
        guard end > start, now < end else { return count }
        let ratio = (now - start) / (end - start)
        let lit = Int((ratio * Double(count)).rounded(.down))
        return min(max(lit, 0), count)
    }
}
