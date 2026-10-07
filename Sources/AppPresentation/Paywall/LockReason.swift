import Foundation

/// 为什么锁着（锁定叠层的标题与主按钮按它选；阶段 6 第 3.5 节）。
///
/// Task 1 先建（冻结的视图桩 `LockedOverlay(reason:onUnlock:onRestore:)` 要它；裁定 R-P6-25）；由 `EntitlementState` 求它的
/// 纯函数是 `LockPresentation.reason(for:)`（Task 4）。
public enum LockReason: Sendable, Equatable {
    /// 从没开始过试用（R-P5-B3：免费使用的唯一入口是显式开始试用）。
    case trialAvailable
    /// 试用已结束。
    case trialEnded
    /// 购买被撤销（退款、家庭共享移除，R-P5-B4）。
    case refunded

    /// 锁定叠层与设置购买节的主按钮是不是「开始免费试用」（只有从没试用过的人）；否则是「解锁」。两者都先开付费墙——
    /// 试用要在付费墙上看过条款再开始（指南 3.1.1）。
    public var offersTrial: Bool {
        switch self {
        case .trialAvailable: true
        case .trialEnded, .refunded: false
        }
    }
}
