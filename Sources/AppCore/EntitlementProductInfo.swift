import Foundation

/// 付费墙上的一件商品：显示名与本地化价格都来自 App Store（`Product.displayName` / `displayPrice`），不在代码里写死。
public struct EntitlementProductInfo: Sendable, Equatable {
    public let product: EntitlementProduct
    public let displayName: String
    public let displayPrice: String

    public init(product: EntitlementProduct, displayName: String, displayPrice: String) {
        self.product = product
        self.displayName = displayName
        self.displayPrice = displayPrice
    }
}
