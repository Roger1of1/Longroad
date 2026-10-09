import Foundation

/// 首次启动的步骤（规格 10.7；阶段 6 第 3.2 节八步、裁定 R-P6-20，附录 C R-P6-34）。顺序见 `OnboardingFlow`。
/// rawValue 是 DEBUG `-DVStep` 的参数值与 UI 测试的步骤标识符（`onboarding.step.<rawValue>`），不改名。
public enum OnboardingStep: String, Sendable, Equatable, CaseIterable {
    /// 价值说明三页（阶段 6 新加）：坡度、天气、点一下开始专注；每页一张示例场景。
    case tour
    /// 夜间数据从哪来（附录 C R-P6-34）：连接 WHOOP（`ASWebAuthenticationSession`，规格 11.3），或改用夜里戴着的 Apple Watch。
    case whoop
    /// HealthKit 授权（一张授权页，读取类型由组合根按生效的夜间来源定）。
    case health
    /// 性别与生日（来自健康 app，只读）、地区（寿命表与公共假日）。VO2 校准不放引导（放设置）。
    case profile
    /// 引导关闭 WHOOP 对 Apple 健康的步数与锻炼写入——只在检测到 WHOOP 来源的步数时出现（规格 4.4）。
    case whoopWrites
    /// 通知权限（负荷提醒、每周小结、「起身走走」，时间敏感级别）。
    case notifications
    /// 免费试用（阶段 6 新加；付费墙的引导版）——权益已放行（试用中 / 已解锁）时跳过。
    case trial
    /// 冷启动时间线（规格 14 的定性说法）、免责、「前几周小人是线稿」。
    case finale
}
