import Foundation
@testable import AppCore

/// App Store 的假对象：交易表与订阅状态可改、可让读取失败或挂住；购买把交易加进表（the yearly plan's first purchase is its free
/// trial, as Apple gives it to an Account that never subscribed）；更新流由测试手动推。
actor FakePurchaseStore: PurchaseStoreProviding {
    private(set) var stored: [EntitlementTransaction]
    private(set) var renewals: [EntitlementRenewal] = []
    private var failure: FakeFailure?
    private var statusFailure: FakeFailure?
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
    func setRenewals(_ renewals: [EntitlementRenewal]) { self.renewals = renewals }
    func setFailure(_ failure: FakeFailure?) { self.failure = failure }
    func setStatusFailure(_ failure: FakeFailure?) { statusFailure = failure }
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

    func subscriptionStatuses() async throws -> [EntitlementRenewal] {
        if let statusFailure { throw statusFailure }
        return renewals
    }

    func appTransactionSignedDate() async -> Date? { appSignedDate }

    func purchase(_ product: EntitlementProduct) async throws -> EntitlementPurchaseOutcome {
        nextID += 1
        let at = clock.now
        let neverSubscribed = !stored.contains { $0.product?.isSubscription == true }
        let expires: Date? = switch product {
        case .yearly: at.addingTimeInterval(neverSubscribed ? EntitlementPolicyTests.trialLength : EntitlementPolicyTests.year)
        case .monthly: at.addingTimeInterval(EntitlementPolicyTests.month)
        case .lifetime: nil
        }
        stored.append(EntitlementTransaction(
            id: nextID, productID: product.rawValue, purchaseDate: at, isVerified: true, signedDate: at, expirationDate: expires,
            isIntroductoryOffer: product == .yearly && neverSubscribed
        ))
        return .purchased
    }

    func restore() async throws { restores += 1 }

    func products() async throws -> [EntitlementProductInfo] {
        [
            EntitlementProductInfo(product: .yearly, displayName: "Yearly", displayPrice: "$39.99", freeTrialDays: 14),
            EntitlementProductInfo(product: .monthly, displayName: "Monthly", displayPrice: "$7.99"),
            EntitlementProductInfo(product: .lifetime, displayName: "Lifetime", displayPrice: "$99.99"),
        ]
    }

    nonisolated func updates() -> AsyncStream<Void> { stream }
}
