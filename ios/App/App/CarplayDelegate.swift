import CarPlay
import UIKit

/// CarPlay 车机的前端壳（feat 114，YTM 的 CarPlay 集成对齐物）：模板
/// 是 UI，决策全在 core——列表由 CarplayCatalog 从 store 折叠，选择动
/// 作按桥前缀字符串投回 SwiftUI 根，经 ShortcutRoute 路由到与快捷指令
/// 共用的播放入口。跨表面通知同 QuickActionRoute 先例：delegate 不持
/// 有 player，投递经 NotificationCenter 由 App 根消费。
final class CarplaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
    static let routeNotification = Notification.Name("CarplayRoute")
    /// 车机搜索结果行的投递通道（feat 172）：object 走装箱壳，
    /// routeNotification 的 String 通道走桥前缀语义，两道分开。
    static let pickNotification = Notification.Name("CarplaySearchPick")

    /// 搜索结果的投递壳：NotificationCenter.object 只收类实例，
    /// BiliSearchItem 是 struct，装箱过桥。
    final class SearchPickCarrier {
        let item: BiliSearchItem
        init(item: BiliSearchItem) { self.item = item }
    }

    private weak var interfaceController: CPInterfaceController?
    /// 起播后把系统共享的正在播放模板压上栈，只压一次（断连重连由
    /// 标志复位兜底）。
    private var didPushNowPlaying = false
    /// 最近一次搜索的原始结果行（feat 172）：selectedResult 只回投壳
    /// 行（CPListItem），靠 text/detailText 反查 BiliSearchItem 原件；
    /// 同名同 UP 主取首个——车机搜索页语义上等价。
    private var searchResults: [BiliSearchItem] = []
    /// 搜索键入是逐键回调，在途请求取消旧留新。
    private var searchTask: Task<Void, Never>?

    func templateApplicationScene(_ templateApplicationScene: CPTemplateApplicationScene, didConnect interfaceController: CPInterfaceController) {
        self.interfaceController = interfaceController
        didPushNowPlaying = false
        reload(interfaceController)
    }

    func templateApplicationScene(_ templateApplicationScene: CPTemplateApplicationScene, didDisconnect interfaceController: CPInterfaceController) {
        self.interfaceController = nil
        searchTask?.cancel()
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
        // 搜索段置顶（feat 172）：单行推 CPSearchTemplate，结果行点选
        // 经 pickNotification 装箱投回（不走桥前缀通道）。
        let searchItem = CPListItem(text: "搜索歌曲", detailText: "B 站全站")
        searchItem.handler = { [weak self] _, completion in
            self?.pushSearch()
            completion()
        }
        let searchSection = CPListSection(items: [searchItem], header: nil, sectionIndexTitle: nil)
        let template = CPListTemplate(title: "音乐", sections: [searchSection] + sections)
        interfaceController.setRootTemplate(template, animated: false) { _, _ in }
    }

    private func pushNowPlayingIfNeeded() {
        guard !didPushNowPlaying, let interfaceController else { return }
        didPushNowPlaying = true
        interfaceController.pushTemplate(CPNowPlayingTemplate.shared, animated: true) { _, _ in }
    }

    private func pushSearch() {
        guard let interfaceController else { return }
        let template = CPSearchTemplate()
        template.delegate = self
        interfaceController.pushTemplate(template, animated: true) { _, _ in }
    }

    private func deliver(_ query: String) {
        NotificationCenter.default.post(name: Self.routeNotification, object: query)
    }

    private func deliverPick(_ item: BiliSearchItem) {
        NotificationCenter.default.post(name: Self.pickNotification, object: SearchPickCarrier(item: item))
    }
}

extension CarplaySceneDelegate: CPSearchTemplateDelegate {
    /// 逐键搜索（feat 172）：关键词剥空白，空词给空行集；在途请求取
    /// 消旧留新，失败折空行集（车机呈现"无结果"面，不弹错）。
    func searchTemplate(_ searchTemplate: CPSearchTemplate, updatedSearchText searchText: String, completionHandler: @escaping ([CPListItem], Error?) -> Void) {
        searchTask?.cancel()
        let keyword = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !keyword.isEmpty else {
            searchResults = []
            completionHandler([], nil)
            return
        }
        searchTask = Task { [weak self] in
            let rows = (try? await BiliDirectClient.shared.search(keyword: keyword)) ?? []
            guard !Task.isCancelled else { return }
            let items = self?.presentSearchResults(rows) ?? []
            completionHandler(items, nil)
        }
    }

    /// 结果行点选：反查 BiliSearchItem 原件装箱投回，起播压正在播放
    /// 模板（与列表选择同一 face）。
    func searchTemplate(_ searchTemplate: CPSearchTemplate, selectedResult result: CPListItem, completionHandler: @escaping () -> Void) {
        let match = searchResults.first { $0.title == result.text && ($0.author.isEmpty ? nil : $0.author) == result.detailText }
        if let match {
            deliverPick(match)
            pushNowPlayingIfNeeded()
        }
        completionHandler()
    }

    func searchTemplateSearchButtonTapped(_ searchTemplate: CPSearchTemplate) {
        // 车机键盘的搜索键无独立语义，结果集已随逐键回调刷新。
    }

    private func presentSearchResults(_ results: [BiliSearchItem]) -> [CPListItem] {
        searchResults = results
        return CarplayCatalog.searchRows(results: results).map { row in
            CPListItem(text: row.title, detailText: row.detail)
        }
    }
}
