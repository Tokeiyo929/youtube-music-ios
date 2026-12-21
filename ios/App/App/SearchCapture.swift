import AVFoundation
import Observation
import ShazamKit
import Speech

@MainActor @Observable
final class SearchCapture {
    enum Mode { case voice, song }

    private(set) var mode: Mode?
    private(set) var transcript = ""
    private(set) var failure: String?
    var match: SongMatchPlan.Outcome?

    @ObservationIgnored private var operation: Task<Void, Never>?
    @ObservationIgnored private var stopRecording: (() -> Void)?

    func stop() {
        operation?.cancel()
        operation = nil
        stopRecording?()
        stopRecording = nil
        mode = nil
        transcript = ""
        failure = nil
    }

    func start(_ requested: Mode, history: SearchHistory, onTranscript: @escaping (String) -> Void) {
        stop()
        match = nil
        mode = requested
        operation = Task {
            guard !Task.isCancelled else { return }
            if requested == .voice {
                let status = await withCheckedContinuation { continuation in
                    SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
                }
                guard !Task.isCancelled else { return }
                guard status == .authorized else { return fail("语音识别未授权") }
            }
            guard !Task.isCancelled else { return }
            let granted = await AVAudioApplication.requestRecordPermission()
            guard !Task.isCancelled else { return }
            guard granted else { return fail("麦克风未授权") }
            switch requested {
            case .voice:
                await listen(onTranscript: onTranscript)
            case .song:
                await identify(history: history)
            }
        }
    }

    private func fail(_ message: String) {
        stop()
        failure = message
    }

    private func listen(onTranscript: (String) -> Void) async {
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN")),
              recognizer.isAvailable else { return fail("语音识别暂不可用") }
        let audio = AVAudioSession.sharedInstance()
        let category = audio.category
        let mode = audio.mode
        let options = audio.categoryOptions
        // Playback shares the session. Restore its routing without deactivating it.
        let restore = { () -> Void in
            try? audio.setCategory(category, mode: mode, options: options)
        }
        stopRecording = restore
        do {
            try audio.setCategory(.playAndRecord, mode: .measurement, options: [.mixWithOthers, .defaultToSpeaker])
            try audio.setActive(true)
            let engine = AVAudioEngine()
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.channelCount > 0, format.sampleRate > 0 else { return fail("麦克风不可用") }
            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                request.append(buffer)
            }
            let (updates, continuation) = AsyncThrowingStream<String, Error>.makeStream()
            let recognition = recognizer.recognitionTask(with: request) { result, error in
                if let result {
                    continuation.yield(result.bestTranscription.formattedString)
                    if result.isFinal { continuation.finish() }
                }
                if let error { continuation.finish(throwing: error) }
            }
            stopRecording = {
                input.removeTap(onBus: 0)
                engine.stop()
                request.endAudio()
                recognition.cancel()
                continuation.finish()
                restore()
            }
            engine.prepare()
            try engine.start()
            for try await text in updates {
                guard !Task.isCancelled else { return }
                transcript = text
            }
            guard !Task.isCancelled else { return }
            let text = VoiceQuery.cleanup(transcript)
            stop()
            if !text.isEmpty { onTranscript(text) }
        } catch {
            if !Task.isCancelled { fail("语音识别失败，请重试") }
        }
    }

    private func identify(history: SearchHistory) async {
        let session = SHManagedSession()
        let timeout = Task {
            try await Task.sleep(for: .seconds(15))
            try Task.checkCancellation()
            finishMatch(.init(title: nil, artist: nil, errorMessage: nil), history: history)
        }
        stopRecording = {
            timeout.cancel()
            session.cancel()
        }
        let result = await session.result()
        guard !Task.isCancelled else { return }
        switch result {
        case .match(let match):
            let first = match.mediaItems.first
            finishMatch(.init(title: first?.title, artist: first?.artist, errorMessage: nil), history: history)
        case .noMatch:
            finishMatch(.init(title: nil, artist: nil, errorMessage: nil), history: history)
        case .error:
            finishMatch(.init(title: nil, artist: nil, errorMessage: "识别出错，稍后再试"), history: history)
        }
    }

    func finishMatch(_ outcome: SongMatchPlan.Outcome, history: SearchHistory) {
        stop()
        history.record(SongMatchPlan.historyEntry(outcome))
        match = outcome
    }
}
