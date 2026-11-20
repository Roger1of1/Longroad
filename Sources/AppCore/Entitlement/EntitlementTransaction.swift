import Foundation

/// 一笔 App Store 交易的值镜像：app target 的 StoreKit 适配器把 `Transaction.all` 的每个 `VerificationResult<Transaction>` 映射成它，
/// AppCore 不 import StoreKit，状态机（`EntitlementPolicy`）只读这些字段，测试用假交易。
///
/// **验证不在这里丢**：`.unverified` 的交易也照样映射过来（`isVerified == false`），由状态机统一忽略——「只有已验证的算数」
/// 只写在 `EntitlementPolicy` 一处，而且有测试能看见它（适配器里悄悄丢掉的话，一处漏丢就没人知道）。
///
/// Subscriptions (20 November 2026): each period of the yearly or monthly plan is its own transaction, with the end of that period
/// (`expirationDate`), whether it is the introductory offer (the free trial), and whether a higher-level plan replaced it
/// (`isUpgraded`).
public struct EntitlementTransaction: Sendable, Equatable, Codable {
    /// 交易的所有权（`Transaction.ownershipType`）。
    public enum Ownership: String, Sendable, Equatable, Codable {
        /// 本人购买。
        case purchased
        /// Family Sharing. Not honoured for now (Family Sharing is off for every product in App Store Connect, R-P5-B1 as revised
        /// on 20 November 2026): such a transaction gives no access.
        case familyShared
    }

    /// `Transaction.id`。
    public let id: UInt64
    /// `Transaction.productID`；不认识的商品号（将来的商品、测试残留）状态机不看。
    public let productID: String
    /// App Store 记录的购买时刻（服务器时钟）；for a subscription, the start of this period.
    public let purchaseDate: Date
    /// 退款或撤销的时刻；nil = 没有撤销。
    public let revocationDate: Date?
    public let ownership: Ownership
    /// `VerificationResult` 是 `.verified`。
    public let isVerified: Bool
    /// JWS 的签名时刻（App Store 服务器时钟）。回拨时钟的下限之一（R-P5-B2）。
    public let signedDate: Date
    /// `Transaction.expirationDate`: the end of this subscription period (exclusive); nil for the lifetime purchase.
    public let expirationDate: Date?
    /// This period is the introductory offer (`Transaction.offer?.type == .introductory`). Longroad's only introductory offer is the
    /// yearly plan's two free weeks, so this marks the free trial.
    public let isIntroductoryOffer: Bool
    /// `Transaction.isUpgraded`: the person moved to a higher-level plan in the group and this transaction was replaced at once.
    /// It neither gives access nor counts as a refund.
    public let isUpgraded: Bool

    public init(
        id: UInt64, productID: String, purchaseDate: Date, revocationDate: Date? = nil,
        ownership: Ownership = .purchased, isVerified: Bool, signedDate: Date,
        expirationDate: Date? = nil, isIntroductoryOffer: Bool = false, isUpgraded: Bool = false
    ) {
        self.id = id
        self.productID = productID
        self.purchaseDate = purchaseDate
        self.revocationDate = revocationDate
        self.ownership = ownership
        self.isVerified = isVerified
        self.signedDate = signedDate
        self.expirationDate = expirationDate
        self.isIntroductoryOffer = isIntroductoryOffer
        self.isUpgraded = isUpgraded
    }

    /// 映射到已知商品；不认识的商品号为 nil。
    public var product: EntitlementProduct? {
        EntitlementProduct(rawValue: productID)
    }
}
