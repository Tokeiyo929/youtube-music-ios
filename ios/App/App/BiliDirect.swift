import CoreGraphics
import Foundation

// MARK: - WBI 签名（wbi/search/type 门禁）

/// B 站 web 端搜索接口的 wbi 参数签名。签名是纯函数所以 core 测试
/// 能离线验证：mixinKey 置换、md5、以及最终 query 的字节形状都必须
/// 与 bilibili-API-collect 的参考实现逐字节一致，否则接口回 -412。
enum WbiSign {
    /// 官方混淆表：把 img_key+sub_key 拼成的 64 字符串按下表重排后取前 32 位。
    static let mixinEncTab: [Int] = [
        46, 47, 18, 2, 53, 8, 23, 32, 15, 50, 10, 31, 58, 3, 45, 35, 27, 43,
        5, 49, 33, 9, 42, 19, 29, 28, 14, 39, 12, 38, 41, 13, 37, 48, 7, 16,
        24, 55, 40, 61, 26, 17, 0, 1, 60, 51, 30, 4, 22, 25, 54, 21, 56, 59,
        6, 63, 57, 62, 11, 36, 20, 34, 44, 52,
    ]

    static func mixinKey(imgKey: String, subKey: String) -> String {
        let raw = Array(imgKey + subKey)
        return String(mixinEncTab.compactMap { $0 < raw.count ? raw[$0] : nil }.prefix(32))
    }

    /// JS encodeURIComponent 的等价编码：仅保留 ASCII 字母数字与 -_.~，
    /// 其余全按 UTF-8 百分号编码（含 !'()* 与 CJK）。注意不能用
    /// CharacterSet.alphanumerics——它放行全部 Unicode 字母，CJK 会原样
    /// 逃过编码，md5 输入就与 JS 端不一致了。
    static func jsEncode(_ value: String) -> String {
        let allowed = CharacterSet(charactersIn:
            "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_.~")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }

    /// 参数按 key 字典序排序拼接。返回的字符串已编码，可直接追加到 URL。
    static func encodedQuery(_ params: [String: String]) -> String {
        params.keys.sorted()
            .map { "\($0)=\(jsEncode(params[$0] ?? ""))" }
            .joined(separator: "&")
    }

    /// 参数按 key 字典序排序后拼接并附上 w_rid。返回的字符串已编码，
    /// 可以直接追加到请求 URL。
    static func signedQuery(_ params: [String: String], key: String) -> String {
        let qs = encodedQuery(params)
        let rid = md5Hex(qs + key)
        return "\(qs)&w_rid=\(rid)"
    }

    // MARK: MD5（RFC 1321，手写避免引入 CryptoKit 依赖）

    /// K 表：floor(|sin(i+1)| * 2^32) 的标准常量。硬编码而不是现算，
    /// Double 的 sin 近似误差会让个别常量差 1，破坏与 JS 端的一致性。
    private static let md5K: [UInt32] = [
        0xd76aa478, 0xe8c7b756, 0x242070db, 0xc1bdceee,
        0xf57c0faf, 0x4787c62a, 0xa8304613, 0xfd469501,
        0x698098d8, 0x8b44f7af, 0xffff5bb1, 0x895cd7be,
        0x6b901122, 0xfd987193, 0xa679438e, 0x49b40821,
        0xf61e2562, 0xc040b340, 0x265e5a51, 0xe9b6c7aa,
        0xd62f105d, 0x02441453, 0xd8a1e681, 0xe7d3fbc8,
        0x21e1cde6, 0xc33707d6, 0xf4d50d87, 0x455a14ed,
        0xa9e3e905, 0xfcefa3f8, 0x676f02d9, 0x8d2a4c8a,
        0xfffa3942, 0x8771f681, 0x6d9d6122, 0xfde5380c,
        0xa4beea44, 0x4bdecfa9, 0xf6bb4b60, 0xbebfbc70,
        0x289b7ec6, 0xeaa127fa, 0xd4ef3085, 0x04881d05,
        0xd9d4d039, 0xe6db99e5, 0x1fa27cf8, 0xc4ac5665,
        0xf4292244, 0x432aff97, 0xab9423a7, 0xfc93a039,
        0x655b59c3, 0x8f0ccc92, 0xffeff47d, 0x85845dd1,
        0x6fa87e4f, 0xfe2ce6e0, 0xa3014314, 0x4e0811a1,
        0xf7537e82, 0xbd3af235, 0x2ad7d2bb, 0xeb86d391,
    ]

    private static let md5Shifts: [UInt32] = [
        7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22,
        5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20,
        4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23,
        6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21,
    ]

    static func md5Hex(_ string: String) -> String {
        var message = Array(string.utf8)
        message.append(0x80)
        while message.count % 64 != 56 { message.append(0) }
        let bitCount = UInt64(string.utf8.count) &* 8
        for shift in stride(from: UInt64(0), to: 64, by: 8) {
            message.append(UInt8((bitCount >> shift) & 0xFF))
        }

        var a0: UInt32 = 0x67452301
        var b0: UInt32 = 0xefcdab89
        var c0: UInt32 = 0x98badcfe
        var d0: UInt32 = 0x10325476

        for chunk in stride(from: 0, to: message.count, by: 64) {
            var m = [UInt32](repeating: 0, count: 16)
            for j in 0..<16 {
                let o = chunk + j * 4
                m[j] = UInt32(message[o])
                    | UInt32(message[o + 1]) << 8
                    | UInt32(message[o + 2]) << 16
                    | UInt32(message[o + 3]) << 24
            }
            var (a, b, c, d) = (a0, b0, c0, d0)
            for i in 0..<64 {
                var f: UInt32
                var g: Int
                switch i {
                case 0..<16:
                    f = (b & c) | (~b & d); g = i
                case 16..<32:
                    f = (d & b) | (~d & c); g = (5 * i + 1) % 16
                case 32..<48:
                    f = b ^ c ^ d; g = (3 * i + 5) % 16
                default:
                    f = c ^ (b | ~d); g = (7 * i) % 16
                }
                f = f &+ a &+ md5K[i] &+ m[g]
                a = d
                d = c
                c = b
                let shift = md5Shifts[i]
                b = b &+ ((f << shift) | (f >> (32 - shift)))
            }
            a0 = a0 &+ a
            b0 = b0 &+ b
            c0 = c0 &+ c
            d0 = d0 &+ d
        }

        var digest = [UInt8]()
        for v in [a0, b0, c0, d0] {
            for byte in 0..<4 {
                digest.append(UInt8((v >> (byte * 8)) & 0xFF))
            }
        }
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}

// MARK: - 搜索结果

/// wbi/search/type 的单条视频结果。搜索项不带 cid —— 入队前必须先
/// 用 bvid 调 pagelist 换 cid（见 BiliDirectClient.firstCID）。
struct BiliSearchItem: Equatable {
    let bvid: String
    /// 剥掉 <em class="keyword"> 高亮标记后的标题。
    let title: String
    let author: String
    let durationSeconds: Int
    let pic: URL?
    let play: Int
}

/// search_type=bili_user 的单条 UP 主结果。mid 是空间页主键
/// （space.bilibili.com/<mid>）；用户行不带任何视频内容——点进
/// UP 主要先经 space 接口拉投稿列表，再走视频搜索同一条入队链。
struct BiliSearchUser: Equatable {
    let mid: UInt64
    let name: String
    let signature: String
    let fans: Int
    let videos: Int
    let pic: URL?
}

enum BiliSearch {
    /// 高亮标记会污染 UI 与排序匹配（中文按码点比较），解析期剥净。
    static func stripEmTags(_ text: String) -> String {
        var out = text
        for tag in ["<em class=\"keyword\">", "<em>", "</em>"] {
            out = out.replacingOccurrences(of: tag, with: "")
        }
        return out
    }

    /// B 站返回 "4:30" 或 "1:02:03" 两种时长形状。任一组件解析失败
    /// 即整体拒绝——compactMap 会静默丢掉 "x:30" 的 "x"，把垃圾时长
    /// 当成 30 秒放进队列。
    static func durationSeconds(_ text: String) -> Int? {
        let parts = text.split(separator: ":")
        guard !parts.isEmpty else { return nil }
        var seconds = 0
        for part in parts {
            guard let value = Int(part), value >= 0 else { return nil }
            seconds = seconds * 60 + value
        }
        return seconds
    }

    /// pic 形如 "//i0.hdslb.com/..."，缺协议就补 https:。明文 http://
    /// (view 接口实测形状) 也升 https——图片 CDN 支持 https 且 ATS 默认拦
    /// 明文 http, 放行即真机封面全灭; 只动自家 CDN 域不误伤外站链接。
    static func httpsPic(_ text: String) -> URL? {
        if text.hasPrefix("//") { return URL(string: "https:\(text)") }
        if text.hasPrefix("http://"), let host = URL(string: text)?.host, host.hasSuffix("hdslb.com") {
            return URL(string: "https://" + text.dropFirst("http://".count))
        }
        if text.hasPrefix("http") { return URL(string: text) }
        return nil
    }

    /// gaia 风控挑战的空载荷形状：code:0 但 data 里只有 v_voucher、没有
    /// result。签名与 headers 都无辜（同参 curl/python 放行、URLSession
    /// 被判），是客户端传输指纹被盯上的信号——客户端据此降级 unsigned
    /// 老接口重试。纯函数，core 测试用真实挑战体 fixture 钉死。只在
    /// decode 已失败后咨询，所以无需处理 result 同时存在的形状。
    static func isChallenge(_ data: Data) -> Bool {
        struct Payload: Decodable {
            struct PayloadData: Decodable {
                let v_voucher: String?
            }
            let data: PayloadData
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data) else { return false }
        return payload.data.v_voucher != nil
    }

    static func decode(_ data: Data) -> [BiliSearchItem]? {
        struct Payload: Decodable {
            struct PayloadData: Decodable {
                struct Item: Decodable {
                    let bvid: String?
                    let title: String?
                    let author: String?
                    let duration: String?
                    let pic: String?
                    let play: Int?
                    let isPay: Int?
                    // is_pay 在 JSON 里是 snake_case，合成键名对不上。
                    enum CodingKeys: String, CodingKey {
                        case bvid, title, author, duration, pic, play
                        case isPay = "is_pay"
                    }

                    init(from decoder: Decoder) throws {
                        let c = try decoder.container(keyedBy: CodingKeys.self)
                        bvid = try c.decodeIfPresent(String.self, forKey: .bvid)
                        title = try c.decodeIfPresent(String.self, forKey: .title)
                        author = try c.decodeIfPresent(String.self, forKey: .author)
                        pic = try c.decodeIfPresent(String.self, forKey: .pic)
                        // B 站不同 type 的结果项字段类型漂移：play/duration/
                        // isPay 可能以字符串或数字出现（live/ketang/special
                        // 形状各异），任一形状都解成统一类型，坏值归 nil。
                        // 一个硬类型断言失败会炸掉整个 result 数组的解码，
                        // 把 17 条好结果陪葬——全部宽容化。
                        play = Self.flexibleInt(c, .play)
                        isPay = Self.flexibleInt(c, .isPay)
                        if let seconds = Self.flexibleInt(c, .duration) {
                            duration = String(seconds)
                        } else {
                            duration = try c.decodeIfPresent(String.self, forKey: .duration)
                        }
                    }

                    private static func flexibleInt(_ c: KeyedDecodingContainer<CodingKeys>, _ key: CodingKeys) -> Int? {
                        if let n = try? c.decodeIfPresent(Int.self, forKey: key) { return n }
                        if let s = try? c.decodeIfPresent(String.self, forKey: key) { return Int(s) }
                        return nil
                    }
                }
                let result: [Item]?
            }
            let data: PayloadData
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data) else { return nil }
        // is_pay=1 是大会员/付费视频，直接 resolve 会 403，解析期滤掉。
        return payload.data.result?.compactMap { item in
            guard let bvid = item.bvid, !bvid.isEmpty, item.isPay != 1,
                  let seconds = item.duration.flatMap(durationSeconds) else { return nil }
            return BiliSearchItem(
                bvid: bvid,
                title: item.title.map(stripEmTags) ?? "",
                author: item.author ?? "",
                durationSeconds: seconds,
                pic: item.pic.flatMap(httpsPic),
                play: item.play ?? 0
            )
        }
    }

    /// search_type=bili_user 的行解码。用户行字段同样类型漂移：
    /// mid/fans/videos 在不同响应里数字或字符串形状都有，任一形状
    /// 都收（同视频行的宽容化）；缺 mid 或 uname 的行整行丢弃，
    /// 缺粉丝/投稿数只归零该项，不陪葬整组结果。
    static func decodeUsers(_ data: Data) -> [BiliSearchUser]? {
        struct Payload: Decodable {
            struct PayloadData: Decodable {
                struct User: Decodable {
                    let mid: UInt64?
                    let uname: String?
                    let usign: String?
                    let fans: Int?
                    let videos: Int?
                    let upic: String?

                    enum CodingKeys: String, CodingKey { case mid, uname, usign, fans, videos, upic }

                    init(from decoder: Decoder) throws {
                        let c = try decoder.container(keyedBy: CodingKeys.self)
                        mid = BiliVideoDetail.flexibleUInt64(c, .mid)
                        uname = try c.decodeIfPresent(String.self, forKey: .uname)
                        usign = try c.decodeIfPresent(String.self, forKey: .usign)
                        upic = try c.decodeIfPresent(String.self, forKey: .upic)
                        fans = BiliVideoDetail.flexibleInt(c, .fans)
                        videos = BiliVideoDetail.flexibleInt(c, .videos)
                    }
                }
                let result: [User]?
            }
            let data: PayloadData?
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data),
              let rows = payload.data?.result else { return nil }
        return rows.compactMap { user in
            guard let mid = user.mid, let name = user.uname, !name.isEmpty else { return nil }
            return BiliSearchUser(
                mid: mid,
                name: stripEmTags(name),
                signature: stripEmTags(user.usign ?? ""),
                fans: user.fans ?? 0,
                videos: user.videos ?? 0,
                pic: user.upic.flatMap(httpsPic)
            )
        }
    }

    // MARK: - feat 156 搜索最佳匹配

    /// 从视频结果里评出"最佳匹配"置顶卡,对齐 YouTube Music 搜索页的
    /// Top result 大卡。评分逐规则累加、由组合钉逐项手算钉死:整串相等
    /// (100)>标题包含整串(60)>词级覆盖(+15/词)>UP主命中(整串12/
    /// 逐词4),同分由播放量裁决。零命中返回 nil——没有可靠的最佳匹配
    /// 就不置顶,结果列表保持原序。标题已过 stripEmTags,高亮标记不
    /// 参与匹配。
    enum BestMatchPlan {
        /// query 分词:按空白/标点/符号切开,单字符词剔除(噪声大);
        /// 全被剔除时词级规则空转,整串匹配不受影响。
        static func queryTerms(_ query: String) -> [String] {
            query
                .split { $0.isWhitespace || $0.isPunctuation || $0.isSymbol }
                .map(String.init)
                .filter { $0.count >= 2 }
        }

        static func score(item: BiliSearchItem, query: String) -> Int {
            let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return 0 }
            let lowerTitle = item.title.lowercased()
            let lowerAuthor = item.author.lowercased()
            let lowerQuery = trimmed.lowercased()
            var total = 0
            if lowerTitle == lowerQuery {
                total += 100
            } else if lowerTitle.contains(lowerQuery) {
                total += 60
            }
            let terms = queryTerms(trimmed)
            for term in terms where lowerTitle.contains(term.lowercased()) {
                total += 15
            }
            if lowerAuthor.contains(lowerQuery) {
                total += 12
            } else {
                for term in terms where lowerAuthor.contains(term.lowercased()) {
                    total += 4
                }
            }
            return total
        }

        static func topCard(items: [BiliSearchItem], query: String) -> BiliSearchItem? {
            let scored = items
                .map { (item: $0, value: score(item: $0, query: query)) }
                .filter { $0.value > 0 }
            guard let best = scored.max(by: {
                if $0.value != $1.value { return $0.value < $1.value }
                return $0.item.play < $1.item.play
            }) else { return nil }
            return best.item
        }

        /// feat 335 识曲历史行「播放」:最佳匹配置顶卡的直放面。评分命
        /// 中走 topCard;全部零分(题名/UP 主全不沾)时信任 B 站搜索序
        /// 回退首行——识曲词本身就是识别产物,结果序已是相关性序;空
        /// 结果才 nil(调用侧出「没搜到」回执)。
        static func playPick(items: [BiliSearchItem], query: String) -> BiliSearchItem? {
            topCard(items: items, query: query) ?? items.first
        }
    }
}

/// 视频详情：view(bvid) 的 UP 主与播放/点赞/评论。搜索结果只带作者名，
/// 详情卡要的是观看数——对齐 YouTube Music 播放页的频道行。字段全部
/// 宽容解码（数字或字符串形状都收），缺一项只归零该项，不炸整体。
/// view 响应 data.tags[] 的一行:B 站话题标签(feat 143 详情卡 chips)。
/// BiliPage 同款宽容行:坏形状归零值(id=0/名空),由解码侧行门卫剔除
/// ——单个 chip 的形状漂移不陪葬整张详情卡。
struct BiliVideoTag: Equatable, Decodable {
    let tagId: UInt64
    let tagName: String

    enum CodingKeys: String, CodingKey { case tagId = "tag_id", tagName = "tag_name" }

    init(from decoder: Decoder) throws {
        guard let c = try? decoder.container(keyedBy: CodingKeys.self) else {
            tagId = 0
            tagName = ""
            return
        }
        tagId = BiliVideoDetail.flexibleUInt64(c, .tagId) ?? 0
        tagName = (try? c.decodeIfPresent(String.self, forKey: .tagName)) ?? ""
    }
}

/// view 响应 data.staff[] 的一行：联合投稿贡献者（feat 208）。单主
/// 视频没有 staff 键；行内字段宽容，mid 数字/字符串双兼容（Postgres
/// 同款 int8 序列化形状），name 缺失或 mid 无效的行由构造点门卫剔除。
struct BiliVideoStaffRow: Equatable, Decodable {
    let mid: UInt64
    let name: String
    /// 贡献者角色（API 的 title 字段：UP主/主唱/和声……）。
    let role: String
    let face: String

    enum CodingKeys: String, CodingKey { case mid, name, title, face }

    init(from decoder: Decoder) throws {
        guard let c = try? decoder.container(keyedBy: CodingKeys.self) else {
            mid = 0
            name = ""
            role = ""
            face = ""
            return
        }
        mid = BiliVideoDetail.flexibleUInt64(c, .mid) ?? 0
        name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
        role = (try? c.decodeIfPresent(String.self, forKey: .title)) ?? ""
        face = (try? c.decodeIfPresent(String.self, forKey: .face)) ?? ""
    }
}

struct BiliVideoDetail: Equatable {
    let title: String
    let pic: URL?
    let ownerName: String
    let view: Int
    let like: Int
    let reply: Int
    /// 视频所属合集（view 响应的 ugc_season）；无归属为 nil。
    /// 默认值让 archive/stat 降级腿的构造点零改动。
    var season: BiliSeason? = nil
    /// 分P 列表（view 响应的 data.pages）。单 P 视频同样返回一行，
    /// 入口判断 count > 1；默认值让降级腿构造点零改动。
    var pages: [BiliPage] = []
    /// UP 主 mid（feat 106 关注入口寻址）。archive/stat 降级腿没有
    /// owner，默认 nil 让构造点零改动；sheet 缺 mid 时隐藏关注按钮。
    var ownerMid: UInt64? = nil
    /// 话题标签（view 响应的 data.tags，feat 143 详情卡 chips）。
    /// 降级腿没有 tags，默认空数组让构造点零改动。
    var tags: [BiliVideoTag] = []
    /// 视频简介（view 响应的 data.desc，feat 145 时间戳跳转）。
    /// 降级腿没有 desc，默认空串让构造点零改动。
    var desc: String = ""
    /// 联合投稿贡献者（view 响应的 data.staff，feat 208）。降级腿与
    /// 单主视频都没有 staff，默认空数组让构造点零改动。
    var staff: [BiliVideoStaffRow] = []

    /// 贡献者显示行（feat 208）：联合投稿用 staff 全列，单主视频回退
    /// owner 一行（角色「UP主」）；无 owner mid 的降级腿净零不显示。
    /// staff 行角色缺省时兜底「联合投稿」。
    static func creditsRows(detail: BiliVideoDetail)
        -> [(mid: UInt64, name: String, role: String, face: String)] {
        if !detail.staff.isEmpty {
            return detail.staff.map {
                ($0.mid, $0.name, $0.role.isEmpty ? "联合投稿" : $0.role, $0.face)
            }
        }
        guard let mid = detail.ownerMid, mid > 0 else { return [] }
        return [(mid, detail.ownerName, "UP主", "")]
    }

    /// B 站播放页的计数格式：万/亿缩放，不足一万原样。与
    /// stripEmTags 同级纯函数，core 测试钉住边界。
    static func countText(_ value: Int) -> String {
        func scale(_ unit: String, divisor: Double) -> String {
            let text = String(format: "%.1f", Double(value) / divisor)
            return (text.hasSuffix(".0") ? String(text.dropLast(2)) : text) + unit
        }
        if value >= 100_000_000 { return scale("亿", divisor: 100_000_000) }
        if value >= 10_000 { return scale("万", divisor: 10_000) }
        return String(value)
    }

