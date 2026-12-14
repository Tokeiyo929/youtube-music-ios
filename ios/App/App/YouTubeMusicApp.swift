import SwiftUI
import Combine
import UIKit
import UniformTypeIdentifiers
import CoreSpotlight
import CarPlay

/// Rotation gate for the whole app: only the video mode may turn sideways,
/// matching YouTube Music where the player page rotates freely and every
/// other page stays portrait. supportedInterfaceOrientationsFor is
/// consulted on every rotation attempt, so flipping the static flag in
/// updateNowPlaying is all it takes to lock or free the screen.
final class AppDelegate: NSObject, UIApplicationDelegate {
    static var isLandscapeAllowed = false
    // 封面缓存的地基: URLCache.shared 默认内存 512KB/磁盘 10MB, 和全部
    // app 流量挤一个池子, 封面被换出→每次打开都重拉。B站封面 CDN 回
    // max-age=1y 且 URL 稳定, 完全可缓——给 AsyncImage 一块专属大池子,
    // init 里设(任何请求发出前)。
    override init() {
        URLCache.shared = URLCache(
            memoryCapacity: 32 * 1024 * 1024,
            diskCapacity: 256 * 1024 * 1024,
            directory: nil
        )
    }
    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        AppDelegate.isLandscapeAllowed ? .allButUpsideDown : .portrait
    }
    // 主屏快捷动作的投递壳: 只换 delegateClass, WindowGroup 的窗口
    // 仍由 SwiftUI 自己管 (见 QuickActions.swift)。冷启动快捷动作
    // 不赌 delegateClass 换壳是否生效——connectionOptions.shortcutItem
    // 就在 AppDelegate 这一层的 options 里, 直接读, 与 delegate 无关。
    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        print("[quickAction] config requested (role: \(connectingSceneSession.role.rawValue))")
        // CarPlay session（feat 114）走自己的 delegate——QuickAction 壳
        // 不 conform CPTemplateApplicationSceneDelegate，车机 scene 挂错
        // 壳在连接时即崩。快捷动作投递只属于主窗 role，CarPlay 不读。
        if connectingSceneSession.role == .carTemplateApplication {
            let configuration = UISceneConfiguration(name: "CarPlay", sessionRole: connectingSceneSession.role)
            configuration.delegateClass = CarplaySceneDelegate.self
            return configuration
        }
        if let item = options.shortcutItem {
            print("[quickAction] cold route via options \(item.type)")
            QuickActionRoute.deliver(item.type)
        }
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = QuickActionSceneDelegate.self
        return configuration
    }
    // 旧式快捷动作入口 (iOS 12 时代, scene 化后官方说不再投递)。零成本
    // 保险: 若 UIKit 对未实现 scene 版 performActionFor 的 app 有 fallback,
    // 这里就是热启动的唯一活路; print 是判据, 没走到就是死刑确认。
    func application(_ application: UIApplication, performActionFor shortcutItem: UIApplicationShortcutItem, completionHandler: @escaping (Bool) -> Void) {
        print("[quickAction] legacy app-delegate route \(shortcutItem.type)")
        QuickActionRoute.deliver(shortcutItem.type)
        completionHandler(true)
    }
}

/// Spotlight donation (YTM's system searchability): every played track
/// becomes a CoreSpotlight item keyed by bvid, so a system-search hit can
/// drop the recipient straight back into the track. Pure side effect —
/// indexing failures stay silent because Spotlight is an affordance, not
/// a surface.
enum SpotlightIndexer {
    static func donate(_ track: DemoTrack) {
        let attributes = CSSearchableItemAttributeSet(contentType: UTType.audio)
        attributes.title = track.title
        attributes.creator = track.artist
        attributes.contentDescription = track.album
        let item = CSSearchableItem(
            uniqueIdentifier: track.bvid,
            domainIdentifier: "youtube-music-ios",
            attributeSet: attributes
        )
        CSSearchableIndex.default().indexSearchableItems([item]) { _ in }
    }

    /// feat 119 曲库全库索引: the library snapshot (tracks + playlists +
    /// liked + listen later + albums + artists) rides the same donation
    /// domain as the per-play items; catalog rows carry the kind prefixes
    /// SpotlightRoute routes back. Failures stay silent like donate's —
    /// Spotlight is an affordance, not a surface.
    static func indexCatalog(_ entries: [SpotlightCatalog.Entry]) {
        guard !entries.isEmpty else { return }
        let items = entries.map { entry -> CSSearchableItem in
            let attributes = CSSearchableItemAttributeSet(contentType: contentType(for: entry.kind))
            attributes.title = entry.title
            attributes.contentDescription = entry.subtitle
            return CSSearchableItem(
                uniqueIdentifier: entry.identifier,
                domainIdentifier: "youtube-music-ios",
                attributeSet: attributes
            )
        }
        CSSearchableIndex.default().indexSearchableItems(items) { _ in }
    }

    private static func contentType(for kind: String) -> UTType {
        switch kind {
        case "playlist": .playlist
        case "album": .audio
        default: .audio
        }
    }
}

/// Replaces the hardcoded `.preferredColorScheme(.dark)` on every surface
/// root with the persisted 外观 choice, read through the @Observable model:
/// the 外观 menu flips `player.appearance`, and every root whose body read
/// that property re-renders and re-declares its scheme live, just like
/// YouTube Music's appearance switch. The first @AppStorage-in-ViewModifier
/// version stayed inert on the already-mounted player surface (34's
/// 30-scheme screenshot froze dark with the store already light), so the
/// model read is the invalidation contract. The tag→ColorScheme mapping
/// lives here because CatalogModels stays Foundation-only.
struct AppColorSchemeModifier: ViewModifier {
    @Environment(MusicPlayerModel.self) private var player

