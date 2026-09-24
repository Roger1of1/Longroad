import Foundation
@testable import AppCore

/// App Store 的假对象：交易表可改、可让读取失败或挂住；购买把交易加进表；更新流由测试手动推。
actor FakePurchaseStore: PurchaseStoreProviding {
    private(set) var stored: [EntitlementTransaction]
    private var failure: FakeFailure?
    private var loadDelay: Duration?
    private(set) var transactionReads = 0
    private(set) var restores = 0
    private var nextID: UInt64 = 100
    private let clock: TestClock
    private let stream: AsyncStream<Void>
    private let continuation: AsyncStream<Void>.Continuation
    var appSignedDate: Date?

    init(_ transactions: [EntitlementTransaction] = [], clock: TestClock) {
        stored = transactions
        self.clock = clock
        (stream, continuation) = AsyncStream<Void>.makeStream()
    }

    func setTransactions(_ transactions: [EntitlementTransaction]) { stored = transactions }
    func setFailure(_ failure: FakeFailure?) { self.failure = failure }
    func setLoadDelay(_ delay: Duration?) { loadDelay = delay }

    /// 模拟 `Transaction.updates` 来了一笔。
    nonisolated func pushUpdate() { continuation.yield() }
    nonisolated func finishUpdates() { continuation.finish() }

    func transactions() async throws -> [EntitlementTransaction] {
        transactionReads += 1
        if let loadDelay { try? await Task.sleep(for: loadDelay) }
        if let failure { throw failure }
        return stored
    }

    func appTransactionSignedDate() async -> Date? { appSignedDate }

    func purchase(_ product: EntitlementProduct) async throws -> EntitlementPurchaseOutcome {
        nextID += 1
        let at = clock.now
        stored.append(EntitlementTransaction(id: nextID, productID: product.rawValue, purchaseDate: at, isVerified: true, signedDate: at))
        return .purchased
    }

    func restore() async throws { restores += 1 }

    func products() async throws -> [EntitlementProductInfo] {
        [
            EntitlementProductInfo(product: .unlock, displayName: "Unlock DualVitals", displayPrice: "$8.99"),
            EntitlementProductInfo(product: .trial, displayName: "14-Day Free Trial", displayPrice: "Free"),
        ]
    }

    nonisolated func updates() -> AsyncStream<Void> { stream }
}
