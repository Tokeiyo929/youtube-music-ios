import Foundation

struct BilibiliStream {
    let audioURL: URL?
    let videoURL: URL?
    /// Alternate CDN URLs for the same streams; Bilibili's edges reject
    /// unevenly, so a failed primary gets swapped for its backup the way
    /// mature clients treat primary and backup as interchangeable.
    var audioBackups: [URL] = []
    var videoBackups: [URL] = []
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
            URLQueryItem(name: "qn", value: "64"),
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
            let audio = dash.audio?.first
            let video = dash.video?.first
            let audioURL = audio.flatMap(primaryURL)
            let videoURL = video.flatMap(primaryURL)
            if audioURL != nil || videoURL != nil {
                return BilibiliStream(
                    audioURL: audioURL,
                    videoURL: videoURL,
                    audioBackups: backupURLs(from: audio),
                    videoBackups: backupURLs(from: video)
                )
            }
        }
        guard let entry = body?.durl?.first, let url = entry.url.flatMap(URL.init(string:)) else { return nil }
        let backups = (entry.backup_url ?? []).compactMap(URL.init(string:))
        return BilibiliStream(audioURL: url, videoURL: url, audioBackups: backups, videoBackups: backups)
    }

    /// Dash payloads spell backups both as backupUrl and backup_url.
    private static func backupURLs(from media: Payload.Media?) -> [URL] {
        ((media?.backupUrl ?? []) + (media?.backup_url ?? [])).compactMap(URL.init(string:))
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
            let backupUrl: [String]?
            let backup_url: [String]?
        }
    }
}
