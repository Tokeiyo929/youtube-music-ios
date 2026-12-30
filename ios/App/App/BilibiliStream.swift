import Foundation

struct BilibiliStream {
    let audioURL: URL?
    let videoURL: URL?
    /// Set only after the page list confirmed a replacement for a queued CID.
    var correctedCID: UInt64?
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

/// Count one completed online start across all retries, not each HTTP request.
struct PlaybackStartStats {
    private(set) var started = 0
    private(set) var failed = 0
    private var pending = false

    mutating func begin() { pending = true }
    mutating func cancel() { pending = false }
    mutating func finish(playing: Bool) {
        guard pending else { return }
        pending = false
        if playing { started += 1 } else { failed += 1 }
    }

    var summary: String {
        let total = started + failed
        guard total > 0 else { return "暂无样本" }
        let rate = String(format: "%.2f%%", 100 * Double(failed) / Double(total))
        return "失败 \(failed)/\(total) · \(rate)"
    }
}

/// Parses Bilibili playurl responses (fnval=16 DASH) into CDN stream URLs.
/// Resolution must happen on-device: the playurl API rejects datacenter IPs,
/// so proxying it through the worker always fails in production.
enum BilibiliStreamResolver {
    /// Progressive-MP4 request: without fnval=16 Bilibili returns a plain MP4
    /// under durl instead of fMP4 DASH segments. AVPlayer plays that single
    /// progressive file without assembling separate audio and video tracks.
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
    static func resolve(_ data: Data, preferredVideoID: Int? = nil, preferredAudioID: Int? = nil,
                        permits: (URL) -> Bool = { _ in true }) -> BilibiliStream? {
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data), payload.code == 0 else { return nil }
        let body = payload.data
        if let dash = body?.dash {
            func pick(_ entries: [Payload.Media]?, preferred: Int?) -> (BilibiliStream.Tier?, [BilibiliStream.Tier]) {
                let usable = (entries ?? []).compactMap { entry -> BilibiliStream.Tier? in
                    let urls = candidates(entry).filter(permits)
                    guard let first = urls.first else { return nil }
                    return .init(id: entry.id ?? 0, url: first, backups: Array(urls.dropFirst()))
                }
                let tiers = usable.filter { $0.id > 0 }
                return (pickTier(tiers, preferred: preferred) ?? usable.first, tiers)
            }
            let (picture, videoTiers) = pick(dash.video, preferred: preferredVideoID)
            let (sound, audioTiers) = pick(dash.audio, preferred: preferredAudioID)
            if sound != nil || (picture != nil && body?.durl?.isEmpty != false) {
                return BilibiliStream(audioURL: sound?.url, videoURL: picture?.url,
                                      audioBackups: sound?.backups ?? [], videoBackups: picture?.backups ?? [],
                                      qualityID: picture.flatMap { $0.id > 0 ? $0.id : nil }, videoTiers: videoTiers,
                                      audioQualityID: sound.flatMap { $0.id > 0 ? $0.id : nil }, audioTiers: audioTiers)
            }
        }
        guard let entry = body?.durl?.first else { return nil }
        let urls = candidates(entry).filter(permits)
        guard let url = urls.first else { return nil }
        let backups = Array(urls.dropFirst())
        return BilibiliStream(audioURL: url, videoURL: url, audioBackups: backups, videoBackups: backups, qualityID: body?.quality)
    }

    /// The API may repeat the primary in both spellings of the backup list.
    /// Preserve the signed path and query, even when upgrading an HTTP CDN link for ATS.
    private static func candidates(_ media: Payload.Media) -> [URL] {
        let primary = [media.baseUrl, media.base_url, media.url].compactMap { $0 }
        let all = primary + (media.backupUrl ?? []) + (media.backup_url ?? [])
        var seen = Set<URL>()
        let urls: [URL] = all.compactMap { raw in
            var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if value.hasPrefix("//") { value = "https:" + value }
            if value.hasPrefix("http://") { value = "https://" + String(value.dropFirst(7)) }
            guard let url = URL(string: value), url.scheme == "https", url.host?.isEmpty == false,
                  url.user == nil, url.password == nil, seen.insert(url).inserted else { return nil }
            return url
        }
        // Prefer normal mirrors over peer/redirect routes. Only use signed
        // URLs supplied by this response, without rewriting hosts or queries.
        var mirrors: [URL] = []
        var deferred: [URL] = []
        for url in urls {
            let host = url.host?.lowercased() ?? ""
            let peer = host.contains(".mcdn.") || host.contains("-302.") ||
                URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.contains {
                    $0.name == "os" && $0.value == "mcdn"
                } == true
            if peer || !StreamProxyServer.permits(url) { deferred.append(url) }
            else { mirrors.append(url) }
        }
        return mirrors + deferred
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

            private enum CodingKeys: String, CodingKey { case audio, video }
            init(from decoder: Decoder) throws {
                let c = try decoder.container(keyedBy: CodingKeys.self)
                audio = try? c.decode([Media].self, forKey: .audio)
                video = try? c.decode([Media].self, forKey: .video)
            }
        }

        struct Media: Decodable {
            let url: String?
            let baseUrl: String?
            let base_url: String?
            let backupUrl: [String]?
            let backup_url: [String]?
            let id: Int?

            private enum CodingKeys: String, CodingKey { case url, baseUrl, base_url, backupUrl, backup_url, id }
            init(from decoder: Decoder) {
                let c = try? decoder.container(keyedBy: CodingKeys.self)
                url = try? c?.decode(String.self, forKey: .url)
                baseUrl = try? c?.decode(String.self, forKey: .baseUrl)
                base_url = try? c?.decode(String.self, forKey: .base_url)
                backupUrl = (try? c?.decode([String?].self, forKey: .backupUrl))?.compactMap { $0 }
                backup_url = (try? c?.decode([String?].self, forKey: .backup_url))?.compactMap { $0 }
                id = (try? c?.decode(Int.self, forKey: .id))
                    ?? (try? c?.decode(String.self, forKey: .id)).flatMap { Int($0) }
            }
        }
    }
}
