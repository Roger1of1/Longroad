import AppCore
import Foundation

/// 仅 DEBUG 构建：启动参数 `-DVScreen <名字>` 直达某一屏（模拟器上没有点按手段时截图核对用；Release 恒为 nil）。
///
///     xcrun simctl launch booted com.thinkspace.dualvitals -DVScreen settings
///
/// `onboarding` 强制走引导；其余都跳过引导、不改「首启完成」标志（不写任何偏好）。`focus` / `sessionEnd` 经会话服务的公开入口
/// 真开（并结束）一场读书会话——走的是与点按同一条路径，不是注入假数据。
enum DebugLaunchScreen: String {
    case onboarding
    case scene
    case settings
    case methods
    case focus
    case sessionEnd
    case debug

    /// 启动参数 `-DVScreen x` 由系统放进 `UserDefaults.standard` 的参数域。
    static var current: DebugLaunchScreen? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "DVScreen").flatMap(DebugLaunchScreen.init(rawValue:))
        #else
        nil
        #endif
    }

    /// `-DVScreen onboarding -DVStep profile`：引导直接从某一步开始（`OnboardingStep` 的 rawValue）。
    static var onboardingStep: OnboardingStep? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "DVStep").flatMap(OnboardingStep.init(rawValue:))
        #else
        nil
        #endif
    }
}
