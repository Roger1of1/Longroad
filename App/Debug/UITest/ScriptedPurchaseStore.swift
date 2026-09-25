#if DEBUG
import AppCore
import Foundation

/// UI 测试的 App Store（裁定 R-P6-17）：交易表按场景给定；购买即加一笔已验证交易（`.purchased`）；恢复购买在 `restoreUnlocks` 时加一笔
/// 已验证的解锁交易（`lockedExpired` 的恢复流程）。商品的显示名与价格是固定样例（`$8.99`），真价格只来自 App Store。不碰 StoreKit。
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

    func appTransactionSignedDate() async -> Date? {
        nil
    }

    func purchase(_ product: EntitlementProduct) async throws -> EntitlementPurchaseOutcome {
        append(product)
        return .purchased
    }

    func restore() async throws {
        if restoreUnlocks, !stored.contains(where: { $0.product == .unlock }) {
            append(.unlock)
        }
    }

    func products() async throws -> [EntitlementProductInfo] {
        [
            EntitlementProductInfo(product: .unlock, displayName: "Unlock DualVitals", displayPrice: "$8.99"),
            EntitlementProductInfo(product: .trial, displayName: "14-Day Free Trial", displayPrice: "Free"),
        ]
    }

    nonisolated func updates() -> AsyncStream<Void> {
        AsyncStream { _ in }
    }

    private func append(_ product: EntitlementProduct) {
        nextID += 1
        let at = now()
        stored.append(EntitlementTransaction(id: nextID, productID: product.rawValue, purchaseDate: at, isVerified: true, signedDate: at))
    }

    /// 一笔已验证交易（夹具用）。
    static func transaction(_ product: EntitlementProduct, id: UInt64, purchasedAt: Date) -> EntitlementTransaction {
        EntitlementTransaction(id: id, productID: product.rawValue, purchaseDate: purchasedAt, isVerified: true, signedDate: purchasedAt)
    }
}
#endif
