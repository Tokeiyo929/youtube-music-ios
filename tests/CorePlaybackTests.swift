import Foundation
import Network

@main
struct CorePlaybackTests {
    static func main() async throws {
        playStateChecks()
        streamResolverChecks()
        try await proxyChecks()
        lyricParserChecks()
        repeatDecisionChecks()
        print("CORE PLAYBACK PASS")
    }

    /// End-of-track repeat decisions: one stays put, all wraps past the end,
    /// off advances only while tracks remain, and empty queues stop cleanly.
    static func repeatDecisionChecks() {
        precondition(PlaybackState.repeatAdvance(mode: .one, index: 3, count: 5) == 3, "repeat-one replays the same track")
        precondition(PlaybackState.repeatAdvance(mode: .all, index: 4, count: 5) == 0, "repeat-all wraps past the end")
        precondition(PlaybackState.repeatAdvance(mode: .all, index: 0, count: 5) == 1)
        precondition(PlaybackState.repeatAdvance(mode: .off, index: 3, count: 5) == 4)
        precondition(PlaybackState.repeatAdvance(mode: .off, index: 4, count: 5) == nil, "repeat-off stops at the last track")
        precondition(PlaybackState.repeatAdvance(mode: .all, index: 0, count: 0) == nil, "empty queue must not crash")
        precondition(PlaybackState.repeatAdvance(mode: .all, index: 0, count: 1) == 0, "single track still loops under repeat-all")
        precondition(PlaybackState.repeatAdvance(mode: .one, index: 0, count: 1) == 0)
    }

    /// LRC parsing: both timestamp spellings, multi-timestamp fan-out, and
    /// metadata/prose rejected rather than leaking brackets into the list.
    static func lyricParserChecks() {
        let standard = LyricLine.parse("[00:08.34]first"[...])
        precondition(standard.count == 1, "standard mm:ss.xx should parse")
        precondition(abs(standard[0].seconds - 8.34) < 0.001)
        precondition(standard[0].text == "first")

        let colon = LyricLine.parse("[01:02:03]second"[...])
        precondition(colon.count == 1 && abs(colon[0].seconds - 62.03) < 0.001, "mm:ss:xx variant should parse")

        let multi = LyricLine.parse("[00:01.00][00:05.50]chorus"[...])
        precondition(multi.count == 2, "multi-timestamp line should fan out")
        precondition(multi.map(\.seconds) == [1.0, 5.5])
        precondition(multi.allSatisfy { $0.text == "chorus" })

        precondition(LyricLine.parse("[ti:song]"[...]).isEmpty, "metadata tags are not lyrics")
        precondition(LyricLine.parse("prose without a timestamp"[...]).isEmpty)
        precondition(LyricLine.parse("[12]"[...]).isEmpty, "malformed tag must not become a lyric")
        precondition(LyricLine.parse("[00:aa]x"[...]).isEmpty)
    }

    static func playStateChecks() {
        var state = PlaybackState(duration: 181, lyricTimes: [0, 8, 16])
        precondition(state.progress == 0)
        state.play()
        state.advance(by: 8)
        precondition(abs(state.progress - (8.0 / 181.0)) < 0.0001)
        precondition(state.lyricIndex == 1)
        state.seek(progress: 2)
        precondition(state.progress == 1 && !state.isPlaying)

        // sync(seconds:) adopts the player's real clock: stalled time keeps
        // progress still, valid time moves the lyric index, end pauses playback.
        var synced = PlaybackState(duration: 100, lyricTimes: [0, 10, 20])
        synced.play()
        synced.sync(seconds: 12)
        precondition(abs(synced.progress - 0.12) < 0.0001)
        precondition(synced.lyricIndex == 1)
        synced.sync(seconds: -3)
        precondition(abs(synced.progress - 0.12) < 0.0001)
        synced.sync(seconds: .nan)
        precondition(abs(synced.progress - 0.12) < 0.0001)
        synced.sync(seconds: 40)
        precondition(abs(synced.progress - 0.4) < 0.0001)
        precondition(synced.lyricIndex == 2)
        synced.sync(seconds: 100)
        precondition(synced.progress == 1 && !synced.isPlaying)
    }

