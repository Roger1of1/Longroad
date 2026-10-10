import AppCore
import Foundation
import SwiftUI

/// 仅 DEBUG 构建：启动参数 `-DVScreen <名字>` 直达某一屏（模拟器上没有点按手段时截图核对、UI 测试与截图巡览用；Release 恒为 nil）。
///
///     xcrun simctl launch booted com.longroad.app -DVScreen settings
///
/// `onboarding` 强制走引导；其余都跳过引导、不改「首启完成」标志（不写任何偏好）。`focus` / `sessionEnd` 经会话服务的公开入口
/// 真开（并结束）一场读书会话——走的是与点按同一条路径，不是注入假数据。
///
/// 另可直达叠层与弹层本身（`paywall`、`locked`、`landing`、`segmentRating`）、设置的子页（`hardwareChanges`、`alertLayers`、
/// `diagnostics`、`purchase`、`dataPage`、`deleteAll`、`whoopPage`、`appleHealth`、`profile`、`walkRhythm`、`privacyPolicy`：场景屏弹出设置，
/// 设置页据 `current` 自己推到那一页）、方法页的记分卡与实验两节（`methodsScorecard`、`experiment`）与「我的感觉」
///（`checkIn`：场景屏启动后直接弹出，审计与巡览用）。另有 `-DVStep`（引导从某一步开始）、`-DVWhoopConnect oneTap`（预览将来的一键登录
/// 画法，R-P6-7）、`-DVColorScheme light|dark`（UI 测试与截图巡览的深浅）、`-DVEndSheetLarge`（见 `forcesLargeEndSheet`）。
/// `-DVUITest` 见 `UITestScenario`。
enum DebugLaunchScreen: String {
    case onboarding
    case scene
    case settings
    case methods
    case focus
    case sessionEnd
    case debug
    case paywall
    case locked
    case landing
    case segmentRating
    case hardwareChanges
    case alertLayers
    case experiment
    case diagnostics
    case purchase
    case checkIn
    /// Field Notebook 的设置子页（截图巡览与无障碍审计直达；场景屏弹出设置，设置页据 `current` 推到那一页）：数据页、删除确认
    ///（数据页自动打开）、WHOOP 页、Apple 健康页、「You」页、走动节奏表、隐私政策。
    case dataPage
    case deleteAll
    case whoopPage
    case appleHealth
    case profile
    case walkRhythm
    case privacyPolicy
    /// 方法页滚到预报记分卡（§ 9，下面紧跟 § 10「身体年龄怎么算」；Field Notebook 样稿 `p-meth2`，截图巡览与无障碍审计用）。
    case methodsScorecard

    /// 启动参数 `-DVScreen x` 由系统放进 `UserDefaults.standard` 的参数域。
    static var current: DebugLaunchScreen? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "DVScreen").flatMap(DebugLaunchScreen.init(rawValue:))
        #else
        nil
        #endif
    }

    /// `-DVEndSheetLarge YES`：结束弹层只开整页（UI 测试的无障碍审计用：文字截断那一项在中号弹层上对整张弹层的字都报「大字号可能截断」，
    /// 审计改在整页上查截断、在中号上查其余，见 `AccessibilityAuditTests`）。Release 恒为 false。
    static var forcesLargeEndSheet: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "DVEndSheetLarge")
        #else
        false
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

    /// `-DVWhoopConnect oneTap`：连接步骤按将来的画法显示（不改常量 `AppCoreConstants.Whoop.connectMethod`）。
    static var whoopConnectMethod: WhoopConnectMethod? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "DVWhoopConnect").flatMap(WhoopConnectMethod.init(rawValue:))
        #else
        nil
        #endif
    }

    /// `-DVColorScheme light|dark`：根视图的深浅（不带时跟随系统）。
    static var colorScheme: ColorScheme? {
        #if DEBUG
        switch UserDefaults.standard.string(forKey: "DVColorScheme") {
        case "light": .light
        case "dark": .dark
        default: nil
        }
        #else
        nil
        #endif
    }

    /// 场景屏启动后直接弹出设置（设置页据 `current` 推到对应子页）。
    var opensSettings: Bool {
        switch self {
        case .settings, .hardwareChanges, .alertLayers, .diagnostics, .purchase, .dataPage, .deleteAll, .whoopPage, .appleHealth, .profile,
             .walkRhythm, .privacyPolicy:
            true
        default: false
        }
    }

    /// `-DVScreen landing` 的样例落点（占位字，不是通知文案）。
    static let sampleLanding = NotificationLanding(
        notificationID: AppCoreConstants.Notification.weeklyIDPrefix + "1", kind: .weekly, title: "Weekly summary", body: "Sample landing"
    )
}
