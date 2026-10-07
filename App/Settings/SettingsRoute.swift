import Foundation

/// 设置导航栈里能推进去的子页（阶段 6 第 3.4 节）。T8 加自己的页（诊断……）时在这里追加。
enum SettingsRoute: Hashable {
    case whoop
    case profile
    case hardwareChanges
    case rhythm
    case alertLayers
    case data
    case methods
    case privacyPolicy
    #if DEBUG
    case debug
    #endif

    /// DEBUG 的 `-DVScreen` 直达设置的子页（`DebugLaunchScreen`；Release 恒为 nil → 空栈）：场景屏弹出设置后，设置页自己推到那一页。
    static func initialPath(for screen: DebugLaunchScreen?) -> [SettingsRoute] {
        switch screen {
        case .hardwareChanges: [.profile, .hardwareChanges]
        case .alertLayers: [.alertLayers]
        case .diagnostics: [.data]
        default: []
        }
    }
}
