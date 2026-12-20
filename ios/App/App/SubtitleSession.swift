import Foundation
import Observation

/// The menu, timeline and optional translation belong to the selected part.
@MainActor @Observable
final class SubtitleSession {
    enum LoadState { case idle, loading, loaded, requiresLogin, failed }

    private(set) var state = LoadState.idle
    private(set) var timeline = SubtitleTimeline([])
    private(set) var lyrics: [LyricLine] = []
    private(set) var languages: [BiliDirectClient.BiliSubtitleLanguage] = []
    private(set) var preferredLanguage = LocalSubtitleLanguageStore.lan() ?? ""
    private(set) var translations: [Double: String] = [:]
    private(set) var revision = UUID()
    @ObservationIgnored private var translationURL: String?
    @ObservationIgnored private var entries: [BiliDirectClient.SubtitleEntry]?
    @ObservationIgnored private var request: Task<Void, Never>?
    /// feat 281: 本次会话已回填缓存的曲 (translate() 译文合并的目标键)。
    @ObservationIgnored private var cachedMedia: (bvid: String, cid: UInt64)?

    var pickerLanguage: String {
        languages.contains { $0.lan == preferredLanguage } ? preferredLanguage : ""
    }

    func reset(keepLanguages: Bool = false) {
        request?.cancel()
        request = nil
        revision = UUID()
        state = .idle
        timeline = SubtitleTimeline([])
        lyrics = []
        translations = [:]
        translationURL = nil
        cachedMedia = nil
        if !keepLanguages {
            entries = nil
            languages = []
        }
    }

    func selectLanguage(_ language: String) {
        preferredLanguage = language
        LocalSubtitleLanguageStore.save(language)
    }

    func load(for track: DemoTrack, using service: MusicService, onLyrics: @escaping @MainActor () -> Void) async {
        let media = track.mediaID
        guard media.bvid != "0", media.cid != 0, timeline.isEmpty, state != .loaded else { return }
        if let request {
            await request.value
            return
        }
        // feat 281 缓存命中零网络腿: 载荷快照直接出词, 离线可读且重复播放
        // 即时; miss 才落清单/CC/LRC 网络腿。命中即 loaded, 词面与时间轴
        // 同源重建 (LyricLine(time:) 从 LRC 串重解秒数, 与首次加载等值)。
        // 可信门: 载荷记 lan 时, ai- 前缀=译文面不可信 (重选主轨);
        // 无 lan 记录 (旧代际快照) 且曲名拉丁=英文视频老载荷多半压着
        // ai-zh 译文轨, 同样不可信。只在 miss 路径修复, 免为修旧缓存
        // 全量重拉中文视频。
        if let payload = LocalLyricsStore.payload(bvid: media.bvid, cid: media.cid), !payload.isEmpty,
           BiliDirectClient.cacheLanTrustworthy(payload.lan, title: track.title) {
            timeline = SubtitleTimeline(payload.cues.map { SubtitleCue(from: $0.from, to: $0.to, text: $0.text) })
            if track.lyrics.isEmpty {
                lyrics = payload.lines.map { LyricLine(time: $0.time, text: $0.text) }
                translations = Dictionary(payload.translations.map { ($0.seconds, $0.text) }, uniquingKeysWith: { first, _ in first })
                if !lyrics.isEmpty { onLyrics() }
            }
            // CC 对照轨 URL 不缓存 (签名会过期); 译文已有缓存段时 translate() 自然免腿。
            translationURL = nil
            cachedMedia = (media.bvid, media.cid)
            state = .loaded
            return
        }
        let id = revision
        let language = preferredLanguage
        state = .loading
        let task = Task {
            defer { if revision == id { request = nil } }
            do {
                let list: [BiliDirectClient.SubtitleEntry]
                if let entries {
                    list = entries
                } else {
                    list = try await service.subtitleEntries(for: media)
                    guard !Task.isCancelled, revision == id else { return }
                    entries = list
                    languages = BiliDirectClient.subtitleLangRows(list)
                }
                let titleLatin = BiliDirectClient.titleIsLatin(track.title)
                guard let primary = BiliDirectClient.pickSubtitleEntry(list, preferredLan: language, titleIsLatin: titleLatin) else {
                    // 清单空(绝大多数 B 站视频的常态)→ LRC 回退;CC 面
                    // 本身无事,回退成败都收 .loaded。
                    await loadLrcFallback(for: track, revision: id, onLyrics: onLyrics)
                    state = .loaded
                    return
                }
                let cues = try await service.subtitleCues(at: primary.subtitleURL)
                guard !Task.isCancelled, revision == id else { return }
                timeline = SubtitleTimeline(cues)
                if track.lyrics.isEmpty {
                    let ccLyrics = LyricLine.lines(fromSubtitleCues: cues)
                    if ccLyrics.isEmpty {
                        // 挂名 CC(有条目但无词行)同样落 LRC 回退。
                        await loadLrcFallback(for: track, revision: id, onLyrics: onLyrics)
                    } else {
                        lyrics = ccLyrics
                        translationURL = BiliDirectClient.pickTranslationEntry(list, primaryLan: primary.lan)?.subtitleURL
                        onLyrics()
                    }
                }
                let effective = track.lyrics.isEmpty ? lyrics : track.lyrics
                LocalLyricsStore.save(bvid: media.bvid, cid: media.cid, payload: .make(cues: cues, lyrics: effective, translations: [:], lan: primary.lan))
                cachedMedia = (media.bvid, media.cid)
                state = .loaded
            } catch {
                guard !Task.isCancelled, revision == id else { return }
                // Retry with a fresh list if a signed subtitle URL has expired.
                entries = nil
                // CC 腿报错(412/登录墙/超时)先试 LRC 回退:拿到词照常出词,
                // 拿不到才落原错误态。
                if await loadLrcFallback(for: track, revision: id, onLyrics: onLyrics) {
                    state = .loaded
                    return
                }
                if case BiliDirectError.needLogin = error { state = .requiresLogin }
                else { state = .failed }
            }
        }
        request = task
        await task.value
    }

