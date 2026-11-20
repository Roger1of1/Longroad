#if DEBUG
import AppCore
import Foundation

/// UI 测试的 App Store（裁定 R-P6-17; three tiers since 20 November 2026）：交易表按场景给定；购买即加一笔已验证交易（`.purchased`）——
/// the yearly plan's first purchase is its two-week free trial, as Apple gives it to an Apple Account that never subscribed, a later
/// one a paid year; the monthly plan a month; the lifetime no end. 恢复购买在 `restoreUnlocks` 时加一笔已验证的终身交易（`lockedExpired`
/// 的恢复流程）。商品的显示名与价格是固定样例（`sampleProducts`），真价格只来自 App Store。不碰 StoreKit。
actor ScriptedPurchaseStore: PurchaseStoreProviding {
    private var stored: [EntitlementTransaction]
    private let restoreUnlocks: Bool
    private let now: @Sendable () -> Date
    private var nextID: UInt64 = 1_000

    init(transactions: [EntitlementTransaction], restoreUnlocks: Bool, now: @escaping @Sendable () -> Date) {
        stored = transactions
        self.restoreUnlocks = restoreUnlocks
        self.now = now
    }

    func transactions() async throws -> [EntitlementTransaction] {
        stored
    }

    /// The latest subscription period's status: subscribed and renewing while it runs, expired after.
    func subscriptionStatuses() async throws -> [EntitlementRenewal] {
        let periods: [EntitlementTransaction] = stored.filter { $0.product?.isSubscription == true && $0.expirationDate != nil }
        guard let latest = periods.max(by: { ($0.expirationDate ?? .distantPast) < ($1.expirationDate ?? .distantPast) }) else {
            return []
        }
        let running: Bool = now() < (latest.expirationDate ?? .distantPast)
        return [EntitlementRenewal(
            productID: latest.productID, state: running ? .subscribed : .expired, willAutoRenew: running, isVerified: true,
            signedDate: latest.signedDate
        )]
    }

    func appTransactionSignedDate() async -> Date? {
        nil
    }

    func purchase(_ product: EntitlementProduct) async throws -> EntitlementPurchaseOutcome {
        append(product)
        return .purchased
    }

    func restore() async throws {
        if restoreUnlocks, !stored.contains(where: { $0.product == .lifetime }) {
            append(.lifetime)
        }
    }

    func products() async throws -> [EntitlementProductInfo] {
        let eligible: Bool = !hasSubscribed
        return Self.sampleProducts.map { info in
            EntitlementProductInfo(
                product: info.product, displayName: info.displayName, displayPrice: info.displayPrice, price: info.price,
                freeTrialDays: eligible ? info.freeTrialDays : nil
            )
        }
    }

    nonisolated func updates() -> AsyncStream<Void> {
        AsyncStream { _ in }
    }

    /// Sample products for the UI tests, the screenshot tour and the previews (the yearly plan with its two free weeks for an
    /// Apple Account that never subscribed): fixed sample values in the pricing baseline's amounts, never what the app charges.
    static let sampleProducts: [EntitlementProductInfo] = [
        EntitlementProductInfo(
            product: .yearly, displayName: "Longroad Yearly", displayPrice: "$39.99", price: samplePrice(3_999), freeTrialDays: 14
        ),
        EntitlementProductInfo(product: .monthly, displayName: "Longroad Monthly", displayPrice: "$7.99", price: samplePrice(799)),
        EntitlementProductInfo(product: .lifetime, displayName: "Longroad Lifetime", displayPrice: "$99.99", price: samplePrice(9_999)),
    ]

    /// A sample US price of `cents`.
    private static func samplePrice(_ cents: Int) -> EntitlementPrice {
        EntitlementPrice(amount: Decimal(cents) / 100, currencyCode: "USD", locale: Locale(identifier: "en_US"))
    }

    /// The Apple Account has had a subscription (no more introductory offer).
    private var hasSubscribed: Bool {
        stored.contains { $0.product?.isSubscription == true }
    }

    private func append(_ product: EntitlementProduct) {
        nextID += 1
        let at = now()
        let trial: Bool = product == .yearly && !hasSubscribed
        let calendar = Calendar(identifier: .gregorian)
        let expires: Date?
        switch product {
        case .yearly where trial:
            expires = at.addingTimeInterval(Self.trialLength)
        case .yearly:
            expires = calendar.date(byAdding: .year, value: 1, to: at)
        case .monthly:
            expires = calendar.date(byAdding: .month, value: 1, to: at)
        case .lifetime:
            expires = nil
        }
        stored.append(EntitlementTransaction(
            id: nextID, productID: product.rawValue, purchaseDate: at, isVerified: true, signedDate: at, expirationDate: expires,
            isIntroductoryOffer: trial
        ))
    }

    /// The sample trial's length (two weeks, as the yearly plan's introductory offer in App Store Connect).
    static let trialLength: TimeInterval = 14 * 86_400

    /// 一笔已验证交易（夹具用）：the lifetime purchase, or a subscription period from `purchasedAt` to `expiresAt`.
    static func transaction(
        _ product: EntitlementProduct, id: UInt64, purchasedAt: Date, expiresAt: Date? = nil, trial: Bool = false
    ) -> EntitlementTransaction {
        EntitlementTransaction(
            id: id, productID: product.rawValue, purchaseDate: purchasedAt, isVerified: true, signedDate: purchasedAt,
            expirationDate: expiresAt, isIntroductoryOffer: trial
        )
    }
}
#endif
