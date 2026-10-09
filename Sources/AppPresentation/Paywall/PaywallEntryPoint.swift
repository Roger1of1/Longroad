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

    /// 有没有「Not Now」：只有引导的试用步（不试用也是一个选项，引导照样往下走，R-P6-20）。其余入口是弹出的付费墙，用关闭按钮收起；
    /// 锁定叠层本身没有「以后再说」——锁定时能做的只有试用、解锁、恢复，与照常可用的设置（R-P6-9）。
    public var offersNotNow: Bool {
        switch self {
        case .onboarding: true
        case .locked, .settings, .sceneTap: false
        }
    }
}
