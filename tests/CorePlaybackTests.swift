import Foundation

@main
struct CorePlaybackTests {
    static func main() {
        playStateChecks()
        streamResolverChecks()
        print("CORE PLAYBACK PASS")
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
        let dash = #"{"code":0,"message":"OK","data":{"dash":{"audio":[{"baseUrl":"https://cdn.example/audio.m4s","base_url":"https://cdn.example/audio-fallback.m4s"}],"video":[{"base_url":"https://cdn.example/video.m4s"}]}}}"#
        let stream = BilibiliStreamResolver.resolve(Data(dash.utf8))
        precondition(stream?.audioURL?.absoluteString == "https://cdn.example/audio.m4s")
        precondition(stream?.videoURL?.absoluteString == "https://cdn.example/video.m4s")

        // Legacy progressive payload (durl) serves one URL for both tracks.
        let durl = #"{"code":0,"data":{"durl":[{"url":"https://cdn.example/progressive.mp4"}]}}"#
        let fallback = BilibiliStreamResolver.resolve(Data(durl.utf8))
        precondition(fallback?.audioURL?.absoluteString == "https://cdn.example/progressive.mp4")
        precondition(fallback?.videoURL?.absoluteString == "https://cdn.example/progressive.mp4")

        // Error codes and malformed bodies resolve to nothing.
        precondition(BilibiliStreamResolver.resolve(Data(#"{"code":-404,"data":{}}"#.utf8)) == nil)
        precondition(BilibiliStreamResolver.resolve(Data("not json".utf8)) == nil)
        precondition(BilibiliStreamResolver.resolve(Data()) == nil)

        // The request URL carries the query Bilibili's API expects.
        let request = BilibiliStreamResolver.requestURL(bvid: "BV1d6Et6WE8E", cid: 38935396652)
        precondition(request?.absoluteString == "https://api.bilibili.com/x/player/playurl?fnval=16&fnver=0&fourk=1&bvid=BV1d6Et6WE8E&cid=38935396652")
    }
}
