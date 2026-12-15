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

/// One danmaku comment (Bilibili's signature scrolling overlay): the
/// second it appears, its display mode (1-3 scroll, 4 bottom-fixed, 5
/// top-fixed), its packed RGB color, and the text. The sender rides the
/// dm attribute line's sixth field — feat 168 发送者屏蔽 reads it to
/// drop one user's comments everywhere. A var with a default so the
/// memberwise initializer keeps compiling every pre-168 construction
/// site; the parser always passes it explicitly.
struct Danmaku: Equatable {
    let seconds: Double
    let mode: Int
    let color: Int
    let text: String
    var sender: String = ""
    /// feat 169 弹幕列表合并相同内容: the merged run's size — one means
    /// the comment stands alone. A var with a default so the memberwise
    /// initializer keeps compiling every pre-169 construction site (same
    /// design as Danmaku.sender).
    var dupCount: Int = 1
}

/// Parses Bilibili's dm/list.so XML (Foundation-only, core-testable): one
/// `<d p="time,mode,fontSize,color,pool,sender,dmid">text</d>` per comment.
/// A string scan instead of XMLParser keeps the failure mode total-and-
/// simple — malformed attributes and empty texts drop out one entry at a
/// time rather than aborting the whole file.
enum DanmakuParser {
    static func parse(_ data: Data) -> [Danmaku] {
        guard let xml = String(data: data, encoding: .utf8) else { return [] }
        var result: [Danmaku] = []
        var cursor = xml.startIndex
        while let attrStart = xml.range(of: "<d p=\"", range: cursor..<xml.endIndex) {
            guard let attrEnd = xml.range(of: "\">", range: attrStart.upperBound..<xml.endIndex) else { break }
            let attrs = String(xml[attrStart.upperBound..<attrEnd.lowerBound])
            guard let close = xml.range(of: "</d>", range: attrEnd.upperBound..<xml.endIndex) else { break }
            let text = unescaped(String(xml[attrEnd.upperBound..<close.lowerBound]))
            if let entry = danmaku(attrs: attrs, text: text) {
                result.append(entry)
            }
            cursor = close.upperBound
        }
        return result.sorted { $0.seconds < $1.seconds }
    }

    /// One entry's attribute line + text; nil for truncated attribute
    /// lines (the documented format carries at least
    /// time,mode,fontSize,color,pool,sender,dmid), unparsable fields,
    /// blank texts, and the code/BTS modes (6-9) the player cannot render.
    static func danmaku(attrs: String, text: String) -> Danmaku? {
        let fields = attrs.split(separator: ",", omittingEmptySubsequences: false)
        guard fields.count >= 7,
              let seconds = Double(fields[0]),
              seconds.isFinite, seconds >= 0,
              let mode = Int(fields[1]),
              let color = Int(fields[3]),
              (1...5).contains(mode),
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        // The documented attribute line carries the sender in field six
        // (time,mode,fontSize,color,pool,sender,dmid) — the guard above
        // requires all seven, so the index is always in bounds.
        return Danmaku(seconds: seconds, mode: mode, color: color, text: text,
                       sender: String(fields[5]))
    }

    /// The five entities the dm XML actually carries; &amp; last so the
    /// escaped forms it guards survive one pass.
    static func unescaped(_ text: String) -> String {
        var out = text
        out = out.replacingOccurrences(of: "&lt;", with: "<")
        out = out.replacingOccurrences(of: "&gt;", with: ">")
        out = out.replacingOccurrences(of: "&quot;", with: "\"")
        out = out.replacingOccurrences(of: "&#39;", with: "'")
        out = out.replacingOccurrences(of: "&apos;", with: "'")
        out = out.replacingOccurrences(of: "&amp;", with: "&")
        return out
    }
}

/// One overlay row at one playback moment: a stable full-list identity
/// (the overlay's ForEach key), the comment, its lane, and how long it has
/// been on screen. A struct rather than a tuple because SwiftUI's ForEach
/// ids travel by keypath and keypaths cannot reference tuple members.
struct DanmakuEntry {
    let id: Int
    let comment: Danmaku
    let lane: Int
    let elapsed: Double
}

/// The overlay's render contract, kept pure so the core test layer pins it:
/// which comments a moment shows, which lane each scrolls in, and how far
/// across the screen it has travelled.
enum DanmakuLayout {
    static let laneCount = 6

    /// How long one comment stays on screen (seconds). The overlay's
    /// travel duration and the parser's visibility window both derive from
    /// this; the core test layer pins it so the literal in the function
    /// signatures cannot drift away from the constant the view reads.
    static let window: Double = 6

