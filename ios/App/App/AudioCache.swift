import AVFoundation
import Observation
import UserNotifications

/// All file publication, removal and measurement writes run on the same actor.
/// Network transfers and audio decoding can finish after cancellation.
@MainActor @Observable
final class AudioCache {
    private(set) var bytes = 0
    private(set) var tracks: [StreamCache.TrackSummary] = []
    private var audioCids: [String: Set<UInt64>] = [:]
    private var downloads: [URL: Task<Bool, Never>] = [:]
    @ObservationIgnored private var analyses: [URL: Task<Void, Never>] = [:]
    @ObservationIgnored private var silence: (id: DemoTrack.MediaID, windows: [SilenceDetection.Window])?
    private(set) var generation = UUID()

    // Keep even an empty result off the playback timer's UserDefaults path.
    func silenceWindows(for id: DemoTrack.MediaID) -> [SilenceDetection.Window] {
        if let silence, silence.id == id { return silence.windows }
        let windows = LocalSilenceStore.windows(bvid: id.bvid, cid: id.cid)
        silence = (id, windows)
        return windows
    }

    func resetSilenceWindows() {
        silence = nil
    }

    var pendingCount: Int { downloads.count }

    func isDownloading(_ track: DemoTrack) -> Bool {
        downloads[StreamCache.fileURL(for: track.bvid, cid: track.cid, kind: "audio")] != nil
    }

    func contains(_ track: DemoTrack) -> Bool {
        audioCids[track.bvid]?.contains(track.cid) == true
    }

    func cachedParts(for bvid: String) -> Set<UInt64> {
        audioCids[bvid] ?? []
    }

    func refresh(enforceQuota: Bool = false) {
        let cap = enforceQuota ? StreamCache.capacityBytes : 0
        var entries = StreamCache.directoryEntries(includeDates: cap > 0)
        let expired = Set(StreamCache.evictionPlan(entries, capBytes: cap))
        if !expired.isEmpty {
            entries.removeAll { expired.contains($0.name) && removeFile($0.name) }
        }
        bytes = StreamCache.totalBytes(entries)
        tracks = StreamCache.groupedSummaries(entries)
        audioCids = StreamCache.cachedAudioCids(from: entries)
    }

    /// A group can include audio and video. Count it only when both are gone.
    @discardableResult
    func removeTracks(where shouldRemove: (StreamCache.TrackID) -> Bool) -> Int {
        var attempted = false
        var removed = 0
        for track in tracks where shouldRemove(track.id) {
            attempted = true
            var complete = true
            for entry in track.entries {
                if !removeFile(entry.name) { complete = false }
            }
            if complete { removed += 1 }
        }
        if attempted { refresh() }
        return removed
    }

    @discardableResult
    func removeFile(_ name: String) -> Bool {
        let file = StreamCache.directory.appendingPathComponent(name)
        downloads.removeValue(forKey: file)?.cancel()
        analyses.removeValue(forKey: file)?.cancel()
        guard StreamCache.remove(name) else { return false }
        if let entry = StreamCache.parsed(name), entry.kind == "audio" {
            LocalLoudnessStore.remove(bvid: entry.bvid, cid: entry.cid)
            LocalSilenceStore.remove(bvid: entry.bvid, cid: entry.cid)
            LocalLyricsStore.remove(bvid: entry.bvid, cid: entry.cid)
            if silence?.id == DemoTrack.MediaID(bvid: entry.bvid, cid: entry.cid) { silence = nil }
        }
        return true
    }

    func cancelPendingWork() {
        generation = UUID()
        for download in downloads.values { download.cancel() }
        downloads.removeAll()
        for analysis in analyses.values { analysis.cancel() }
        analyses.removeAll()
    }

    func clear() {
        cancelPendingWork()
        StreamCache.clearAll()
        LocalLoudnessStore.removeAll()
        LocalSilenceStore.removeAll()
        LocalLyricsStore.removeAll()
        silence = nil
        refresh()
    }

    func download(_ track: DemoTrack, service: MusicService, quality: Int?,
                  onLoudness: @escaping @MainActor () -> Void) async -> Bool {
        guard !Task.isCancelled, track.cid != 0 else { return false }
        let destination = StreamCache.fileURL(for: track.bvid, cid: track.cid, kind: "audio")
        if let pending = downloads[destination] { return await pending.value }
        if StreamCache.has(destination) { return true }

        let task = Task { () -> Bool in
            // Removal cancels and unregisters synchronously. A cancelled task no
            // longer owns this key, even if the same track was queued again.
            defer { if !Task.isCancelled { downloads[destination] = nil } }
            guard !Task.isCancelled,
                  let url = await service.resolveStream(bvid: track.bvid, cid: track.cid,
                                                        preferredAudioID: quality, audioOnly: true)?.audioURL,
                  !Task.isCancelled,
                  let file = await StreamCache.download(from: url, headers: StreamProxyServer.injectedHeaders)
            else { return false }
            let manager = FileManager.default
            defer { try? manager.removeItem(at: file) }
            guard !Task.isCancelled else { return false }
            do {
                try manager.createDirectory(at: StreamCache.directory, withIntermediateDirectories: true)
                try manager.moveItem(at: file, to: destination)
            } catch {
                return StreamCache.has(destination)
            }
            refresh(enforceQuota: true)
            guard contains(track) else { return false }
            analyze(track, file: destination, onLoudness: onLoudness)
            return true
        }
        downloads[destination] = task
        return await task.value
    }

