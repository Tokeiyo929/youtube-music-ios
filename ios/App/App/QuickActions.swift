import UIKit
import UserNotifications

/// 主屏快捷动作 (YTM iOS 长按图标的 Quick Actions): 静态项声明在
/// Info.plist, 选中事件只投递给 scene delegate。SwiftUI 生命周期默认
/// 挂自己的内部 scene delegate, 这里在 AppDelegate 的
/// configurationForConnecting 把 delegateClass 换成本文件的路由壳——
/// 壳不创建窗口、不碰 WindowGroup, 只把 type 翻成与 youtubemusic://
/// 小组件 URL 同款的目标, 再由主 App 统一分流。
enum QuickActionRoute {
    static let notification = Notification.Name("quickActionRoute")

    /// 冷启动时 delegate 比 SwiftUI 的订阅者先醒来, 先落袋再由
    /// task/scenePhase 双入口补消费 (同 AppIntents 桥的形状)。
    static var pending: String?

    static func deliver(_ type: String) {
        pending = type
        NotificationCenter.default.post(name: notification, object: type)
    }

    /// 把快捷动作 type 分流到 sheet (open 类目标只前台化: 主屏 tab 结构
    /// 下正在播放页是 cover 呈现, isPlayerPresented 即前台化开关)。
    @MainActor
    static func route(_ type: String?, into player: MusicPlayerModel) {
        switch type?.lowercased() {
        case "youtubemusic.open": if player.hasCurrentTrack { player.isPlayerPresented = true }
        case "youtubemusic.queue": if player.hasCurrentTrack { player.presentedSheet = .queue }
        case "youtubemusic.search": player.isSearchPresented = true
        default: break
        }
    }

    @MainActor
    static func consumePending(into player: MusicPlayerModel) {
        guard let type = pending else { return }
        pending = nil
        route(type, into: player)
    }
}

final class QuickActionSceneDelegate: NSObject, UISceneDelegate {
    /// 冷启动: 快捷动作随 connectionOptions 到场, 不接就丢。无条件
    /// print 是 delegateClass 换壳生效的 stdout 判据——没走到这里说明
    /// configurationForConnecting 没把壳装上。
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        print("[quickAction] delegate installed (shortcut: \(connectionOptions.shortcutItem?.type ?? "none"))")
        if let item = connectionOptions.shortcutItem {
            print("[quickAction] cold route \(item.type)")
            QuickActionRoute.deliver(item.type)
        }
    }

    /// 热启动: App 已在内存, 直接转发。
    func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem, completionHandler: @escaping (Bool) -> Void) {
        print("[quickAction] warm route \(shortcutItem.type)")
        QuickActionRoute.deliver(shortcutItem.type)
        completionHandler(true)
    }
}