    /// 简介时间戳（feat 145）：desc 里的 h:mm:ss / m:ss 可点跳转。
    /// 模式 = 可选小时组 + 分钟 + 两位秒；秒缺两位（1:5）或超 59 的
    /// 分钟（1:60）天然不匹配，00:00 无跳转价值丢弃，起点紧邻数字或
    /// 冒号的匹配丢弃（12:34:56 已被最左整段吃掉，防残余 34:56 重复
    /// 入列）。range 挂在传入串上供详情卡染色渲染。
    struct DescTimestamp: Equatable {
        let seconds: Int
        let range: Range<String.Index>
    }

    static func descTimestamps(_ desc: String) -> [DescTimestamp] {
        guard !desc.isEmpty else { return [] }
        let pattern = "(?:(\\d{1,3}):)?([0-5]?\\d):([0-5]\\d)"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let ns = desc as NSString
        var rows: [DescTimestamp] = []
        for match in regex.matches(in: desc, range: NSRange(location: 0, length: ns.length)) {
            let start = match.range.location
            if start > 0 {
                let prevRange = NSRange(location: start - 1, length: 1)
                let prev = ns.substring(with: prevRange)
                if let scalar = prev.unicodeScalars.first,
                   CharacterSet.decimalDigits.contains(scalar) || prev == ":" {
                    continue
                }
            }
            let hours = match.range(at: 1).location != NSNotFound
                ? Int(ns.substring(with: match.range(at: 1))) ?? 0 : 0
            let minutes = Int(ns.substring(with: match.range(at: 2))) ?? 0
            let seconds = hours * 3600 + minutes * 60 + (Int(ns.substring(with: match.range(at: 3))) ?? 0)
            guard seconds > 0 else { continue }
            let lower = String.Index(utf16Offset: start, in: desc)
            let upper = String.Index(utf16Offset: start + match.range.length, in: desc)
            rows.append(DescTimestamp(seconds: seconds, range: lower..<upper))
        }
        return rows
    }

    /// 简介行拆片段（feat 145 渲染面）：一行按 descTimestamps 匹配拆成
    /// 正文/时间戳交替片段——UI ForEach 直渲，不再在 ViewBuilder 闭包
    /// 里做游标赋值（赋值语句进 buildExpression 是编译悬崖）。无时间戳
    /// 行整行一段正文。
    struct DescSegment: Equatable {
        let text: String
        let isStamp: Bool
        let seconds: Int
    }

    static func descSegments(_ line: String) -> [DescSegment] {
        // 空行(多行 desc split 的产物)零段——ForEach 渲染零元素,
        // 不给空 HStack 占位。
        guard !line.isEmpty else { return [] }
        let stamps = descTimestamps(line)
        guard !stamps.isEmpty else {
            return [DescSegment(text: line, isStamp: false, seconds: 0)]
        }
        var rows: [DescSegment] = []
        var cursor = line.startIndex
        for stamp in stamps {
            if cursor < stamp.range.lowerBound {
                rows.append(DescSegment(
                    text: String(line[cursor..<stamp.range.lowerBound]),
                    isStamp: false, seconds: 0
                ))
            }
            rows.append(DescSegment(text: String(line[stamp.range]), isStamp: true, seconds: stamp.seconds))
            cursor = stamp.range.upperBound
        }
        if cursor < line.endIndex {
            rows.append(DescSegment(text: String(line[cursor...]), isStamp: false, seconds: 0))
        }
        return rows
    }

    /// 评论文本拆行成段（feat 187）：评论正文可含换行，按行复用
    /// descSegments——同一匹配语义（m:ss / h:mm:ss、前置数字或冒号
    /// 防重、00:00 丢弃）。空行零段，渲染侧 ForEach 零占位。
    static func commentSegments(_ text: String) -> [[DescSegment]] {
        text.split(separator: "\n", omittingEmptySubsequences: true)
            .map { descSegments(String($0)) }
    }

    static func decode(_ data: Data) -> BiliVideoDetail? {
        struct Payload: Decodable {
            struct PayloadData: Decodable {
                struct Owner: Decodable {
                    let name: String?
                    let mid: Int?
                }
                struct Stats: Decodable {
                    let view: Int?
                    let like: Int?
                    let reply: Int?
                    enum CodingKeys: String, CodingKey { case view, like, reply }
                    init(from decoder: Decoder) throws {
                        let c = try decoder.container(keyedBy: CodingKeys.self)
                        // stat 数值对未登录/风控态可能是字符串形状，宽容化
                        // 同 BiliSearch.play；共用外层的 flexibleInt。
                        view = BiliVideoDetail.flexibleInt(c, .view)
                        like = BiliVideoDetail.flexibleInt(c, .like)
                        reply = BiliVideoDetail.flexibleInt(c, .reply)
                    }
                }
                let title: String?
                let pic: String?
                let owner: Owner?
                let stat: Stats?
                // var：空 items 的合集要在 init 里归 nil（let 二次赋值非法）
                var season: BiliSeason?
                var pages: [BiliPage]
                var tags: [BiliVideoTag]?
                var staff: [BiliVideoStaffRow]?
                let desc: String?

                enum CodingKeys: String, CodingKey {
                    case title, pic, owner, stat, pages, tags, staff, desc
                    case season = "ugc_season"
                }

                init(from decoder: Decoder) throws {
                    let c = try decoder.container(keyedBy: CodingKeys.self)
                    title = try? c.decodeIfPresent(String.self, forKey: .title)
                    pic = try? c.decodeIfPresent(String.self, forKey: .pic)
                    owner = try? c.decodeIfPresent(Owner.self, forKey: .owner)
                    stat = try? c.decodeIfPresent(Stats.self, forKey: .stat)
                    // 合集与正文解耦：ugc_season 形状漂移只丢合集入口，
                    // 不陪葬整张详情卡（合成解码遇坏形状会让整包解码失败）。
                    season = try? c.decodeIfPresent(BiliSeason.self, forKey: .season)
                    // 无可播行的合集没有入口价值，归 nil——否则卡片会出现
                    // "0 集"按钮（同 BiliSeason.decode 的门槛）。
                    if season?.items.isEmpty == true { season = nil }
                    // 分P 同合集解耦：pages 形状漂移只丢分P入口。行门卫
                    // （cid≠0 + 时长>0）在这里过，缺键行的 BiliPage 全零
                    // 值恰被滤掉——单 P 视频保留一行，入口判 count > 1。
                    let rawPages = (try? c.decodeIfPresent([BiliPage].self, forKey: .pages)) ?? []
                    pages = rawPages.filter { $0.cid != 0 && $0.seconds > 0 }
                    // 话题标签同分P解耦：tags 形状漂移只丢 chips 行。
                    // 行门卫（id≠0 + 名非空白）在这里过。
                    let rawTags = (try? c.decodeIfPresent([BiliVideoTag].self, forKey: .tags)) ?? []
                    tags = rawTags.filter { $0.tagId != 0 && !$0.tagName.trimmingCharacters(in: .whitespaces).isEmpty }
                    // 联合投稿同分P解耦：staff 形状漂移只丢贡献者行，
                    // 不陪葬详情卡。行门卫（mid≠0 + name 非空 + mid 去重）
                    // 在构造点过，行内坏值全零恰被滤掉。
                    staff = try? c.decodeIfPresent([BiliVideoStaffRow].self, forKey: .staff)
                    // 简介纯文本：形状漂移（对象/数组）只丢简介行，不陪葬详情卡。
                    desc = (try? c.decodeIfPresent(String.self, forKey: .desc)) ?? nil
                }
            }
            let data: PayloadData?
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data),
              let detail = payload.data,
              let name = detail.owner?.name, !name.isEmpty else { return nil }
        // 联合投稿行门卫：mid 无效/name 空白的行剔除，重复 mid 取首个
        // （同人偶发多行同 mid，显示侧重复无意义）。单主视频天然空。
        var seenMids = Set<UInt64>()
        var staffRows: [BiliVideoStaffRow] = []
        for row in (detail.staff ?? []) {
            guard row.mid != 0,
                  !row.name.trimmingCharacters(in: .whitespaces).isEmpty,
                  seenMids.insert(row.mid).inserted else { continue }
            staffRows.append(row)
        }
        return BiliVideoDetail(
            title: detail.title ?? "",
            pic: detail.pic.flatMap(BiliSearch.httpsPic),
            ownerName: name,
            view: detail.stat?.view ?? 0,
            like: detail.stat?.like ?? 0,
            reply: detail.stat?.reply ?? 0,
            season: detail.season,
            pages: detail.pages,
            ownerMid: detail.owner?.mid.flatMap { UInt64(max(0, $0)) },
            tags: detail.tags ?? [],
            desc: detail.desc ?? "",
            staff: staffRows
        )
    }

    /// archive/stat 的裸统计解码（core 测试用 fixture 走同一入口）。
    /// 复用 Stats 的宽容整数解码，形状只有 code/data/{view,like,reply}。
    static func decodeArchiveStat(_ data: Data) -> (view: Int, like: Int, reply: Int)? {
        struct Payload: Decodable {
            struct PayloadData: Decodable {
                let view: Int?
                let like: Int?
                let reply: Int?
                enum CodingKeys: String, CodingKey { case view, like, reply }
                init(from decoder: Decoder) throws {
                    let c = try decoder.container(keyedBy: CodingKeys.self)
                    view = BiliVideoDetail.flexibleInt(c, .view)
                    like = BiliVideoDetail.flexibleInt(c, .like)
                    reply = BiliVideoDetail.flexibleInt(c, .reply)
                }
            }
            let data: PayloadData?
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data),
              let stats = payload.data else { return nil }
        return (view: stats.view ?? 0, like: stats.like ?? 0, reply: stats.reply ?? 0)
    }

    fileprivate static func flexibleInt<K: CodingKey>(_ c: KeyedDecodingContainer<K>, _ key: K) -> Int? {
        if let n = try? c.decodeIfPresent(Int.self, forKey: key) { return n }
        if let s = try? c.decodeIfPresent(String.self, forKey: key) { return Int(s) }
        return nil
    }

    fileprivate static func flexibleUInt64<K: CodingKey>(_ c: KeyedDecodingContainer<K>, _ key: K) -> UInt64? {
        if let n = try? c.decodeIfPresent(UInt64.self, forKey: key) { return n }
        if let s = try? c.decodeIfPresent(String.self, forKey: key) { return UInt64(s) }
        return nil
    }
}

// MARK: - 合集

/// A video can occur more than once, including with different parts.
struct BiliPlaylistEntry: Equatable {
    let item: BiliSearchItem
    let cid: UInt64
    var page: Int? = nil
}

struct BiliSeasonSection: Equatable {
    let title: String
    let indices: Range<Int>
}

struct BiliSeason: Equatable, Decodable, Identifiable {
    let id: Int64
    let title: String
    let items: [BiliPlaylistEntry]
    let sections: [BiliSeasonSection]

    init(id: Int64, title: String, items: [BiliPlaylistEntry], sections: [BiliSeasonSection] = []) {
        self.id = id
        self.title = title
        self.items = items
        self.sections = sections
    }

    private struct Episode: Decodable {
        let bvid: String
        let cid: UInt64
        let page: BiliPage?
        let title: String?
        let pic: String?
        let author: String?
        let seconds: Int?
        let view: Int?

        enum CodingKeys: String, CodingKey { case bvid, cid, title, arc, page }
        enum ArcKeys: String, CodingKey { case pic, duration, owner, stat }
        enum OwnerKeys: String, CodingKey { case name }
        enum StatKeys: String, CodingKey { case view }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            // bvid/cid 是播放链必需键；cid 形状漂移同 mid，字符串也收
            bvid = (try? c.decodeIfPresent(String.self, forKey: .bvid)) ?? ""
            let part = try? c.decode(BiliPage.self, forKey: .page)
            let episodeCID = BiliVideoDetail.flexibleUInt64(c, .cid) ?? 0
            let resolvedCID = episodeCID == 0 ? (part?.cid ?? 0) : episodeCID
            cid = resolvedCID
            page = part?.cid == resolvedCID ? part : nil
            title = try? c.decodeIfPresent(String.self, forKey: .title)
            // 封面/时长/UP主/播放数都在 arc 里（实测 ep 顶层只有
            // aid/bvid/cid/title/page...），任一缺失只归空，不陪葬
            if let arc = try? c.nestedContainer(keyedBy: ArcKeys.self, forKey: .arc) {
                pic = try? arc.decodeIfPresent(String.self, forKey: .pic)
                seconds = BiliVideoDetail.flexibleInt(arc, .duration)
                if let stat = try? arc.nestedContainer(keyedBy: StatKeys.self, forKey: .stat) {
                    view = BiliVideoDetail.flexibleInt(stat, .view)
                } else {
                    view = nil
                }
                if let owner = try? arc.nestedContainer(keyedBy: OwnerKeys.self, forKey: .owner) {
                    author = try? owner.decodeIfPresent(String.self, forKey: .name)
                } else {
                    author = nil
                }
            } else {
                pic = nil
                seconds = nil
                view = nil
                author = nil
            }
        }

        var entry: BiliPlaylistEntry? {
            let duration = page.flatMap { $0.seconds > 0 ? $0.seconds : nil } ?? seconds ?? 0
            guard !bvid.isEmpty, cid != 0, duration > 0 else { return nil }
            let item = BiliSearchItem(bvid: bvid, title: title.map(BiliSearch.stripEmTags) ?? page?.title ?? "",
                                      author: author ?? "", durationSeconds: duration,
                                      pic: pic.flatMap(BiliSearch.httpsPic), play: view ?? 0)
            return BiliPlaylistEntry(item: item, cid: cid, page: page.flatMap { $0.page > 0 ? $0.page : nil })
        }
    }

    /// 占位解码器：空 init(from:) 对任何 JSON 元素都不抛错。unkeyed
    /// 容器 decode 失败不前进游标，原地重试同一行会死循环——坏行
    /// 用它垫一步跳过。
    private struct AnyElement: Decodable { init(from decoder: Decoder) throws {} }

    enum CodingKeys: String, CodingKey { case seasonId = "season_id", title, sections }
    enum SectionKeys: String, CodingKey { case title, episodes }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let n = try? c.decodeIfPresent(Int64.self, forKey: .seasonId) {
            id = n
        } else {
            id = (try? c.decodeIfPresent(String.self, forKey: .seasonId))?.flatMap(Int64.init) ?? 0
        }
        title = (try? c.decodeIfPresent(String.self, forKey: .title)) ?? ""
        var entries: [BiliPlaylistEntry] = []
        var groups: [BiliSeasonSection] = []
        if var sections = try? c.nestedUnkeyedContainer(forKey: .sections) {
            while !sections.isAtEnd {
                guard let section = try? sections.nestedContainer(keyedBy: SectionKeys.self) else {
                    _ = try sections.decode(AnyElement.self)
                    continue
                }
                // nestedContainer already advanced the section cursor.
                guard var episodes = try? section.nestedUnkeyedContainer(forKey: .episodes) else { continue }
                let start = entries.count
                while !episodes.isAtEnd {
                    if let episode = try? episodes.decode(Episode.self) {
                        if let entry = episode.entry { entries.append(entry) }
                    } else {
                        _ = try episodes.decode(AnyElement.self)
                    }
                }
                guard entries.count > start else { continue }
                let name = (try? section.decode(String.self, forKey: .title)) ?? ""
                groups.append(BiliSeasonSection(title: name, indices: start..<entries.count))
            }
        }
        items = entries
        sections = groups
    }

    /// view 全响应的静态入口（core 测试用 fixture 走同一入口）。
    /// 没有可播行的合集归 nil——没有行就没有入口价值。
    static func decode(_ data: Data) -> BiliSeason? {
        struct Payload: Decodable {
            struct PayloadData: Decodable { let ugc_season: BiliSeason? }
            let data: PayloadData?
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data),
              let season = payload.data?.ugc_season, !season.items.isEmpty else { return nil }
        return season
    }
}

// feat 138 UP主合集货架：seasons_list 响应 data.list[] 的一行——
/// 货架 chip 只需要点开锚 + 展示三件套（season_id/标题/封面/集数），
/// bvid 是抓取锚（seasons_list 自带一集 bvid，view(bvid:) 响应的
/// ugc_season 即整季，136/137 同一条解码通路零新增解析）。宽容解码
/// 同 BiliSeason 族：数值双兼容、缺字段归缺省；bvid 缺失的行丢弃
///（没有锚就点不开，同 Episode 的 bvid 门卫——抛错即丢行，游标由
/// unkeyed 垫步推进）。
struct BiliSeasonSummary: Equatable, Decodable {
    let seasonId: Int64
    let title: String
    let cover: String?
    let total: Int
    let bvid: String

    enum CodingKeys: String, CodingKey {
        case seasonId = "season_id", title, cover, total, bvid
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        seasonId = Int64(BiliVideoDetail.flexibleInt(c, .seasonId) ?? 0)
        title = (try? c.decodeIfPresent(String.self, forKey: .title)) ?? ""
        cover = (try? c.decodeIfPresent(String.self, forKey: .cover)) ?? nil
        total = BiliVideoDetail.flexibleInt(c, .total) ?? 0
        bvid = (try? c.decodeIfPresent(String.self, forKey: .bvid)) ?? ""
        if bvid.isEmpty {
            throw DecodingError.dataCorrupted(
                DecodingError.Context(codingPath: decoder.codingPath,
                                      debugDescription: "seasons_list row without bvid anchor"))
        }
    }

    /// seasons_list 的静态入口（core 测试 fixture 走同一入口）。
    /// data.list 逐行宽容化：坏行垫游标跳过而不是炸整个货架（unkeyed
    /// 容器 decode 失败不前进游标，AnyElement 垫一步防死循环，同
    /// BiliSeason.Episode 的 AnyElement 形状）；list 缺失归空货架
    /// ——空货架是合法降级态，不挡投稿页。
    static func decodeList(_ data: Data) -> [BiliSeasonSummary] {
        struct PayloadData: Decodable {
            let list: [BiliSeasonSummary]
            enum PayloadKeys: String, CodingKey { case list }
            private struct AnyElement: Decodable { init(from decoder: Decoder) throws {} }
            init(from decoder: Decoder) throws {
                let c = try decoder.container(keyedBy: PayloadKeys.self)
                var rows: [BiliSeasonSummary] = []
                if var unkeyed = try? c.nestedUnkeyedContainer(forKey: .list) {
                    while !unkeyed.isAtEnd {
                        if let row = try? unkeyed.decode(BiliSeasonSummary.self) {
                            rows.append(row)
                        } else {
                            _ = try? unkeyed.decode(AnyElement.self)
                        }
                    }
                }
                list = rows
            }
        }
        struct Payload: Decodable {
            let data: PayloadData?
        }
        return (try? JSONDecoder().decode(Payload.self, from: data))?.data?.list ?? []
    }
}

extension BiliSeasonSummary {
    /// 显式成员构造器：init(from:) 写在主体里杀掉隐式 memberwise 合成
    ///（137 同坑），probe/钉测直接构造货架行全靠它。cover 缺省 nil。
    init(seasonId: Int64, title: String, cover: String? = nil, total: Int, bvid: String) {
        self.seasonId = seasonId
        self.title = title
        self.cover = cover
        self.total = total
        self.bvid = bvid
    }
}

// MARK: - 分P

/// view 响应 data.pages[] 的一行：同一 bvid 下的分P（YTM 碟片多音轨的
/// 对应物，实测周杰伦演唱会实况 200 P）。单 P 视频同样带一行 pages，
/// 入口由调用侧判 count > 1。行宽容化同合集剧集：字段全 try?，init
/// 对任何元素形状都不抛——坏行落全零值，由 BiliVideoDetail 侧按
/// cid/时长门卫丢弃而不是炸整个数组解码。
struct BiliPage: Hashable, Decodable {
    /// 页序号（view 的 page 字段），sheet 行 id 与 "P{n}" 兜底标题用。
    let page: Int
    let cid: UInt64
    /// part 字段；缺失/坏形状归空串，显示侧兜底 "P\(page)"。
    let title: String
    let seconds: Int

    enum CodingKeys: String, CodingKey { case page, cid, duration, part }

    init(from decoder: Decoder) throws {
        guard let c = try? decoder.container(keyedBy: CodingKeys.self) else {
            page = 0
            cid = 0
            title = ""
            seconds = 0
            return
        }
        page = BiliVideoDetail.flexibleInt(c, .page) ?? 0
        cid = BiliVideoDetail.flexibleUInt64(c, .cid) ?? 0
        // part 走 stripEmTags：搜索词高亮的 <em> 标签同样会出现在分P标题里
        title = (try? c.decodeIfPresent(String.self, forKey: .part)).map(BiliSearch.stripEmTags) ?? ""
        seconds = BiliVideoDetail.flexibleInt(c, .duration) ?? 0
    }
}

// MARK: - 相关推荐

/// archive/related 的单条相关视频：游客可达端点里唯一现成给 cid 的，
/// 入队零请求直通（同分P行的 knownCID 路径）。cid 由行结构单独携带
/// ——BiliSearchItem 形状保持与搜索/投稿同一入队链零适配。
struct BiliRelatedRow {
    let item: BiliSearchItem
    let cid: UInt64
}

enum BiliRelated {
    struct Archive: Decodable {
        let bvid: String?
        let title: String?
        let duration: Int?
        let pic: String?
        private let cid: CID?
        private let videos: Int?
        private let owner: Owner?
        private let stat: Stat?

