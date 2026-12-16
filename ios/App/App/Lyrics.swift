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
            return LyricLine(time: time, text: cue.text)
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
            return LyricLine(time: nearest.time, text: line.text)
        }
    }

    /// feat 180 锁屏歌词: the text to show on the Lock Screen card for the
    /// line at `index`. Out-of-range and whitespace-only lines (interlude
    /// "♪" placeholders included) yield nil so the card shows nothing
    /// instead of an empty or padded row — the caller decides whether a
    /// nil means "skip the push" (toggle off / no activity) or "hide the
    /// row" (UI reads the same nil from ContentState.lyricLine).
    static func lockScreenText(in lines: [LyricLine], at index: Int) -> String? {
        guard lines.indices.contains(index) else { return nil }
        let text = lines[index].text.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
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

/// The immersive lyrics mode (YouTube Music's immersive lyrics): the
/// chrome hides and the active line grows past even the largest font
/// step while lines away from the playhead fade. Pure helpers so the
/// core test layer pins the lift and the fade curve.
extension LyricScale {
    /// The immersive sizes lift the scaled ones multiplicatively, so the
    /// three-step font-scale preference keeps meaning in this mode too.
    static func immersiveActiveSize(for scale: Double) -> Double { activeSize(for: scale) * 1.45 }
    static func immersiveRestSize(for scale: Double) -> Double { restSize(for: scale) * 1.45 }

    /// One-shot drill seed for smoke 22: the probe plants the flag before
    /// presenting the lyrics sheet and the sheet's onAppear consumes (and
    /// clears) it. The view keeps `immersive` as session-local @State — the
    /// product semantics stay "reopening returns to the plain mode", and
    /// @State cannot be driven from outside the view, so this UserDefaults
    /// key is the only reachable entry point for the smoke layer.
    enum LyricsImmersiveSeed {
        static let key = "lyricsImmersiveSeed"

        static func plant(_ value: Bool) {
            UserDefaults.standard.set(value, forKey: key)
        }

        /// Read-and-clear: the seed is one-shot by design, so a stale key can
        /// never leak the immersive mode into a later normal launch.
        static func consume() -> Bool {
            let value = UserDefaults.standard.bool(forKey: key)
            if value { UserDefaults.standard.removeObject(forKey: key) }
            return value
        }

        /// The probe's net-zero restore. `consume` already clears on a
        /// successful presentation; this covers the failed-presentation case
        /// (46869700868) where onAppear never ran and the key would otherwise
        /// leak across smoke rounds.
        static func clear() {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    /// The fade by line distance from the playhead: the active line is
    /// full, neighbors step down, and everything past the second neighbor
    /// rests at the floor. Negative distances are caller bugs (the view
    /// passes absolute index gaps) and fall to the floor — never rendered
    /// as the active line's full brightness.
    static func immersiveOpacity(distance: Int) -> Double {
        switch distance {
        case ..<0: return 0.25
        case 0: return 1.0
        case 1: return 0.7
        case 2: return 0.45
        default: return 0.25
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
    static func highlightedCount(text: String, start: Double, end: Double, now: Double) -> Int {
        let count = text.count
        guard count > 0 else { return 0 }
        guard now >= start else { return 0 }
        guard end > start, now < end else { return count }
        let ratio = (now - start) / (end - start)
        let lit = Int((ratio * Double(count)).rounded(.down))
        return min(max(lit, 0), count)
    }
}

/// 歌词分享卡片 (YTM 的 share-lyrics): 卡片装当前行前后各 context 行的
/// 窗口, 页脚标题超长截断。纯函数让核心层钉住裁剪边界——窗口以
/// [start, end) 半开区间返回, 空词表给空卡片而不是崩溃。
enum LyricShareCard {
    /// The windowed index range around the active line. The active index
    /// clamps into the list (out-of-range callers are probe/scroll bugs,
    /// never a reason to crash the sheet), a zero context renders just the
    /// active line while a negative one yields the empty (0, 0) range, and
    /// an empty lyric list does the same so the sheet can show its
    /// fallback instead.
    static func window(count: Int, activeIndex: Int, context: Int) -> (start: Int, end: Int) {
        guard count > 0, context >= 0 else { return (0, 0) }
        let active = min(max(activeIndex, 0), count - 1)
        return (max(active - context, 0), min(active + context + 1, count))
    }

    /// The card's highlighted row index: the clamped active line minus the
    /// window start, so the highlight always lands inside the rendered
    /// window (an empty list yields 0 for the sheet's fallback).
    static func activeOffset(count: Int, activeIndex: Int, context: Int) -> Int {
        guard count > 0, context >= 0 else { return 0 }
        let active = min(max(activeIndex, 0), count - 1)
        return active - max(active - context, 0)
    }

    /// The card footer's title line: anything past the limit folds to the
    /// first characters plus an ellipsis, so a CJK long title can't blow
    /// the static layout. Short titles (and the empty title) pass through.
    static func headline(_ text: String, limit: Int = 18) -> String {
        guard text.count > limit else { return text }
        return String(text.prefix(limit)) + "…"
    }
}
