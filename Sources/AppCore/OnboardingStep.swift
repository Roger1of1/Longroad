import Foundation

/// 首次启动的步骤（规格 10.7：顺序固定，五步 + 最后一屏）。
public enum OnboardingStep: String, Sendable, Equatable, CaseIterable {
    /// WHOOP 授权（`ASWebAuthenticationSession`，规格 11.3）。
    case whoop
    /// HealthKit 授权（一张授权页，读取类型见组合根）。
    case health
    /// 生日与性别（来自健康 app）、所在地（寿命表）、可选的实验室 VO2 max 校准值。
    case profile
    /// 引导关闭 WHOOP 对 Apple 健康的步数与锻炼写入——只在检测到 WHOOP 来源的步数时出现（规格 4.4）。
    case whoopWrites
    /// 通知权限（急性红色与周通知、「起身走走」，时间敏感级别）。
    case notifications
    /// 冷启动时间线（规格 14）、免责、「前几周小人是线稿」。
    case finale
}
