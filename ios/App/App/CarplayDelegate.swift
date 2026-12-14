import CarPlay
import UIKit

/// 车机收藏钮快照的静态仓（feat 175，车机收藏钮状态镜像）：delegate
/// 不持有 player，isLiked 读侧照 CarplayQueueStore 先例走静态仓；写
/// 侧模型在 prepareTrack（挂曲漏斗，随曲变化）、toggleLike（收藏切
/// 换漏斗）两处显式刷新，不挂 track didSet——selectQueueIndex 只推
/// 游标不写 track，挂那里会把上一曲的收藏态投给新曲。
final class CarplayLikeStore {
    static let shared = CarplayLikeStore()
    static let changedNotification = Notification.Name("CarplayLikeChanged")

    private(set) var isLiked = false

    /// 读写都在主线程（模型 MainActor 写，车机回调主线程读），不加锁。
    /// 态未变时不推送，免得挂曲高频重放时刷屏。
    func replace(isLiked: Bool) {
        guard isLiked != self.isLiked else { return }
        self.isLiked = isLiked
        NotificationCenter.default.post(name: Self.changedNotification, object: nil)
    }
}

/// 车机队列快照的静态仓（feat 173，车机队列面）：delegate 不持有
/// player，读侧照 LocalPlaylistStore 先例走静态仓；写侧模型在
/// replaceQueue（行集漏斗）、selectQueueIndex/prepareTrack（游标漏
/// 斗）三处显式刷新，不挂 didSet——行集写完时游标还没重排，didSet
/// 只会投脏游标。变更有推送，车机正停在队列模板里时即时重拍行，
/// 避免自动跳过失败曲后"正在播放"标记停在旧行。
final class CarplayQueueStore {
    /// 折叠位直通：行形状就是 core 折叠（CarplayCatalog.queueRows）的
    /// 输出——当前曲 detail 折"正在播放"，其余行透传 UP 主（空折
    /// nil）；id 是逐次出现独立的行 ID，点选反查跳行用。
    struct Row: Equatable {
        let id: UUID
        let title: String
        let detail: String?
        let isCurrent: Bool
    }

    static let shared = CarplayQueueStore()
    static let changedNotification = Notification.Name("CarplayQueueChanged")

    private(set) var rows: [Row] = []
    private(set) var currentRowID: UUID?

