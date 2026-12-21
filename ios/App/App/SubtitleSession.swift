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
    @ObservationIgnored private var primaryLanguage: String?
    @ObservationIgnored private var entries: [BiliDirectClient.SubtitleEntry]?
    @ObservationIgnored private var request: Task<Void, Never>?
    @ObservationIgnored private var cachedMedia: DemoTrack.MediaID?

    var hasTranslation: Bool {
        !translations.isEmpty || (primaryLanguage != "lrc" && languages.count > 1)
    }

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
        primaryLanguage = nil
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
        if let payload = LocalLyricsStore.payload(bvid: media.bvid, cid: media.cid), !payload.isEmpty,
           payload.matches(language: preferredLanguage, title: track.title) {
            languages = payload.languages
            primaryLanguage = payload.lan
            timeline = SubtitleTimeline(payload.cues.map { SubtitleCue(from: $0.from, to: $0.to, text: $0.text) })
            if track.lyrics.isEmpty {
                lyrics = payload.lines.map { LyricLine(time: $0.time, text: $0.text) }
                translations = Dictionary(payload.translations.map { ($0.seconds, $0.text) }, uniquingKeysWith: { first, _ in first })
                if !lyrics.isEmpty { onLyrics() }
            }
            cachedMedia = media
            state = .loaded
            return
        }
        let id = revision
        state = .loading
        let task = Task {
            defer { if revision == id { request = nil } }
            var emptyState = LoadState.loaded
            var cues: [SubtitleCue] = []
            do {
                let list = try await subtitleEntries(for: media, using: service, revision: id)
                guard !Task.isCancelled, revision == id else { return }
                if let primary = BiliDirectClient.pickSubtitleEntry(list, preferredLan: preferredLanguage,
                                                                   titleIsLatin: BiliDirectClient.titleIsLatin(track.title)) {
                    cues = try await service.subtitleCues(at: primary.subtitleURL)
                    guard !Task.isCancelled, revision == id else { return }
                    timeline = SubtitleTimeline(cues)
                    primaryLanguage = primary.lan
                    if track.lyrics.isEmpty { lyrics = LyricLine.lines(fromSubtitleCues: cues) }
                }
            } catch {
                guard !Task.isCancelled, revision == id else { return }
                entries = nil
                if case BiliDirectError.needLogin = error { emptyState = .requiresLogin }
                else { emptyState = .failed }
            }

            if track.lyrics.isEmpty && lyrics.isEmpty {
                let result = await NetEaseLyrics.lookup(title: track.title, artist: track.artist, duration: track.duration)
                guard !Task.isCancelled, revision == id else { return }
                if let result {
                    lyrics = result.lines
                    translations = result.translations
                    primaryLanguage = "lrc"
                }
            }
            guard !cues.isEmpty || !lyrics.isEmpty else {
                state = emptyState
                return
            }
            let effective = track.lyrics.isEmpty ? lyrics : track.lyrics
            var payload = LocalLyricsPayload.make(cues: cues, lyrics: effective, translations: translations, lan: primaryLanguage)
            payload.languages = languages
            payload.selectedLanguage = pickerLanguage
            LocalLyricsStore.save(bvid: media.bvid, cid: media.cid, payload: payload)
            cachedMedia = media
            state = .loaded
            if !lyrics.isEmpty { onLyrics() }
        }
        request = task
        await task.value
    }

    private func subtitleEntries(for media: DemoTrack.MediaID, using service: MusicService,
                                 revision id: UUID) async throws -> [BiliDirectClient.SubtitleEntry] {
        if let entries { return entries }
        let list = try await service.subtitleEntries(for: media)
        guard !Task.isCancelled, revision == id else { throw CancellationError() }
        entries = list
        languages = BiliDirectClient.subtitleLangRows(list)
        return list
    }

    func translate(using service: MusicService) async {
        guard let media = cachedMedia, let primaryLanguage, primaryLanguage != "lrc",
              !lyrics.isEmpty, translations.isEmpty else { return }
        let id = revision
        // 字幕地址会过期。离线命中主轨后，只有打开翻译才需要重新取地址。
        guard let list = try? await subtitleEntries(for: media, using: service, revision: id),
              let target = BiliDirectClient.pickTranslationEntry(list, primaryLan: primaryLanguage),
              let cues = try? await service.subtitleCues(at: target.subtitleURL),
              !Task.isCancelled, revision == id else { return }
        let aligned = LyricLine.alignTranslationLines(primary: lyrics, translation: LyricLine.lines(fromSubtitleCues: cues))
        translations = Self.index(aligned)
        LocalLyricsStore.mergeTranslations(bvid: media.bvid, cid: media.cid, translations: translations, lyrics: lyrics)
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