    func body(content: Content) -> some View {
        content.preferredColorScheme(player.appearance.colorSchemeValue)
    }
}

extension LocalColorSchemeStore.Option {
    /// The SwiftUI mapping for the modifier above.
    var colorSchemeValue: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

extension View {
    func appColorScheme() -> some View { modifier(AppColorSchemeModifier()) }
}

@main
struct YouTubeMusicApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var player = MusicPlayerModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            MusicHomeView()
                // 链序铁律: appColorScheme 的 @Environment 模型读只看它所在
                // 位置的环境——放在 .environment 内侧才能拿到 player, 放外
                // 侧首帧即 fatal (CI 47634739617)。
                .appColorScheme()
                .environment(player)
                .task {
                    #if DEBUG
                    if ProcessInfo.processInfo.arguments.contains("-autoTest") { return }
                    #endif
                    player.schedulePlayCountSync()
                    // feat 119 曲库全库索引: refresh at cold start — the
                    // persisted library, playlists and lists are the
                    // snapshot, so the catalog donation covers the whole
                    // 曲库 without waiting for a per-play hit.
                    player.refreshSpotlightCatalog()
                }
                .task(id: player.mode == .video ? player.trackSelection : nil) {
                    guard player.mode == .video else { return }
                    await player.loadDanmakuIfNeeded()
                }
                .task(id: player.shouldLoadSubtitles ? player.trackSelection : nil) {
                    guard player.shouldLoadSubtitles else { return }
                    await player.loadSubtitlesIfNeeded()
                }
                // Spotlight 续播 (YTM's search-entry continuity): tapping
                // an indexed item in system search routes back by its
                // identifier — plain bvids replay a track (feat 94), the
                // 曲库 catalog's kind prefixes open playlist/album/artist
                // pages (feat 119).
                .onContinueUserActivity(CSSearchableItemActionType) { activity in
                    guard let identifier = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String else { return }
                    Task { await player.acceptSpotlightIdentifier(identifier, fallbackTitle: activity.title ?? "") }
                }
                // 快捷指令消费 (AppIntents 桥): 冷启动出现即吃一次; 已在
                // 运行的 App 被 openAppWhenRun 前台化时 .task 不重跑, 由
                // scenePhase .active 补一刀——两个入口都即清即消费。
                .task { await player.consumeShortcutQuery() }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        player.schedulePlayCountSync()
                        // feat 119: 同一条 foreground 腿也刷曲库索引,
                        // 会话内新增的歌单/收藏/列表在下次前台入库。
                        player.refreshSpotlightCatalog()
                        Task { await player.consumeShortcutQuery() }
                        // 冷启动快捷动作的补刀: delegate 先醒, pending
                        // 在这里被 SwiftUI 侧消费。
                        QuickActionRoute.consumePending(into: player)

                    }
                }
                // 主屏快捷动作 (YTM's quick actions): 热启动即时路,
                // 冷启动走上面 scenePhase 的补刀。
                .onReceive(NotificationCenter.default.publisher(for: QuickActionRoute.notification)) { note in
                    QuickActionRoute.route(note.object as? String, into: player)
                }
                // CarPlay 车机选择 (feat 114): delegate 经 NotificationCenter
                // 投递桥前缀查询串,这里路由到与快捷指令同一批播放入口。
                .onReceive(NotificationCenter.default.publisher(for: CarplaySceneDelegate.routeNotification)) { note in
                    guard let query = note.object as? String else { return }
                    Task { await player.playCarplaySelection(query) }
                }
                // CarPlay 车机搜索结果行 (feat 172): object 是装箱壳,拆
                // 出 BiliSearchItem 后走与搜索行点选同一播放入口。
                .onReceive(NotificationCenter.default.publisher(for: CarplaySceneDelegate.pickNotification)) { note in
                    guard let carrier = note.object as? CarplaySceneDelegate.SearchPickCarrier else { return }
                    Task { await player.playSearchResult(carrier.item, album: "CarPlay 搜索") }
                }
                // CarPlay 车机队列行 (feat 173): object 装箱行 ID,跳行走
                // 与 app 内队列行点选同一 playQueueRow 入口(同行=播放/
                // 暂停,异行=直接跳)。
                .onReceive(NotificationCenter.default.publisher(for: CarplaySceneDelegate.queuePickNotification)) { note in
                    guard let carrier = note.object as? CarplaySceneDelegate.QueuePickCarrier else { return }
                    Task { await player.playQueueRow(carrier.rowID) }
                }
                // 桌面小组件直达 (YTM's home-screen widget): widgetURL 经
                // WidgetCommand.parse 分流, 解析成功的命令交给 model 的
                // applyWidgetCommand 执行; nil (未知入口) 只前台化回主
                // 界面 (App 本体就是正在播放页)。
                .onOpenURL { url in
                    if let command = WidgetCommand.parse(url) {
                        player.applyWidgetCommand(command)
                    }
                }
                // The append actions' one shared confirmation (YTM's
                // add-to-queue snackbar): the root owns the single
                // presentation site so every page's append lands here.
                .overlay(alignment: .bottom) {
                    if let toast = player.appendToast {
                        Text(toast)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            .background(.black.opacity(0.78), in: Capsule())
                            .padding(.bottom, 90)
                    }
                }
        }
    }
}
