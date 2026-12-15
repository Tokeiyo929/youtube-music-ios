import AppIntents
import Foundation

/// 快捷指令入口 (YTM 的 Shortcuts 集成)：Siri/快捷指令中心发一个查询词，
/// 桥存 UserDefaults；App 端 consumeShortcutQuery() 消费——队内命中跳播，
/// 未命中拉搜索第一行直接开播。跨进程只有这一条 UserDefaults 桥，写入
/// 即留痕、消费即清，同一个查询不会重放。
struct PlayMusicIntent: AppIntent {
    static var title: LocalizedStringResource = "播放歌曲"
    static var description = IntentDescription("按歌名或 UP 主关键词直接开播")
    /// 空查询也要前台化 App——恢复最近播放由 App 端自己判断，桥里不写值。
    static var openAppWhenRun = true

    @Parameter(title: "关键词") var query: String?

    func perform() async throws -> some IntentResult {
        if let query, !query.isEmpty {
            UserDefaults.standard.set(query, forKey: "shortcutPendingQuery")
        }
        return .result()
    }
}

/// Siri 短语的声明面：applicationName 必须出现，短语才通过系统校验；
/// 关键词留成可替换槽位，让"用 xx 播放 yy"直接带着参数起播。协议要求
/// appShortcuts 是静态属性，短语在安装时静态注册。
/// feat 124 语音播控短语的声明面并入此处：AppShortcutsProvider 每 app
/// 只允许一个 conform（appintentsmetadataprocessor 硬校验，双声明 CI 红：
/// "Only 1 ... is allowed per app"），故 VoicePlaybackShortcuts 不可独立
/// 存在。applicationName 必须出现短语才过系统校验；play 系短语的触发词
/// 压在与锁屏遥控一致的方向——"继续"对应 play。
struct MusicShortcuts: AppShortcutsProvider {
    @AppShortcutsBuilder
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: PlayMusicIntent(),
            phrases: [
                "用 \(.applicationName) 播放歌曲",
                "播放歌曲 在 \(.applicationName)",
            ],
            shortTitle: "播放歌曲",
            systemImageName: "play.circle.fill"
        )
        AppShortcut(
            intent: PlayPlaylistIntent(),
            phrases: [
                "用 \(.applicationName) 播放歌单",
                "播放歌单 在 \(.applicationName)",
            ],
            shortTitle: "播放歌单",
            systemImageName: "music.note.list"
        )
        AppShortcut(
            intent: PlaySourceIntent(),
            phrases: [
                "用 \(.applicationName) 播放固定源",
                "播放固定源 在 \(.applicationName)",
            ],
            shortTitle: "播放固定源",
            systemImageName: "play.square.stack"
        )
        AppShortcut(
            intent: SiriResumeIntent(),
            phrases: [
                "用 \(.applicationName) 继续播放",
                "继续播放 在 \(.applicationName)",
            ],
            shortTitle: "继续播放",
            systemImageName: "play.fill"
        )
        AppShortcut(
            intent: SiriPauseIntent(),
            phrases: [
                "用 \(.applicationName) 暂停播放",
                "暂停播放 在 \(.applicationName)",
            ],
            shortTitle: "暂停播放",
            systemImageName: "pause.fill"
        )
        AppShortcut(
            intent: SiriNextIntent(),
            phrases: [
                "用 \(.applicationName) 播放下一首",
                "下一首 在 \(.applicationName)",
            ],
            shortTitle: "下一首",
            systemImageName: "forward.end.fill"
        )
        AppShortcut(
            intent: SiriPrevIntent(),
            phrases: [
                "用 \(.applicationName) 播放上一首",
                "上一首 在 \(.applicationName)",
            ],
            shortTitle: "上一首",
            systemImageName: "backward.end.fill"
        )
        AppShortcut(
            intent: SiriLikeIntent(),
            phrases: [
                "用 \(.applicationName) 收藏这首歌",
                "收藏这首歌 在 \(.applicationName)",
            ],
            shortTitle: "收藏这首歌",
            systemImageName: "heart.fill"
        )
        AppShortcut(
            intent: PlaybackInfoIntent(),
            phrases: [
                "用 \(.applicationName) 查当前歌",
                "当前在放什么 在 \(.applicationName)",
            ],
            shortTitle: "查当前歌",
            systemImageName: "music.note"
        )
    }
}