    /// Lanes are assigned from the full list's index — the archive is
    /// time-ordered, so this round-robins comments across lanes by arrival
    /// and, critically, stays stable as playback advances (an index taken
    /// from the visible window alone would re-lane a comment mid-flight
    /// every time an older one expired).
    static func entries(on danmaku: [Danmaku], at seconds: Double, window: Double = DanmakuLayout.window,
                        limit: Int = 0, include: (Danmaku, Int) -> Bool = { _, _ in true }) -> [DanmakuEntry] {
        guard seconds.isFinite, window > 0 else { return [] }
        var start = 0
        var end = danmaku.count
        while start < end {
            let middle = start + (end - start) / 2
            if seconds - danmaku[middle].seconds >= window {
                start = middle + 1
            } else {
                end = middle
            }
        }
        var result: [DanmakuEntry] = []
        for index in start..<danmaku.count {
            let entry = danmaku[index]
            guard entry.seconds <= seconds else { break }
            let lane = index % laneCount
            guard include(entry, lane) else { continue }
            result.append(DanmakuEntry(id: index, comment: entry, lane: lane, elapsed: seconds - entry.seconds))
            if limit > 0 && result.count == limit { break }
        }
        return result
    }

    /// Travel fraction through the window (0 = just entered, 1 = expiring);
    /// the view maps this straight onto right-to-left offset.
    static func progress(elapsed: Double, window: Double) -> Double {
        min(max(elapsed / window, 0), 1)
    }

    /// The packed 0xRRGGBB the dm attribute line carries, split into
    /// 0-1 channels; core layer has no SwiftUI, so the view converts.
    static func colorChannels(for packed: Int) -> (red: Double, green: Double, blue: Double) {
        (red: Double((packed >> 16) & 0xFF) / 255,
         green: Double((packed >> 8) & 0xFF) / 255,
         blue: Double(packed & 0xFF) / 255)
    }
}

/// Bilibili's danmaku settings drawer, kept pure so the core test layer
/// pins it: a stepped opacity cycle, a speed multiplier that derives the
/// travel window from the base one, and per-display-mode switches that
/// mirror the site's 滚动/顶部/底部 toggles. The site persists these per
/// account; this app has no accounts, so feat 46 stands UserDefaults in —
/// opacity/speed ride the model with a persisted write per tap, while the
/// mode switches stay session-local.
enum DanmakuSettings {
    /// Stepped values instead of sliders: the three steps label cleanly
    /// and the core cycle test can pin both ends, matching how the app's
    /// other steppers (font scale) work.
    static let opacities: [Double] = [1.0, 0.8, 0.5]
    static let speeds: [Double] = [0.75, 1.0, 1.5]

    static func nextOpacity(after current: Double) -> Double {
        cycle(current, through: opacities)
    }

    static func nextSpeed(after current: Double) -> Double {
        cycle(current, through: speeds)
    }

    private static func cycle(_ current: Double, through values: [Double]) -> Double {
        // Walk by array position, not magnitude: these cycles descend
        // (opacity 1.0→0.8→0.5), unlike the font scale's ascending steps,
        // so "next bigger value" would deadlock on the first entry.
        if let index = values.firstIndex(where: { abs($0 - current) < 0.001 }) {
            return values[(index + 1) % values.count]
        }
        return values[0]
    }

    static func opacityLabel(for opacity: Double) -> String {
        switch opacity {
        case ...0.6: return "淡"
        case ...0.9: return "半"
        default: return "实"
        }
    }

    static func speedLabel(for speed: Double) -> String {
        switch speed {
        case ...0.9: return "慢速"
        case ...1.1: return "标准"
        default: return "快速"
        }
    }

    /// One comment's travel window: faster playback of the lane stream
    /// shortens the stay. Deriving from the base constant keeps the
    /// parser's visibility window and the overlay's drift in lockstep.
    static func travelWindow(speedScale: Double) -> Double {
        DanmakuLayout.window / speedScale
    }

    /// The site's three display-mode switches, collapsed onto the modes
    /// the parser admits: scrolling (modes 1-3), top-fixed (5), and
    /// bottom-fixed (4).
    static func allows(mode: Int, scrolling: Bool, top: Bool, bottom: Bool) -> Bool {
        switch mode {
        case ...3: return scrolling
        case 4: return bottom
        default: return top
        }
    }

