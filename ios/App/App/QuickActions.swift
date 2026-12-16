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
        case "youtubemusic.open": player.isPlayerPresented = true
        case "youtubemusic.queue": player.presentedSheet = .queue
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

/// feat 240 订阅新投稿通知点按直达: 系统通知横幅/通知中心的点按事件把
/// userInfo 解析成路由。落袋→消费走与 QuickActionRoute 同族双门——
/// delegate 先醒落袋发 NotificationCenter (热路径即时消费), 冷启动/
/// 前台化由 scenePhase 补刀吃 pending。纯解析 parse 住 PlaybackState
/// (core 车道同域钉测), 运行时壳住这里。
extension NewPostTapRoute {
    static let notification = Notification.Name("newPostTapRoute")

    static var pending: (name: String, mid: UInt64?)?

    @MainActor
    static func deliver(_ tap: (name: String, mid: UInt64?)) {
        pending = tap
        NotificationCenter.default.post(name: notification, object: nil)
    }

    /// 消费即清: 命中即直驶 spaceVideos sheet (id 契约
    /// spaceVideos-<name>-<mid>)。
    @MainActor
    static func consumePending(into player: MusicPlayerModel) {
        guard let tap = pending else { return }
        pending = nil
        player.presentedSheet = .spaceVideos(tap.name, tap.mid)
    }
}

final class NewPostTapDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NewPostTapDelegate()

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        if let tap = NewPostTapRoute.parse(response.notification.request.content.userInfo) {
            Task { @MainActor in NewPostTapRoute.deliver(tap) }
        }
        completionHandler()
    }

    /// 显式 [] 保持 222/239 的前台姿态: 前台反馈面是 toast, 装上
    /// delegate 不引入前台横幅——不实现 willPresent 的默认行为随系统
    /// 版本漂移, 写死才稳。
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([])
    }
}
