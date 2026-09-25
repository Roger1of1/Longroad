import Foundation

/// 付费墙从哪里打开（阶段 6 第 3.5 节）：只影响「Not Now」是否出现与关闭后的去向。
///
/// Task 1 先建（冻结的视图桩 `PaywallSheet(entryPoint:)` 要它；裁定 R-P6-25），Task 4 在同一文件里补用法，不改形状。
public enum PaywallEntryPoint: Sendable {
    /// 引导的试用步。
    case onboarding
    /// 锁定叠层的「What's Included」或主按钮。
    case locked
    /// 设置的购买节。
    case settings
    /// 锁定时单击场景。
    case sceneTap
}