    private func analyze(_ track: DemoTrack, file: URL, onLoudness: @escaping @MainActor () -> Void) {
        let bvid = track.bvid
        let cid = track.cid
        let loudness = LocalLoudnessStore.lufs(bvid: bvid, cid: cid) == nil
        let silence = !LocalSilenceStore.isMeasured(bvid: bvid, cid: cid)
        guard loudness || silence else { return }
        analyses[file]?.cancel()
        analyses[file] = Task.detached(priority: .utility) { [weak self] in
            let result = AudioMeasurement.read(file, loudness: loudness, silence: silence)
            await self?.finishAnalysis(result, file: file, bvid: bvid, cid: cid, onLoudness: onLoudness)
        }
    }

    private func finishAnalysis(_ result: AudioMeasurement?, file: URL, bvid: String, cid: UInt64,
                                onLoudness: @MainActor () -> Void) {
        guard !Task.isCancelled else { return }
        analyses[file] = nil
        guard let result, StreamCache.has(file) else { return }
        if let windows = result.windows {
            LocalSilenceStore.save(bvid: bvid, cid: cid, windows)
            if silence?.id == DemoTrack.MediaID(bvid: bvid, cid: cid) { silence = nil }
        }
        if let lufs = result.lufs {
            LocalLoudnessStore.save(bvid: bvid, cid: cid, lufs)
            onLoudness()
        }
    }
}

/// Decode once. Loudness uses K-weighted samples, silence the original signal.
private struct AudioMeasurement {
    let lufs: Double?
    let windows: [SilenceDetection.Window]?

    static func read(_ url: URL, loudness: Bool, silence: Bool) -> AudioMeasurement? {
        guard !Task.isCancelled, let file = try? AVAudioFile(forReading: url) else { return nil }
        let format = file.processingFormat
        let channels = Int(format.channelCount)
        guard channels > 0, format.sampleRate > 0, file.length > 0 else { return nil }
        let windowSeconds = 0.5
        let windowFrames = Int(exactly: windowSeconds * format.sampleRate) ?? 0
        let measureSilence = silence && windowFrames > 0
        var filters = (0..<channels).map { _ in LoudnessKFilter(sampleRate: format.sampleRate) }
        var accumulator = LoudnessBlockAccumulator(sampleRate: format.sampleRate)
        var meanSquares: [Double] = []
        var sum = 0.0
        var frames = 0
        let capacity = AVAudioFrameCount(min(file.length, 65_536))
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else { return nil }
        while file.framePosition < file.length {
            guard !Task.isCancelled, (try? file.read(into: buffer, frameCount: capacity)) != nil,
                  buffer.frameLength > 0, let samples = buffer.floatChannelData else { return nil }
            for i in 0..<Int(buffer.frameLength) {
                var power = 0.0
                var weightedPower = 0.0
                for channel in 0..<channels {
                    let sample = Double(samples[channel][i])
                    if measureSilence { power += sample * sample }
                    if loudness {
                        let weighted = filters[channel].apply(sample)
                        weightedPower += weighted * weighted
                    }
                }
                if loudness { accumulator.feed(framePower: weightedPower) }
                if measureSilence {
                    sum += power
                    frames += 1
                    if frames == windowFrames {
                        meanSquares.append(sum / Double(frames))
                        frames = 0
                        sum = 0
                    }
                }
            }
        }
        return AudioMeasurement(
            lufs: loudness ? LoudnessMath.integratedLUFS(blockMeanSquares: accumulator.blockMeanSquares) : nil,
            windows: measureSilence ? SilenceDetection.windows(meanSquares: meanSquares, windowSeconds: windowSeconds) : nil
        )
    }
}

/// feat 222 下载完成本地通知: 批下载收尾补一发系统通知——app 在后台或锁屏
/// 时前台 toast 不可见, 通知面补上这一眼。授权惰性请求, 拒绝即静默——通知
/// 是增强面, 主反馈面仍是 toast; 前台未开展示 delegate, 只吃 toast 不重复吵。
enum DownloadNotifier {
    /// title 带默认值：既有调用侧（下载完成）零改动。
    static func post(body: String, title: String = "下载完成") {
        // feat 305 静态首道门: 开关即关即静默, 与触感反馈 (167) 同语义,
        // 逐调用点零接线。授权申请也一并跳过, 关闭时不打扰系统弹窗。
        #if DEBUG
        // Permission prompts otherwise cover every later queue and player screenshot.
        if ProcessInfo.processInfo.arguments.contains("-autoSmoke") { return }
        #endif
        guard LocalDownloadNotifyStore.isOn() else { return }
        let center = UNUserNotificationCenter.current()
        Task {
            let granted = (try? await center.requestAuthorization(options: [.alert])) ?? false
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            try? await center.add(UNNotificationRequest(identifier: UUID().uuidString,
                                                        content: content,
                                                        trigger: nil))
        }
    }
}
