import CarPlay
import UIKit

/// CarPlay 车机的前端壳（feat 114，YTM 的 CarPlay 集成对齐物）：模板
/// 是 UI，决策全在 core——列表由 CarplayCatalog 从 store 折叠，选择动
/// 作按桥前缀字符串投回 SwiftUI 根，经 ShortcutRoute 路由到与快捷指令
/// 共用的播放入口。跨表面通知同 QuickActionRoute 先例：delegate 不持
/// 有 player，投递经 NotificationCenter 由 App 根消费。
final class CarplaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
    static let routeNotification = Notification.Name("CarplayRoute")

    private weak var interfaceController: CPInterfaceController?
    /// 起播后把系统共享的正在播放模板压上栈，只压一次（断连重连由
    /// 标志复位兜底）。
    private var didPushNowPlaying = false

    func templateApplicationScene(_ templateApplicationScene: CPTemplateApplicationScene, didConnect interfaceController: CPInterfaceController) {
        self.interfaceController = interfaceController
        didPushNowPlaying = false
        reload(interfaceController)
    }

    func templateApplicationScene(_ templateApplicationScene: CPTemplateApplicationScene, didDisconnect interfaceController: CPInterfaceController) {
        self.interfaceController = nil
    }

    private func reload(_ interfaceController: CPInterfaceController) {
        let nodes = CarplayCatalog.nodes(playlists: LocalPlaylistStore.playlists())
        let sections = CarplayCatalog.sections(nodes: nodes).map { section -> CPListSection in
            let items: [CPListItem] = section.nodes.map { node in
                let item = CPListItem(text: node.title, detailText: node.subtitle)
                item.handler = { [weak self] _, completion in
                    self?.deliver(node.id)
                    self?.pushNowPlayingIfNeeded()
                    completion()
                }
                return item
            }
            return CPListSection(items: items, header: section.kind == .playlist ? "歌单" : nil, sectionIndexTitle: nil)
        }
        let template = CPListTemplate(title: "音乐", sections: sections)
        interfaceController.setRootTemplate(template, animated: false) { _, _ in }
    }

    private func pushNowPlayingIfNeeded() {
        guard !didPushNowPlaying, let interfaceController else { return }
        didPushNowPlaying = true
        interfaceController.pushTemplate(CPNowPlayingTemplate.shared, animated: true) { _, _ in }
    }

    private func deliver(_ query: String) {
        NotificationCenter.default.post(name: Self.routeNotification, object: query)
    }
}
