import AppCore
import AppPresentation
import Foundation
import Observation

extension EntitlementState {
    /// The yearly plan's two-week free trial ending at `end` (a test shorthand; three tiers, 20 November 2026).
    static func trialUntil(_ end: Date, willRenew: Bool? = nil) -> EntitlementState {
        .subscribed(EntitlementSubscription(
            product: .yearly, periodStart: end.addingTimeInterval(-14 * 86_400), expiresAt: end, isTrial: true, willRenew: willRenew
        ))
    }
}

/// 假权益端口：状态可改，商品、购买、恢复的结果可编排；购买 / 恢复之后可由 `onPurchase` / `onRestore` 改权益（模拟转换回调）。
@Observable @MainActor
final class FakeEntitlementPort: EntitlementPort {
    var entitlement: EntitlementState?
    var cached: EntitlementState?
    var productsResult: Result<[EntitlementProductInfo], any Error> = .failure(FakePortError.unscripted)
    var purchaseResult: Result<EntitlementPurchaseOutcome, any Error> = .failure(FakePortError.unscripted)
    var restoreResult: Result<Void, any Error> = .success(())
    @ObservationIgnored var onPurchase: ((EntitlementProduct) -> Void)?
    @ObservationIgnored var onRestore: (() -> Void)?
    /// 为真时购买与恢复记下调用后挂起，直到 `resumeHeldCalls()`（Task 4：测「进行中再点不再调用端口」）。缺省 false，行为同前。
    @ObservationIgnored var holdsCalls = false
    @ObservationIgnored private var heldCalls: [CheckedContinuation<Void, Never>] = []
    private(set) var calls: [String] = []

    init(entitlement: EntitlementState? = nil) {
        self.entitlement = entitlement
    }

    /// 放行挂起的购买 / 恢复（`holdsCalls`）。
    func resumeHeldCalls() {
        let held = heldCalls
        heldCalls = []
        for call in held {
            call.resume()
        }
    }

    private func holdIfNeeded() async {
        guard holdsCalls else { return }
        await withCheckedContinuation { heldCalls.append($0) }
    }

    func cachedEntitlement() -> EntitlementState? {
        calls.append("cachedEntitlement")
        return cached
    }

    func entitlementProducts() async throws -> [EntitlementProductInfo] {
        calls.append("entitlementProducts")
        return try productsResult.get()
    }

    func purchase(_ product: EntitlementProduct) async throws -> EntitlementPurchaseOutcome {
        calls.append("purchase(\(product.rawValue))")
        await holdIfNeeded()
        let outcome = try purchaseResult.get()
        onPurchase?(product)
        return outcome
    }

    func restorePurchases() async throws {
        calls.append("restorePurchases")
        await holdIfNeeded()
        try restoreResult.get()
        onRestore?()
    }
}
