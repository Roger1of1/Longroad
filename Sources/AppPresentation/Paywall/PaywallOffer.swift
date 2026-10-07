import AppCore
import Foundation

/// 付费墙上此刻能买的东西（阶段 6 第 3.5 节、裁定 R-P6-8）：显示名与价格只来自 App Store（`EntitlementProductInfo`），代码里不写死
/// 任何价格与币种。
///
/// - 试用项只在权益是 `trialAvailable`（从没试用过）时给；试用用过（`trialExpired` / `revoked`）、试用中、已解锁、未判定都只给解锁。
/// - 没有解锁商品、或它的价格是空的：没有报价（**拿不到价格就不让买**，付费墙显示 unavailable）——试用条款要写明之后的一次性价格。
public struct PaywallOffer: Sendable, Equatable {
    public let trial: EntitlementProductInfo?
    public let unlock: EntitlementProductInfo

    public init(trial: EntitlementProductInfo?, unlock: EntitlementProductInfo) {
        self.trial = trial
        self.unlock = unlock
    }

    /// 由 App Store 的商品与此刻的权益组成报价（规则见类型注释）；不成立为 nil。
    public init?(products: [EntitlementProductInfo], entitlement: EntitlementState?) {
        guard let unlock = products.first(where: { $0.product == .unlock }),
              !unlock.displayPrice.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        let trial = entitlement == .trialAvailable ? products.first(where: { $0.product == .trial }) : nil
        self.init(trial: trial, unlock: unlock)
    }

    /// 试用天数（试用条款里的天数）：取权益判定用的同一个常量（`AppCoreConstants.Entitlement.trialLength`），不另写。
    public static var trialDays: Int {
        Int((AppCoreConstants.Entitlement.trialLength / 86_400).rounded())
    }
}
