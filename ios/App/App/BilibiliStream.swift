import Foundation

struct BilibiliStream {
    let audioURL: URL?
    let videoURL: URL?
}

/// Parses Bilibili playurl responses (fnval=16 DASH) into CDN stream URLs.
/// Resolution must happen on-device: the playurl API rejects datacenter IPs,
/// so proxying it through the worker always fails in production.
enum BilibiliStreamResolver {
    /// Progressive-MP4 request: without fnval=16 Bilibili returns a plain MP4
    /// under durl instead of fMP4 DASH segments. AVPlayer plays that single
    /// progressive file far more reliably, so it is requested first and DASH
    /// stays as the fallback.
    static func html5RequestURL(bvid: String, cid: UInt64) -> URL? {
        var components = URLComponents(string: "https://api.bilibili.com/x/player/playurl")
        components?.queryItems = [
            URLQueryItem(name: "fnval", value: "0"),
            URLQueryItem(name: "platform", value: "html5"),
            URLQueryItem(name: "high_quality", value: "1"),
            URLQueryItem(name: "bvid", value: bvid),
            URLQueryItem(name: "cid", value: String(cid)),
        ]
        return components?.url
    }

    static func requestURL(bvid: String, cid: UInt64) -> URL? {
        var components = URLComponents(string: "https://api.bilibili.com/x/player/playurl")
        components?.queryItems = [
            URLQueryItem(name: "fnval", value: "16"),
            URLQueryItem(name: "fnver", value: "0"),
            URLQueryItem(name: "fourk", value: "1"),
            URLQueryItem(name: "bvid", value: bvid),
            URLQueryItem(name: "cid", value: String(cid)),
        ]
        return components?.url
    }

    static func resolve(_ data: Data) -> BilibiliStream? {
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data), payload.code == 0 else { return nil }
        let body = payload.data
        if let dash = body?.dash {
            let audio = dash.audio?.first.flatMap(primaryURL)
            let video = dash.video?.first.flatMap(primaryURL)
            if audio != nil || video != nil { return BilibiliStream(audioURL: audio, videoURL: video) }
        }
        guard let url = body?.durl?.first?.url.flatMap(URL.init(string:)) else { return nil }
        return BilibiliStream(audioURL: url, videoURL: url)
    }

    private static func primaryURL(_ media: Payload.Media) -> URL? {
        (media.baseUrl ?? media.base_url).flatMap(URL.init(string:))
    }

    private struct Payload: Decodable {
        let code: Int
        let data: PayloadData?

        struct PayloadData: Decodable {
            let dash: Dash?
            let durl: [Media]?
        }

        struct Dash: Decodable {
            let audio: [Media]?
            let video: [Media]?
        }

        struct Media: Decodable {
            let url: String?
            let baseUrl: String?
            let base_url: String?
        }
    }
}