    /// The site's 屏蔽词 keyword block: a comment survives the overlay only
    /// when none of the saved keywords appears inside its text (substring
    /// match, same semantics as the drawer's word list). Empty keywords are
    /// skipped so a blank field entry can never silently nuke every
    /// comment, and the check is any-of — one hit is enough to filter.
    static func survivesKeywords(_ text: String, blocked: [String]) -> Bool {
        blocked.allSatisfy { keyword in
            keyword.isEmpty || !text.contains(keyword)
        }
    }

    /// feat 168 发送者屏蔽: a comment survives when its sender is not in
    /// the blocked set — exact-name match (Bilibili's dm sender is a user
    /// ID, so substring matching would be wrong here, unlike the keyword
    /// list's text semantics). An empty sender always survives so a
    /// mangled store can never nuke every comment the way a blank
    /// keyword would.
    static func survivesSender(_ sender: String, blocked: Set<String>) -> Bool {
        sender.isEmpty || !blocked.contains(sender)
    }

    /// feat 144 弹幕列表: one comment as the drawer's list panel shows it —
    /// the moment it appears (the comment's video-time onset plus the 校时
    /// offset, the same instant the overlay renders it), its text, and its
    /// packed RGB color.
    struct DanmakuListRow: Equatable {
        let seconds: Double
        let text: String
        let color: Int
        /// feat 168: the row's sender — the panel shows it dimmed and the
        /// row's trailing 屏蔽 capsule flips it into the blocked set. A var
        /// with a default so the memberwise initializer keeps compiling
        /// every pre-168 construction site (same design as Danmaku.sender).
        var sender: String = ""
        /// feat 169: the merged run's size, carried straight from the
        /// merged source — one means the row stands alone (no badge).
        var dupCount: Int = 1
    }

    /// feat 169 弹幕列表合并相同内容: collapses runs of same-text comments
    /// within `window` seconds of the run's head into one comment whose
    /// dupCount carries the run size — the row keeps the earliest comment's
    /// identity (its seconds/mode/color/sender), so a merged run still
    /// seeks to where the room first said it. The input must already be in
    /// the parser's time order (DanmakuParser.parse sorts); the window
    /// counts from the run's head, not the previous member, so a slow drip
    /// of repeats stays one row rather than growing an unbounded tail. The
    /// overlay keeps rendering every comment — this only shapes the list
    /// panel, where repeated spam reads as one line plus an "xN" badge.
    static func mergedByContent(_ danmaku: [Danmaku], window: Double = 30) -> [Danmaku] {
        var out: [Danmaku] = []
        for comment in danmaku {
            if let last = out.last,
               last.text == comment.text,
               comment.seconds - last.seconds <= window {
                out[out.count - 1].dupCount += 1
            } else {
                out.append(comment)
            }
        }
        return out
    }

    /// The list panel's rows: the same keyword filter the overlay applies
    /// (the list never advertises a comment the 屏蔽词 list bans), each
    /// survivor's onset shifted by the 校时 offset, and the parser's time
    /// order preserved — a filter over a sorted list stays sorted. Mode
    /// toggles and density/area caps deliberately don't apply: they shape
    /// the lane grid, not what the room said.
    static func listRows(_ danmaku: [Danmaku], blocked: [String],
                         senders: Set<String> = [], offset: Double) -> [DanmakuListRow] {
        // The list trusts only the walk's own offset steps — a foreign
        // value sanitizes to 0s here, the same gate the overlay rides —
        // and a negative shift whose onset lands before zero is dropped:
        // the clock column never shows a negative time. The default
        // senders param keeps every pre-168 call site compiling.
        let sanitized = sanitizedOffset(offset)
        return danmaku
            .filter { survivesKeywords($0.text, blocked: blocked) }
            .filter { survivesSender($0.sender, blocked: senders) }
            .map { DanmakuListRow(seconds: $0.seconds + sanitized, text: $0.text, color: $0.color, sender: $0.sender, dupCount: $0.dupCount) }
            .filter { $0.seconds >= 0 }
    }

    /// One comment's opacity: the drawer's setting fades every comment,
    /// on top of the color the dm attribute carries.
    static func renderedOpacity(base: Double, setting: Double) -> Double {
        min(max(base * setting, 0.1), 1.0)
    }

    /// The site's 密度 stepper: the four steps cap how many comments may be
    /// on screen at once (0 = 不限, otherwise fractions of a 24-entry busy
    /// room: ¼屏/½屏/¾屏). Applied after the keyword filter so blocked
    /// comments never count toward the cap, and after the mode filter for
    /// the same reason — the cap only spends its budget on comments the
    /// drawer actually shows.
    static let densityCaps: [Int] = [0, 6, 12, 18]

