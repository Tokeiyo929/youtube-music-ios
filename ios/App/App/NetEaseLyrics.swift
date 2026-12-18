import Foundation

/// LRC 歌词回退源（网易云公开接口）：B 站视频大多没有 CC 字幕，字幕腿
/// 空手而归时按标题搜歌换 LRC 歌词，tlyric 顺路带回译文。
/// music.163.com 的无签名 web API，标准 GET + 浏览器 UA 即可（本地
/// curl 已实证形状：search 返回 result.songs[]，lyric 返回 lrc/tlyric
/// 的 .lyric 字段）。纯函数（清洗/选歌）与 IO 分离，core 车道钉纯函数。
enum NetEaseLyrics {
    struct Song: Equatable {
        let id: Int
        let name: String
        let artist: String
        let durationMS: Int
    }

    struct LrcLyrics: Equatable {
        let lines: [LyricLine]
        let translations: [Double: String]
    }

    /// 搜索词清洗：剥掉 B 站标题的包裹段（全半角方括号/圆括号整段连同
    /// 内容），空白压成单空格，修边。剥完为空（全包裹标题）退回原词；
    /// 原词空白为 nil，调用方跳过 LRC 腿。纯函数，core 钉。
    static func cleanQuery(_ title: String) -> String? {
        var result = ""
        var depth = 0
        for character in title {
            switch character {
            case "【", "[", "（", "(":
                depth += 1
            case "】", "]", "）", ")":
                depth = max(0, depth - 1)
            default:
                if depth == 0 { result.append(character) }
            }
        }
        let collapsed = result.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        let text = collapsed.isEmpty ? title.trimmingCharacters(in: .whitespaces) : collapsed
        return text.isEmpty ? nil : text
    }

    /// 归一化比较：小写 + 去全部空白，让「晴天 」「QingTian」类拼写在
    /// 评分里等价。纯函数。
    static func normalized(_ text: String) -> String {
        text.lowercased().filter { !$0.isWhitespace }
    }

    /// 选歌评分：歌名与清洗词比对为主分——精确等 +100，一方包含另一方
    /// +40；主分为零的歌不选（拉错歌的词比没有更糟）。平分加分项：
    /// 艺人重合 +20（B 站 artist 常是 UP 主名，重合是强信号）；时长
    /// 贴近（±5s +10，±15s +5）。稳定平局先来先得（接口默认按相关度
    /// 排序）。纯函数，core 钉。
    static func pickSong(_ songs: [Song], matching query: String, artist: String, duration: Double) -> Song? {
        let target = normalized(query)
        guard !target.isEmpty else { return nil }
        let artistKey = normalized(artist)
        var best: (song: Song, score: Int)?
        for song in songs {
            let name = normalized(song.name)
            var nameScore = 0
            if name == target { nameScore = 100 }
            else if name.contains(target) || target.contains(name) { nameScore = 40 }
            guard nameScore > 0 else { continue }
            var score = nameScore
            if !artistKey.isEmpty, normalized(song.artist).contains(artistKey)
                || artistKey.contains(normalized(song.artist)) { score += 20 }
            let delta = abs(Double(song.durationMS) / 1000 - duration)
            if delta <= 5 { score += 10 } else if delta <= 15 { score += 5 }
            if best == nil || score > best!.score { best = (song, score) }
        }
        return best?.song
    }

    // MARK: IO

    /// 标准浏览器 UA（中国域名直连，无签名无 Cookie，本地 curl 实证）。
    /// 自持一份，本文件不依赖 BiliDirect，core 车道可独立编译。
    private static let browserUA = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4 Safari/605.1.15"

    private static func get(_ url: URL) async throws -> Data {
        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        request.setValue(browserUA, forHTTPHeaderField: "User-Agent")
        let (data, _) = try await URLSession.shared.data(for: request)
        return data
    }

    /// 搜索（api/search/get，type=1 歌曲面，limit=30）。解码失败或风控
    /// 空体一律抛错，由 lookup 兜成 nil。
    static func search(_ query: String) async throws -> [Song] {
        let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
        guard let address = URL(string: "https://music.163.com/api/search/get?type=1&limit=30&s=" + encoded) else {
            throw URLError(.badURL)
        }
        let wrapper = try JSONDecoder().decode(SearchResponse.self, from: try await get(address))
        return (wrapper.result?.songs ?? []).map { wire in
            Song(id: wire.id ?? 0, name: wire.name ?? "", artist: wire.artists?.first?.name ?? "", durationMS: wire.duration ?? 0)
        }
    }

    /// 歌词（api/song/lyric）。返回未解析的 LRC 原文与译文原文，缺字段
    /// 为空串。
    static func lyricTexts(songID: Int) async throws -> (lrc: String, tlyric: String) {
        guard let address = URL(string: "https://music.163.com/api/song/lyric?lv=1&kv=1&tv=-1&id=" + String(songID)) else {
            throw URLError(.badURL)
        }
        let wrapper = try JSONDecoder().decode(LyricResponse.self, from: try await get(address))
        return (wrapper.lrc?.text ?? "", wrapper.tlyric?.text ?? "")
    }

    /// 编排腿：清洗→搜索→选歌→拉词→解析对齐。任一步落空返回 nil，
    /// 调用方保持「暂无歌词」现状（候选歌没有 LRC 也不降级到次优歌，
    /// 拉错歌的词比没有更糟）。
    static func lookup(title: String, artist: String, duration: Double) async -> LrcLyrics? {
        guard let query = cleanQuery(title) else { return nil }
        guard let songs = try? await search(query),
              let song = pickSong(songs, matching: query, artist: artist, duration: duration),
              let texts = try? await lyricTexts(songID: song.id) else { return nil }
        let lines = LyricLine.parse(texts.lrc[...])
        guard !lines.isEmpty else { return nil }
        let aligned = LyricLine.alignTranslationLines(primary: lines, translation: LyricLine.parse(texts.tlyric[...]))
        return LrcLyrics(lines: lines, translations: Dictionary(aligned.map { ($0.seconds, $0.text) }, uniquingKeysWith: { first, _ in first }))
    }

    // MARK: 解码（宽容：字段缺失走可选项，映射时给默认值）

    private struct SearchResponse: Decodable {
        let result: SearchResult?
    }

    private struct SearchResult: Decodable {
        let songs: [SongWire]?
    }

    private struct SongWire: Decodable {
        let id: Int?
        let name: String?
        let duration: Int?
        let artists: [ArtistWire]?
    }

    private struct ArtistWire: Decodable {
        let name: String?
    }

    private struct LyricResponse: Decodable {
        let lrc: LyricBox?
        let tlyric: LyricBox?
    }

    private struct LyricBox: Decodable {
        let lyric: String?
    }
}