    static func streamResolverChecks() {
        // fnval=16 DASH payload: audio and video resolve to the first CDN URLs.
        let dash = #"{"code":0,"message":"OK","data":{"dash":{"audio":[{"baseUrl":"https://upos.example/audio.m4s","base_url":"https://upos.example/audio-fallback.m4s"}],"video":[{"base_url":"https://upos.example/video.m4s"}]}}}"#
        let stream = BilibiliStreamResolver.resolve(Data(dash.utf8))
        precondition(stream?.audioURL?.absoluteString == "https://upos.example/audio.m4s")
        precondition(stream?.videoURL?.absoluteString == "https://upos.example/video.m4s")

        // Legacy progressive payload (durl) serves one URL for both tracks.
        let durl = #"{"code":0,"data":{"durl":[{"url":"https://upos.example/progressive.mp4"}]}}"#
        let fallback = BilibiliStreamResolver.resolve(Data(durl.utf8))
        precondition(fallback?.audioURL?.absoluteString == "https://upos.example/progressive.mp4")
        precondition(fallback?.videoURL?.absoluteString == "https://upos.example/progressive.mp4")

        // Error codes and malformed bodies resolve to nothing.
        precondition(BilibiliStreamResolver.resolve(Data(#"{"code":-404,"data":{}}"#.utf8)) == nil)
        precondition(BilibiliStreamResolver.resolve(Data("not json".utf8)) == nil)
        precondition(BilibiliStreamResolver.resolve(Data()) == nil)

        // The request URL carries the query Bilibili's API expects.
        let request = BilibiliStreamResolver.requestURL(bvid: "BV1d6Et6WE8E", cid: 38935396652)
        precondition(request?.absoluteString == "https://api.bilibili.com/x/player/playurl?fnval=16&fnver=0&fourk=1&bvid=BV1d6Et6WE8E&cid=38935396652")

        // Progressive html5 request keeps its own query shape, asking for
        // 720P directly (the API serves qn=64 without login on this platform).
        let html5 = BilibiliStreamResolver.html5RequestURL(bvid: "BV1d6Et6WE8E", cid: 38935396652)
        precondition(html5?.absoluteString == "https://api.bilibili.com/x/player/playurl?fnval=0&platform=html5&high_quality=1&qn=64&bvid=BV1d6Et6WE8E&cid=38935396652")

        // Backup CDN URLs survive resolution in both payload spellings.
        let dashBackups = BilibiliStreamResolver.resolve(Data(#"{"code":0,"data":{"dash":{"audio":[{"baseUrl":"https://a.primary","backupUrl":["https://a.backup1","https://a.backup2"]}],"video":[{"base_url":"https://v.primary","backup_url":["https://v.backup"]}]}}}"#.utf8))
        precondition(dashBackups?.audioBackups.map(\.absoluteString) == ["https://a.backup1", "https://a.backup2"])
        precondition(dashBackups?.videoBackups.map(\.absoluteString) == ["https://v.backup"])
        let durlBackups = BilibiliStreamResolver.resolve(Data(#"{"code":0,"data":{"durl":[{"url":"https://p.primary","backup_url":["https://p.backup"]}]}}"#.utf8))
        precondition(durlBackups?.audioBackups.map(\.absoluteString) == ["https://p.backup"])
        precondition(durlBackups?.videoBackups.map(\.absoluteString) == ["https://p.backup"])
    }

    /// End-to-end check of the loopback proxy: an echo origin echoes back the
    /// Referer/User-Agent/Range it received, so a request routed through the
    /// proxy proves the headers Bilibili's CDN requires are really injected
    /// and that Range passthrough (seeking) survives the hop.
    static func proxyChecks() async throws {
        await StreamProxyServer.shared.start()
        guard let proxyBase = StreamProxyServer.shared.baseURL else {
            preconditionFailure("proxy did not start")
        }
        guard let origin = await EchoOriginServer.start() else {
            preconditionFailure("echo origin did not start")
        }
        let target = URL(string: "http://127.0.0.1:\(origin.port)/audio.m4s")!
        let via = StreamProxyServer.shared.proxyURL(for: target)
        precondition(via?.host == "127.0.0.1", "proxy URL should stay loopback")
        precondition(via?.query?.hasPrefix("target=http") == true, "proxy URL should wrap the target")

        var request = URLRequest(url: via!)
        request.setValue("bytes=1024-", forHTTPHeaderField: "Range")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { preconditionFailure("non-HTTP proxy response") }
        precondition(http.statusCode == 200, "expected 200, got \(http.statusCode)")
        precondition(String(decoding: data, as: UTF8.self) == "HELLO-DASH-SEGMENT", "body mismatch")
        precondition(http.value(forHTTPHeaderField: "X-Echo-Referer") == "https://www.bilibili.com/", "Referer not injected")
        precondition(http.value(forHTTPHeaderField: "X-Echo-User-Agent")?.hasPrefix("Mozilla/5.0 (iPhone") == true, "browser User-Agent not injected")
        precondition(http.value(forHTTPHeaderField: "X-Echo-Range") == "bytes=1024-", "Range not forwarded")
        precondition(http.value(forHTTPHeaderField: "Accept-Ranges") == "bytes")

        // Requests without a usable CDN target are refused, not proxied blindly.
        let (_, junkResponse) = try await URLSession.shared.data(from: URL(string: "\(proxyBase.absoluteString)/stream")!)
        precondition((junkResponse as? HTTPURLResponse)?.statusCode == 400, "expected 400 for targetless request")
    }
}

/// Minimal HTTP origin for the proxy test: answers GET with a fixed body and
/// echoes the header values the proxy was supposed to inject.
final class EchoOriginServer {
    let listener: NWListener
    let queue = DispatchQueue(label: "core.test.origin")

    var port: UInt16 { listener.port?.rawValue ?? 0 }

    private init(listener: NWListener) { self.listener = listener }

    static func start() async -> EchoOriginServer? {
        guard let listener = try? NWListener(using: .tcp, on: .any) else { return nil }
        let server = EchoOriginServer(listener: listener)
        listener.newConnectionHandler = { server.serve($0) }
        listener.start(queue: server.queue)
        for _ in 0..<40 {
            if server.port != 0 { return server }
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
        return nil
    }

    private func serve(_ connection: NWConnection) {
        connection.start(queue: queue)
        receiveHead(connection, accumulated: Data())
    }

    private func receiveHead(_ connection: NWConnection, accumulated: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 16 * 1024) { [weak self] data, _, isComplete, error in
            guard let self, error == nil, !isComplete, let data else { connection.cancel(); return }
            let buffer = accumulated + data
            guard let headEnd = buffer.range(of: Data("\r\n\r\n".utf8)) else {
                if buffer.count > 32 * 1024 { connection.cancel() } else { self.receiveHead(connection, accumulated: buffer) }
                return
            }
            let head = String(decoding: buffer[..<headEnd.lowerBound], as: UTF8.self)
            var headers: [String: String] = [:]
            for line in head.components(separatedBy: "\r\n").dropFirst() {
                guard let colon = line.firstIndex(of: ":") else { continue }
                headers[String(line[..<colon]).trimmingCharacters(in: .whitespaces).lowercased()] =
                    String(line[line.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
            }
            let body = Data("HELLO-DASH-SEGMENT".utf8)
            var response = "HTTP/1.1 200 OK\r\n"
            response += "Content-Type: application/octet-stream\r\n"
            response += "Content-Length: \(body.count)\r\n"
            response += "Accept-Ranges: bytes\r\n"
            response += "X-Echo-Referer: \(headers["referer"] ?? "MISSING")\r\n"
            response += "X-Echo-User-Agent: \(headers["user-agent"] ?? "MISSING")\r\n"
            response += "X-Echo-Range: \(headers["range"] ?? "MISSING")\r\n"
            response += "Connection: close\r\n\r\n"
            connection.send(content: Data(response.utf8) + body, completion: .contentProcessed { _ in
                connection.cancel()
            })
        }
    }
}
