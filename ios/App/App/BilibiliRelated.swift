import Foundation

/// One related-video candidate — the 自动连播 pool. Exactly the fields the
/// queue entry needs; the related rail omits cid, so a candidate must pass
/// through the view API before it can play.
struct BilibiliRelatedCandidate {
    let bvid: String
    let title: String
    let artist: String
    let coverURL: String
    let duration: Int
}

/// Parses Bilibili's related-archive API (the site's 自动连播 rail) into
/// candidate tracks. The API rejects uncoookied requests with code -503, so
/// every request must carry a persisted buvid3 cookie — the model layer
/// builds those requests, this type stays pure so the core test layer can
/// pin the parsing.
enum BilibiliRelated {
    /// code==0 rows carrying a bvid; rows without one are skipped. Missing
    /// text fields degrade to "" and the model layer drops unusable entries.
    static func parse(_ data: Data) -> [BilibiliRelatedCandidate] {
        struct Payload: Decodable {
            let code: Int
            let data: [Row]?

            struct Row: Decodable {
                let bvid: String?
                let title: String?
                let pic: String?
                let duration: Int?

                struct Owner: Decodable { let name: String? }
                let owner: Owner?
            }
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data),
              payload.code == 0 else { return [] }
        return (payload.data ?? []).compactMap { row in
            guard let bvid = row.bvid, !bvid.isEmpty else { return nil }
            return BilibiliRelatedCandidate(
                bvid: bvid,
                title: row.title ?? "",
                artist: row.owner?.name ?? "",
                coverURL: row.pic ?? "",
                duration: row.duration ?? 0
            )
        }
    }

    /// The view payload's cid; Postgres int8 could arrive quoted, so either
    /// spelling is accepted. nil when the body isn't a code==0 response.
    static func parseViewCid(_ data: Data) -> UInt64? {
        struct Payload: Decodable {
            let code: Int
            let data: Body?

            struct Body: Decodable {
                let cid: Int64Value?
            }

            struct Int64Value: Decodable {
                let value: UInt64?

                init(from decoder: Decoder) throws {
                    let container = try decoder.singleValueContainer()
                    if let text = try? container.decode(String.self), let parsed = UInt64(text) {
                        value = parsed
                    } else {
                        value = try? container.decode(UInt64.self)
                    }
                }
            }
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data),
              payload.code == 0 else { return nil }
        return payload.data?.cid?.value
    }

    /// Related archives for one source video; ps caps the rail length.
    static func requestURL(bvid: String, ps: Int = 8) -> URL? {
        var components = URLComponents(string: "https://api.bilibili.com/x/web-interface/archive/related")
        components?.queryItems = [
            URLQueryItem(name: "bvid", value: bvid),
            URLQueryItem(name: "ps", value: String(ps)),
        ]
        return components?.url
    }

    /// Playback metadata for one candidate: the related rail leaves out the
    /// cid, which only the view API carries.
    static func viewRequestURL(bvid: String) -> URL? {
        var components = URLComponents(string: "https://api.bilibili.com/x/web-interface/view")
        components?.queryItems = [URLQueryItem(name: "bvid", value: bvid)]
        return components?.url
    }
}
