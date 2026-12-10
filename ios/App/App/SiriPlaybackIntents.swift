import AppIntents
import Foundation

/// feat 124 Siri 语音播控（YTM 的 "hey Siri, pause" 对齐物）：四条确定性
/// 命令复用 feat 120 的 ActivityCommandBus——语音在锁屏/后台也要生效，
/// AudioPlaybackIntent 保证 perform 在 App 进程内后台执行，与快捷指令的
/// UserDefaults 桥无关。play/pause 与 UI 的 playPause toggle 分家：语音
/// 的"继续"在已播放时必须是 no-op 而非暂停，语义由 core 的 ActivityCommand
/// 折叠（applyActivityCommand 按当前态短路）。本文件只编 App target——
/// AppShortcutsProvider 的短语注册属于主 App，进 Widget extension 无效。
struct SiriPauseIntent: AudioPlaybackIntent {
    static var title: LocalizedStringResource = "暂停播放"
    static var description = IntentDescription("暂停当前正在播放的歌曲")

    func perform() async throws -> some IntentResult {
        ActivityCommandBus.shared.dispatch("activity:pause")
        return .result()
    }
}

struct SiriResumeIntent: AudioPlaybackIntent {
    static var title: LocalizedStringResource = "继续播放"
    static var description = IntentDescription("继续播放上次暂停的歌曲")

    func perform() async throws -> some IntentResult {
        ActivityCommandBus.shared.dispatch("activity:play")
        return .result()
    }
}

struct SiriNextIntent: AudioPlaybackIntent {
    static var title: LocalizedStringResource = "下一首"
    static var description = IntentDescription("跳到队列里的下一首")

    func perform() async throws -> some IntentResult {
        ActivityCommandBus.shared.dispatch("activity:next")
        return .result()
    }
}

struct SiriPrevIntent: AudioPlaybackIntent {
    static var title: LocalizedStringResource = "上一首"
    static var description = IntentDescription("回到上一首")

    func perform() async throws -> some IntentResult {
        ActivityCommandBus.shared.dispatch("activity:prev")
        return .result()
    }
}

struct SiriLikeIntent: AudioPlaybackIntent {
    static var title: LocalizedStringResource = "收藏这首歌"
    static var description = IntentDescription("把当前播放的歌曲加入喜欢的歌曲")

    func perform() async throws -> some IntentResult {
        ActivityCommandBus.shared.dispatch("activity:like")
        return .result()
    }
}

struct SiriListenLaterIntent: AudioPlaybackIntent {
    static var title: LocalizedStringResource = "稍后听这首歌"
    static var description = IntentDescription("把当前播放的歌曲加入稍后听")

    func perform() async throws -> some IntentResult {
        ActivityCommandBus.shared.dispatch("activity:listenLater")
        return .result()
    }
}

/// 语音短语的声明面（同 MusicShortcuts 的形状约束）：applicationName
/// 必须出现短语才过系统校验；安装时静态注册，快捷指令面板里可关。
/// play 系短语的触发词压在与锁屏遥控一致的方向——"继续"对应 play。
struct VoicePlaybackShortcuts: AppShortcutsProvider {
    @AppShortcutsBuilder
    static var appShortcuts: [AppShortcut] {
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
            intent: SiriListenLaterIntent(),
            phrases: [
                "用 \(.applicationName) 稍后听这首歌",
                "稍后听这首歌 在 \(.applicationName)",
            ],
            shortTitle: "稍后听这首歌",
            systemImageName: "clock.badge.checkmark"
        )
    }
}
