import Foundation

/// Share-link time stamps (YouTube Music's "share at time"): Bilibili's web
/// player honors `?t=<seconds>`, so a mid-track share link drops the
/// recipient straight into the moment. Pure so the core test layer can pin
/// the query splicing.
enum BilibiliLink {
    /// Appends (or replaces) the `t` query item. Zero/negative and
    /// unparseable inputs return the URL untouched — a fresh track has no
    /// moment worth deep-linking to.
    static func timeStamped(_ url: URL, at seconds: Double) -> URL {
        guard seconds > 0, var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return url }
        var items = components.queryItems ?? []
        items.removeAll { $0.name == "t" }
        items.append(URLQueryItem(name: "t", value: String(Int(seconds))))
        components.queryItems = items
        return components.url ?? url
    }
}

struct BilibiliStream {
    let audioURL: URL?
    let videoURL: URL?
    var isMuxed: Bool { videoURL != nil && videoURL == audioURL }
    /// Alternate CDN URLs for the same streams; Bilibili's edges reject
    /// unevenly, so a failed primary gets swapped for its backup the way
    /// mature clients treat primary and backup as interchangeable.
    var audioBackups: [URL] = []
    var videoBackups: [URL] = []
    /// The qn id of the tier actually loaded: the chosen DASH video entry's
    /// id, or the progressive payload's quality field. nil when neither
    /// spell carries it, so the chip simply hides.
    var qualityID: Int?
    /// Every tier the DASH payload offered (primary payload order), so the
    /// quality menu can list what this session can actually load. Progressive
    /// payloads offer exactly one choice, so they leave this empty.
    var videoTiers: [Tier] = []
    /// The DASH audio id actually loaded: the chosen 音质 entry's id. nil
    /// when the payload carries no id (fixture payloads), so the chip hides.
    var audioQualityID: Int?
    /// DASH audio entries (30216/30232/30280 kbps ladder), same menu fuel as
    /// videoTiers. Payload order is quality-descending, so the first entry
    /// is the best the payload carries.
    var audioTiers: [Tier] = []

    struct Tier {
        let id: Int
        let url: URL?
        let backups: [URL]
    }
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

    /// `preferredVideoID` biases the DASH video choice toward the tier the
    /// user picked before (quality selector); `preferredAudioID` does the
    /// same for the 音质 selector. A tier the payload does not offer falls
    /// back to the payload's own first entry.
    static func resolve(_ data: Data, preferredVideoID: Int? = nil, preferredAudioID: Int? = nil) -> BilibiliStream? {
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data), payload.code == 0 else { return nil }
        let body = payload.data
        if let dash = body?.dash {
            // Only id-carrying entries become menu tiers; real DASH payloads
            // always spell the qn id, but hand-rolled fixtures may not.
            let tiers = (dash.video ?? []).compactMap { media -> BilibiliStream.Tier? in
                guard let id = media.id, id > 0 else { return nil }
                return BilibiliStream.Tier(id: id, url: primaryURL(media), backups: backupURLs(from: media))
            }
            let chosen = pickTier(tiers, preferred: preferredVideoID)
            let audioTiers = (dash.audio ?? []).compactMap { media -> BilibiliStream.Tier? in
                guard let id = media.id, id > 0 else { return nil }
                return BilibiliStream.Tier(id: id, url: primaryURL(media), backups: backupURLs(from: media))
            }
            let chosenAudio = pickTier(audioTiers, preferred: preferredAudioID)

            // An id-less first entry (fixture payloads) still resolves as
            // video/audio, it just stays out of the tier menus.
            let fallbackVideo = dash.video?.first
            let videoURL = chosen?.url ?? fallbackVideo.flatMap(primaryURL)
            let videoBackups = chosen?.backups ?? backupURLs(from: fallbackVideo)
            let fallbackAudio = dash.audio?.first
            let audioURL = chosenAudio?.url ?? fallbackAudio.flatMap(primaryURL)
            if audioURL != nil || videoURL != nil {
                return BilibiliStream(
                    audioURL: audioURL,
                    videoURL: videoURL,
                    audioBackups: chosenAudio?.backups ?? backupURLs(from: fallbackAudio),
                    videoBackups: videoBackups,
                    qualityID: chosen?.id,
                    videoTiers: tiers,
                    audioQualityID: chosenAudio?.id,
                    audioTiers: audioTiers
                )
            }
        }
        guard let entry = body?.durl?.first, let url = entry.url.flatMap(URL.init(string:)) else { return nil }
        let backups = (entry.backup_url ?? []).compactMap(URL.init(string:))
        return BilibiliStream(audioURL: url, videoURL: url, audioBackups: backups, videoBackups: backups, qualityID: body?.quality)
    }

    /// The 数据节省 audio bias: the cheapest tier in the label ladder.
    /// Real DASH payloads offer it; pickTier falls back to the payload's
    /// own first entry when a payload (or fixture) does not.
    static let dataSaverLowAudioID = 30216

    /// Bilibili DASH audio ids to the bitrate labels the site shows; unknown
    /// ids surface as their number so the chip never lies silently. Pure so
    /// the core test layer pins the ladder and the fallback.
    static func audioLabel(for id: Int?) -> String? {
        guard let id else { return nil }
        switch id {
        case 30280: return "320K"
        case 30232: return "192K"
        case 30216: return "64K"
        default: return "\(id)"
        }
    }

    /// The quality selector's decision rule: the preferred tier when the
    /// payload carries it, otherwise the payload's own first entry. Pure so
    /// the core test layer pins all three cases.
    static func pickTier(_ tiers: [BilibiliStream.Tier], preferred: Int?) -> BilibiliStream.Tier? {
        guard !tiers.isEmpty else { return nil }
        if let preferred, let match = tiers.first(where: { $0.id == preferred }) { return match }
        return tiers.first
    }


    /// Bilibili qn ids to the labels the site shows; unknown ids surface as
    /// their number so the chip never lies silently. Pure so the core test
    /// layer pins the common tiers and the fallback.
    static func qualityLabel(for id: Int?) -> String? {
        guard let id else { return nil }
        switch id {
        case 127: return "8K"
        case 126: return "杜比"
        case 125: return "HDR"
        case 120: return "4K"
        case 116: return "1080P60"
        case 112: return "1080P+"
        case 80: return "1080P"
        case 74: return "720P60"
        case 64: return "720P"
        case 32: return "480P"
        case 16: return "360P"
        default: return "\(id)"
        }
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
            /// Progressive (html5/durl) payloads carry the tier here; DASH
            /// payloads spell it per-media as `id` instead.
            let quality: Int?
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
            let id: Int?
        }
    }
}
