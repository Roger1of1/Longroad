import AppCore
import Foundation

/// 付费墙上此刻能买的东西（阶段 6 第 3.5 节、裁定 R-P6-8; three tiers since 20 November 2026, the pricing baseline）：显示名与价格只来自
/// App Store（`EntitlementProductInfo`），代码里不写死任何价格与币种。
///
/// - The plans, in the paywall's order: yearly, monthly, lifetime. A plan whose product did not load or has an empty price is
///   left out (**拿不到价格就不让买**); none at all → no offer (the paywall shows unavailable).
/// - The yearly plan carries its free trial only when StoreKit says this Apple Account is eligible for it (`freeTrialDays`; Apple
///   gives the introductory offer once per subscription group).
/// - Worked out from App Store prices, never from a written one: the yearly plan's per-month equivalent; the monthly plan's anchor
///   (how many months of it the yearly costs); the lifetime's early-bird label (`isEarlyBird`: below
///   `AppCoreConstants.Entitlement.earlyBirdBelowYearlyMultiple` yearly prices).
/// - `isCurrent` marks the plan the person has now (an active subscription's, or the lifetime purchase): shown, not purchasable.
public struct PaywallOffer: Sendable, Equatable {
    public let plans: [PaywallPlan]

    public init(plans: [PaywallPlan]) {
        self.plans = plans
    }

    /// 由 App Store 的商品与此刻的权益组成报价（规则见类型注释）；不成立为 nil。
    public init?(products: [EntitlementProductInfo], entitlement: EntitlementState?) {
        let priced: [EntitlementProductInfo] = EntitlementProduct.allCases.compactMap { product in
            products.first { $0.product == product && !$0.displayPrice.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        }
        guard !priced.isEmpty else { return nil }
        let yearlyPrice: EntitlementPrice? = priced.first { $0.product == .yearly }?.price
        let plans: [PaywallPlan] = priced.map { info in
            PaywallPlan(info: info, yearlyPrice: yearlyPrice, isCurrent: Self.isCurrent(info.product, entitlement: entitlement))
        }
        self.init(plans: plans)
    }

    public func plan(_ product: EntitlementProduct) -> PaywallPlan? {
        plans.first { $0.product == product }
    }

    /// The yearly plan, when it has a price.
    public var yearly: PaywallPlan? {
        plan(.yearly)
    }

    /// The yearly plan when it offers its free trial to this Apple Account (and is not the current plan).
    public var trial: PaywallPlan? {
        yearly.flatMap { $0.freeTrialDays != nil && !$0.isCurrent ? $0 : nil }
    }

    /// The plan selected when the paywall opens: the yearly plan (the main plan), else the first plan that can be bought; nil when
    /// every plan shown is the current one.
    public var defaultSelection: EntitlementProduct? {
        let purchasable: [PaywallPlan] = plans.filter { !$0.isCurrent }
        return purchasable.first { $0.product == .yearly }?.product ?? purchasable.first?.product
    }

    private static func isCurrent(_ product: EntitlementProduct, entitlement: EntitlementState?) -> Bool {
        switch entitlement {
        case .subscribed(let subscription)?: subscription.product == product
        case .unlocked?: product == .lifetime
        case .neverSubscribed?, .expired?, .revoked?, nil: false
        }
    }
}

/// One plan on the paywall (`PaywallOffer`). The billed price (`displayPrice`) is the most prominent number wherever a plan is
/// shown (guideline 3.1.2); the per-month equivalent and the anchor are smaller.
public struct PaywallPlan: Sendable, Equatable, Identifiable {
    public let product: EntitlementProduct
    public let displayName: String
    /// The billed price, as the App Store writes it.
    public let displayPrice: String
    /// The yearly plan's free trial in days, when this Apple Account is eligible; nil otherwise.
    public let freeTrialDays: Int?
    /// The yearly plan's price over twelve months, in the App Store's currency and format; nil otherwise.
    public let perMonthPrice: String?
    /// The monthly plan's anchor: about how many months of it the yearly plan costs (rounded); nil otherwise.
    public let monthsOfYearly: Int?
    /// The lifetime purchase is at its early-bird price.
    public let isEarlyBird: Bool
    /// The person's current plan.
    public let isCurrent: Bool

    public var id: EntitlementProduct { product }

    public init(
        product: EntitlementProduct, displayName: String, displayPrice: String, freeTrialDays: Int? = nil, perMonthPrice: String? = nil,
        monthsOfYearly: Int? = nil, isEarlyBird: Bool = false, isCurrent: Bool = false
    ) {
        self.product = product
        self.displayName = displayName
        self.displayPrice = displayPrice
        self.freeTrialDays = freeTrialDays
        self.perMonthPrice = perMonthPrice
        self.monthsOfYearly = monthsOfYearly
        self.isEarlyBird = isEarlyBird
        self.isCurrent = isCurrent
    }

    /// From the App Store's product; `yearlyPrice` is the yearly plan's price (the monthly plan's anchor and the lifetime's
    /// early-bird label are measured against it), nil when the yearly plan has none.
    init(info: EntitlementProductInfo, yearlyPrice: EntitlementPrice?, isCurrent: Bool) {
        let product: EntitlementProduct = info.product
        let price: EntitlementPrice? = info.price
        var trialDays: Int?
        var perMonth: String?
        var months: Int?
        var earlyBird = false
        switch product {
        case .yearly:
            trialDays = info.freeTrialDays.flatMap { $0 > 0 ? $0 : nil }
            perMonth = price.map { $0.formatted($0.amount / 12) }
        case .monthly:
            months = Self.ratio(yearlyPrice, over: price).flatMap { ratio in
                let rounded: Int = Int(ratio.rounded())
                return rounded >= 2 ? rounded : nil
            }
        case .lifetime:
            earlyBird = Self.ratio(price, over: yearlyPrice).map {
                $0 < NSDecimalNumber(decimal: AppCoreConstants.Entitlement.earlyBirdBelowYearlyMultiple).doubleValue
            } ?? false
        }
        self.init(
            product: product, displayName: info.displayName, displayPrice: info.displayPrice, freeTrialDays: trialDays,
            perMonthPrice: perMonth, monthsOfYearly: months, isEarlyBird: earlyBird, isCurrent: isCurrent
        )
    }

    /// `numerator / denominator` when both are known, in the same currency and the denominator is positive.
    private static func ratio(_ numerator: EntitlementPrice?, over denominator: EntitlementPrice?) -> Double? {
        guard let numerator, let denominator, numerator.currencyCode == denominator.currencyCode, denominator.amount > 0 else {
            return nil
        }
        return NSDecimalNumber(decimal: numerator.amount / denominator.amount).doubleValue
    }
}