    /// LRC 回退腿:CC 空手(清单空/挂名条目)或 CC 腿报错时,按曲名找
    /// 网易云 LRC 歌词,tlyric 顺路直注译文(不走 translate 腿,那是 CC
    /// 对照轨的腿)。成功置词+缓存+回执并返回 true;失败返回 false,
    /// 状态仲裁归调用方(loaded 照收或错误态照落)。词面由 LRC 承载时
    /// translations 非空即驱动双面翻译开关,无需 CC 语言清单。
    @discardableResult
    private func loadLrcFallback(for track: DemoTrack, revision id: UUID, onLyrics: @escaping @MainActor () -> Void) async -> Bool {
        guard track.lyrics.isEmpty,
              let result = await NetEaseLyrics.lookup(title: track.title, artist: track.artist, duration: track.duration) else { return false }
        guard !Task.isCancelled, revision == id else { return false }
        lyrics = result.lines
        translations = result.translations
        // lan: "lrc" 伪语言标记——LRC 面不是 CC 译文, 缓存可信门放行。
        LocalLyricsStore.save(bvid: track.mediaID.bvid, cid: track.mediaID.cid, payload: .make(cues: [], lyrics: result.lines, translations: result.translations, lan: "lrc"))
        cachedMedia = (track.mediaID.bvid, track.mediaID.cid)
        onLyrics()
        return true
    }

    /// The view cancels this task when the lyrics close or translation is disabled.
    func translate(using service: MusicService) async {
        guard let url = translationURL, !lyrics.isEmpty, translations.isEmpty else { return }
        let id = revision
        guard let cues = try? await service.subtitleCues(at: url),
              !Task.isCancelled, revision == id else { return }
        let aligned = LyricLine.alignTranslationLines(primary: lyrics, translation: LyricLine.lines(fromSubtitleCues: cues))
        translations = Self.index(aligned)
        // feat 281 译文回填缓存: 下次缓存命中直接带双语, 不再依赖会过期的
        // CC 对照轨 URL (缓存命中的会话 translationURL 为 nil, 回填是唯一出口)。
        if let media = cachedMedia {
            LocalLyricsStore.mergeTranslations(bvid: media.bvid, cid: media.cid, translations: translations, lyrics: lyrics)
        }
    }

    private static func index(_ lines: [LyricLine]) -> [Double: String] {
        Dictionary(lines.map { ($0.seconds, $0.text) }, uniquingKeysWith: { first, _ in first })
    }

    #if DEBUG
    func harnessSeedSubtitles(duration: Double) {
        guard ProcessInfo.processInfo.arguments.contains("-autoSmoke") else { return }
        reset()
        let cues = stride(from: 0.0, to: duration, by: 2.5).enumerated().map { index, second in
            SubtitleCue(from: second, to: min(second + 2.5, duration), text: String(format: "CC%02d", index))
        }
        timeline = SubtitleTimeline(cues)
    }

    func harnessSeedSubtitleLans(_ rows: [BiliDirectClient.BiliSubtitleLanguage]) { languages = rows }
    func harnessSeedSubtitleLyrics(_ lines: [LyricLine]) { lyrics = lines }
    func harnessSeedSubtitleTranslationLines(_ lines: [LyricLine]) { translations = Self.index(lines) }
    #endif
}
