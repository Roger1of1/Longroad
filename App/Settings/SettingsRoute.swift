import AppCore
import Foundation

/// 设置导航栈里能推进去的子页（阶段 6 第 3.4 节）。数据页的口令、运行报告预览与删除确认都是数据页自己弹的页，不进导航栈。
/// `methodsTopic`：方法页并滚到某一节（脚注的「Learn More」：实验开关 → 个人实验能看出多少，跨源提示 → 数字从哪来）。
enum SettingsRoute: Hashable {
    case whoop
    case profile
    case hardwareChanges
    case rhythm
    case alertLayers
    case data
    case methods
    case methodsTopic(MethodsTopic)
    case privacyPolicy
    #if DEBUG
    case debug
    #endif

    /// DEBUG 的 `-DVScreen` 直达设置的子页（`DebugLaunchScreen`；Release 恒为 nil → 空栈）：场景屏弹出设置后，设置页自己推到那一页。
    /// `diagnostics` 推到数据页，数据页再自动打开一次运行报告的预览（`DataPage`）。
    static func initialPath(for screen: DebugLaunchScreen?) -> [SettingsRoute] {
        switch screen {
        case .hardwareChanges: [.profile, .hardwareChanges]
        case .alertLayers: [.alertLayers]
        case .diagnostics: [.data]
        default: []
        }
    }
}