        private struct Owner: Decodable { let name: String? }
        private struct Stat: Decodable { let view: Int? }

        var item: BiliSearchItem? {
            guard let bvid, !bvid.isEmpty, title != "视频已失效" else { return nil }
            return BiliSearchItem(
                bvid: bvid, title: title ?? "", author: owner?.name ?? "",
                durationSeconds: duration ?? 0, pic: pic.flatMap(BiliSearch.httpsPic),
                play: stat?.view ?? 0
            )
        }

        var isMultipart: Bool { (videos ?? 1) > 1 }
        var playbackCID: UInt64? { cid?.value }
    }

    private struct CID: Decodable {
        let value: UInt64?

        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            let parsed = (try? container.decode(UInt64.self))
                ?? (try? container.decode(String.self)).flatMap { UInt64($0) }
            value = parsed.flatMap { $0 > 0 ? $0 : nil }
        }
    }

    static func decodeArchives(_ data: Data) -> [Archive]? {
        struct Payload: Decodable {
            let code: Int
            let data: [Archive]?
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data),
              payload.code == 0 else { return nil }
        return payload.data
    }

    static func decodeRows(_ data: Data) -> [BiliRelatedRow]? {
        decodeArchives(data)?.compactMap { archive in
            guard let item = archive.item, item.durationSeconds > 0,
                  let cid = archive.playbackCID else { return nil }
            return BiliRelatedRow(item: item, cid: cid)
        }
    }

    static func parseViewCid(_ data: Data) -> UInt64? {
        struct Payload: Decodable {
            struct Body: Decodable { let cid: CID? }
            let code: Int
            let data: Body?
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data),
              payload.code == 0 else { return nil }
        return payload.data?.cid?.value
    }

    static func requestURL(bvid: String, limit: Int) -> URL? {
        var components = URLComponents(string: "https://api.bilibili.com/x/web-interface/archive/related")
        components?.queryItems = [
            URLQueryItem(name: "bvid", value: bvid),
            URLQueryItem(name: "pn", value: "1"),
            URLQueryItem(name: "ps", value: String(limit)),
        ]
        return components?.url
    }

    /// Fallback for an archive whose related row omits its cid.
    static func viewRequestURL(bvid: String) -> URL? {
        var components = URLComponents(string: "https://api.bilibili.com/x/web-interface/view")
        components?.queryItems = [URLQueryItem(name: "bvid", value: bvid)]
        return components?.url
    }
}

// MARK: - 热门榜

/// ranking/v2 音乐区榜单行。行字段与 archive/related 同名同形
/// （bvid/title/cid/duration/pic/owner/stat），cid 内联所以入队零请求
/// 直通——直接复用 BiliRelatedRow 的 (item, cid) 对，UI 行链零适配。
enum BiliRanking {
    /// data.list 是 data 下嵌一层的数组（related 是 data 直接数组）。
    /// 榜单行都是当日活跃视频不混失效行，只做 bvid/cid/duration 兜底
    /// 剔除。纯函数，core 测试用最小 fixture 验证嵌层与形状映射。
    static func decodeRows(_ data: Data) -> [BiliRelatedRow]? {
        struct Owner: Decodable { let name: String }
        struct Stat: Decodable { let view: Int }
        struct Row: Decodable {
            let bvid: String
            let title: String
            let cid: UInt64
            let duration: Int
            let pic: String?
            let owner: Owner
            let stat: Stat
        }
        struct Payload: Decodable {
            struct PayloadData: Decodable { let list: [Row]? }
            let data: PayloadData?
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data),
              let rows = payload.data?.list else { return nil }
        return rows.compactMap { row in
            guard row.duration > 0,
                  !row.bvid.isEmpty,
                  row.cid != 0 else { return nil }
            return BiliRelatedRow(
                item: BiliSearchItem(
                    bvid: row.bvid,
                    title: row.title,
                    author: row.owner.name,
                    durationSeconds: row.duration,
                    pic: row.pic.flatMap(BiliSearch.httpsPic),
                    play: row.stat.view
                ),
                cid: row.cid
            )
        }
    }
}

/// 音乐区分区榜（135）：x/web-interface/ranking/region rid=28。行形状
/// 平铺——author/play/duration/pic 全在顶层（related 是 owner/stat 嵌
/// 套），无 cid，选择视频时再读取分 P 列表。
/// duration 是字符串 "m:ss"（实测 "61:18" 分钟破 60，"0:10" 也有），
/// 复用 BiliSearch.durationSeconds 的逐段解析。day 参数实测 row 数：
/// day=1 十一行最肥，day=3 只四行、day=7 九行——不照 web 页"三日榜"
/// 叙事硬编码 day=3。免签可达（无 cookie curl code:0），gaia 对免签腿
/// 历史上放行（ranking/v2 同族先例）。
enum BiliRegionRank {
    static func requestURL(rid: Int = 28, day: Int = 1) -> URL? {
        var components = URLComponents(string: "https://api.bilibili.com/x/web-interface/ranking/region")
        components?.queryItems = [
            URLQueryItem(name: "rid", value: String(rid)),
            URLQueryItem(name: "day", value: String(day)),
        ]
        return components?.url
    }

    static func decodeRows(_ data: Data) -> [BiliSearchItem]? {
        struct Row: Decodable {
            let bvid: String?
            let title: String?
            let author: String?
            let play: Int?
            let duration: String?
            let pic: String?
        }
        struct Payload: Decodable {
            let code: Int
            let data: [Row?]?
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data),
              payload.code == 0, let rows = payload.data else { return nil }
        return rows.compactMap { row in
            guard let row, let bvid = row.bvid, !bvid.isEmpty,
                  let seconds = row.duration.flatMap(BiliSearch.durationSeconds),
                  seconds > 0 else { return nil }
            return BiliSearchItem(
                bvid: bvid, title: row.title ?? "", author: row.author ?? "",
                durationSeconds: seconds, pic: row.pic.flatMap(BiliSearch.httpsPic),
                play: row.play ?? 0
            )
        }
    }
}

// MARK: - 收藏夹(feat 65)

/// list-all returns an array on some accounts. The paged list wraps it in data.list.
struct BiliFavFolderSummary: Identifiable, Equatable {
    let id: String
    let title: String
    let mediaCount: Int
    var isDefault: Bool = false

    static func decode(_ data: Data) -> [BiliFavFolderSummary]? {
        decodePage(data)?.folders
    }

    static func decodePage(_ data: Data) -> (folders: [BiliFavFolderSummary], hasMore: Bool)? {
        struct Folder: Decodable {
            let id: Int?
            let title: String?
            let count: Int
            let isDefault: Bool
            enum CodingKeys: String, CodingKey {
                case id, title, mediaID = "media_id", count = "media_count", isDefault = "is_default"
            }
            init(from decoder: Decoder) throws {
                let c = try decoder.container(keyedBy: CodingKeys.self)
                id = BiliVideoDetail.flexibleInt(c, .id) ?? BiliVideoDetail.flexibleInt(c, .mediaID)
                title = try? c.decode(String.self, forKey: .title)
                count = BiliVideoDetail.flexibleInt(c, .count) ?? 0
                isDefault = (try? c.decode(Bool.self, forKey: .isDefault))
                    ?? (BiliVideoDetail.flexibleInt(c, .isDefault) == 1)
            }
        }
        struct Payload: Decodable {
            let code: Int
            let data: Page
            struct Page: Decodable {
                let list: [Folder]
                let hasMore: Bool
                enum CodingKeys: String, CodingKey { case list, count, hasMore = "has_more" }
                init(from decoder: Decoder) throws {
                    if let array = try? decoder.singleValueContainer().decode([Folder].self) {
                        list = array
                        hasMore = false
                        return
                    }
                    let c = try decoder.container(keyedBy: CodingKeys.self)
                    if BiliVideoDetail.flexibleInt(c, .count) == 0, try c.decodeNil(forKey: .list) {
                        list = []
                    } else {
                        list = try c.decode([Folder].self, forKey: .list)
                    }
                    hasMore = (try? c.decode(Bool.self, forKey: .hasMore)) ?? false
                }
            }
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data), payload.code == 0 else { return nil }
        let folders = payload.data.list.compactMap { folder -> BiliFavFolderSummary? in
            guard let id = folder.id, id > 0, let title = folder.title, !title.isEmpty else { return nil }
            return BiliFavFolderSummary(id: String(id), title: title, mediaCount: folder.count,
                                        isDefault: folder.isDefault || title == "默认收藏夹")
        }
        guard payload.data.list.isEmpty || !folders.isEmpty else { return nil }
        return (folders, payload.data.hasMore)
    }
}

/// feat 185 B站点赞列表:x/v2/liked/videos 行的宽容解码。行锚 bvid+
/// title(读侧只需合并序与标题快照,author 顺带),duration/owner 等
/// 宽容可缺;老形状 data 直挂数组也接(同 BiliFav 的双形状传统)。
/// 单页解码失败归 nil 由调用方打日志降级,本地态不动。
enum BiliLiked {
    struct Row {
        let bvid: String
        let title: String
        let author: String
    }

    private struct Media: Decodable {
        let bvid: String?
        let title: String?
        let owner: Owner?
        struct Owner: Decodable { let name: String? }
    }

    /// 单页解码:data.list 行数组(现行形状);老形状 data 直挂数组
    /// 也接。缺 list 且缺数组=形状不认,归 nil。count 缺失归 0
    /// (调用方按"未知总数只认空页"继续翻)。
    static func decodePage(_ data: Data) -> (rows: [Row], total: Int)? {
        func rows(_ medias: [Media]?) -> [Row] {
            (medias ?? []).compactMap { m -> Row? in
                guard let bvid = m.bvid, !bvid.isEmpty,
                      let title = m.title, !title.isEmpty else { return nil }
                return Row(bvid: bvid, title: title, author: m.owner?.name ?? "")
            }
        }
        struct Body: Decodable { let list: [Media]?; let count: Int? }
        struct PayloadObj: Decodable { let data: Body? }
        struct PayloadArr: Decodable { let data: [Media]? }
        if let payload = try? JSONDecoder().decode(PayloadObj.self, from: data), let body = payload.data {
            return (rows: rows(body.list), total: body.count ?? 0)
        }
        if let payload = try? JSONDecoder().decode(PayloadArr.self, from: data) {
            return (rows: rows(payload.data), total: 0)
        }
        return nil
    }
}

/// x/v3/fav/resource/list 行解码 + fid 链接解析。media 行 bvid 走 bv
/// 字段兜底(两字段名共存);非音频行(type≠2)/缺 bv/空标题/零时长
/// 行剔除——播放链必需键,与 search/ranking 行同契约。cid 不在行内,
/// 入队时走 pagelist 现解(与搜索链同跳)。
/// 行模型直接用 BiliSearchItem:入队/详情路径整条复用搜索链。
/// 纯函数,core 测试钉 bv 兜底、失效行剔除、fid 双形态解析。
enum BiliFav {
    /// code 信封:签名腿 code 非 0 时打日志换裸腿(与 gaia 降级日志同形)。
    struct CodeEnvelope: Decodable { let code: Int }

    /// 请求参数:核心参数 + space 同族 SPA 指纹(收藏页与空间页同
    /// 遥测画像;裸腿按 key 前缀剔除指纹族,保留纯核心串)。
    static func itemsParams(fid: String, page: Int) -> [String: String] {
        var params: [String: String] = [
            "media_id": fid,
            "pn": String(page),
            "ps": "20",
            "keyword": "",
            "order": "mtime",
            "type": "0",
            "tid": "0",
            "platform": "web",
        ]
        for (name, value) in BiliSpace.fingerprint { params[name] = value }
        return params
    }

    struct Video {
        let item: BiliSearchItem
        let pageCount: Int?
        let firstCID: UInt64?
    }

    static func pendingVideos(_ videos: [Video], existing: [String]) -> [Video] {
        var seen = Set(existing.map(PlaylistTrackReference.videoID))
        return videos.filter { seen.insert($0.item.bvid).inserted }
    }

    static func decodeMedias(_ data: Data) -> (items: [Video], total: Int)? {
        struct Media: Decodable {
            let bvid: String?
            let bv: String?
            let title: String?
            let upper: Upper?
            let duration: Int
            let cover: String?
            let type: Int
            let page: Int?
            let ugc: UGC?
            struct UGC: Decodable { let first_cid: UInt64? }
            struct Upper: Decodable { let name: String? }
        }
        struct Info: Decodable { let title: String?; let media_count: Int? }
        struct Payload: Decodable {
            struct Body: Decodable { let medias: [Media]?; let info: Info? }
            let data: Body?
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data),
              let body = payload.data else { return nil }
        let items = (body.medias ?? []).compactMap { m -> Video? in
            guard m.type == 2, let bvid = m.bvid ?? m.bv, !bvid.isEmpty,
                  m.duration > 0, let title = m.title, !title.isEmpty else { return nil }
            let item = BiliSearchItem(
                bvid: bvid,
                title: title,
                author: m.upper?.name ?? "",
                durationSeconds: m.duration,
                pic: m.cover.flatMap(BiliSearch.httpsPic),
                play: 0
            )
            return Video(item: item, pageCount: m.page, firstCID: m.ugc?.first_cid)
        }
        return (items: items, total: body.info?.media_count ?? 0)
    }

    /// 收藏夹元信息(x/v3/fav/folder/info):data.title。缺 data 归 nil。
    static func decodeFolderInfo(_ data: Data) -> String? {
        struct Payload: Decodable {
            struct Body: Decodable { let title: String? }
            let data: Body?
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data) else { return nil }
        return payload.data?.title
    }

    static func parseFid(_ text: String) -> String? {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let id = UInt64(value), id > 0 { return String(id) }
        let query = URLComponents(string: value)?.queryItems ?? []
        guard let raw = query.first(where: { $0.name == "fid" || $0.name == "media_id" })?.value,
              let id = UInt64(raw), id > 0 else { return nil }
        return String(id)
    }
}

// MARK: - UP 主投稿

/// space/wbi/arc/search 的风控指纹参数。space 搜索端点在缺这些 SPA
/// 遥测字段时回 code -352（tests/fetch_space_catalog.py 用真实请求
/// 逐一验证过）；值是一次页面访问截获的静态串，B 站目前不校验内容。
enum BiliSpace {
    static let fingerprint: [String: String] = [
        "dm_cover_img_str":
            "QU5HTEUgKE5WSURJQSwgTlZJRElBIEdlRm9yY2UgR1RYIDEwNTAgVGkgKDB4MDAwMDFDODIpIERpcmVjdDNEMTEgdnNfNV8wIHBzXzVfMCwgRDNEMTEpR29vZ2xlIEluYy4gKE5WSURJQS",
        "dm_img_inter": "{\"ds\":[],\"wh\":[4246,4482,82],\"of\":[290,580,290]}",
        "dm_img_list": "[]",
        "dm_img_str": "V2ViR0wgMS4wIChPcGVuR0wgRVMgMi4wIENocm9taXVtKQ",
        "web_location": "333.1387",
        "x-bili-device-req-json":
            "{\"platform\":\"web\",\"device\":\"pc\",\"spmid\":\"333.1387\",\"mobi_app\":\"web_cn\"}",
        "x-bili-locale-json":
            "{\"c_locale\":{\"language\":\"zh\",\"script\":\"Hans\"},\"always_translate\":false}",
    ]

    /// vlist 行解码成 BiliSearchItem——投稿列表与搜索结果同一形状，
    /// UI 的入队/详情路径整条复用，不需要第二套行模型。字段宽容化
    /// 同视频搜索行；缺 bvid 或时长的行丢掉（播放链必需键）。
    static func decodeVideos(_ data: Data) -> [BiliSearchItem]? {
        struct Payload: Decodable {
            struct PayloadData: Decodable {
                struct List: Decodable {
                    struct Video: Decodable {
                        let bvid: String?
                        let title: String?
                        let author: String?
                        let length: String?
                        let pic: String?
                        let play: Int?

                        enum CodingKeys: String, CodingKey {
                            case bvid, title, author, length, pic, play
                        }

                        init(from decoder: Decoder) throws {
                            let c = try decoder.container(keyedBy: CodingKeys.self)
                            bvid = try c.decodeIfPresent(String.self, forKey: .bvid)
                            title = try c.decodeIfPresent(String.self, forKey: .title)
                            author = try c.decodeIfPresent(String.self, forKey: .author)
                            pic = try c.decodeIfPresent(String.self, forKey: .pic)
                            // 与搜索行同款宽容化：length 可能漂移成数字秒数
                            // （live 等形状各异），硬类型断言失败会炸掉整个
                            // vlist 的解码；坏形状只丢自己，空串在
                            // durationSeconds 处归 nil。
                            if let seconds = BiliVideoDetail.flexibleInt(c, .length) {
                                length = String(seconds)
                            } else {
                                length = try c.decodeIfPresent(String.self, forKey: .length)
                            }
                            play = BiliVideoDetail.flexibleInt(c, .play)
                        }
                    }
                    let vlist: [Video]?
                }
                let list: List?
            }
            let data: PayloadData?
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data),
              let rows = payload.data?.list?.vlist else { return nil }
        return rows.compactMap { video in
            guard let bvid = video.bvid, !bvid.isEmpty,
                  let seconds = video.length.flatMap(BiliSearch.durationSeconds) else { return nil }
            return BiliSearchItem(
                bvid: bvid,
                title: BiliSearch.stripEmTags(video.title ?? ""),
                author: video.author ?? "",
                durationSeconds: seconds,
                pic: video.pic.flatMap(BiliSearch.httpsPic),
                play: video.play ?? 0
            )
        }
    }
}

// MARK: - 搜索联想

/// 搜索联想（s.search.bilibili.com/main/suggest）：免签名、免 wbi、
/// 免 buvid，与搜索列表同一套浏览器 UA + Referer 门禁。返回形状
/// `{code:0,result:{tag:[{term,value,name,...}]}}`，无建议时
/// `code:3` 且 tag 为空——两种码都是合法形状，decode 统一归空数组。
/// 只取 `term`（纯文本）；`name` 里的 `<em class="suggest_high_light">`
/// 高亮标记留给网页渲染，不进 UI。
enum BiliSuggest {
    /// 联想上限：YTM 的建议行也就一屏；API 本身一拍最多 10 条。
    static let cap = 8

    /// term 走 URLComponents 百分号编码（CJK 与空格安全）。
    static func requestURL(term: String) -> URL? {
        var components = URLComponents(string: "https://s.search.bilibili.com/main/suggest")
        components?.queryItems = [
            URLQueryItem(name: "main_ver", value: "v1"),
            URLQueryItem(name: "term", value: term),
        ]
        return components?.url
    }

    /// 全宽容解码：一行坏形状只丢自己，不陪葬整个 tag 数组。所以
    /// Row 的 init(from:) 里没有一处会抛错的硬类型断言——term 漂移成
    /// 数字时降级成字符串而不是把 typeMismatch 抛给 JSONDecoder。
    static func decode(_ data: Data) -> [String] {
        struct Payload: Decodable {
            struct Result: Decodable { let tag: [Row]? }
            struct Row: Decodable {
                let term: String?
                init(from decoder: Decoder) throws {
                    let c = try decoder.container(keyedBy: CodingKeys.self)
                    // try? 包住 decodeIfPresent：字符串原样，数字漂移
                    // 降级成字符串，其余归 nil——坏形状只丢自己（宽容
                    // 化铁律），不把 typeMismatch 抛给 JSONDecoder。
                    if let s = try? c.decodeIfPresent(String.self, forKey: .term) {
                        term = s
                    } else if let i = try? c.decodeIfPresent(Int.self, forKey: .term) {
                        term = String(i)
                    } else {
                        term = nil
                    }
                }
                private enum CodingKeys: String, CodingKey { case term }
            }
            let code: Int?
            let result: Result?
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data),
              let rows = payload.result?.tag else { return [] }
        var seen = Set<String>()
        var terms: [String] = []
        for row in rows {
            guard let term = row.term?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !term.isEmpty, seen.insert(term).inserted else { continue }
            terms.append(term)
            if terms.count == cap { break }
        }
        return terms
    }
}

/// gaia 风控 v_voucher 握手的纯函数面：挑战体提取 voucher、握手请求体、
/// 握手响应提取 token。ExClimbWuzhi 本地 curl 实证（2026-12-18，哑
/// voucher 回 {"code":130212,"data":null}）端点吃 JSON 体、错误形状是
/// 顶层 code；成功形状按社区契约 {"code":0,"data":{"token":…}}。挑战
/// 只认传输指纹（URLSession h2 被判、同参 curl/python 放行），所以
/// 解法不是改签名也不是改 headers，而是走 gaia 自己的免指纹握手拿
/// vtoken 再原请求重试。
enum BiliGaia {
    /// 挑战响应体 → v_voucher。挑战形状：data 里有非空 v_voucher（code
    /// 可缺席——写接口三态判定的「风控挑战」臂——也可为 0）；普通响应
    /// 的 data 没有这个字段，decode 失败或空值都归 nil。只在小载荷上
    /// 咨询（调用方 8KB 门），不参与大响应的解码成本。
    static func voucher(in data: Data) -> String? {
        struct Payload: Decodable {
            struct PayloadData: Decodable {
                let v_voucher: String?
            }
            let data: PayloadData?
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data),
              let voucher = payload.data?.v_voucher, !voucher.isEmpty else { return nil }
        return voucher
    }