// MARK: - feat 113 参数化播放 (App Intents 实体与固定源)

/// 歌单实体（YTM Shortcuts 的 "play my playlist X" 对齐物）：id 就是
/// 歌单名（本地存储的主键），options 由实体查询从 LocalPlaylistStore
/// 枚举——快捷指令面板里直接选歌单名。跨进程桥仍然是那一个
/// UserDefaults 键，写成 "playlist:<名>" 由 core 路由层折叠。
struct PlaylistEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation { TypeDisplayRepresentation(name: "歌单") }
    static var defaultQuery: PlaylistEntityQuery { PlaylistEntityQuery() }

    let id: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(id)")
    }
}

/// 歌单名的动态选项：suggestedEntities 列出存储里的全部歌单（快捷指令
/// 面板的下拉与搜索都吃它）；entities(for:) 兜底放行任意 id（歌单被
/// 删由消费端 note 降级，面板不拦）。
struct PlaylistEntityQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [PlaylistEntity] {
        identifiers.map { PlaylistEntity(id: $0) }
    }

    func suggestedEntities() async throws -> [PlaylistEntity] {
        LocalPlaylistStore.playlists().map { PlaylistEntity(id: $0.name) }
    }
}

/// 播放固定源枚举：raw 值与 core 的 ShortcutSource 对齐（同一字符串过
/// 桥，core 侧 rawValue 还原），显示名走 YTM 的既有中文叫法。
enum ShortcutSourceOption: String, AppEnum {
    case supermix, liked, libraryShuffle

    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        TypeDisplayRepresentation(name: "播放源")
    }

    static var caseDisplayRepresentations: [ShortcutSourceOption: DisplayRepresentation] {
        [
            .supermix: .init(title: "超级混播"),
            .liked: .init(title: "喜欢的歌曲"),
            .libraryShuffle: .init(title: "全库随机"),
        ]
    }
}

/// 播放指定歌单：只把 "playlist:<名>" 写进桥，起播由 App 端消费端
/// 完成（同 PlayMusicIntent 的桥形状，跨进程只有这一条通道）。
struct PlayPlaylistIntent: AppIntent {
    static var title: LocalizedStringResource = "播放歌单"
    static var description = IntentDescription("从本地歌单里选一个直接开播")
    static var openAppWhenRun = true

    @Parameter(title: "歌单") var playlist: PlaylistEntity?

    func perform() async throws -> some IntentResult {
        if let playlist {
            UserDefaults.standard.set("playlist:\(playlist.id)", forKey: "shortcutPendingQuery")
        }
        return .result()
    }
}

/// 播放固定源（超级混播/喜欢的歌曲/全库随机）：桥写
/// "source:<raw>"，消费端按 core 的 ShortcutSource 分派。
struct PlaySourceIntent: AppIntent {
    static var title: LocalizedStringResource = "播放固定源"
    static var description = IntentDescription("超级混播、喜欢的歌曲或全库随机")
    static var openAppWhenRun = true

    @Parameter(title: "播放源") var source: ShortcutSourceOption?

    func perform() async throws -> some IntentResult {
        if let source {
            UserDefaults.standard.set("source:\(source.rawValue)", forKey: "shortcutPendingQuery")
        }
        return .result()
    }
}

/// feat 181 查询当前播放（Shortcuts 读侧）：不开前台——查询不该把
/// App 拉到前台，读 LocalNowPlayingInfo 快照 + 纯函数三支文案。返回值
/// 挂在 Shortcuts 链上可接后续动作，Siri 念 dialog；App 被杀时读侧
/// 进程仍能读 UserDefaults，陈旧窗负责把措辞降级。
struct PlaybackInfoIntent: AppIntent {
    static var title: LocalizedStringResource = "查询当前播放"
    static var description = IntentDescription("返回正在播放的歌名与 UP 主")
    static var openAppWhenRun = false

    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let text = LocalNowPlayingInfo.infoText()
        return .result(value: text, dialog: IntentDialog(stringLiteral: text))
    }
}