    /// 读写都在主线程（模型 MainActor 写，车机回调主线程读），不加锁。
    /// 行集与游标均未变时不推送，免得模型高频重挂曲时刷屏。
    func replace(rows: [Row], currentRowID: UUID?) {
        guard rows != self.rows || currentRowID != self.currentRowID else { return }
        self.rows = rows
        self.currentRowID = currentRowID
        NotificationCenter.default.post(name: Self.changedNotification, object: nil)
    }
}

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
    /// 车机队列行点选的投递通道（feat 173）：object 装箱 rowID，消费
    /// 侧走 playQueueRow 的 UUID 跳行入口（与 app 内队列行点选同一路）。
    static let queuePickNotification = Notification.Name("CarplayQueuePick")

    /// 搜索结果的投递壳：NotificationCenter.object 只收类实例，
    /// BiliSearchItem 是 struct，装箱过桥。
    final class SearchPickCarrier {
        let item: BiliSearchItem
        init(item: BiliSearchItem) { self.item = item }
    }

    /// 队列行点选的投递壳（feat 173）：同装箱先例。
    final class QueuePickCarrier {
        let rowID: UUID
        init(rowID: UUID) { self.rowID = rowID }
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
    /// 车机队列模板的引用（feat 173）：快照变更时原地 update 行集，
    /// 免得用户停在队列页里看到旧行/旧标记；不持有即不更新。
    private var queueTemplate: CPListTemplate?
    /// 快照变更观察者句柄（didConnect 挂、didDisconnect 摘）。
    private var queueObserver: NSObjectProtocol?
    /// 收藏态变更观察者句柄（feat 175，didConnect 挂、didDisconnect 摘）。
    private var likeObserver: NSObjectProtocol?

    func templateApplicationScene(_ templateApplicationScene: CPTemplateApplicationScene, didConnect interfaceController: CPInterfaceController) {
        self.interfaceController = interfaceController
        didPushNowPlaying = false
        queueObserver = NotificationCenter.default.addObserver(forName: CarplayQueueStore.changedNotification, object: nil, queue: .main) { [weak self] _ in
            self?.refreshQueueTemplate()
        }
        likeObserver = NotificationCenter.default.addObserver(forName: CarplayLikeStore.changedNotification, object: nil, queue: .main) { [weak self] _ in
            self?.refreshLikeButtons()
        }
        reload(interfaceController)
    }

    func templateApplicationScene(_ templateApplicationScene: CPTemplateApplicationScene, didDisconnect interfaceController: CPInterfaceController) {
        self.interfaceController = nil
        searchTask?.cancel()
        if let queueObserver {
            NotificationCenter.default.removeObserver(queueObserver)
            self.queueObserver = nil
        }
        if let likeObserver {
            NotificationCenter.default.removeObserver(likeObserver)
            self.likeObserver = nil
        }
        queueTemplate = nil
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
        // 经 pickNotification 装箱投回（不走桥前缀通道）。队列段随
        // 后（feat 173）：单行推车机队列模板，行集由 CarplayQueueStore
        // 折叠、点选经 queuePickNotification 投回 playQueueRow。
        let searchItem = CPListItem(text: "搜索歌曲", detailText: "B 站全站")
        searchItem.handler = { [weak self] _, completion in
            self?.pushSearch()
            completion()
        }
        let searchSection = CPListSection(items: [searchItem], header: nil, sectionIndexTitle: nil)
        let queueItem = CPListItem(text: "队列", detailText: CarplayQueueStore.shared.rows.isEmpty ? "当前队列为空" : "正在播放 \(CarplayQueueStore.shared.rows.count) 首")
        queueItem.handler = { [weak self] _, completion in
            self?.pushQueue()
            completion()
        }
        let queueSection = CPListSection(items: [queueItem], header: nil, sectionIndexTitle: nil)
        let template = CPListTemplate(title: "音乐", sections: [searchSection, queueSection] + sections)
        interfaceController.setRootTemplate(template, animated: false) { _, _ in }
    }

    private func pushNowPlayingIfNeeded() {
        guard !didPushNowPlaying, let interfaceController else { return }
        didPushNowPlaying = true
        // 正在播放页收藏按钮（feat 174）：按钮镜像由 core 折叠
        // （CarplayCatalog.nowPlayingButtons）出，delegate 只做 UIImage
        // 渲染与 CPNowPlayingImageButton 包壳；点选直投 ActivityCommandBus
        // （feat 120 进程内总线，feat 128 收藏面同一条 activity:like 线，
        // 语义是切换不查当前态）。SF Symbol 渲染失败折空按钮集，不崩。
        let buttons = likeButtons()
        CPNowPlayingTemplate.shared.updateNowPlayingButtons(buttons)
        interfaceController.pushTemplate(CPNowPlayingTemplate.shared, animated: true) { _, _ in }
    }

    /// 收藏态镜像的读侧与重拍（feat 175）：初始拍读静态仓（挂曲漏斗
    /// 已先把 isLiked 写进仓），后续模型侧 toggleLike/挂曲变更经
    /// changedNotification 到达这里原地重拍——车机正停在正在播放页
    /// 时图标跟着翻，不依赖下一次模板 push。CPNowPlayingTemplate 是
    /// 系统单例，update 无害可盲调。
    private func refreshLikeButtons() {
        CPNowPlayingTemplate.shared.updateNowPlayingButtons(likeButtons())
    }

    private func likeButtons() -> [CPNowPlayingImageButton] {
        CarplayCatalog.nowPlayingButtons(isLiked: CarplayLikeStore.shared.isLiked).compactMap { button -> CPNowPlayingImageButton? in
            guard let image = UIImage(systemName: button.icon) else { return nil }
            return CPNowPlayingImageButton(image: image) { _ in
                ActivityCommandBus.shared.dispatch(button.command)
            }
        }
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

    // MARK: - 车机队列（feat 173）

    /// 车机队列模板：行集由 CarplayQueueStore 折叠（core 纯函数管标
    /// 记），行点选经 queuePickNotification 装箱投回 playQueueRow（与
    /// app 内队列行点选同一路）。模板引用留底，快照变更即时重拍。
    private func pushQueue() {
        guard let interfaceController else { return }
        let template = CPListTemplate(title: "队列", sections: queueSections())
        queueTemplate = template
        interfaceController.pushTemplate(template, animated: true) { _, _ in }
    }

    /// 快照折叠位的 delegate 包壳：Row → CPListItem，detail 直接透传
    /// 折叠结果（当前曲"正在播放"，其余行 UP 主/nil）。
    private func queueSections() -> [CPListSection] {
        let store = CarplayQueueStore.shared
        if store.rows.isEmpty {
            let empty = CPListItem(text: "队列为空", detailText: "播放任意歌曲后这里会列出整条队列")
            return [CPListSection(items: [empty], header: nil, sectionIndexTitle: nil)]
        }
        let items: [CPListItem] = store.rows.map { row in
            let item = CPListItem(text: row.title, detailText: row.detail)
            item.handler = { [weak self] _, completion in
                self?.deliverQueuePick(row.id)
                self?.pushNowPlayingIfNeeded()
                completion()
            }
            return item
        }
        return [CPListSection(items: items, header: nil, sectionIndexTitle: nil)]
    }

    /// 快照变更的即时重拍（feat 173）：车机正停在队列模板里时原地
    /// update 行集，游标推进/自动跳过失败曲后"正在播放"标记跟着走；
    /// 不在队列页时模板引用虽留底但重拍无感知面（update 只改持有的
    /// 那份模板）。空快照折"队列为空"占位行，不崩也不留死列表。
    private func refreshQueueTemplate() {
        guard let template = queueTemplate else { return }
        template.update(queueSections())
    }

    private func deliverQueuePick(_ rowID: UUID) {
        NotificationCenter.default.post(name: Self.queuePickNotification, object: QueuePickCarrier(rowID: rowID))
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
