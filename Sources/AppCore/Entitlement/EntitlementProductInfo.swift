import Foundation

/// 付费墙上的一件商品：显示名与本地化价格都来自 App Store（`Product.displayName` / `displayPrice`），不在代码里写死。
///
/// Since 20 November 2026 (three tiers) it also carries the price as a number (`price`, for the yearly plan's per-month equivalent,
/// the monthly plan's anchor line and the lifetime's early-bird label: all worked out from App Store prices, never from a written
/// price) and the yearly plan's free trial when this Apple Account is eligible for it (`freeTrialDays`).
public struct EntitlementProductInfo: Sendable, Equatable {
    public let product: EntitlementProduct
    public let displayName: String
    /// The billed price as the App Store formats it (`Product.displayPrice`): the most prominent number on every purchase screen.
    public let displayPrice: String
    /// The same price as a number with its currency and the storefront's format (`Product.price`, `priceFormatStyle`); nil when
    /// the store gave none.
    public let price: EntitlementPrice?
    /// The length of the introductory free trial in days, when the product has one and StoreKit says this Apple Account is
    /// eligible for it (`Product.SubscriptionInfo.isEligibleForIntroOffer`); nil otherwise. Only the yearly plan has one.
    public let freeTrialDays: Int?

    public init(
        product: EntitlementProduct, displayName: String, displayPrice: String, price: EntitlementPrice? = nil, freeTrialDays: Int? = nil
    ) {
        self.product = product
        self.displayName = displayName
        self.displayPrice = displayPrice
        self.price = price
        self.freeTrialDays = freeTrialDays
    }
}

/// A price from the App Store as a number: the amount, its currency and the storefront's locale (`Product.price` and
/// `Product.priceFormatStyle`), so a derived amount (a year's price over twelve months) is written the way the App Store writes
/// the price itself.
public struct EntitlementPrice: Sendable, Equatable {
    public let amount: Decimal
    /// ISO 4217 (`USD`, `EUR`).
    public let currencyCode: String
    public let locale: Locale

    public init(amount: Decimal, currencyCode: String, locale: Locale) {
        self.amount = amount
        self.currencyCode = currencyCode
        self.locale = locale
    }

    /// `amount` (a derived one, such as a per-month equivalent) in this price's currency and format.
    public func formatted(_ amount: Decimal) -> String {
        amount.formatted(.currency(code: currencyCode).locale(locale))
    }
}
