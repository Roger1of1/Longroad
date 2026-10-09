import Foundation

/// 一次购买的结果（`PurchaseStoreProviding.purchase`）。权益本身不看它：购买之后 `EntitlementService` 照样从交易重算。
public enum EntitlementPurchaseOutcome: Sendable, Equatable {
    /// 已验证的交易到手（并已 `finish()`）。
    case purchased
    /// 等家长批准（Ask to Buy）或别的延迟；批准后经 `Transaction.updates` 到达。
    case pending
    /// 本人在确认页取消。
    case cancelled
    /// 交易到了但验证不过：不算数（R-P5-B4），也不 `finish()`。
    case unverified
}
