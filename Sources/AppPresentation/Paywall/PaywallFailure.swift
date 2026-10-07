import Foundation

/// 付费墙上的一次操作没成（阶段 6 第 3.5 节）。模型只给这个语义枚举，视图把它 `switch` 成目录键（裁定 R-P6-2）。
/// 读不到商品不在这里：那由 `PaywallModel.Phase.unavailable` 表达（带 Retry）。用户在确认页取消不算失败。
public enum PaywallFailure: Sendable, Equatable {
    /// 恢复购买时连不上 App Store（`restorePurchases` 抛错）。
    case storeUnavailable
    /// 交易到了但验证不过：不算数（R-P5-B4），权益没有变化。
    case purchaseUnverified
    /// 恢复成功，但这个 Apple 账户下没有可恢复的试用或解锁（恢复之后仍锁定）。
    case restoreFoundNothing
    /// 购买没有完成（`purchase` 抛错）。
    case purchaseFailed
}
