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
        guard !track.isLocal, media.bvid != "0", media.cid != 0, timeline.isEmpty, state != .loaded else { return }
        if let request {
            await request.value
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
                guard let primary = BiliDirectClient.pickSubtitleEntry(list, preferredLan: language) else {
                    state = .loaded
                    return
                }
                let cues = try await service.subtitleCues(at: primary.subtitleURL)
                guard !Task.isCancelled, revision == id else { return }
                timeline = SubtitleTimeline(cues)
                if track.lyrics.isEmpty {
                    lyrics = LyricLine.lines(fromSubtitleCues: cues)
                    translationURL = BiliDirectClient.pickTranslationEntry(list, primaryLan: primary.lan)?.subtitleURL
                    onLyrics()
                }
                let effective = track.lyrics.isEmpty ? lyrics : track.lyrics
                LocalLyricsStore.save(bvid: media.bvid, cid: media.cid, lines: effective.map(\.text))
                state = .loaded
            } catch {
                guard !Task.isCancelled, revision == id else { return }
                // Retry with a fresh list if a signed subtitle URL has expired.
                entries = nil
                if case BiliDirectError.needLogin = error { state = .requiresLogin }
                else { state = .failed }
            }
        }
        request = task
        await task.value
    }

    /// The view cancels this task when the lyrics close or translation is disabled.
    func translate(using service: MusicService) async {
        guard let url = translationURL, !lyrics.isEmpty, translations.isEmpty else { return }
        let id = revision
        guard let cues = try? await service.subtitleCues(at: url),
              !Task.isCancelled, revision == id else { return }
        let aligned = LyricLine.alignTranslationLines(primary: lyrics, translation: LyricLine.lines(fromSubtitleCues: cues))
        translations = Self.index(aligned)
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
