import AppCore
import Foundation

/// 设置购买节显示的状态（阶段 6 第 3.4 节; three tiers since 20 November 2026）：the active plan (its trial, renewal or end date),
/// the lifetime purchase, 锁定给原因（与锁定叠层同一张表，`LockPresentation`），权益还没判定为 `pending`。
public enum PurchaseStatus: Sendable, Equatable {
    /// 本进程还没判定权益（冷启动 ≤ 5 s，R-P6-23）。
    case pending
    /// The yearly or monthly plan, in its free trial or paid (or in Apple's billing grace period).
    case subscribed(EntitlementSubscription)
    /// Access for good: the lifetime purchase.
    case lifetime
    case locked(LockReason)

    public init(entitlement state: EntitlementState?) {
        switch state {
        case nil:
            self = .pending
        case .subscribed(let subscription)?:
            self = .subscribed(subscription)
        case .unlocked?:
            self = .lifetime
        case .neverSubscribed?, .expired?, .revoked?:
            // 锁定三种：原因与锁定叠层同一张表。
            self = LockPresentation.reason(for: state).map(PurchaseStatus.locked) ?? .pending
        }
    }

    /// 有没有开付费墙的按钮：锁定时「Start free trial」或「See plans」；a subscriber's 「See other plans」 (to move to another plan or
    /// buy the lifetime). The lifetime purchase and the undecided state have none.
    public var offersPurchase: Bool {
        switch self {
        case .subscribed, .locked: true
        case .pending, .lifetime: false
        }
    }

    /// 有没有「恢复购买」（指南 3.1.1：付费墙、锁定叠层、设置三处都有）：除终身外都给，未判定也给——恢复不需要先知道状态。
    public var offersRestore: Bool {
        switch self {
        case .pending, .subscribed, .locked: true
        case .lifetime: false
        }
    }

    /// "Manage subscription" (Apple's sheet: cancel, change plan, billing): for a plan that is active, or one that ended (the sheet
    /// also resubscribes). Not before any purchase, not for a refund, not for the lifetime purchase.
    public var offersManageSubscription: Bool {
        switch self {
        case .subscribed, .locked(.trialEnded), .locked(.subscriptionEnded): true
        case .pending, .lifetime, .locked(.neverSubscribed), .locked(.refunded): false
        }
    }
}