    /// Entries arrive in list (time) order, so the kept prefix is the
    /// earliest-arriving comments and later ones drop off the right edge —
    /// the site's own behavior when the room floods. A cap of 0 or less is
    /// unlimited and a cap at or above the count changes nothing, so a
    /// mangled persisted value can never silently blank the screen.
    static func densityCapped(_ entries: [DanmakuEntry], cap: Int) -> [DanmakuEntry] {
        guard cap > 0, entries.count > cap else { return entries }
        return Array(entries.prefix(cap))
    }

    static func nextDensityCap(after current: Int) -> Int {
        // Int-native walk: the opacity/speed cycle above is Double-typed,
        // so reusing it would force the cap through Double round-trips.
        if let index = densityCaps.firstIndex(where: { $0 == current }) {
            return densityCaps[(index + 1) % densityCaps.count]
        }
        return densityCaps[0]
    }

    static func densityLabel(for cap: Int) -> String {
        switch cap {
        case 0: return "不限"
        case ...6: return "¼屏"
        case ...12: return "½屏"
        default: return "¾屏"
        }
    }

    /// feat 45 弹幕字号: the comment glyph's size multiplier, cycled in the
    /// drawer (标准 → 大 → 小). The overlay's base 15pt is pinned by
    /// fontScaledSize so the drawer label and the rendered glyph never
    /// drift apart.
    static let fontScales: [Double] = [1.0, 1.4, 0.8]

    static func nextFontScale(after current: Double) -> Double {
        // Same firstIndex walk as the density cap; the values ride
        // UserDefaults' exact Double round-trip, so equality holds.
        if let index = fontScales.firstIndex(where: { $0 == current }) {
            return fontScales[(index + 1) % fontScales.count]
        }
        return fontScales[0]
    }

    static func fontScaleLabel(for scale: Double) -> String {
        switch scale {
        case ...0.9: return "小"
        case ...1.2: return "标准"
        default: return "大"
        }
    }

    static func fontScaledSize(base: Double, scale: Double) -> Double {
        // A mangled or zero persisted scale renders at the base size rather
        // than blanking or exploding the glyphs.
        guard scale > 0 else { return base }
        return base * scale
    }

    /// feat 46 弹幕设置持久化: opacity/speed survive launches through
    /// UserDefaults, so a mangled stored value must fall back to the B站
    /// default instead of wedging the cycle walk — the walk only recognizes
    /// its own steps, so a foreign value would silently send every tap to
    /// the first step forever. The tolerance mirrors the cycle's walk, so a
    /// value the cycle accepts as current is exactly a value the sanitizer
    /// accepts as stored.
    static func sanitizedOpacity(_ raw: Double) -> Double {
        knownStep(raw, in: opacities, fallback: 1.0)
    }

    static func sanitizedSpeed(_ raw: Double) -> Double {
        knownStep(raw, in: speeds, fallback: 1.0)
    }

    private static func knownStep(_ raw: Double, in values: [Double], fallback: Double) -> Double {
        values.contains { abs($0 - raw) < 0.001 } ? raw : fallback
    }

    /// feat 48 弹幕校时 (B站's danmaku timeline offset): when a comment
    /// track drifts against the audio, the whole timeline shifts instead of
    /// each entry. The stepped presets mirror the drawer's other chips —
    /// 0s / +3s / -3s, cycled — where positive delays every comment (弹幕
    /// 比画面快时校回来) and negative advances them. Sanitizing keeps the
    /// same contract as opacity/speed: only the walk's own steps survive a
    /// persisted round-trip, so a mangled value opens at 0s instead of
    /// wedging the cycle or silently blanking the overlay forever.
    static let offsets: [Double] = [0, 3, -3]

    static func nextOffset(after current: Double) -> Double {
        if let index = offsets.firstIndex(where: { abs($0 - current) < 0.001 }) {
            return offsets[(index + 1) % offsets.count]
        }
        return offsets[0]
    }

    static func offsetLabel(for offset: Double) -> String {
        switch offset {
        case ..<(-0.001): return "校时 \(Int(offset))s"
        case 0.001...: return "校时 +\(Int(offset))s"
        default: return "校时 0s"
        }
    }

    static func sanitizedOffset(_ raw: Double) -> Double {
        // NaN fails every tolerance compare, so knownStep's walk alone
        // would hand the cycle a foreign current and fall to step 0 —
        // correct outcome, but the persisted key must not hold NaN.
        guard raw.isFinite else { return 0 }
        return knownStep(raw, in: offsets, fallback: 0)
    }

