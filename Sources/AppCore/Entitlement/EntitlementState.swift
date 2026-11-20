import Foundation

/// 权益状态（阶段 5 B 线计划第 1 节的表；three tiers since 20 November 2026, `EntitlementPolicy`）。由 `EntitlementPolicy.evaluate`
/// 从已验证交易、订阅状态与此刻算出，不持久化为真相（StoreKit 是唯一真相；App Group 里只有给组件看的缓存，R-P5-B8）。
public enum EntitlementState: Sendable, Equatable, Codable {
    /// Nothing bought yet: no subscription and no lifetime purchase. Locked (R-P5-B3: the way in is to start the yearly plan's free
    /// trial or choose a plan).
    case neverSubscribed
    /// The yearly or monthly plan is active: in its free trial or paid, or in Apple's billing grace period.
    case subscribed(EntitlementSubscription)
    /// The last subscription period (the free trial, or a paid period) ended at `endedAt` and nothing renewed it: locked.
    case expired(endedAt: Date, wasTrial: Bool)
    /// Access for good: the lifetime purchase (and the purchase-free build, which has no App Store).
    case unlocked
    /// 没有访问，且有已验证的交易在 `at` 被撤销（退款）：锁定（R-P5-B4）。
    case revoked(at: Date)

    /// 流水线（WHOOP 拉取、结算、引擎、回填、场景刷新）是否放行：只有终身与订阅中（试用或付费，含账单宽限期；R-P5-B3、B5）。
    public var admitsPipelines: Bool {
        switch self {
        case .unlocked, .subscribed: true
        case .neverSubscribed, .expired, .revoked: false
        }
    }

    /// 呈现锁（组件、app 屏、通知、新的专注会话）：与流水线同一判据。
    public var isLocked: Bool { !admitsPipelines }

    /// 这一段锁定从何时起（能从状态里读出来的：订阅或试用结束、撤销）；其余锁定状态为 nil，调用方用第一次观察到的时刻。
    public var lockStart: Date? {
        switch self {
        case .expired(let endedAt, _): endedAt
        case .revoked(let at): at
        case .neverSubscribed, .subscribed, .unlocked: nil
        }
    }

    /// The active subscription, when there is one.
    public var subscription: EntitlementSubscription? {
        if case .subscribed(let subscription) = self { return subscription }
        return nil
    }
}

/// The active yearly or monthly plan (`EntitlementState.subscribed`).
public struct EntitlementSubscription: Sendable, Equatable, Codable {
    /// `.yearly` or `.monthly`.
    public let product: EntitlementProduct
    /// The start of the current period (its transaction's purchase date).
    public let periodStart: Date
    /// The end of the current period (exclusive): the free trial's end, or the next renewal.
    public let expiresAt: Date
    /// The current period is the yearly plan's free trial (the introductory offer).
    public let isTrial: Bool
    /// Apple's billing grace period: Apple could not renew at `expiresAt`, keeps trying, and access lasts until here. Nil otherwise.
    public let gracePeriodEndsAt: Date?
    /// Auto-renew is on (`RenewalInfo.willAutoRenew`); nil when StoreKit gave no verified renewal info.
    public let willRenew: Bool?

    public init(
        product: EntitlementProduct, periodStart: Date, expiresAt: Date, isTrial: Bool, gracePeriodEndsAt: Date? = nil,
        willRenew: Bool? = nil
    ) {
        self.product = product
        self.periodStart = periodStart
        self.expiresAt = expiresAt
        self.isTrial = isTrial
        self.gracePeriodEndsAt = gracePeriodEndsAt
        self.willRenew = willRenew
    }

    /// When access ends unless something renews it: the period's end, or the end of the billing grace period.
    public var accessEndsAt: Date {
        max(expiresAt, gracePeriodEndsAt ?? expiresAt)
    }

    /// In Apple's billing grace period.
    public var inGracePeriod: Bool {
        gracePeriodEndsAt != nil
    }
}
