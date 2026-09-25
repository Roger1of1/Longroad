import AppCore
import AppPresentation
import Foundation
import Observation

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
    private(set) var calls: [String] = []

    init(entitlement: EntitlementState? = nil) {
        self.entitlement = entitlement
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
        let outcome = try purchaseResult.get()
        onPurchase?(product)
        return outcome
    }

    func restorePurchases() async throws {
        calls.append("restorePurchases")
        try restoreResult.get()
        onRestore?()
    }
}
