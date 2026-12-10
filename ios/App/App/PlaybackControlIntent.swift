import AppIntents
import Foundation
import WidgetKit
#if canImport(ControlWidget)
import ControlWidget
#endif

/// feat 120 锁屏/灵动岛播控的总线：AppIntent 按钮与正在跑的播放器之间
/// 的进程内交接。与快捷指令的 UserDefaults 桥不同——播控按钮不能
/// openAppWhenRun（锁屏点播放不该把 App 拉到前台），而 UserDefaults
/// 轮询在后台消费不到，所以走进程内单例：模型 init 时 bind，intent
/// perform 时 dispatch。AudioPlaybackIntent 保证 perform 在 App 自己的
/// 进程里执行（App 没跑时系统后台拉起，@main 结构体的 @State 初始化
/// 一定先于 intent 执行），主线程串行下 pending 队列只是理论保险。
/// 本文件编进 App 与 Widget 两个 target（同 PlaybackActivityAttributes
/// 的双份编译），bus 只搬原始线串，"activity:" 前缀的解析留在 App 侧
/// 的 core（ActivityCommand.route）。
final class ActivityCommandBus {
    static let shared = ActivityCommandBus()

    private var handler: ((String) -> Void)?
    private var pending: String?

    func bind(_ handler: @escaping (String) -> Void) {
        self.handler = handler
        if let pending {
            self.pending = nil
            handler(pending)
        }
    }

    func dispatch(_ raw: String?) {
        guard let raw else { return }
        if let handler {
            handler(raw)
        } else {
            pending = raw
        }
    }
}

/// 播控按钮的 intent 面（YTM 锁屏卡片的播放/下一首）：@Parameter 参与
/// 跨进程序列化——perform 在 App 进程里重建实例时只有参数活下来，裸
/// 存储属性会丢。perform 把 "activity:<命令>" 整条线串递给总线，App 侧
/// 由 ActivityCommand.route 折叠成播控命令；未注册进快捷指令中心，
/// 参数不进面板，所以非可选参数不需要默认值。
struct PlaybackControlIntent: AudioPlaybackIntent {
    static var title: LocalizedStringResource = "播控"

    @Parameter(title: "命令") var command: String

    init(command: String) {
        self.command = command
    }

    /// AppIntent 协议要求 init()：上面自定义的 init(command:) 把隐式无参
    /// init 遮掉了，不显式补这条，声明处即报 does not conform——系统在
    /// 注册面/控制中心实例化 intent 走的就是无参构造，默认落 playPause。
    init() {
        self.command = "playPause"
    }

    func perform() async throws -> some IntentResult {
        ActivityCommandBus.shared.dispatch("activity:\(command)")
        return .result()
    }
}

/// feat 123 控制中心：同一 intent 补 ControlActionIntent conformance——
/// iOS 18 的 ControlWidgetButton 要求 Action: ControlActionIntent（协议
/// 真名；ControlIntent 这个名字在 SDK 里不存在，写它即 cannot find
/// type）。协议住在 ControlWidget 模块里，只 import AppIntents 透不出
/// 来——33 连红链的真病灶就是缺这条 import（Widget.swift 同符号裸用
/// 却编译过，是 SwiftUI/WidgetKit 侧的透出面在兜底，与本文件无关）；
/// canImport 守卫让协议缺席的旧 SDK 直接编掉 extension，iOS 17 上本
/// 类型仍是普通 AppIntent。perform 走同一条 bus，命令面零新增
/// （activity: 前缀路由与锁屏/桌面 Widget 共面）。
#if canImport(ControlWidget)
@available(iOS 18.0, *)
extension PlaybackControlIntent: ControlActionIntent {}
#endif