    /// 握手请求体：{"v_voucher": …}。JSONSerialization 负责转义，voucher
    /// 是服务端回的随机串，不能手工拼。
    static func requestBody(voucher: String) -> Data {
        guard let body = try? JSONSerialization.data(withJSONObject: ["v_voucher": voucher]) else {
            return Data("{}".utf8)
        }
        return body
    }

    /// 握手响应体 → token。code:0 且 data.token 非空才算成功（130212
    /// 一类的拒绝 code 走失败臂）；其余形状归 nil，调用方降级现有
    /// fallback 腿——握手失败绝不向上抛错打断原链路。
    static func token(in data: Data) -> String? {
        struct Payload: Decodable {
            struct PayloadData: Decodable {
                let token: String?
            }
            let code: Int?
            let data: PayloadData?
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data),
              payload.code == 0,
              let token = payload.data?.token, !token.isEmpty else { return nil }
        return token
    }
}

// MARK: - 直连客户端

/// App 直连 B 站的搜索与 cid 解析客户端。worker 侧搜索路线已被
/// Cloudflare 出口 IP 门禁判死（见 verify_playurl.sh 实验记录），所以
/// 搜索/cid 只能端上直连；playurl 的流解析仍归 BilibiliStream。
final class BiliDirectClient {
    static let shared = BiliDirectClient()

    /// 浏览器 UA 是所有 B 站 web 接口的门禁之一（未知 UA 回 781/412），
    /// 与 StreamProxy 注入的 Safari UA 同理。
    static let browserUA =
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36"

    private let session: URLSession
    /// 伪造 buvid3（大写 UUID + infoc 后缀）不必先调 spi 接口——本机探针
    /// 证实它能过搜索门禁，一次请求省一次往返。实例级稳定避免风控
    /// 看到每次刷新都换设备。
    private let buvidCookie: String
    /// 真实 buvid 对（finger/spi 免登录领取）——space 端点的风控对伪造
    /// buvid 直接 -352（fetch_space_catalog.py 实证），搜索门禁则不挑。
    /// 会话内缓存一次。
    private var realBuvid: String?
    /// wbi key 按天轮换，会话内缓存即可；nil 表示尚未从 nav 取到。
    private var wbiKey: String?
    private var wbiKeyFetchedAt = Date.distantPast
    /// gaia vtoken：一次握手全端点复用，保守 TTL 30 分钟。nil=尚未握手
    /// 或上次重试仍被挑战（token 被清，下次挑战重新握手）。
    private var gaiaToken: String?
    private var gaiaTokenFetchedAt = Date.distantPast

    init(session: URLSession = .shared) {
        self.session = session
        let uuid = UUID().uuidString.uppercased()
        buvidCookie = "buvid3=\(uuid)infoc"
    }