    /// The overlay samples the player's clock through this shift: a
    /// comment whose video-time onset is t renders at t + offset, so at any
    /// sample instant the parser sees the clock pulled back by offset.
    /// Pausing freezes the shifted clock and seeking re-derives from the
    /// new position exactly as before — the shift lives at one point.
    static func shiftedClock(_ seconds: Double, offset: Double) -> Double {
        seconds - offset
    }

    /// feat 90 弹幕显示区域 (B站's 显示区域): the drawer's three-step
    /// ratio caps the vertical span of the lane grid — 全屏 / ½屏 / ¼屏.
    /// The overlay keeps its fixed lane rows and hides any lane the ratio
    /// no longer admits (see areaCapped), matching the site's behavior of
    /// squeezing the comment stream into the upper band instead of
    /// rescaling glyphs.
    static let areaRatios: [Double] = [1.0, 0.5, 0.25]

    static func nextAreaRatio(after current: Double) -> Double {
        // Same firstIndex walk as the density cap's Int cycle: the values
        // ride UserDefaults' exact Double round-trip, so equality holds.
        if let index = areaRatios.firstIndex(where: { $0 == current }) {
            return areaRatios[(index + 1) % areaRatios.count]
        }
        return areaRatios[0]
    }

    static func areaLabel(for ratio: Double) -> String {
        switch ratio {
        case 0.9...: return "全屏"
        case 0.4..<0.9: return "½屏"
        default: return "¼屏"
        }
    }

    /// How many of the layout's lanes the ratio still admits: Int(total ×
    /// ratio) floored, never below one — at ¼屏 a six-lane grid keeps
    /// exactly one row rather than vanishing. The walk's tolerance is
    /// exact-typed like nextAreaRatio, so a mangled persisted value is the
    /// sanitizer's problem, not the lane count's.
    static func areaLanes(ratio: Double, total: Int) -> Int {
        guard ratio > 0 else { return total }
        return max(1, Int((Double(total) * ratio).rounded(.down)))
    }

    static func sanitizedAreaRatio(_ raw: Double) -> Double {
        knownStep(raw, in: areaRatios, fallback: 1.0)
    }

    /// The display-area cap applied to the entry stream: entries whose
    /// lane the ratio no longer admits drop out entirely, except the
    /// bottom-fixed mode-4 comments — their identity is hugging the lower
    /// edge, so pulling them up into the band would misplace the very
    /// comments the site keeps pinned. Runs before the density cap so
    /// hidden entries never spend the visible budget, mirroring how the
    /// keyword filter precedes the cap.
    static func areaCapped(_ entries: [DanmakuEntry], ratio: Double) -> [DanmakuEntry] {
        let lanes = areaLanes(ratio: ratio, total: DanmakuLayout.laneCount)
        return entries.filter { $0.comment.mode == 4 || $0.lane < lanes }
    }
}

/// feat 107 弹幕高能条: B站 progress bar's 高能条 — the comment-density
/// miniature under the scrubber. The archive splits into equal time
/// buckets, each normalized against the busiest bucket, so the strip is a
/// pure shape read off data the player already holds (no extra request).
/// Kept pure so the core test layer pins the bucketing, and so the player
/// page can recompute per render without touching playback state.
enum DanmakuHeat {
    /// 48 buckets ≈ one per 10 s on a 8-minute track: fine enough to show
    /// the t=0 comment burst as a spike, coarse enough that the strip's
    /// ~1.5pt bars stay drawable at the player column's width.
    static let defaultBucketCount = 48

    /// One density value per bucket in 0...1, normalized against the
    /// busiest bucket (the site's own high-contrast read: the peak bar is
    /// full height, everything else scales down). Comments past the
    /// duration, negative, or non-finite drop out — the archive can
    /// outlive a trimmed stream tail. Empty inputs, a non-positive
    /// duration (the free-floating clock state), or a duration that no
    /// comment lands inside return [] so the strip hides instead of
    /// rendering a flat line.
    static func buckets(danmaku: [Danmaku], duration: Double, bucketCount: Int = defaultBucketCount) -> [Double] {
        guard bucketCount > 0, duration > 0, !danmaku.isEmpty else { return [] }
        var counts = [Double](repeating: 0, count: bucketCount)
        var peak = 0.0
        for comment in danmaku {
            guard comment.seconds.isFinite, comment.seconds >= 0, comment.seconds < duration else { continue }
            let index = min(Int(comment.seconds / duration * Double(bucketCount)), bucketCount - 1)
            counts[index] += 1
            peak = max(peak, counts[index])
        }
        guard peak > 0 else { return [] }
        return counts.map { $0 / peak }
    }
}
