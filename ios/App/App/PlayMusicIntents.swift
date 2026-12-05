import AppIntents
import Foundation

/// 快捷指令入口 (YTM 的 Shortcuts 集成)：Siri/快捷指令中心发一个查询词，
/// 桥存 UserDefaults；App 端 consumeShortcutQuery() 消费——队内命中跳播，
/// 未命中拉搜索第一行直接开播。跨进程只有这一条 UserDefaults 桥，写入
/// 即留痕、消费即清，同一个查询不会重放。
@MainActor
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
struct MusicShortcuts: AppShortcutsProvider {
    @AppShortcutsBuilder
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: PlayMusicIntent.self,
            phrases: [
                "用 \(.applicationName) 播放 \(\.$query)",
                "播放 \(\.$query) 在 \(.applicationName)",
            ],
            shortTitle: "播放歌曲",
            systemImageName: "play.circle.fill"
        )
    }
}