    func search(keyword: String, page: Int = 1, order: String = "", duration: Int = 0) async throws -> [BiliSearchItem] {
        let key = try await wbiKeyWithRefresh()
        let signedData = try await searchData(keyword: keyword, page: page, signed: true, key: key, order: order, duration: duration)
        if let items = BiliSearch.decode(signedData), !items.isEmpty { return items }
        let challenge = BiliSearch.isChallenge(signedData)
        // The response body is the only evidence of which shape broke the
        // decode — dump its head to stdout, where the smoke console and CI
        // can correlate it with the failure state. Run 47325052381 added a
        // second degraded shape: code:0 with an empty result and no
        // v_voucher — an "empty success" that decodes as zero rows, so the
        // empty leg falls back to unsigned exactly like the challenge.
        print("SEARCH signed decode fail challenge=\(challenge): \(String(data: signedData.prefix(600), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
        // gaia 挑战只认传输指纹，与签名无关：同一 headers 走 unsigned 老
        // 接口（runner 探针证实同网络放行），响应形状相同、decode 共用。
        let fallbackData = try await searchData(keyword: keyword, page: page, signed: false, key: nil, order: order, duration: duration)
        if let items = BiliSearch.decode(fallbackData) {
            if items.isEmpty {
                // A genuinely empty unsigned page is legitimate for an
                // obscure keyword, but for the smoke seed it means risk
                // control degraded both legs — dump the body for evidence.
                print("SEARCH fallback empty: \(String(data: fallbackData.prefix(600), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
            }
            return items
        }
        print("SEARCH fallback decode fail: \(String(data: fallbackData.prefix(600), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
        throw BiliDirectError.badSearchResponse
    }

    /// 用户搜索：同一 search/type 端点换 search_type=bili_user，
    /// 响应形状与视频搜索同构，降级腿也完全同构（gaia 挑战只认
    /// 传输指纹，与 search_type 无关）。
    func searchUsers(keyword: String, page: Int = 1) async throws -> [BiliSearchUser] {
        let key = try await wbiKeyWithRefresh()
        let signedData = try await searchData(keyword: keyword, page: page, signed: true, key: key, searchType: "bili_user")
        if let users = BiliSearch.decodeUsers(signedData), !users.isEmpty { return users }
        let challenge = BiliSearch.isChallenge(signedData)
        print("SEARCHU signed decode fail challenge=\(challenge): \(String(data: signedData.prefix(600), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
        let fallbackData = try await searchData(keyword: keyword, page: page, signed: false, key: nil, searchType: "bili_user")
        if let users = BiliSearch.decodeUsers(fallbackData) {
            if users.isEmpty {
                print("SEARCHU fallback empty: \(String(data: fallbackData.prefix(600), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
            }
            return users
        }
        print("SEARCHU fallback decode fail: \(String(data: fallbackData.prefix(600), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
        throw BiliDirectError.badSearchResponse
    }

    /// 搜索联想：suggest 端点免签名免 buvid，浏览器 UA + Referer 即过。
    /// 解码层不抛错（坏载荷归空数组），传输错误才向上抛，由 UI 静默
    /// 吞掉——联想是锦上添花，不值得打断搜索主流程。
    func suggestions(term: String) async throws -> [String] {
        guard let url = BiliSuggest.requestURL(term: term) else { return [] }
        let (data, _) = try await fetch(
            request(url: url, referer: "https://www.bilibili.com/")
        )
        return BiliSuggest.decode(data)
    }

    /// UP 主投稿列表：x/space/wbi/arc/search。四道门禁全要——wbi 签名
    /// （unsigned 版本 2022 起回错误页）、SPA 指纹参数（缺了 -352）、
    /// 真 buvid 对（伪造的 -352）、浏览器 UA。没有 unsigned 降级腿可换
    /// （同端点画像只有这一条），失败交给调用方降级 UI；Python 探针
    /// fetch_space_catalog.py 用真实请求验证过全部门禁。order 同搜索侧：
    /// pubdate=最新发布（缺省）、click=最多播放，随签名一起进门禁。
    func spaceVideos(mid: UInt64, page: Int = 1, order: String = "pubdate") async throws -> [BiliSearchItem] {
        let key = try await wbiKeyWithRefresh()
        let cookie = try await realBuvidCookie()
        var params: [String: String] = [
            "mid": String(mid),
            "pn": String(page),
            "ps": "30",
            "order": order,
        ]
        for (name, value) in BiliSpace.fingerprint { params[name] = value }
        params["wts"] = String(Int(Date().timeIntervalSince1970))
        let query = WbiSign.signedQuery(params, key: key)
        let url = URL(string: "https://api.bilibili.com/x/space/wbi/arc/search?\(query)")!
        let (data, _) = try await fetch(
            request(url: url, referer: "https://space.bilibili.com/\(mid)/", cookie: cookie)
        )
        guard let items = BiliSpace.decodeVideos(data) else {
            print("SPACE decode fail: \(String(data: data.prefix(600), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
            throw BiliDirectError.badSpaceResponse
        }
        return items
    }

    // feat 333 自评删除判定用会话级 mid 缓存: nav 腿一次成功后本会话
    // 复用（评论 sheet 每开一次省一条 nav 腿）; 登出走
    // invalidateAccountMidCache 清位, 防换号后把别人评论误判成自评。
    private var cachedAccountMid: Int?

    /// feat 333: 命中缓存零网络; miss 才走 nav 腿, 失败回 nil(未登录或
    /// 风控), 调用侧 nil=不做自评判定（删除菜单不出）。
    func accountMidCached() async -> Int? {
        if let cached = cachedAccountMid { return cached }
        guard let mid = try? await accountMid() else { return nil }
        cachedAccountMid = mid
        return mid
    }

    func invalidateAccountMidCache() {
        cachedAccountMid = nil
    }

    /// feat 185: nav 取账号 mid(点赞列表 vmid 参数与收藏夹列表同源)。
    /// SESSDATA 缺失先短路 needLogin(未登录零网络腿);code≠0 归
    /// needLogin——过期凭据与未登录同语义:本地继续,云端不动。
    /// mid 宽容解码(int8 串形同兼容,与收藏夹 nav 块同形)。
    func accountMid() async throws -> Int {
        guard let sessdata = BiliSessdataKey.value() else {
            throw BiliDirectError.needLogin
        }
        let cookie = "\(buvidCookie); SESSDATA=\(sessdata)"
        let navURL = URL(string: "https://api.bilibili.com/x/web-interface/nav")!
        let (navData, _) = try await fetch(request(url: navURL, referer: "https://www.bilibili.com/", cookie: cookie))
        struct NavPayload: Decodable {
            struct NavData: Decodable {
                let mid: Int?
                enum CodingKeys: String, CodingKey { case mid }
                init(from decoder: Decoder) throws {
                    let c = try decoder.container(keyedBy: CodingKeys.self)
                    mid = BiliVideoDetail.flexibleInt(c, .mid)
                }
            }
            let code: Int
            let data: NavData?
        }
        guard let nav = try? JSONDecoder().decode(NavPayload.self, from: navData),
              nav.code == 0, let mid = nav.data?.mid else {
            print("LIKED nav mid fail: \(String(data: navData.prefix(600), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
            throw BiliDirectError.needLogin
        }
        cachedAccountMid = mid
        return mid
    }

    /// feat 185 B站点赞列表读侧:x/v2/liked/videos?vmid={mid}&pn=&ps=20。
    /// 自赞列表必带 SESSDATA(匿名不带 vmid 只能看别人的),免 wbi 老端点。
    /// 双形状解码同 BiliLiked.decodePage;HTTP 非 200 或形状不认归
    /// badLikedResponse(风控族文案),raw 载荷只进 stdout。
    func likedVideos(mid: Int, page: Int) async throws -> (rows: [BiliLiked.Row], total: Int) {
        guard let sessdata = BiliSessdataKey.value() else {
            throw BiliDirectError.needLogin
        }
        guard let url = URL(string: "https://api.bilibili.com/x/v2/liked/videos?vmid=\(mid)&pn=\(page)&ps=20") else {
            throw BiliDirectError.badLikedResponse
        }
        let cookie = "\(buvidCookie); SESSDATA=\(sessdata)"
        let (data, response) = try await fetch(request(url: url, referer: "https://space.bilibili.com/", cookie: cookie))
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              let pageResult = BiliLiked.decodePage(data) else {
            print("LIKED videos decode fail: \(String(data: data.prefix(600), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
            throw BiliDirectError.badLikedResponse
        }
        return pageResult
    }

    /// 收藏夹内容页：x/v3/fav/resource/list。wbi 族同 space 投稿列表
    /// （media_id=收藏夹 fid，pn/ps 翻页，每页 20）。主腿带签名+SPA
    /// 指纹+真 buvid 对+浏览器 UA；老端点历史上免签也可达，签名腿
    /// code 非 0 时换无签名裸腿重试一次。行数 0 + medias_count>0 是
    /// 降级信号（与 related/ranking 的空态契约一致），真空夹
    /// （medias_count==0）由调用方按"空收藏夹"提示。
    func favFolderItems(fid: String, page: Int) async throws -> (items: [BiliFav.Video], total: Int) {
        let cookie = try await realBuvidCookie()
        // 主腿：wbi 签名。
        let key = try await wbiKeyWithRefresh()
        var params = BiliFav.itemsParams(fid: fid, page: page)
        params["wts"] = String(Int(Date().timeIntervalSince1970))
        let signedURL = URL(string: "https://api.bilibili.com/x/v3/fav/resource/list?\(WbiSign.signedQuery(params, key: key))")!
        let (signedData, signedResp) = try await fetch(
            request(url: signedURL, referer: "https://space.bilibili.com/", cookie: cookie)
        )
        if let page = BiliFav.decodeMedias(signedData) {
            return (page.items, page.total)
        }
        if let code = (try? JSONDecoder().decode(BiliFav.CodeEnvelope.self, from: signedData))?.code, code != 0 {
            print("FAV signed code=\(code), trying unsigned leg"); fflush(stdout)
        }
        // 降级腿：无签名裸端点（老客户端形状）。
        let bareParams = BiliFav.itemsParams(fid: fid, page: page)
            .filter { !$0.key.hasPrefix("dm_") && $0.key != "web_location" && !$0.key.hasPrefix("x-bili-") }
            .map { "\($0.key)=\($0.value)" }.joined(separator: "&")
        guard let bareURL = URL(string: "https://api.bilibili.com/x/v3/fav/resource/list?\(bareParams)") else {
            throw BiliDirectError.badFavResponse
        }
        let (bareData, bareResp) = try await fetch(
            request(url: bareURL, referer: "https://space.bilibili.com/", cookie: cookie)
        )
        guard (bareResp as? HTTPURLResponse)?.statusCode == 200,
              let page = BiliFav.decodeMedias(bareData) else {
            print("FAV bare decode fail: \(String(data: bareData.prefix(600), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
            throw BiliDirectError.badFavResponse
        }
        return (page.items, page.total)
    }

    /// 收藏夹元信息：x/v3/fav/folder/info 免签游客可达。失败归 nil，
    /// 由调用方回退默认名——导入的主价值在曲目，名字只是锦上添花。
    func favFolderTitle(fid: String) async -> String? {
        guard let url = URL(string: "https://api.bilibili.com/x/v3/fav/folder/info?media_id=\(fid)") else { return nil }
        guard let (data, response) = try? await fetch(
            request(url: url, referer: "https://space.bilibili.com/")
        ), (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return BiliFav.decodeFolderInfo(data)
    }

    /// feat 111 账号收藏夹 picker：nav(带 SESSDATA) 取 mid，再拉
    func fetchFavFolders() async throws -> [BiliFavFolderSummary] {
        guard let sessdata = BiliSessdataKey.value() else { throw BiliDirectError.needLogin }
        let cookie = await authedCookie(sessdata: sessdata, jct: BiliJctKey.value() ?? "")
        return try await favoriteFolders(cookie: cookie, aid: nil)
    }

    private func favoriteFolders(cookie: String, aid: UInt64?) async throws -> [BiliFavFolderSummary] {
        // Use the same account snapshot for nav, folder lookup and the eventual mutation.
        func read(_ path: String, optionalList: Bool = false) async throws -> Data {
            try Task.checkCancellation()
            guard let url = URL(string: "https://api.bilibili.com" + path) else { throw BiliDirectError.badFavResponse }
            var req = request(url: url, referer: "https://www.bilibili.com/", cookie: cookie)
            req.httpShouldHandleCookies = false
            req.cachePolicy = .reloadIgnoringLocalCacheData
            let (data, response) = try await session.data(for: req)
            let status = (response as? HTTPURLResponse)?.statusCode
            let code = (try? JSONDecoder().decode(BiliFav.CodeEnvelope.self, from: data))?.code
            if code == -101 || status == 401 { throw BiliDirectError.needLogin }
            if optionalList && (status == 404 || code == -404) { return Data() }
            guard status == 200, code == 0, BiliGaia.voucher(in: data) == nil else {
                throw BiliDirectError.badFavResponse
            }
            return data
        }

        struct Nav: Decodable {
            let data: Account
            struct Account: Decodable {
                let mid: Int?
                let loggedIn: Bool?
                enum CodingKeys: String, CodingKey { case mid, loggedIn = "isLogin" }
                init(from decoder: Decoder) throws {
                    let c = try decoder.container(keyedBy: CodingKeys.self)
                    mid = BiliVideoDetail.flexibleInt(c, .mid)
                    loggedIn = try? c.decode(Bool.self, forKey: .loggedIn)
                }
            }
        }
        let nav = try await read("/x/web-interface/nav")
        guard let account = try? JSONDecoder().decode(Nav.self, from: nav).data else {
            throw BiliDirectError.badFavResponse
        }
        if account.loggedIn == false { throw BiliDirectError.needLogin }
        guard let mid = account.mid, mid > 0 else { throw BiliDirectError.badFavResponse }

        let base = "/x/v3/fav/folder/created/"
        let resource = aid.map { "&type=2&rid=\($0)" } ?? ""
        let all = try await read(base + "list-all?up_mid=\(mid)" + resource, optionalList: true)
        if let result = BiliFavFolderSummary.decodePage(all), !result.folders.isEmpty, !result.hasMore,
           aid == nil || result.folders.contains(where: \.isDefault) {
            return result.folders
        }

        // list-all can return code 0 with null data. Never guess a folder ID from the user ID.
        var seen = Set<String>()
        var folders: [BiliFavFolderSummary] = []
        var page = 1
        while true {
            let data = try await read(base + "list?up_mid=\(mid)&pn=\(page)&ps=20")
            guard let result = BiliFavFolderSummary.decodePage(data) else { throw BiliDirectError.badFavResponse }
            let fresh = result.folders.filter { seen.insert($0.id).inserted }
            folders.append(contentsOf: fresh)
            if !result.hasMore || fresh.isEmpty || (aid != nil && folders.contains(where: \.isDefault)) {
                return folders
            }
            page += 1
        }
    }

    /// 相关推荐：x/web-interface/archive/related。免签名游客可达，
    /// 一次全量（pn 无效，探针实证 pn=2 回同一批），失效行解析期
    /// 剔除。gaia 若拦只会给空载荷——行数 0 即降级信号，调用方按空
    /// 态提示而非"没有相关"。
    func relatedVideos(bvid: String) async throws -> [BiliRelatedRow] {
        let data = try await relatedData(bvid: bvid, limit: 20)
        guard let rows = BiliRelated.decodeRows(data) else {
            print("RELATED decode fail: \(String(data: data.prefix(600), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
            throw BiliDirectError.badRelatedResponse
        }
        return rows
    }

    func radioRows(bvid: String) async throws -> [BiliRelatedRow] {
        let data = try await relatedData(bvid: bvid, limit: 20, cookie: radioCookie())
        guard let archives = BiliRelated.decodeArchives(data) else { throw BiliDirectError.badRelatedResponse }
        let candidates = archives.filter { !$0.isMultipart && $0.item != nil && $0.bvid != bvid }
        // Prefer ready-to-play rows. A slow CID lookup must not hold up the next track.
        let ready = candidates.compactMap { archive -> BiliRelatedRow? in
            guard let item = archive.item, let cid = archive.playbackCID else { return nil }
            return BiliRelatedRow(item: item, cid: cid)
        }
        if !ready.isEmpty { return ready }
        for archive in candidates.prefix(3) {
            try Task.checkCancellation()
            if let item = archive.item, let cid = await radioCID(for: archive) {
                return [BiliRelatedRow(item: item, cid: cid)]
            }
        }
        return []
    }

    func radioCID(for archive: BiliRelated.Archive) async -> UInt64? {
        if let cid = archive.playbackCID { return cid }
        guard let bvid = archive.bvid, let url = BiliRelated.viewRequestURL(bvid: bvid),
              let (data, response) = try? await fetch(request(
                url: url, referer: "https://www.bilibili.com", cookie: radioCookie())),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return BiliRelated.parseViewCid(data)
    }

    private func relatedData(bvid: String, limit: Int, cookie: String? = nil) async throws -> Data {
        guard let url = BiliRelated.requestURL(bvid: bvid, limit: limit) else {
            throw BiliDirectError.badRelatedResponse
        }
        let referer = cookie == nil ? "https://www.bilibili.com/video/\(bvid)/" : "https://www.bilibili.com"
        let (data, response) = try await fetch(request(url: url, referer: referer, cookie: cookie))
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw BiliDirectError.badRelatedResponse }
        return data
    }

    private func radioCookie() -> String { "buvid3=\(LocalBuvidStore.ensure())" }

    /// 热门榜：ranking/v2 音乐区（rid=3）免签可达（2026-12-05 探针 97
    /// 行，cid 内联）。榜单与 related 的 decode 契约同款：行数 0 即降级
    /// 信号，调用方按空态提示而非"真没有热门"。
    func rankingChart() async throws -> [BiliRelatedRow] {
        let url = URL(string: "https://api.bilibili.com/x/web-interface/ranking/v2?rid=3&type=all")!
        let (data, _) = try await fetch(
            request(url: url, referer: "https://www.bilibili.com/v/popular/rank/all")
        )
        guard let rows = BiliRanking.decodeRows(data), !rows.isEmpty else {
            print("RANK decode fail: \(String(data: data.prefix(600), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
            throw BiliDirectError.badRankingResponse
        }
        return rows
    }

    /// 音乐区分区榜（135）：ranking/region rid=28 day=1 免签可达（
    /// 2026-12-11 探针 code:0 十一行，duration 平铺字符串无 cid）。
    /// 行数 0 即降级信号，与 rankingChart 同契约。
    func regionRanking() async throws -> [BiliSearchItem] {
        guard let url = BiliRegionRank.requestURL() else {
            throw BiliDirectError.badRankingResponse
        }
        let (data, _) = try await fetch(
            request(url: url, referer: "https://www.bilibili.com/v/music")
        )
        guard let rows = BiliRegionRank.decodeRows(data), !rows.isEmpty else {
            print("REGION decode fail: \(String(data: data.prefix(600), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
            throw BiliDirectError.badRankingResponse
        }
        return rows
    }


    /// UP主合集货架（feat 138）：x/polymer/web-space/home/seasons_list。
    /// 免签名端点（同 ranking 族，wbi 不拦），referer 挂
    /// space 域对齐 web 前台。每页 page_size=20（feat 280 翻页：调用
    /// 侧传 pageNum 拉后续页，页 1 缺省兼容旧调用面）。行解析失败归
    /// 空货架由调用侧降级。
    func seasonsList(mid: UInt64, pageNum: Int = 1) async throws -> [BiliSeasonSummary] {
        var comps = URLComponents(string: "https://api.bilibili.com/x/polymer/web-space/home/seasons_list")!
        comps.queryItems = [
            URLQueryItem(name: "mid", value: String(mid)),
            URLQueryItem(name: "page_num", value: String(max(1, pageNum))),
            URLQueryItem(name: "page_size", value: String(SeasonShelfPlan.pageSize)),
        ]
        guard let url = comps.url else { throw BiliDirectError.badSpaceResponse }
        let (data, _) = try await fetch(
            request(url: url, referer: "https://space.bilibili.com/\(mid)/")
        )
        let rows = BiliSeasonSummary.decodeList(data)
        if rows.isEmpty {
            print("SEASONS empty: \(String(data: data.prefix(600), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
        }
        return rows
    }

    /// feat 280 合集货架翻页纯计划（同 BestMatchPlan 家族）：下一页
    /// 并进货架的合并与续页判定。seasonId keep-first 去重——重叠页/
    /// 重复合集不产生重复 chip（ForEach id: \.seasonId 面已天然防
    /// 重渲染，本层管数据面）；续页判定 = 下一页满页（count ≥
    /// page_size）才有更多，短页即 API 末页信号，空页归无更多且货
    /// 架原样。loadSeasonShelf 首页侧同用此判定。
    enum SeasonShelfPlan {
        /// 与 seasonsList 的 page_size 同一真源。
        static let pageSize = 20

        struct Append: Equatable {
            let merged: [BiliSeasonSummary]
            let hasMore: Bool
        }

        static func append(current: [BiliSeasonSummary], next: [BiliSeasonSummary],
                           pageSize: Int = SeasonShelfPlan.pageSize) -> Append {
            var seen = Set(current.map(\.seasonId))
            var fresh: [BiliSeasonSummary] = []
            for row in next where !seen.contains(row.seasonId) {
                seen.insert(row.seasonId)
                fresh.append(row)
            }
            return Append(merged: current + fresh, hasMore: next.count >= pageSize)
        }
    }

    /// finger/spi 领真 buvid 对并缓存。返回 cookie 头串。
    private func realBuvidCookie() async throws -> String {
        if let realBuvid { return realBuvid }
        let url = URL(string: "https://api.bilibili.com/x/frontend/finger/spi")!
        let (data, _) = try await fetch(
            request(url: url, referer: "https://www.bilibili.com/")
        )
        guard let cookie = Self.decodeFingerBuvid(data) else {
            print("BUVID decode fail: \(String(data: data.prefix(600), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
            throw BiliDirectError.badSpaceResponse
        }
        realBuvid = cookie
        return cookie
    }

    /// 解析 finger/spi 的 data.b_3/b_4 成 cookie 串（core 测试用同一
    /// 入口）。缺任一半对都算失败——space 风控要的是一对。
    static func decodeFingerBuvid(_ data: Data) -> String? {
        struct Payload: Decodable {
            struct PayloadData: Decodable {
                let b_3: String?
                let b_4: String?
            }
            let data: PayloadData?
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data),
              let b3 = payload.data?.b_3, !b3.isEmpty,
              let b4 = payload.data?.b_4, !b4.isEmpty else { return nil }
        return "buvid3=\(b3); buvid4=\(b4)"
    }

    /// feat 222 写腿统一 cookie：真 buvid 对优先。gaia 对伪造 buvid 在
    /// 敏感端点直接挑战（space -352 实证同族），收藏/点赞/评论/关注全
    /// 挂同一张伪造 buvid 上读账——swap 成 finger/spi 领的真对。领对失
    /// 败不拦写：回退伪造继续走（与旧行为等价，诊断面负责报真腿）。
    private func authedCookie(sessdata: String, jct: String) async -> String {
        let buvid = (try? await realBuvidCookie()) ?? buvidCookie
        var cookie = "\(buvid); SESSDATA=\(sessdata)"
        if !jct.isEmpty { cookie += "; bili_jct=\(jct)" }
        return cookie
    }

    /// signed 走 wbi/search/type（query 自带 w_rid），unsigned 走老接口。
    /// searchType 缺省 video；用户搜索传 bili_user。
    private func searchData(keyword: String, page: Int, signed: Bool, key: String?, searchType: String = "video", order: String = "", duration: Int = 0) async throws -> Data {
        var params: [String: String] = [
            "search_type": searchType,
            "keyword": keyword,
            "page": String(page),
        ]
        // 排序筛选：综合排序是空串缺省，只有显式选了最多播放(click)或
        // 最新发布(pubdate)才带 order 参数；签名腿与降级腿同享。
        if !order.isEmpty {
            params["order"] = order
        }
        // 时长筛选：0（全部）是空参数缺省，只有显式选档才带 duration
        // 参数；签名腿与降级腿同享（与 order 同构）。
        if duration > 0 {
            params["duration"] = String(duration)
        }
        var path = "search/type"
        if signed {
            params["wts"] = String(Int(Date().timeIntervalSince1970))
            path = "wbi/search/type"
        }
        let query = signed
            ? WbiSign.signedQuery(params, key: key ?? "")
            : WbiSign.encodedQuery(params)
        let url = URL(string: "https://api.bilibili.com/x/web-interface/\(path)?\(query)")!
        let (data, _) = try await fetch(
            request(url: url, referer: "https://search.bilibili.com/")
        )
        return data
    }

    /// Only the API request carries the account cookie. Signed CDN addresses
    /// expire, so reconnects must not reuse a cached playurl response.
    @MainActor
    func playbackStream(bvid: String, cid: UInt64, video: Bool, videoQuality: Int?, audioQuality: Int?,
                        progressiveFirst: Bool, progressiveOnly: Bool = false,
                        note: (String) -> Void) async -> BilibiliStream? {
        let formats = progressiveOnly ? [true] : [progressiveFirst, !progressiveFirst]
        var transient: Bool?
        for index in 0...formats.count {
            let progressive: Bool
            if index < formats.count {
                progressive = formats[index]
            } else {
                guard let retry = transient, !Task.isCancelled else { return nil }
                do { try await Task.sleep(for: .milliseconds(400)) } catch { return nil }
                progressive = retry
            }
            let url = progressive ? BilibiliStreamResolver.html5RequestURL(bvid: bvid, cid: cid)
                                  : BilibiliStreamResolver.requestURL(bvid: bvid, cid: cid)
            guard let url, !Task.isCancelled else { return nil }
            var req = request(url: url, referer: "https://www.bilibili.com/", cookie: playbackCookie())
            req.cachePolicy = .reloadIgnoringLocalCacheData
            req.httpShouldHandleCookies = false
            req.timeoutInterval = 5
            let format = progressive ? "MP4" : "DASH"
            do {
                let (data, response) = try await session.data(for: req)
                guard !Task.isCancelled else { return nil }
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                if status == 200,
                   let stream = BilibiliStreamResolver.resolve(data, preferredVideoID: videoQuality, preferredAudioID: audioQuality),
                   stream.audioURL != nil, !video || stream.videoURL != nil, !progressive || stream.isMuxed {
                    note("playurl " + format + " ready")
                    return stream
                }
                let body = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
                let code = body?["code"] as? Int
                note("playurl " + format + " http=\(status) code=\(code.map(String.init) ?? "?")")
                if status == 429 || status == 412 || code == -412 { return nil }
                if transient == nil, status == 408 || (500...599).contains(status) { transient = progressive }
            } catch {
                guard !Task.isCancelled else { return nil }
                let code = (error as? URLError)?.code
                note("playurl " + format + " transport=\((error as NSError).code)")
                if code == .notConnectedToInternet || code == .cancelled { return nil }
                if transient == nil, code == .timedOut || code == .networkConnectionLost || code == .cannotConnectToHost {
                    transient = progressive
                }
            }
        }
        return nil
    }

    /// pagelist(bvid) 取第一个分 P 的 cid。搜索结果不带 cid，这是
    /// 入队播放前唯一缺的键。
    func firstCID(bvid: String) async throws -> UInt64 {
        let pages = try await pageList(bvid: bvid)
        guard let first = pages.first else {
            throw BiliDirectError.badPageListResponse
        }
        return first.cid
    }

    func pageList(bvid: String) async throws -> [BiliPage] {
        var components = URLComponents(string: "https://api.bilibili.com/x/player/pagelist")
        components?.queryItems = [URLQueryItem(name: "bvid", value: bvid)]
        guard let url = components?.url else { throw BiliDirectError.badBvid }
        let (data, _) = try await fetch(request(url: url, referer: "https://www.bilibili.com/"))
        guard let pages = Self.decodePageList(data) else { throw BiliDirectError.badPageListResponse }
        return pages
    }

    /// feat 57 CC 字幕: x/player/wbi/v2 报回 data.subtitle.subtitles[]
    /// (无 CC 时合法为空), 挑一条字幕 URL 再拉 aisubtitle JSON 的 body。
    /// feat 209: 同时回传全部条目的 (lan, lanDoc) 给语言菜单, 挑选走
    /// pickSubtitleEntry(用户偏好优先)。cid 传 0 时先经 pagelist 自取。
    /// nav 失败直接走 unsigned 老 x/player/v2 降级腿; 结构性坏形(风控
    /// 挑战 HTML)才降级, 合法空清单不算错误。
    /// feat 210: 同时回传对照轨 URL(pickTranslationEntry 挑 ≠ 主轨 lan
    /// 的第一条)——拉不拉对照 JSON 由 Model 层的翻译开关决定, 这里只
    /// 供数据源, 单轨视频/清单空为 nil。
    typealias SubtitleEntry = (lan: String, lanDoc: String, subtitleURL: String)

    func subtitleEntries(bvid: String, cid cidIn: UInt64) async throws -> [SubtitleEntry] {
        let cid = cidIn != 0 ? cidIn : try await firstCID(bvid: bvid)
        let cookie = playbackCookie()
        let key = try? await wbiKeyWithRefresh()
        if let key {
            var params = ["bvid": bvid, "cid": String(cid)]
            params["wts"] = String(Int(Date().timeIntervalSince1970))
            let query = WbiSign.signedQuery(params, key: key)
            let url = URL(string: "https://api.bilibili.com/x/player/wbi/v2?\(query)")!
            let (data, _) = try await fetch(request(url: url, referer: "https://www.bilibili.com/", cookie: cookie))
            if let list = Self.decodeSubtitleList(data) {
                if list.rows.isEmpty, list.needLogin {
                    // 登录墙:need_login_subtitle=true 且清单恒空。两腿
                    // 同墙,再打降级腿只会复现同一形状——直接显性失败,
                    // 让 UI 挂"需要登录"而不是静默"暂无歌词"。
                    throw BiliDirectError.needLogin
                }
                return list.rows
            }
            let challenge = BiliSearch.isChallenge(data)
            print("SUBTITLE signed decode fail challenge=\(challenge): \(String(data: data.prefix(600), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
        }
        let fallbackURL = URL(string: "https://api.bilibili.com/x/player/v2?bvid=\(bvid)&cid=\(cid)")!
        let (fallbackData, _) = try await fetch(request(url: fallbackURL, referer: "https://www.bilibili.com/", cookie: cookie))
        guard let list = Self.decodeSubtitleList(fallbackData) else {
            print("SUBTITLE fallback decode fail: \(String(data: fallbackData.prefix(600), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
            throw BiliDirectError.badSubtitleResponse
        }
        if list.rows.isEmpty, list.needLogin {
            throw BiliDirectError.needLogin
        }
        return list.rows
    }

    /// feat 209: 语言菜单数据源——清单条目折叠成 (lan, lanDoc) 行,
    /// 纯函数, core 测试 fixture 走同一入口。struct 而非 tuple: ForEach
    /// keyPath id 不支持 tuple 成员。
    struct BiliSubtitleLanguage: Codable, Equatable, Identifiable {
        let lan: String
        let lanDoc: String
        var id: String { lan }
    }

    static func subtitleLangRows(_ list: [SubtitleEntry]) -> [BiliSubtitleLanguage] {
        var seen = Set<String>()
        return list.compactMap {
            guard !$0.lan.isEmpty, seen.insert($0.lan).inserted else { return nil }
            return BiliSubtitleLanguage(lan: $0.lan, lanDoc: $0.lanDoc)
        }
    }

    /// feat 100: CC 字幕的登录墙腿 — 未登录 player/v2 回 need_login_subtitle
    /// 且 subtitles 恒空(实测+yt-dlp 互证), 已填 SESSDATA 时把 cookie 拼上
    /// (buvid 保底)。nil 退回 request 的默认 buvidCookie, 与未填行为一致。
    private func playbackCookie() -> String? {
        guard let sessdata = BiliSessdataKey.value() else { return nil }
        return "\(buvidCookie); SESSDATA=\(sessdata)"
    }

    /// feat 209: 字幕条目挑选纯函数。用户所选语言精确匹配优先, 其次
    /// zh 族(人工 zh-Hans 与 AI ai-zh 都算), 没有就第一条; 清单空=nil。
    /// core 测试 fixture 走同一入口。
    static func pickSubtitleEntry(_ list: [SubtitleEntry], preferredLan: String?, titleIsLatin: Bool = false) -> SubtitleEntry? {
        if let preferred = preferredLan, !preferred.isEmpty, let hit = list.first(where: { $0.lan == preferred }) {
            return hit
        }
        if titleIsLatin {
            // 拉丁标题视频: zh 族轨道几乎必是 AI 译文轨而非原文——先取
            // 非 AI 非 zh 的原文轨, 缺席才退人工轨, 再落 zh 族/第一条。
            if let foreign = list.first(where: { !$0.lan.hasPrefix("ai-") && !$0.lan.contains("zh") }) { return foreign }
            if let manual = list.first(where: { !$0.lan.hasPrefix("ai-") }) { return manual }
        }
        return list.first(where: { $0.lan.contains("zh") }) ?? list.first
    }

    /// 拉丁标题判据 (纯函数): 标题不含 CJK 表意/假名/谚文标量即拉丁。
    /// 空串与纯 ASCII 同判拉丁——英文视频标题缺省形状。用户手动选过
    /// 语言时该判据不参与 (preferredLan 精确匹配先于一切)。
    static func titleIsLatin(_ title: String) -> Bool {
        !title.unicodeScalars.contains { scalar in
            (0x4E00...0x9FFF).contains(scalar.value)          // CJK 统一表意
                || (0x3400...0x4DBF).contains(scalar.value)   // CJK 扩展 A
                || (0x3040...0x30FF).contains(scalar.value)   // 日文假名
                || (0xAC00...0xD7AF).contains(scalar.value)   // 韩文音节
        }
    }

    /// 载荷 lan 可信门 (纯函数): 载荷快照里记下的主轨语言决定缓存词面
    /// 是否就是想要的原文。ai- 前缀=当时压了机翻轨, 必须重走网络腿;
    /// 旧代际快照没有 lan 记录 (nil/空), 只对拉丁标题视频判不可信 (英文
    /// 视频的老载荷多半压着 ai-zh 译文), 中文视频老缓存照常命中免重拉;
    /// "lrc" 伪语言标记=LRC 回退面, 同样可信。core 测试 fixture 走同一入口。
    static func cacheLanTrustworthy(_ lan: String?, title: String) -> Bool {
        guard let lan, !lan.isEmpty else { return !titleIsLatin(title) }
        return !lan.hasPrefix("ai-")
    }

    /// feat 210: 对照轨挑选纯函数——清单里 lan ≠ 主轨 lan 的第一条。
    /// 主轨 lan 为 nil(清单空/主轨未挑中)或只剩主轨一条(单轨视频,
    /// 双语无意义)= nil。core 测试 fixture 走同一入口。
    static func pickTranslationEntry(_ list: [SubtitleEntry], primaryLan: String?) -> SubtitleEntry? {
        guard let primary = primaryLan else { return nil }
        return list.first(where: { $0.lan != primary })
    }

    func subtitleBody(urlString: String) async throws -> [SubtitleCue] {
        var standard = urlString
        if standard.hasPrefix("//") { standard = "https:\(standard)" }
        guard let url = URL(string: standard) else { throw BiliDirectError.badSubtitleResponse }
        let (data, _) = try await fetch(request(url: url, referer: "https://www.bilibili.com/"))
        guard let cues = Self.decodeSubtitleBody(data) else {
            print("SUBTITLE body decode fail: \(String(data: data.prefix(600), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
            throw BiliDirectError.badSubtitleResponse
        }
        return cues
    }

    /// 解析 player/v2 的字幕清单: nil = 结构坏(风控/异形), rows 空 +
    /// needLogin=false = 该视频无 CC(合法空); rows 空 + needLogin=true
    /// = 登录墙(need_login_subtitle, 凭据缺失或失效), 调用方显性抛
    /// needLogin 而不是静默"暂无歌词"。core 测试 fixture 走同一入口。
    static func decodeSubtitleList(_ data: Data) -> (rows: [(lan: String, lanDoc: String, subtitleURL: String)], needLogin: Bool)? {
        struct Payload: Decodable {
            struct Subtitle: Decodable {
                let lan: String?
                let lanDoc: String?
                let subtitleURL: String?
                enum CodingKeys: String, CodingKey { case lan, lanDoc = "lan_doc", subtitleURL = "subtitle_url" }
            }
            /// data.subtitle 层——subtitles 清单住这里(真机 2026-12-16
            /// 实证 data.subtitle.subtitles)。
            struct InnerBox: Decodable {
                let subtitles: [Subtitle]?
            }
            /// data 层: need_login_subtitle 挂在 data 一侧, 不在
            /// data.subtitle 里; 清单要再下一层。
            struct Box: Decodable {
                let subtitle: InnerBox?
                let needLoginSubtitle: Bool?
                enum CodingKeys: String, CodingKey { case subtitle, needLoginSubtitle = "need_login_subtitle" }
            }
            let data: Box?
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data) else { return nil }
        let rows: [(lan: String, lanDoc: String, subtitleURL: String)] = (payload.data?.subtitle?.subtitles ?? []).compactMap { row in
            guard let subtitleURL = row.subtitleURL else { return nil }
            return (lan: row.lan ?? "", lanDoc: row.lanDoc ?? "", subtitleURL: subtitleURL)
        }
        return (rows, payload.data?.needLoginSubtitle ?? false)
    }

    /// 解析 aisubtitle JSON: {body: [{from,to,content}]} → SubtitleCue
    /// 半开窗口。清洗交给 PlaybackState.sanitizedSubtitles, 这里只映射。
    static func decodeSubtitleBody(_ data: Data) -> [SubtitleCue]? {
        struct Payload: Decodable {
            struct Line: Decodable {
                let from: Double
                let to: Double
                let content: String
            }
            let body: [Line]?
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data), let lines = payload.body else { return nil }
        return lines.map { SubtitleCue(from: $0.from, to: $0.to, text: $0.content) }
    }

    static func decodePageList(_ data: Data) -> [BiliPage]? {
        struct Payload: Decodable {
            let code: Int?
            let data: [BiliPage]
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data), (payload.code ?? 0) == 0 else { return nil }
        var seen = Set<UInt64>()
        return payload.data.filter { $0.cid != 0 && seen.insert($0.cid).inserted }
    }

    /// view(bvid)：详情卡的 UP 主与统计。与 pagelist 同 referer 族；
    /// 这条接口的风控放行与否本地 curl 探不到（Windows 出口直连被 WAF
    /// 拦成 HTML 中间页，见 2026-12-04 探针），失败由调用方降级为不显示。
    func view(bvid: String) async throws -> BiliVideoDetail {
        let url = URL(string: "https://api.bilibili.com/x/web-interface/view?bvid=\(bvid)")!
        let (data, _) = try await fetch(request(url: url, referer: "https://www.bilibili.com/"))
        guard let detail = BiliVideoDetail.decode(data) else {
            // 与 SEARCH 同款证据：解不开时把响应头 600 字节打到 stdout，
            // WAF HTML 中间页、-412 拒绝体在 CI 控制台一眼可辨。
            print("VIEW decode fail: \(String(data: data.prefix(600), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
            throw BiliDirectError.badViewResponse
        }
        return detail
    }

    /// archive/stat(bvid)：view 的老接口兄弟——没有 owner，统计裸出，
    /// 与 unsigned search/type 同思路的降级腿。run 47337938049 证实 view
    /// 的 WAF 挑战是按请求掷骰（同会话四拍全拦），不是首拍门槛，所以
    /// 梯子的第二条腿换端点画像，而不是同端点重试。
    func archiveStat(bvid: String) async throws -> (view: Int, like: Int, reply: Int) {
        let url = URL(string: "https://api.bilibili.com/x/web-interface/archive/stat?bvid=\(bvid)")!
        let (data, _) = try await fetch(request(url: url, referer: "https://www.bilibili.com/"))
        guard let stats = BiliVideoDetail.decodeArchiveStat(data) else {
            print("VIEW stat decode fail: \(String(data: data.prefix(600), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
            throw BiliDirectError.badStatResponse
        }
        return stats
    }

    private func request(url: URL, referer: String, cookie: String? = nil) -> URLRequest {
        var r = URLRequest(url: url)
        // URLSession's default idle timeout is 60s; a hung risk-control leg
        // would stall the whole smoke chain (run 47325052381's 07 capture
        // caught the spinner still up 8s in). Bound each leg so a hang
        // surfaces as an error while the capture window is still open.
        r.timeoutInterval = 10
        r.setValue(Self.browserUA, forHTTPHeaderField: "User-Agent")
        r.setValue(referer, forHTTPHeaderField: "Referer")
        r.setValue(cookie ?? buvidCookie, forHTTPHeaderField: "Cookie")
        return r
    }

    /// 统一出网腿：所有 B 站 JSON 腿（GET 和 POST）都从这里走，签名与
    /// 调用侧零改动（返回元组形状同 session.data）。响应体若带 v_voucher
    /// 挑战（gaia 只认传输指纹，URLSession h2 被判、同参 curl/python 放
    /// 行），走 gaia 免指纹握手换 token 后原请求挂 x-bili-gaia-vtoken
    /// 重试一次。握手失败或重试仍挑战都原样返回挑战体——降级腿
    /// （unsigned 老接口/换端点画像）照旧接管，本层零回归。挑战体是小
    /// 载荷（v_voucher 随机串，无 result 数组），8KB 门省掉大响应的
    /// decode 成本。
    private func fetch(_ r: URLRequest) async throws -> (Data, URLResponse) {
        let (data, response) = try await session.data(for: r)
        guard data.count < 8192, let voucher = BiliGaia.voucher(in: data) else { return (data, response) }
        let path = r.url.map { "\($0.host ?? "?")\($0.path)" } ?? "?"
        print("GAIA challenge \(path) voucher=\(voucher.prefix(24))…; resolving"); fflush(stdout)
        guard let token = await gaiaTokenFor(voucher: voucher) else {
            print("GAIA handshake failed, challenge body returned for fallback"); fflush(stdout)
            return (data, response)
        }
        var retry = r
        retry.setValue(token, forHTTPHeaderField: "x-bili-gaia-vtoken")
        let (retryData, retryResp) = try await session.data(for: retry)
        if retryData.count < 8192, BiliGaia.voucher(in: retryData) != nil {
            // 重试仍挑战：token 失效或场景不符，清缓存让下次重新握手。
            gaiaToken = nil
            print("GAIA retry still challenged, challenge body returned for fallback"); fflush(stdout)
        }
        return (retryData, retryResp)
    }

    /// gaia 免指纹握手：POST ExClimbWuzhi {"v_voucher":…} 换 token。缓存
    /// 命中直接复用（voucher 参数被忽略）；任何网络/形状失败归 nil，
    /// 不抛错——决定权交还调用方的降级腿。
    private func gaiaTokenFor(voucher: String) async -> String? {
        if let token = gaiaToken, Date().timeIntervalSince(gaiaTokenFetchedAt) < 30 * 60 {
            return token
        }
        var req = URLRequest(url: URL(string: "https://api.bilibili.com/x/internal/gaia-gateway/ExClimbWuzhi")!)
        req.timeoutInterval = 10
        req.httpMethod = "POST"
        req.setValue(Self.browserUA, forHTTPHeaderField: "User-Agent")
        req.setValue("https://www.bilibili.com/", forHTTPHeaderField: "Referer")
        req.setValue("https://www.bilibili.com", forHTTPHeaderField: "Origin")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = BiliGaia.requestBody(voucher: voucher)
        guard let (resp, _) = try? await session.data(for: req) else { return nil }
        guard let token = BiliGaia.token(in: resp) else {
            print("GAIA ExClimbWuzhi reject: \(String(data: resp.prefix(300), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
            return nil
        }
        gaiaToken = token
        gaiaTokenFetchedAt = Date()
        print("GAIA token acquired len=\(token.count)"); fflush(stdout)
        return token
    }

    /// nav 未登录回 -101 但仍带 wbi_img，key 是 URL 的文件名。
    /// 缓存 12 小时（key 实际按天轮换，取一半保守值）。
    private func wbiKeyWithRefresh() async throws -> String {
        if let key = wbiKey, Date().timeIntervalSince(wbiKeyFetchedAt) < 12 * 3600 {
            return key
        }
        let url = URL(string: "https://api.bilibili.com/x/web-interface/nav")!
        let (data, _) = try await fetch(request(url: url, referer: "https://www.bilibili.com/"))
        struct Payload: Decodable {
            struct NavData: Decodable {
                let wbi_img: WbiImg
            }
            struct WbiImg: Decodable {
                let img_url: String
                let sub_url: String
            }
            let data: NavData
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data),
              let imgKey = payload.data.wbi_img.img_url.split(separator: "/").last,
              let subKey = payload.data.wbi_img.sub_url.split(separator: "/").last else {
            throw BiliDirectError.badNavResponse
        }
        let key = WbiSign.mixinKey(
            imgKey: String(imgKey),
            subKey: String(subKey)
        )
        wbiKey = key
        wbiKeyFetchedAt = Date()
        return key
    }

    /// feat 112 账号页：x/web-interface/nav 的账户域二次消费（wbi key
    /// 腿在 wbiKeyWithRefresh）。cookie 带 SESSDATA 才能识别已登录，
    /// 没有就 buvidCookie 兜底（未登录形状）。decode 不看 code——未登录
    /// 是 code=-101 但 data 仍在；挑战 HTML（按请求掷骰 WAF 同款）解不
    /// 开，抛 badNavResponse 由 UI 侧区分「未登录」与「查询失败」。
    func navInfo() async throws -> BiliNavAccount {
        let url = URL(string: "https://api.bilibili.com/x/web-interface/nav")!
        let (data, _) = try await fetch(
            request(url: url, referer: "https://www.bilibili.com/", cookie: playbackCookie())
        )
        if let info = BiliNavAccount.decode(data) {
            return info
        }
        // 与 COMMENTS/SEARCH 同款证据：响应头 600 字节进 stdout，WAF
        // HTML 中间页在 CI 控制台一眼可辨。
        print("NAV decode fail: \(String(data: data.prefix(600), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
        throw BiliDirectError.badNavResponse
    }

    // MARK: - feat 177 扫码登录

    /// /x/passport-login/web/qrcode/generate：免签名免登录端点，返回二
    /// 维码内容 + 轮询凭据。解码走 BiliQRCodePayload（core 纯函数，钉测
    /// 覆盖漂移形状），坏形态按家族惯例留 600 字节 stdout 证据再抛。
    func qrGenerate() async throws -> BiliQRCodePayload {
        let url = URL(string: "https://passport.bilibili.com/x/passport-login/web/qrcode/generate")!
        let (data, _) = try await fetch(
            request(url: url, referer: "https://passport.bilibili.com/login")
        )
        guard let payload = BiliQRCodePayload.decode(data) else {
            print("QR generate decode fail: \(String(data: data.prefix(600), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
            throw BiliDirectError.badQRResponse
        }
        return payload
    }

    /// 轮询 poll：waiting/scanned/expired 直接回状态由 UI 继续转；confirmed
    /// 时登录 cookie（SESSDATA/bili_jct/DedeUserID 等）以 Set-Cookie 回到
    /// 响应，session=.shared 自动入 HTTPCookieStorage.shared——按响应 URL
    /// 取回三枚域 .bilibili.com 的 cookie 落凭据。直接读 allHeaderFields
    /// 的 Set-Cookie 会踩 iOS 多头合并成逗号串的坑（SESSDATA 值本身含
    /// 逗号，切不回去），所以只走 cookie 库；取不到显式 qrCookiesMissing，
    /// 不静默装成功。
    func qrPoll(key: String) async throws -> BiliQRLoginState {
        var comps = URLComponents(string: "https://passport.bilibili.com/x/passport-login/web/qrcode/poll")!
        comps.queryItems = [URLQueryItem(name: "qrcode_key", value: key)]
        let url = comps.url!
        let (data, _) = try await fetch(
            request(url: url, referer: "https://passport.bilibili.com/login")
        )
        guard let state = BiliQRLoginState.decode(data) else {
            print("QR poll decode fail: \(String(data: data.prefix(600), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
            throw BiliDirectError.badQRResponse
        }
        guard state.phase == .confirmed else { return state }
        let cookies = HTTPCookieStorage.shared.cookies(for: url) ?? []
        let named = Dictionary(uniqueKeysWithValues: cookies.map { ($0.name, $0.value ?? "") })
        guard let sessdata = named["SESSDATA"], !sessdata.isEmpty,
              let jct = named["bili_jct"], !jct.isEmpty else {
            throw BiliDirectError.qrCookiesMissing
        }
        try Task.checkCancellation()
        BiliSessdataKey.save(sessdata)
        BiliJctKey.save(jct)
        UserDefaults.standard.set(true, forKey: "music.confirmedQR")
        return state
    }

    /// 评论列表：x/v2/reply/main 的 cursor 翻页。老分页接口 x/v2/reply
    /// 现在只回热评 3 条且 pn/ps 翻页全空（2026-12-05 探针），main 是
    /// 现行端点且免 wbi 签名。oid 只认 aid，而端上全链路只携带 bvid，
    /// 所以先走 BiliIDConverter 的纯数学转换——零网络，绕开 view 家族
    /// 的按请求掷骰 WAF。mode=3 热门序，mode=2 按时间最新在前
    /// （2026-12-05 探针：两模式免签可达，mode=2 首页 ctime 严格降序，
    /// cursor 接口 support_mode [2,3]）。2026-12-18 起未登录的 main 也
    /// 降级成 code:0+热评 3 行+is_end:true（all_count 仍报全量，footer
    /// 直接收工）——wbi 签名与 UA 都不救，唯一解锁是登录 cookie，已填
    /// SESSDATA 时拼上（playbackCookie 同款，nil 时保持未填行为）。
    func comments(bvid: String, cursor: Int, mode: Int = 3) async throws -> BiliCommentPage {
        guard let aid = BiliIDConverter.aid(from: bvid) else {
            throw BiliDirectError.badBvid
        }
        let url = URL(string: "https://api.bilibili.com/x/v2/reply/main?jsonp=jsonp&type=1&oid=\(aid)&mode=\(mode)&next=\(cursor)")!
        let (data, _) = try await fetch(request(url: url, referer: "https://www.bilibili.com/", cookie: playbackCookie()))
        guard let page = BiliCommentPage.decode(data) else {
            // 与 SEARCH/VIEW 同款证据：解不开时把响应头 600 字节打到
            // stdout，WAF HTML 中间页、-412 拒绝体在 CI 控制台一眼可辨。
            print("COMMENTS decode fail: \(String(data: data.prefix(600), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
            throw BiliDirectError.badCommentsResponse
        }
        if page.isEnd && page.comments.count <= 3 && page.allCount > page.comments.count {
            // 12-18 未登录降级形状的幸存面：SESSDATA 缺席/失效时 main 只
            // 回热评 3 行。留 stdout 证据让设备侧盲查有锚。
            print("COMMENTS degraded: rows=\(page.comments.count)/\(page.allCount) is_end — SESSDATA 未挂或已失效"); fflush(stdout)
        }
        return page
    }

    /// 楼中楼全量：x/v2/reply/reply 按 root rpid 取一页（免 wbi，
    /// 参数名是 root 不是 rpid——rpid 会回 code 12006）。ps=20 覆盖
    /// 绝大多数楼；feat 198 pn 翻页（默认首页），调用侧按已展示行数
    /// 折算下一页页码。
    func thread(bvid: String, rpid: String, pn: Int = 1) async throws -> BiliThreadPage {
        guard let aid = BiliIDConverter.aid(from: bvid) else {
            throw BiliDirectError.badBvid
        }
        let url = URL(string: "https://api.bilibili.com/x/v2/reply/reply?type=1&oid=\(aid)&root=\(rpid)&pn=\(pn)&ps=20")!
        let (data, _) = try await fetch(request(url: url, referer: "https://www.bilibili.com/"))
        guard let page = BiliThreadPage.decode(data) else {
            print("THREAD decode fail: \(String(data: data.prefix(600), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
            throw BiliDirectError.badCommentsResponse
        }
        return page
    }

    /// feat 101 评论点赞：POST x/v2/reply/like。免 wbi 但必带 SESSDATA
    /// + bili_jct（csrf 参数）—— mutations 都要 csrf，GET 族不需要。
    /// 拒绝不抛错返回 outcome（-101 未登录 / 其他 code 风控或服务端
    /// 拒绝），让 View 层做乐观回退时拿得到确定形态。
    func likeComment(bvid: String, rpid: String, like: Bool) async throws -> BiliLikeOutcome {
        guard let sessdata = BiliSessdataKey.value(), let jct = BiliJctKey.value() else {
            return .notLoggedIn
        }
        guard let aid = BiliIDConverter.aid(from: bvid) else {
            throw BiliDirectError.badBvid
        }
        let url = URL(string: "https://api.bilibili.com/x/v2/reply/like")!
        var r = request(url: url, referer: "https://www.bilibili.com/",
                        cookie: await authedCookie(sessdata: sessdata, jct: jct))
        r.httpMethod = "POST"
        r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        r.httpBody = "oid=\(aid)&type=1&rpid=\(rpid)&like=\(CommentLike.apiValue(isLiked: like))&csrf=\(jct)".data(using: .utf8)
        let (data, _) = try await fetch(r)
        // 形状 {code: 0, message: "...", ttl: 1}；拒绝体同样形但 code!=0，
        // gaia 挑战(v_voucher)则完全没有 code。
        struct Envelope: Decodable { let code: Int? }
        guard let code = (try? JSONDecoder().decode(Envelope.self, from: data))?.code else {
            print("COMMENT-LIKE challenge: \(String(data: data.prefix(300), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
            return .rejected
        }
        if code == 0 { return .ok }
        if code == -101 { return .notLoggedIn }
        print("COMMENT-LIKE reject code=\(code): \(String(data: data.prefix(200), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
        return .rejected
    }

    /// feat 193 评论举报：POST x/v2/reply/report。与 likeComment 同一
    /// mutations 门禁（SESSDATA + bili_jct csrf），表单多 platform=web 与
    /// reason 理由码。拒绝不抛错返回 outcome，同 likeComment 形状（-101
    /// 未登录 / 其他 code 风控或服务端拒绝 / 无 code 是 gaia 挑战）。
    /// 调用侧 fire-and-forget：举报无本地状态镜像，结果只走人话回执。
    func reportComment(bvid: String, rpid: String, reason: CommentReportReason) async throws -> BiliLikeOutcome {
        guard let sessdata = BiliSessdataKey.value(), let jct = BiliJctKey.value() else {
            return .notLoggedIn
        }
        guard let aid = BiliIDConverter.aid(from: bvid) else {
            throw BiliDirectError.badBvid
        }
        let url = URL(string: "https://api.bilibili.com/x/v2/reply/report")!
        var r = request(url: url, referer: "https://www.bilibili.com/",
                        cookie: await authedCookie(sessdata: sessdata, jct: jct))
        r.httpMethod = "POST"
        r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        r.httpBody = "oid=\(aid)&type=1&rpid=\(rpid)&platform=web&reason=\(reason.apiValue)&csrf=\(jct)".data(using: .utf8)
        let (data, _) = try await fetch(r)
        // 形状 {code: 0, message: "...", ttl: 1}；拒绝体同样形但 code!=0，
        // gaia 挑战(v_voucher)则完全没有 code。
        struct Envelope: Decodable { let code: Int? }
        guard let code = (try? JSONDecoder().decode(Envelope.self, from: data))?.code else {
            print("COMMENT-REPORT challenge: \(String(data: data.prefix(300), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
            return .rejected
        }
        if code == 0 { return .ok }
        if code == -101 { return .notLoggedIn }
        print("COMMENT-REPORT reject code=\(code): \(String(data: data.prefix(200), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
        return .rejected
    }

    /// feat 333 删除自己的评论：POST x/v2/reply/del。与 reportComment
    /// 同一 mutations 门禁（SESSDATA + bili_jct csrf），表单 oid=aid&type=1。
    /// 拒绝/挑战不抛错返回 outcome，同 likeComment 形状（-101 未登录 /
    /// 其他 code 风控或服务端拒绝 / 无 code 是 gaia 挑战）。归属校验
    /// （comment.mid==登录 mid）在 CommentsView，client 不再验。
    func deleteReply(bvid: String, rpid: String) async throws -> BiliLikeOutcome {
        guard let sessdata = BiliSessdataKey.value(), let jct = BiliJctKey.value() else {
            return .notLoggedIn
        }
        guard let aid = BiliIDConverter.aid(from: bvid) else {
            throw BiliDirectError.badBvid
        }
        let url = URL(string: "https://api.bilibili.com/x/v2/reply/del")!
        var r = request(url: url, referer: "https://www.bilibili.com/",
                        cookie: await authedCookie(sessdata: sessdata, jct: jct))
        r.httpMethod = "POST"
        r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        r.httpBody = "oid=\(aid)&type=1&rpid=\(rpid)&csrf=\(jct)".data(using: .utf8)
        let (data, _) = try await fetch(r)
        // 形状 {code: 0, message: "...", ttl: 1}；拒绝体同样形但 code!=0，
        // gaia 挑战(v_voucher)则完全没有 code。
        struct Envelope: Decodable { let code: Int? }
        guard let code = (try? JSONDecoder().decode(Envelope.self, from: data))?.code else {
            print("COMMENT-DELETE challenge: \(String(data: data.prefix(300), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
            return .rejected
        }
        if code == 0 { return .ok }
        if code == -101 { return .notLoggedIn }
        print("COMMENT-DELETE reject code=\(code): \(String(data: data.prefix(200), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
        return .rejected
    }

    /// 喜欢歌曲↔B站点赞接线：POST x/web-interface/archive/like。与评论
    /// 点赞同一 mutations 门禁（SESSDATA + bili_jct csrf），但 bvid 直接
    /// 进表单不用换 aid。拒绝不抛错返回 outcome，同 likeComment 形状
    /// （-101 未登录 / 其他 code 风控或服务端拒绝 / 无 code 是 gaia 挑战）。
    /// 调用侧（MusicPlayerModel.pushVideoLike）fire-and-forget：拒单不回退
    /// 本地喜欢状态。
    func likeVideo(bvid: String, like: Bool) async throws -> BiliLikeOutcome {
        guard let sessdata = BiliSessdataKey.value(), let jct = BiliJctKey.value() else {
            return .notLoggedIn
        }
        let url = URL(string: "https://api.bilibili.com/x/web-interface/archive/like")!
        var r = request(url: url, referer: "https://www.bilibili.com/",
                        cookie: await authedCookie(sessdata: sessdata, jct: jct))
        r.httpMethod = "POST"
        r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        r.httpBody = VideoLike.payload(bvid: bvid, isLiked: like, csrf: jct).data(using: .utf8)
        let (data, _) = try await fetch(r)
        struct Envelope: Decodable { let code: Int? }
        guard let code = (try? JSONDecoder().decode(Envelope.self, from: data))?.code else {
            print("VIDEO-LIKE challenge: \(String(data: data.prefix(300), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
            return .rejected
        }
        if code == 0 { return .ok }
        if code == -101 { return .notLoggedIn }
        print("VIDEO-LIKE reject code=\(code): \(String(data: data.prefix(200), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
        return .rejected
    }

    /// A chosen folder already has a media ID. For quick saves resolve the account's default first.
    func favVideo(bvid: String, add: Bool, folderFid: String? = nil,
                  defaults: UserDefaults = .standard) async throws -> BiliFavOutcome {
        guard let sessdata = BiliSessdataKey.value(defaults: defaults),
              let jct = BiliJctKey.value(defaults: defaults) else { return .notLoggedIn }
        guard let aid = BiliIDConverter.aid(from: bvid) else { throw BiliDirectError.badBvid }
        let cookie = await authedCookie(sessdata: sessdata, jct: jct)
        let fid: String
        if let folderFid {
            fid = folderFid
        } else {
            do {
                let folders = try await favoriteFolders(cookie: cookie, aid: aid)
                guard let folder = folders.first(where: \.isDefault) else {
                    let reason = folders.isEmpty ? "没有可用的 B 站收藏夹" : "未找到默认收藏夹，请从「保存」选择指定收藏夹"
                    return .rejected(reason: reason)
                }
                fid = folder.id
            } catch BiliDirectError.needLogin {
                return .notLoggedIn
            } catch BiliDirectError.badFavResponse {
                return .rejected(reason: "B 站未返回有效收藏夹，请稍后重试")
            }
        }
        guard let folderID = UInt64(fid), folderID > 0 else { return .rejected(reason: "收藏夹 ID 无效") }
        try Task.checkCancellation()
        guard BiliSessdataKey.value(defaults: defaults) == sessdata,
              BiliJctKey.value(defaults: defaults) == jct else { return .notLoggedIn }
        let url = URL(string: "https://api.bilibili.com/x/v3/fav/resource/deal")!
        var r = request(url: url, referer: "https://www.bilibili.com/video/\(bvid)/", cookie: cookie)
        r.httpShouldHandleCookies = false
        r.httpMethod = "POST"
        r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        r.setValue("https://www.bilibili.com", forHTTPHeaderField: "Origin")
        r.httpBody = VideoFav.dealPayload(
            rid: aid, csrf: jct,
            addMediaIds: add ? [fid] : [],
            delMediaIds: add ? [] : [fid]
        ).data(using: .utf8)
        let (data, response) = try await session.data(for: r)
        if (response as? HTTPURLResponse)?.statusCode == 401 { return .notLoggedIn }
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            return .rejected(reason: "B 站请求失败，请稍后重试")
        }
        return VideoFav.outcome(from: data)
    }

    /// feat 103 发表主楼评论：POST x/v2/reply/add。免 wbi 但必带 SESSDATA
    /// + bili_jct（csrf），与 likeComment 同一 mutations 门禁。拒绝不抛错
    /// 返回 outcome（-101 未登录 / 其他 code 风控或服务端拒绝），发送
    /// 成败由 View 层按确定性形态展示。
    func postComment(bvid: String, text: String) async throws -> BiliLikeOutcome {
        guard let sessdata = BiliSessdataKey.value(), let jct = BiliJctKey.value() else {
            return .notLoggedIn
        }
        guard let aid = BiliIDConverter.aid(from: bvid) else {
            throw BiliDirectError.badBvid
        }
        let url = URL(string: "https://api.bilibili.com/x/v2/reply/add")!
        var r = request(url: url, referer: "https://www.bilibili.com/",
                        cookie: await authedCookie(sessdata: sessdata, jct: jct))
        r.httpMethod = "POST"
        r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        r.httpBody = CommentPost.payload(aid: aid, text: text, csrf: jct).data(using: .utf8)
        let (data, _) = try await fetch(r)
        // 形状 {code: 0, message: "...", data: {rpid: ...}}；拒绝体同样
        // 形但 code!=0，gaia 挑战(v_voucher)则完全没有 code。
        struct Envelope: Decodable { let code: Int? }
        guard let code = (try? JSONDecoder().decode(Envelope.self, from: data))?.code else {
            print("COMMENT-POST challenge: \(String(data: data.prefix(300), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
            return .rejected
        }
        if code == 0 { return .ok }
        if code == -101 { return .notLoggedIn }
        print("COMMENT-POST reject code=\(code): \(String(data: data.prefix(200), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
        return .rejected
    }

    /// feat 103 发表楼中楼回复：POST x/v2/reply/reply/add。root=根评论
    /// rpid，parent=直接回复的 rpid（行内回复时与 root 同值），plat=1
    /// 是现行 web 端约定。
    func postReply(bvid: String, root: Int64, parent: Int64, text: String) async throws -> BiliLikeOutcome {
        guard let sessdata = BiliSessdataKey.value(), let jct = BiliJctKey.value() else {
            return .notLoggedIn
        }
        guard let aid = BiliIDConverter.aid(from: bvid) else {
            throw BiliDirectError.badBvid
        }
        let url = URL(string: "https://api.bilibili.com/x/v2/reply/reply/add")!
        var r = request(url: url, referer: "https://www.bilibili.com/",
                        cookie: await authedCookie(sessdata: sessdata, jct: jct))
        r.httpMethod = "POST"
        r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        r.httpBody = CommentPost.replyPayload(aid: aid, root: root, parent: parent, text: text, csrf: jct).data(using: .utf8)
        let (data, _) = try await fetch(r)
        struct Envelope: Decodable { let code: Int? }
        guard let code = (try? JSONDecoder().decode(Envelope.self, from: data))?.code else {
            print("COMMENT-REPLY challenge: \(String(data: data.prefix(300), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
            return .rejected
        }
        if code == 0 { return .ok }
        if code == -101 { return .notLoggedIn }
        print("COMMENT-REPLY reject code=\(code): \(String(data: data.prefix(200), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
        return .rejected
    }

    /// feat 106 关注/取关 UP 主：POST x/relation/modify。与评论同族
    /// mutations 门禁（SESSDATA + bili_jct），按 mid 寻址（调用侧从
    /// owner 信息携带）。拒绝不抛错返回 outcome，与评论发送同契约。
    func followUser(mid: UInt64, follow: Bool) async throws -> BiliLikeOutcome {
        guard let sessdata = BiliSessdataKey.value(), let jct = BiliJctKey.value() else {
            return .notLoggedIn
        }
        let url = URL(string: "https://api.bilibili.com/x/relation/modify")!
        var r = request(url: url, referer: "https://space.bilibili.com/\(mid)/",
                        cookie: await authedCookie(sessdata: sessdata, jct: jct))
        r.httpMethod = "POST"
        r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        r.httpBody = RelationModify.payload(fid: mid, act: follow ? RelationModify.actFollow : RelationModify.actUnfollow, csrf: jct).data(using: .utf8)
        let (data, _) = try await fetch(r)
        // 形状与评论同族 {code: 0, ...}；gaia 挑战体没有 code。
        struct Envelope: Decodable { let code: Int? }
        guard let code = (try? JSONDecoder().decode(Envelope.self, from: data))?.code else {
            print("FOLLOW-USER challenge: \(String(data: data.prefix(300), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
            return .rejected
        }
        if code == 0 { return .ok }
        if code == -101 { return .notLoggedIn }
        print("FOLLOW-USER reject code=\(code): \(String(data: data.prefix(200), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
        return .rejected
    }

    /// feat 106 查询与某 UP 主的关注关系：GET x/relation。查不到/未登录
    /// (-101)/挑战体一律返回 nil，调用侧降级为"未关注"乐观态——查询
    /// 失败不该挡住 sheet 呈现。
    func queryRelation(mid: UInt64) async -> BiliRelation? {
        let url = URL(string: "https://api.bilibili.com/x/relation?fid=\(mid)")!
        let r = request(url: url, referer: "https://space.bilibili.com/\(mid)/", cookie: buvidCookie)
        guard let (data, _) = try? await fetch(r) else { return nil }
        if let relation = BiliRelation.decode(data) { return relation }
        print("RELATION decode/挑战: \(String(data: data.prefix(200), encoding: .utf8) ?? "non-utf8")"); fflush(stdout)
        return nil
    }
}

/// feat 101 点赞结果的确定形态，View 层乐观回退按 outcome 分支。
enum BiliLikeOutcome: Equatable {
    case ok
    case notLoggedIn
    case rejected
}

/// feat 178 收藏写操作三态：与 BiliLikeOutcome 同构（成功/未登录/
/// 风控或服务端拒绝）。独立 enum 不复用——点赞与收藏语义不同面，
/// 消费侧 switch 各自穷尽不串味。feat 222 拒单带腿归属（诊断面）：
/// 真机侧「收藏还是被拒」无法区分挂在哪条腿，reason 把 fid 解析/
/// gaia 挑战/服务端 code 三面拆开直达 toast，用户报告即精确诊断。
enum BiliFavOutcome: Equatable {
    case ok
    case notLoggedIn
    case rejected(reason: String)
}

enum BiliDirectError: Error {
    case badNavResponse
    case badSearchResponse
    case badPageListResponse
    case badSubtitleResponse
    case badViewResponse
    case badStatResponse
    case badCommentsResponse
    case badSpaceResponse
    case badRelatedResponse
    case badRankingResponse
    case badFavResponse
    /// feat 185 点赞列表读侧的形状/HTTP 不认——bad* 族归风控文案。
    case badLikedResponse
    case needLogin
    case badBvid
    case badQRResponse
    /// poll 回 code=0 但共享 cookie 库里找不到 SESSDATA/bili_jct——
    /// 登录成功却拿不到凭据的形状，UI 出可读错误而不是静默装成功。
    case qrCookiesMissing
}

// MARK: - BV↔AV 纯数学转换

/// BVID ↔ AID 互转，纯位运算零网络——评论接口的 oid 只认 aid，而端上
/// 全链路（搜索行/pagelist/view）只携带 bvid。算法是公开的知乎版本：
/// XOR/MASK 双掩码 + 3↔9、4↔7 两处字符交换 + 58 字符表。转换不触网，
/// 天然绕开 view 家族按请求掷骰的 WAF；双向 roundtrip 在 core 测试
/// 离线回归，与 pagelist?aid= 同 cid 的交叉验证过
/// （BV1d6Et6WE8E → 116708824058879，2026-12-05 探针）。
enum BiliIDConverter {
    private static let xorCode: UInt64 = 23_442_827_791_579
    private static let maskCode: UInt64 = 2_251_799_813_685_247
    private static let maxAid: UInt64 = 1 << 51
    private static let base: UInt64 = 58
    /// 官方 58 字符表（bilibili-api-python 同源），顺序即 base-58 的 0..57。
    private static let alphabet = Array(
        "FcwAPNKTMug3GV5Lj7EJnHpWsx4tb8haYeviqBz6rkCy12mUSDQX9RdoZf"
    )

    /// BV 号转 AV 号。格式不符或含表外字符返回 nil。
    static func aid(from bvid: String) -> UInt64? {
        guard bvid.count == 12, bvid.hasPrefix("BV1") else { return nil }
        var chars = Array(bvid)
        chars.swapAt(3, 9)
        chars.swapAt(4, 7)
        var tmp: UInt64 = 0
        for c in chars[3...] {
            guard let idx = alphabet.firstIndex(of: c) else { return nil }
            tmp = tmp &* base &+ UInt64(idx)
        }
        return (tmp & maskCode) ^ xorCode
    }

    /// AV 号转 BV 号（补 maxAid 位是为了让高位数字以固定长度展开）。
    static func bvid(from aid: UInt64) -> String {
        var bytes = Array("BV1000000000")
        var idx = 11
        var tmp = (maxAid | aid) ^ xorCode
        while tmp != 0 {
            bytes[idx] = alphabet[Int(tmp % base)]
            tmp /= base
            idx -= 1
        }
        bytes.swapAt(3, 9)
        bytes.swapAt(4, 7)
        return String(bytes)
    }
}

// MARK: - 站外 BV 链接探测（feat 151）

/// feat 151 站外 BV 直达：从用户粘贴的任意文本里探出一条站外视频的
/// BV 号。裸 BV 号、bilibili.com/video/ 站内 URL（带不带域名/query 均
/// 可）、混在中文散文里的链接都算命中；b23.tv 短链若路径里直接带 BV
/// 同样命中，不透明短码探测不出（返回 nil 走全文搜索）。大小写敏感：
/// 前缀恒 "BV1"，小写 bv1 不算。表内字符校验不在此层——探测只认
/// ASCII 字母数字体，转换/加载归 BiliIDConverter 与网络腿。
enum BiliVideoLinkProbe {
    /// 命中返回首个 12 位 BV 号（"BV1" + 9 位），没有返回 nil。
    static func detect(_ text: String) -> String? {
        let chars = Array(text)
        guard chars.count >= 12 else { return nil }
        // BV 号字符域是 ASCII 字母数字；isLetter 单独用会把 CJK 字也算
        // 进体字符，"BV1中文…" 会被误判成 BV。
        func isASCIIAlnum(_ c: Character) -> Bool {
            c.isASCII && (c.isLetter || c.isNumber)
        }
        var i = 0
        while i <= chars.count - 12 {
            guard chars[i] == "B", chars[i + 1] == "V", chars[i + 2] == "1" else {
                i += 1
                continue
            }
            // 左边界：前一字符若还是 ASCII 字母数字，说明这 12 位只是更
            // 长 token 的碎片（如 "xBV1..."），不算。
            if i > 0, isASCIIAlnum(chars[i - 1]) {
                i += 1
                continue
            }
            guard chars[(i + 3)..<(i + 12)].allSatisfy(isASCIIAlnum) else {
                i += 1
                continue
            }
            // 右边界：第 13 位若还是 ASCII 字母数字，整段不是 12 位 BV
            //（如 15 位拼接串）；CJK 标点/空格/斜杠/query 分隔符都算边界。
            let next = i + 12
            if next < chars.count, isASCIIAlnum(chars[next]) {
                i += 1
                continue
            }
            return String(chars[i..<(i + 12)])
        }
        return nil
    }
}

// MARK: - b23.tv 不透明短码探测

/// feat 152 站外短链跳转：b23.tv 的不透明短码（如 b23.tv/fZcXWbF）由 B 站
/// 服务端 302 重定向到真正的视频页。151 的 BiliVideoLinkProbe 只认路径
/// 直接带 BV 的形态，短码探测不出——本枚举补上中间分支：runSearch 里
/// BV 探测 miss 后进来，命中短码走网络腿解析出 BV，再回到 151 的
/// openOffsiteBV 挂流链。边界条件与 151 同族惯例：
///   - 域名 "b23.tv" 大小写不敏感（PlaybackState 出站链接同判定）;
///   - 短码体是 ASCII 字母数字，4..12 位（真实短码 6-8 位上下,边界
///     收着防误判）;
///   - 左边界前一字符不能是字母数字或 '.'——"xb23.tv"、"m.b23.tv"
///     是别的域名的尾巴;
///   - 体连跑超过 12 位整段不算;
///   - "BV1"+9 位整长 token 不算——那是 151 的辖区（BV 探测先手，
///     探测不到自有其理,短码分支不越权抢救）;
///   - 多处出现取首个命中;没有返回 nil 走全文搜索。
enum BiliShortCodeProbe {
    /// 命中返回首个短码 token；没有返回 nil。
    static func detect(_ text: String) -> String? {
        // 小写折叠只发生在比较处，不整体 lowercased——部分 Unicode 字符
        // 小写化会变长，String.Index 与字符数组会错位。
        let chars = Array(text)
        let host: [UInt8] = Array("b23.tv/".utf8)
        func foldASCII(_ c: Character) -> UInt8? {
            guard let b = c.asciiValue else { return nil }
            return (b >= 65 && b <= 90) ? b + 32 : b
        }
        func isASCIIAlnum(_ c: Character) -> Bool {
            c.isASCII && (c.isLetter || c.isNumber)
        }
        var i = 0
        while i + host.count <= chars.count {
            guard (0..<host.count).allSatisfy({
                foldASCII(chars[i + $0]) == host[$0]
            }) else {
                i += 1
                continue
            }
            if i > 0 {
                let prev = chars[i - 1]
                if isASCIIAlnum(prev) || prev == "." {
                    i += 1
                    continue
                }
            }
            var j = i + host.count
            while j < chars.count, isASCIIAlnum(chars[j]) { j += 1 }
            let length = j - (i + host.count)
            if length >= 4, length <= 12 {
                let token = String(chars[(i + host.count)..<j])
                if !(length == 12 && token.hasPrefix("BV1")) {
                    return token
                }
            }
            i = j
        }
        return nil
    }
}

// MARK: - 评论解码

/// x/v2/reply/main 的一条评论。rpid/oid 这些 int8 大数不参与定位（列表
/// 用 rpid_str 字符串做 id），只解码展示需要的列。
/// feat 196: content.members 里的被 @ 者档案。B 站现行形状是嵌套
/// member 对象（members[i].member.uname/mid），漂移退化平铺键直接
/// 挂在条目上。两形都收，uname 缺失置空由解码侧过滤，mid 漂移恒
/// nil（丢跳转的精确落点不丢高亮面）。
    struct BiliMention: Equatable, Hashable, Decodable {
    let uname: String
    var mid: UInt64? = nil

    enum CodingKeys: String, CodingKey { case member, uname, mid }
    init(uname: String, mid: UInt64? = nil) {
        self.uname = uname
        self.mid = mid
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let m = try? c.nestedContainer(keyedBy: CodingKeys.self, forKey: .member) {
            uname = (try? m.decode(String.self, forKey: .uname)) ?? ""
            mid = BiliVideoDetail.flexibleUInt64(m, .mid)
        } else {
            uname = (try? c.decode(String.self, forKey: .uname)) ?? ""
            mid = BiliVideoDetail.flexibleUInt64(c, .mid)
        }
    }
}

/// feat 197-fix: Hashable 合成——CommentsView 两处 navigationDestination
/// (item:)（spaceAuthor=BiliComment、spaceMention=BiliMention）要求 Item:
/// Hashable;红链时代 core 车道先行挂,app 编译车道从未跑到,潜伏错跨
/// commit 存活（lane-failure-order 判例）。全成员 Hashable,合成零自定义。
struct BiliComment: Identifiable, Equatable, Hashable {
    let id: String
    let uname: String
    let avatarURL: URL?
    let message: String
    let like: Int
    /// feat 101: 点赞初始态。reply/main 与 reply/reply 的每条目都带
    /// action（1=已赞），未登录时恒 0。0 表示从未点过赞。
    let action: Int
    /// 楼中楼回复数（rcount），0 表示没有内层回复。
    let nestedCount: Int
    /// reply/main 内联的楼中楼预览（最多 2 条，B 站固定只带前两条）。
    /// rcount 超出预览数时全量要走 thread(bvid:rpid:)。
    let nested: [BiliComment]
    let timeText: String

    /// feat 190: emote token(含方括号)→PNG URL。网络行由解码器从
    /// content.emote 注入;直接构造(烟测种子)不传时恒空,消息里的
    /// 方括号 token 照字面当纯文本渲染。
    var emotes: [String: String] = [:]

    /// feat 191: 带图评论的图片附件（content.pictures）。nil/空=纯文
    /// 字行;直接构造(烟测种子)不传时恒 nil,正文照旧只渲染文本。
    struct ImageAttachment: Equatable, Hashable, Identifiable {
        let url: String
        let width: Int?
        let height: Int?
        var id: String { url }
        /// 按原始宽高比折算到 maxSide 内的展示尺寸;宽高缺失或非正
        /// 时回退正方形。纯函数供钉测。
        static func fit(_ image: ImageAttachment, maxSide: CGFloat) -> CGSize {
            let w = CGFloat(image.width ?? 0)
            let h = CGFloat(image.height ?? 0)
            guard w > 0, h > 0 else { return CGSize(width: maxSide, height: maxSide) }
            let scale = maxSide / max(w, h)
            return CGSize(width: (w * scale).rounded(), height: (h * scale).rounded())
        }
    }
    var pictures: [ImageAttachment]? = nil

    /// feat 195: 评论者 UID（member.mid），头像块点击直达 UP 主空间页。
    /// 直接构造（烟测种子/收藏回放）不传时恒 nil，空间页走名字解析兜底。
    var mid: UInt64? = nil

    /// feat 196: 本条正文里 @ 的名单（content.members）。nil/空=无提
    /// 及，正文里的 @ 全按纯文本渲染；直接构造（烟测种子）不传恒 nil。
    var mentions: [BiliMention]? = nil

    /// ctime 是 Unix 秒，展示成 B 站风格的相对时间。now 可注入以便
    /// core 测试离线断言。
    static func relativeTime(from unixSeconds: Int, now: Int = Int(Date().timeIntervalSince1970)) -> String {
        let diff = max(0, now - unixSeconds)
        if diff < 60 { return "刚刚" }
        if diff < 3600 { return "\(diff / 60)分钟前" }
        if diff < 86400 { return "\(diff / 3600)小时前" }
        if diff < 86400 * 30 { return "\(diff / 86400)天前" }
        if diff < 86400 * 365 { return "\(diff / 86400 / 30)个月前" }
        return "\(diff / 86400 / 365)年前"
    }

    /// feat 190: 一行消息按 emote token 拆出的片段。emoteURL 非空即
    /// 表情图片段,nil 是纯文本片段。
    struct EmoteSpan: Equatable {
        let text: String
        let emoteURL: String?
    }

    /// 把一行文本按 emote token 再拆——与 descSegments 的时间戳拆段
    /// 同族但正交(时间戳段不含方括号、表情 token 不含冒号数字,逐段
    /// 再拆即可合成,互不重算)。token 键含括号;未匹配的括号块与无
    /// 闭合括号的尾巴照字面留在文本里。空文本零段(ForEach 零占位)。
    static func emoteSplit(_ text: String, emotes: [String: String]) -> [EmoteSpan] {
        guard !text.isEmpty else { return [] }
        guard let first = text.firstIndex(of: "[") else {
            return [EmoteSpan(text: text, emoteURL: nil)]
        }
        var rows: [EmoteSpan] = []
        var buffer = String(text[..<first])
        var cursor = first
        while cursor < text.endIndex {
            if text[cursor] != "[" {
                // 命中 token 后 cursor 落在正文: 先把到下一个 "[" 为止的
                // 正文 run 收进 buffer, 否则下面的 "]" 扫描会越过正文
                // 抓到后面括号的闭符, 把正文染进 token 候选。
                if let next = text[cursor...].firstIndex(of: "[") {
                    buffer += String(text[cursor..<next])
                    cursor = next
                } else {
                    buffer += String(text[cursor...])
                    break
                }
                continue
            }
            guard let close = text[cursor...].firstIndex(of: "]") else {
                buffer += String(text[cursor...])
                break
            }
            let token = String(text[text.index(after: cursor)..<close])
            if let url = emotes["[\(token)]"] {
                if !buffer.isEmpty {
                    rows.append(EmoteSpan(text: buffer, emoteURL: nil))
                    buffer = ""
                }
                rows.append(EmoteSpan(text: "[\(token)]", emoteURL: url))
            } else {
                buffer += String(text[cursor...close])
            }
            cursor = text.index(after: close)
        }
        if !buffer.isEmpty {
            rows.append(EmoteSpan(text: buffer, emoteURL: nil))
        }
        return rows
    }

    /// feat 196: @提及拆段。uname 非 nil 即命中名单的提及段（整段染
    /// 色可点），nil 是纯文本段。只有命中 members 名单的 @run 才算
    /// 提及——邮箱式 @、未登记的 @ 都照字面留在文本里，防止误染。
    struct MentionSpan: Equatable {
        let text: String
        let uname: String?
        let mid: UInt64?
    }

    /// 把一行文本按 @提及 再拆——与 emoteSplit 同族：扫描到 "@" 后
    /// 收集名字 run（到空白/下一个 @/结尾为止），整 run 与 members
    /// 名单精确比对，命中才切出提及段。空文本零段；空名单恒单段。
    static func mentionSplit(_ text: String, mentions: [BiliMention]) -> [MentionSpan] {
        guard !text.isEmpty else { return [] }
        guard let first = text.firstIndex(of: "@") else {
            return [MentionSpan(text: text, uname: nil, mid: nil)]
        }
        var rows: [MentionSpan] = []
        var buffer = String(text[..<first])
        var cursor = first
        while cursor < text.endIndex {
            if text[cursor] != "@" {
                if let next = text[cursor...].firstIndex(of: "@") {
                    buffer += String(text[cursor..<next])
                    cursor = next
                } else {
                    buffer += String(text[cursor...])
                    break
                }
                continue
            }
            let afterAt = text.index(after: cursor)
            var nameEnd = afterAt
            while nameEnd < text.endIndex {
                let ch = text[nameEnd]
                if ch.isWhitespace || ch == "@" { break }
                nameEnd = text.index(after: nameEnd)
            }
            let name = String(text[afterAt..<nameEnd])
            if let hit = mentions.first(where: { $0.uname == name }) {
                if !buffer.isEmpty {
                    rows.append(MentionSpan(text: buffer, uname: nil, mid: nil))
                    buffer = ""
                }
                rows.append(MentionSpan(text: "@\(name)", uname: hit.uname, mid: hit.mid))
            } else {
                buffer += String(text[cursor..<nameEnd])
            }
            cursor = nameEnd
        }
        if !buffer.isEmpty {
            rows.append(MentionSpan(text: buffer, uname: nil, mid: nil))
        }
        return rows
    }
}

/// feat 101 评论点赞的纯函数面：View 层的乐观更新与展示全部走这里，
/// core 钉测无需网络。B 站 POST x/v2/reply/like 的 like 参数 1=点赞
/// 2=取消（不是布尔）。
enum CommentLike {
    /// 已赞状态翻转：点一下赞，再点一下取消。
    static func flip(isLiked: Bool) -> Bool { !isLiked }

    /// api like 参数值。B 站约定 1=点赞 2=取消；调用侧（CommentsView
    /// toggleLike）传乐观翻转后的新态：isLiked 为真 → 1（刚点了赞）。
    static func apiValue(isLiked: Bool) -> Int { isLiked ? 1 : 2 }

    /// 乐观计数展示：点赞瞬间 +1、取消瞬间回到原值，等接口回来才
    /// 对齐服务端真值。action=1 的初始态已含在 count 里（服务端
    /// like 计数本身含自己的赞），不重复加。
    static func countText(isLiked: Bool, initialLiked: Bool, count: Int) -> String {
        guard isLiked != initialLiked else { return String(count) }
        return String(isLiked ? count + 1 : max(0, count - 1))
    }
}

/// feat 193 评论举报理由码表：B 站 x/v2/reply/report 的 reason 参数
/// 约定枚举码，UI confirmDialog 逐项直排。纯数据面收进 core 钉测。
enum CommentReportReason: CaseIterable {
    case spam          // 1 垃圾广告
    case attack        // 2 人身攻击
    case porn          // 3 色情低俗
    case political     // 4 政治敏感
    case violence      // 5 暴恐血腥
    case prohibited    // 6 违禁
    case spoiler       // 7 剧透
    case other         // 8 其他

    /// 表单 reason 参数值：case 定义序与 B 站码表一一对应。
    var apiValue: Int {
        switch self {
        case .spam: 1
        case .attack: 2
        case .porn: 3
        case .political: 4
        case .violence: 5
        case .prohibited: 6
        case .spoiler: 7
        case .other: 8
        }
    }

    /// confirmDialog 菜单项文案。
    var label: String {
        switch self {
        case .spam: "垃圾广告"
        case .attack: "人身攻击"
        case .porn: "色情低俗"
        case .political: "政治敏感"
        case .violence: "暴恐血腥"
        case .prohibited: "违禁"
        case .spoiler: "剧透"
        case .other: "其他"
        }
    }
}

/// 喜欢歌曲↔B站点赞的纯函数面：表单字段顺序与 like 参数值收进 core
/// 钉测。B 站 POST x/web-interface/archive/like 的 like 参数与评论同族
/// 1=点赞 2=取消；bvid 纯 ASCII 无需编码，csrf 同。
enum VideoLike {
    /// api like 参数值。feat 101 同族教训：按参数名字面直译会写反。
    static func apiValue(isLiked: Bool) -> Int { isLiked ? 1 : 2 }

    /// 表单字段顺序即契约：bvid/like/csrf（& 和 = 会截断字段）。
    static func payload(bvid: String, isLiked: Bool, csrf: String) -> String {
        "bvid=\(bvid)&like=\(apiValue(isLiked: isLiked))&csrf=\(csrf)"
    }
}

/// feat 178 收藏的纯函数面：POST x/v3/fav/resource/deal 表单。rid=aid
/// （type=2 视频资源）。现行契约（老 add=1/2 已被服务端弃用——收藏
/// 被拒实证）：add_media_ids/del_media_ids 携目标收藏夹 fid 列表，
/// 两键恒在、空值=不动（web 端同形），字段顺序即契约。
enum VideoFav {
    /// 表单字段顺序即契约：rid/type/add_media_ids/del_media_ids/csrf。
    static func dealPayload(rid: UInt64, csrf: String,
                            addMediaIds: [String], delMediaIds: [String]) -> String {
        "rid=\(rid)&type=2&add_media_ids=\(addMediaIds.joined(separator: ","))&del_media_ids=\(delMediaIds.joined(separator: ","))&csrf=\(csrf)"
    }

    /// 响应体 → 三态判定（纯函数）：code 缺席=gaia 挑战(v_voucher)、
    /// 0=ok、-101 未登录；其余 code 服务端 message 短句透传进 reason
    /// （11010 收藏夹满一类；bilibili-API-collect 已归档清空无码表，
    /// 人话由服务端给，不本地映射不脑补——PlaybackState:2063 同哲学）。
    /// message 空/纯空白退裸 code。真机 favVideo 只剩网络+证据打印。
    /// 11201/11202 幂等码归 ok：终态已达成（已在夹/已移出），不回拒
    /// 单——本地回声模型下重复 add 是常态（按钮无门 add-only），回声
    /// 漂移落到服务端就是这两个码，当拒单报「B 站收藏被拒」是误报。
    static func outcome(from body: Data) -> BiliFavOutcome {
        struct Envelope: Decodable { let code: Int?; let message: String? }
        guard BiliGaia.voucher(in: body) == nil,
              let env = try? JSONDecoder().decode(Envelope.self, from: body), let code = env.code else {
            return .rejected(reason: "风控挑战")
        }
        if code == 0 { return .ok }
        if code == 11201 || code == 11202 { return .ok }
        if code == -101 { return .notLoggedIn }
        let msg = env.message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if msg.isEmpty { return .rejected(reason: "服务端 code=\(code)") }
        return .rejected(reason: "服务端 code=\(code)：\(msg)")
    }
}

/// feat 103 评论发表的纯函数面：POST body 的字段顺序、message 编码
/// 与发送可点判据全收在 core。message 用与 wbi 同一 charset 的
/// encodeURIComponent 级编码——表单里 & 和 = 会截断字段，CJK 原样
/// 发出会撞风控面。
enum CommentPost {
    /// 主楼 body。oid=视频 aid，type=1（视频评论区）。
    static func payload(aid: UInt64, text: String, csrf: String) -> String {
        let encoded = WbiSign.jsEncode(text)
        return "oid=\(aid)&type=1&message=\(encoded)&csrf=\(csrf)"
    }

    /// 楼中楼 body。root=根评论 rpid，parent=直接回复的 rpid，
    /// plat=1 现行 web 端约定。
    static func replyPayload(aid: UInt64, root: Int64, parent: Int64, text: String, csrf: String) -> String {
        let encoded = WbiSign.jsEncode(text)
        return "oid=\(aid)&type=1&root=\(root)&parent=\(parent)&message=\(encoded)&plat=1&csrf=\(csrf)"
    }

    /// 发送按钮可点判据：空/纯空白禁发（B 站会拒 message 空串）。
    static func isSendable(_ text: String) -> Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

/// feat 106 关注/取关 UP 主 body。fid=UP 主 mid，act=1 关注、2 取消
/// 关注（B 站 relation/modify 的现行枚举），re_src=11 是 web 端来源
/// 约定。响应 {code:0}；未登录 -101，与评论发送同一回报模式。
enum RelationModify {
    static func payload(fid: UInt64, act: Int, csrf: String) -> String {
        "fid=\(fid)&act=\(act)&re_src=11&csrf=\(csrf)"
    }

    static let actFollow = 1
    static let actUnfollow = 2

    /// 动作中文名：未知值落"关注"（写侧默认）。
    static func actName(for act: Int) -> String {
        act == actUnfollow ? "取消关注" : "关注"
    }
}

/// feat 106 x/relation 的 data 节：attribute 0=未关注、2=已关注、
/// 3=特别关注（都算关注面）、128=拉黑。mtime 等字段宽容忽略。
struct BiliRelation {
    let attribute: Int

    static func decode(_ data: Data) -> BiliRelation? {
        struct Payload: Decodable {
            struct Data_: Decodable {
                // int8 直连无引号问题；漂移字段走宽容解码（tolerant-decode 先例）。
                let attribute: Int?
            }
            let data: Data_?
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data),
              let attribute = payload.data?.attribute else { return nil }
        return BiliRelation(attribute: attribute)
    }

    /// 关注面派生：2 已关注、3 特别关注都算"已关注"。
    var isFollowed: Bool { attribute == 2 || attribute == 3 }
}

/// 一页评论 + 翻页游标。nextCursor 为 nil 或 isEnd 为真表示没有下一页。
struct BiliCommentPage: Equatable {
    let comments: [BiliComment]
    // feat 194 置顶评论：reply/main top 节里的 UP 主置顶行（仅首页有
    // 语义，UI 只在首页消费），无置顶/漂移时 nil。
    let pinned: BiliComment?
    let nextCursor: Int?
    let isEnd: Bool
    let allCount: Int

    /// feat 194 首页落地：B 站把置顶行同时放进 replies（2026-12-15 探针
    /// 实证同一 rpid 双处出现），首页列表按 rpid 去重防双渲染；无置顶时
    /// 列表原样。纯函数住核心车道让钉测消费。
    func mergedComments() -> [BiliComment] {
        guard let pin = pinned else { return comments }
        return comments.filter { $0.id != pin.id }
    }

    /// 解码 reply/main 的 data 节。replies 在 0 条评论时是 null，like/
    /// rcount/ctime 是裸 JSON 数字（B 站直连无 worker 的 int8 引号问题）。
    /// now 注入让相对时间在 core 测试里确定。
    static func decode(_ data: Data, now: Int = Int(Date().timeIntervalSince1970)) -> BiliCommentPage? {
        struct Payload: Decodable {
            struct Reply: Decodable {
                struct Member: Decodable {
                    let uname: String
                    let avatar: String
                    // feat 195: UID 双形宽容（B 站数字型，字符串漂移兼收）。
                    // 缺失/漂移恒 nil，只丢跳转面不弃整行。
                    let mid: UInt64?
                    // init(from:) 写在主体=Codable 成员零合成，CodingKeys
                    // 不再自动生成；不显式声明会外溢到 Reply.CodingKeys。
                    // 同族 Content/Keys 全显式，此处照抄。
                    enum CodingKeys: String, CodingKey { case uname, avatar, mid }
                    init(from decoder: Decoder) throws {
                        let c = try decoder.container(keyedBy: CodingKeys.self)
                        uname = try c.decode(String.self, forKey: .uname)
                        avatar = try c.decode(String.self, forKey: .avatar)
                        mid = BiliVideoDetail.flexibleUInt64(c, .mid)
                    }
                }
                struct Emote: Decodable { let url: String? }
                // feat 191: 带图评论条目(img_src 主键,宽高缺失宽容为 nil)。
                struct Pic: Decodable { let img_src: String?; let img_width: Int?; let img_height: Int? }
                struct Content: Decodable {
                    let message: String
                    // feat 190: 表情字典,键即含括号的 token 文本(url 为
                    // PNG)。形状漂移(null/数组/坏条目)只弃表情不弃整行:
                    // dict 级 try?,条目级 url 可选,空串过滤。
                    let emotes: [String: String]?
                    // feat 191: 带图评论附件。decode 级 try? 漂移(null/非
                    // 数组/坏条目)只弃图不弃整行,空 url 条目过滤。
                    let pictures: [BiliComment.ImageAttachment]?
                    // feat 196: @提及名单。形状漂移（null/数组/坏条目）
                    // 只弃名单不弃整行，空 uname 条目过滤。
                    let members: [BiliMention]?
                    enum CodingKeys: String, CodingKey { case message, emote, pictures, members }
                    init(from decoder: Decoder) throws {
                        let c = try decoder.container(keyedBy: CodingKeys.self)
                        message = try c.decode(String.self, forKey: .message)
                        pictures = (try? c.decodeIfPresent([Pic].self, forKey: .pictures))?
                            .map { BiliComment.ImageAttachment(url: $0.img_src ?? "", width: $0.img_width, height: $0.img_height) }
                            .filter { !$0.url.isEmpty }
                        members = (try? c.decodeIfPresent([BiliMention].self, forKey: .members))?
                            .filter { !$0.uname.isEmpty }
                        emotes = (try? c.decodeIfPresent([String: Emote].self, forKey: .emote))?
                            .compactMapValues { $0.url }
                            .filter { !$0.value.isEmpty }
                    }
                }
                let like: Int
                // feat 101: 已赞标记，1=已赞；未登录恒缺省或 0。
                let action: Int?
                // 只有主楼带 rcount，楼中楼预览条目没有这个键。
                let rcount: Int?
                let ctime: Int
                let rpid_str: String
                let member: Member
                let content: Content
                // 楼中楼预览与顶层同构，自引用数组（Swift 数组自带间接
                // 层，无需间接枚举）。主楼没有内联回复时是 null。
                let replies: [Reply]?
            }
            struct Cursor: Decodable {
                let next: Int?
                let is_end: Bool
                let all_count: Int
            }
            // feat 194 置顶节：cursor 形状是 top.upper.reply（B 站现行
            // reply/main），旧形状 top.upper 直挂 Reply。两级都宽容——
            // 漂移(null/数组/非对象)只弃置顶不弃整页。
            struct TopSection: Decodable {
                let upper: Reply?
                enum Keys: String, CodingKey { case upper, reply }
                init(from decoder: Decoder) throws {
                    let c = try decoder.container(keyedBy: Keys.self)
                    if let box = try? c.nestedContainer(keyedBy: Keys.self, forKey: .upper),
                       let reply = try? box.decode(Reply.self, forKey: .reply) {
                        upper = reply
                    } else {
                        upper = try? c.decode(Reply.self, forKey: .upper)
                    }
                }
            }
            // 完整 body 走同一入口（生产与 core 测试同构），信封里剥
            // data 节；code != 0 的拒绝体没有 data，自然解出 nil。
            struct PayloadData: Decodable {
                let replies: [Reply]?
                let cursor: Cursor
                let top: TopSection?
                enum Keys: String, CodingKey { case replies, cursor, top }
                init(from decoder: Decoder) throws {
                    let c = try decoder.container(keyedBy: Keys.self)
                    replies = try c.decodeIfPresent([Reply].self, forKey: .replies)
                    cursor = try c.decode(Cursor.self, forKey: .cursor)
                    // top 节整体漂移（非对象/null）只弃置顶不弃整页。
                    top = try? c.decodeIfPresent(TopSection.self, forKey: .top)
                }
            }
            let data: PayloadData?
        }
        func comment(from reply: Payload.Reply) -> BiliComment {
            BiliComment(
                id: reply.rpid_str,
                uname: reply.member.uname,
                avatarURL: URL(string: reply.member.avatar),
                message: reply.content.message,
                like: reply.like,
                action: reply.action ?? 0,
                nestedCount: reply.rcount ?? 0,
                nested: (reply.replies ?? []).map(comment(from:)),
                timeText: BiliComment.relativeTime(from: reply.ctime, now: now),
                emotes: reply.content.emotes ?? [:],
                pictures: reply.content.pictures,
                mid: reply.member.mid,
                mentions: reply.content.members
            )
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data),
              let body = payload.data else { return nil }
        let comments = (body.replies ?? []).map(comment(from:))
        let pinned = body.top?.upper.map(comment(from:))
        return BiliCommentPage(
            comments: comments,
            pinned: pinned,
            nextCursor: body.cursor.next,
            isEnd: body.cursor.is_end,
            allCount: body.cursor.all_count
        )
    }
}

/// x/v2/reply/reply 的一页楼中楼。reply/main 内联的 replies 只带前
/// 两条预览（2026-12-05 探针：rcount=4 只回 2 条），展开全量走这里。
struct BiliThreadPage: Equatable {
    let comments: [BiliComment]
    let count: Int

    static func decode(_ data: Data, now: Int = Int(Date().timeIntervalSince1970)) -> BiliThreadPage? {
        struct Payload: Decodable {
            struct Reply: Decodable {
                struct Member: Decodable {
                    let uname: String
                    let avatar: String
                    // feat 195: UID 双形宽容（B 站数字型，字符串漂移兼收）。
                    // 缺失/漂移恒 nil，只丢跳转面不弃整行。
                    let mid: UInt64?
                    // init(from:) 写在主体=Codable 成员零合成，CodingKeys
                    // 不再自动生成；不显式声明会外溢到 Reply.CodingKeys。
                    // 同族 Content/Keys 全显式，此处照抄。
                    enum CodingKeys: String, CodingKey { case uname, avatar, mid }
                    init(from decoder: Decoder) throws {
                        let c = try decoder.container(keyedBy: CodingKeys.self)
                        uname = try c.decode(String.self, forKey: .uname)
                        avatar = try c.decode(String.self, forKey: .avatar)
                        mid = BiliVideoDetail.flexibleUInt64(c, .mid)
                    }
                }
                struct Emote: Decodable { let url: String? }
                // feat 191: 带图评论条目(img_src 主键,宽高缺失宽容为 nil)。
                struct Pic: Decodable { let img_src: String?; let img_width: Int?; let img_height: Int? }
                struct Content: Decodable {
                    let message: String
                    // feat 190: 表情字典,键即含括号的 token 文本(url 为
                    // PNG)。形状漂移(null/数组/坏条目)只弃表情不弃整行:
                    // dict 级 try?,条目级 url 可选,空串过滤。
                    let emotes: [String: String]?
                    // feat 191: 带图评论附件。decode 级 try? 漂移(null/非
                    // 数组/坏条目)只弃图不弃整行,空 url 条目过滤。
                    let pictures: [BiliComment.ImageAttachment]?
                    // feat 196: @提及名单（楼中楼同带）。漂移只弃名单。
                    let members: [BiliMention]?
                    enum CodingKeys: String, CodingKey { case message, emote, pictures, members }
                    init(from decoder: Decoder) throws {
                        let c = try decoder.container(keyedBy: CodingKeys.self)
                        message = try c.decode(String.self, forKey: .message)
                        pictures = (try? c.decodeIfPresent([Pic].self, forKey: .pictures))?
                            .map { BiliComment.ImageAttachment(url: $0.img_src ?? "", width: $0.img_width, height: $0.img_height) }
                            .filter { !$0.url.isEmpty }
                        members = (try? c.decodeIfPresent([BiliMention].self, forKey: .members))?
                            .filter { !$0.uname.isEmpty }
                        emotes = (try? c.decodeIfPresent([String: Emote].self, forKey: .emote))?
                            .compactMapValues { $0.url }
                            .filter { !$0.value.isEmpty }
                    }
                }
                let like: Int
                // feat 101: 已赞标记（楼中楼全量条目同带）。
                let action: Int?
                let ctime: Int
                let rpid_str: String
                let member: Member
                let content: Content
            }
            struct Page: Decodable { let count: Int }
            // 与 BiliCommentPage 同款信封剥壳。
            struct PayloadData: Decodable {
                let replies: [Reply]?
                let page: Page
            }
            let data: PayloadData?
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data),
              let body = payload.data else { return nil }
        let comments = (body.replies ?? []).map { reply in
            BiliComment(
                id: reply.rpid_str,
                uname: reply.member.uname,
                avatarURL: URL(string: reply.member.avatar),
                message: reply.content.message,
                like: reply.like,
                action: reply.action ?? 0,
                nestedCount: 0,
                nested: [],
                timeText: BiliComment.relativeTime(from: reply.ctime, now: now),
                emotes: reply.content.emotes ?? [:],
                pictures: reply.content.pictures,
                mid: reply.member.mid,
                mentions: reply.content.members
            )
        }
        return BiliThreadPage(comments: comments, count: body.page.count)
    }
}
