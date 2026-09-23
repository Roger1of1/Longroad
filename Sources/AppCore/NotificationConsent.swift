import Foundation

/// 通知授权在什么时候申请（规格 10.7：顺序固定，第五步「通知权限」；每一步都能「稍后」，设置页里能补做）。纯函数。
///
/// - 引导第五步：「允许通知」→ 申请并记 `.requested`；「稍后」→ 只记 `.deferred`，**不**申请。
/// - 引导结束后的启动工作（`AppEnvironment` 首屏之后的一次性任务）：只有没有记录时才补申请一次——这版之前走完引导的人没有记录；
///   选了「稍后」的不再弹（原先这里无条件申请，引导里选了「稍后」照样在引导结束时弹出授权窗）。
/// - 设置页手动入口：没问过 → 申请（系统弹窗）；拒绝过 → 系统不会再弹，只能去系统设置；已允许 → 不给按钮。
public enum NotificationConsent {

    /// 设置页的手动入口做什么。
    public enum SettingsAction: Sendable, Equatable {
        case request
        case openSystemSettings
    }

    public static func requestsAtStartup(choice: NotificationChoice?) -> Bool {
        choice == nil
    }

    /// 引导第五步的两个按钮：「允许通知」为 true。
    public static func choice(allowTapped: Bool) -> NotificationChoice {
        allowTapped ? .requested : .deferred
    }

    public static func settingsAction(for permission: NotificationPermission) -> SettingsAction? {
        switch permission {
        case .notDetermined: .request
        case .denied: .openSystemSettings
        case .allowed: nil
        }
    }
}
