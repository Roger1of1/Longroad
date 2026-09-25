import AppCore
import Foundation
import os
import StoreKit

/// `PurchaseStoreProviding` 的生产实现（StoreKit 2；阶段 5 B 线计划第 1 节）。只做映射与调用，判定全在 AppCore 的 `EntitlementPolicy`：
///
/// - `transactions`：`Transaction.all`（本机缓存，含已撤销）逐个映射；`.unverified` 的**也映射**（`isVerified == false`），由状态机统一
///   忽略——「只有已验证的算数」只写在一处。
/// - `purchase`：`Product.purchase()`；已验证的交易 `finish()`，未验证的不 finish、报告 `.unverified`（不算数，R-P5-B4）。
/// - `updates`：`Transaction.updates`，已验证的 `finish()` 后交出一次（组合根在启动时开一次，`EntitlementService.listenForUpdates`）。
///   启动时先把 `Transaction.unfinished` 里已验证的 finish 掉（上次进程在 finish 之前被杀）。
///
/// 本地测试：DualVitals scheme 的运行动作挂着 `App/StoreKit/DualVitals.storekit`（`project.yml`），从 Xcode 运行即用本地商品，
/// 不需要 App Store Connect。
struct StoreKitPurchaseStore: PurchaseStoreProviding {
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "storekit")

    func transactions() async throws -> [EntitlementTransaction] {
        var mapped: [EntitlementTransaction] = []
        for await result in Transaction.all {
            mapped.append(Self.map(result))
        }
        return mapped
    }

    func appTransactionSignedDate() async -> Date? {
        do {
            let result = try await AppTransaction.shared
            guard case .verified = result else { return nil }
            return result.signedDate
        } catch {
            logger.notice("AppTransaction 拿不到：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    func purchase(_ product: EntitlementProduct) async throws -> EntitlementPurchaseOutcome {
        guard let storeProduct = try await Product.products(for: [product.rawValue]).first else {
            throw StoreKitPurchaseStoreError.productUnavailable(product.rawValue)
        }
        switch try await storeProduct.purchase() {
        case .success(.verified(let transaction)):
            await transaction.finish()
            return .purchased
        case .success(.unverified(_, let error)):
            logger.error("购买的交易验证不过，不算数：\(String(describing: error), privacy: .public)")
            return .unverified
        case .pending:
            return .pending
        case .userCancelled:
            return .cancelled
        @unknown default:
            return .cancelled
        }
    }

    func restore() async throws {
        try await AppStore.sync()
    }

    func products() async throws -> [EntitlementProductInfo] {
        let loaded = try await Product.products(for: EntitlementProduct.allCases.map(\.rawValue))
        return loaded.compactMap { product in
            EntitlementProduct(rawValue: product.id).map {
                EntitlementProductInfo(product: $0, displayName: product.displayName, displayPrice: product.displayPrice)
            }
        }
    }

    func updates() -> AsyncStream<Void> {
        let logger = self.logger
        return AsyncStream { continuation in
            let task = Task {
                for await result in Transaction.unfinished {
                    if case .verified(let transaction) = result {
                        await transaction.finish()
                    }
                }
                continuation.yield()
                for await result in Transaction.updates {
                    switch result {
                    case .verified(let transaction):
                        await transaction.finish()
                    case .unverified(let transaction, let error):
                        logger.error("更新流里的交易 \(transaction.id, privacy: .private(mask: .hash)) 验证不过：\(String(describing: error), privacy: .public)")
                    }
                    continuation.yield()
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private static func map(_ result: VerificationResult<Transaction>) -> EntitlementTransaction {
        let transaction: Transaction
        let verified: Bool
        switch result {
        case .verified(let value):
            transaction = value
            verified = true
        case .unverified(let value, _):
            transaction = value
            verified = false
        }
        return EntitlementTransaction(
            id: transaction.id, productID: transaction.productID, purchaseDate: transaction.purchaseDate,
            revocationDate: transaction.revocationDate,
            ownership: transaction.ownershipType == .familyShared ? .familyShared : .purchased,
            isVerified: verified, signedDate: transaction.signedDate
        )
    }
}
