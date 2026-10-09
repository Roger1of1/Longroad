import Foundation

/// 一笔 App Store 交易的值镜像：app target 的 StoreKit 适配器把 `Transaction.all` 的每个 `VerificationResult<Transaction>` 映射成它，
/// AppCore 不 import StoreKit，状态机（`EntitlementPolicy`）只读这些字段，测试用假交易。
///
/// **验证不在这里丢**：`.unverified` 的交易也照样映射过来（`isVerified == false`），由状态机统一忽略——「只有已验证的算数」
/// 只写在 `EntitlementPolicy` 一处，而且有测试能看见它（适配器里悄悄丢掉的话，一处漏丢就没人知道）。
public struct EntitlementTransaction: Sendable, Equatable, Codable {
    /// 交易的所有权（`Transaction.ownershipType`）。
    public enum Ownership: String, Sendable, Equatable, Codable {
        /// 本人购买。
        case purchased
        /// 家庭共享得来（R-P5-B1：解锁认、试用不认）。
        case familyShared
    }

    /// `Transaction.id`。
    public let id: UInt64
    /// `Transaction.productID`；不认识的商品号（将来的商品、测试残留）状态机不看。
    public let productID: String
    /// App Store 记录的购买时刻（服务器时钟）。试用窗口从这里起算。
    public let purchaseDate: Date
    /// 退款或撤销的时刻；nil = 没有撤销。
    public let revocationDate: Date?
    public let ownership: Ownership
    /// `VerificationResult` 是 `.verified`。
    public let isVerified: Bool
    /// JWS 的签名时刻（App Store 服务器时钟）。回拨时钟的下限之一（R-P5-B2）。
    public let signedDate: Date

    public init(
        id: UInt64, productID: String, purchaseDate: Date, revocationDate: Date? = nil,
        ownership: Ownership = .purchased, isVerified: Bool, signedDate: Date
    ) {
        self.id = id
        self.productID = productID
        self.purchaseDate = purchaseDate
        self.revocationDate = revocationDate
        self.ownership = ownership
        self.isVerified = isVerified
        self.signedDate = signedDate
    }

    /// 映射到已知商品；不认识的商品号为 nil。
    public var product: EntitlementProduct? {
        EntitlementProduct(rawValue: productID)
    }
}
