import AppCore
import Foundation

/// 设置导航栈里能推进去的子页（阶段 6 第 3.4 节；Field Notebook 起每一页都是一张索引页，D-UI-10 第 13 条：设置仍是弹层、「You」仍是一页）。
/// 数据页的口令、运行报告预览与删除确认，「You」页的地区，都是各自页上弹的弹层，不进导航栈。
/// `methodsTopic`：方法页并滚到某一节（「Learn more」：实验开关 → 个人实验能看出多少，跨源提示 → 数字从哪来）。
enum SettingsRoute: Hashable {
    case whoop
    /// Apple 健康页（读取说明、请求状态、去健康 app 检查；样稿 Connections 里带箭头的那一行）。
    case appleHealth
    case profile
    /// VO2 max 校准与睡眠 RHR 参照点各一页（「You」页上带箭头的两行）。
    case vo2Calibration
    case sleepRHRReference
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
    /// `diagnostics`、`deleteAll` 推到数据页，数据页再自动打开一次运行报告的预览、删除确认（`DataPage`）。
    static func initialPath(for screen: DebugLaunchScreen?) -> [SettingsRoute] {
        switch screen {
        case .hardwareChanges: [.profile, .hardwareChanges]
        case .alertLayers: [.alertLayers]
        case .diagnostics, .dataPage, .deleteAll: [.data]
        case .whoopPage: [.whoop]
        case .appleHealth: [.appleHealth]
        case .profile: [.profile]
        case .walkRhythm: [.rhythm]
        case .privacyPolicy: [.privacyPolicy]
        default: []
        }
    }
}
