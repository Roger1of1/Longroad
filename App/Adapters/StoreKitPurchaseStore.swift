import AppCore
import Foundation
import os
import StoreKit

/// `PurchaseStoreProviding` 的生产实现（StoreKit 2；阶段 5 B 线计划第 1 节; three tiers since 20 November 2026）。只做映射与调用，判定全在
/// AppCore 的 `EntitlementPolicy`：
///
/// - `transactions`：`Transaction.all`（本机缓存，含已撤销、含每一个订阅期）逐个映射；`.unverified` 的**也映射**（`isVerified == false`），
///   由状态机统一忽略——「只有已验证的算数」只写在一处。A period's end is `expirationDate`; the free trial is the introductory offer
///   (`Transaction.offer?.type == .introductory`; Longroad's only introductory offer is the yearly plan's two free weeks).
/// - `subscriptionStatuses`: `Product.SubscriptionInfo.status(for:)` for each subscription group the transactions name (one,
///   "Longroad"): the renewal state, Apple's billing grace period and auto-renew. Nothing to read before the first subscription.
/// - `purchase`：`Product.purchase()`；已验证的交易 `finish()`，未验证的不 finish、报告 `.unverified`（不算数，R-P5-B4）。For the yearly
///   plan Apple's sheet shows the free trial to an eligible Apple Account and says what it renews into.
/// - `products`: the three products with their localized price, the price as a number (`priceFormatStyle`), and the yearly plan's
///   free trial when `isEligibleForIntroOffer` says this Apple Account may have it.
/// - `updates`：`Transaction.updates`（renewals, refunds, purchases on another device, Ask to Buy approvals），已验证的 `finish()`
///   后交出一次（组合根在启动时开一次，`EntitlementService.listenForUpdates`）。启动时先把 `Transaction.unfinished` 里已验证的 finish 掉
///   （上次进程在 finish 之前被杀）。A change of auto-renew in the system's settings is read when the app comes back to the
///   foreground (the composition root refreshes the entitlement then).
///
/// 本地测试：Longroad scheme 的运行动作挂着 `App/StoreKit/Longroad.storekit`（`project.yml`），从 Xcode 运行即用本地商品，
/// 不需要 App Store Connect。
struct StoreKitPurchaseStore: PurchaseStoreProviding {
    private let logger = Logger(subsystem: "com.longroad.app", category: "storekit")

    func transactions() async throws -> [EntitlementTransaction] {
        var mapped: [EntitlementTransaction] = []
        for await result in Transaction.all {
            mapped.append(Self.map(result))
        }
        return mapped
    }

    func subscriptionStatuses() async throws -> [EntitlementRenewal] {
        var groups: Set<String> = []
        for await result in Transaction.all {
            if let group = result.unsafePayloadValue.subscriptionGroupID {
                groups.insert(group)
            }
        }
        var renewals: [EntitlementRenewal] = []
        for group in groups.sorted() {
            let statuses: [Product.SubscriptionInfo.Status] = try await Product.SubscriptionInfo.status(for: group)
            renewals.append(contentsOf: statuses.map(Self.mapStatus))
        }
        return renewals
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
        let loaded: [Product] = try await Product.products(for: EntitlementProduct.allCases.map(\.rawValue))
        var infos: [EntitlementProductInfo] = []
        for product in loaded {
            guard let known = EntitlementProduct(rawValue: product.id) else { continue }
            let style: Decimal.FormatStyle.Currency = product.priceFormatStyle
            let price = EntitlementPrice(amount: product.price, currencyCode: style.currencyCode, locale: style.locale)
            let trialDays: Int? = await Self.eligibleFreeTrialDays(product)
            infos.append(EntitlementProductInfo(
                product: known, displayName: product.displayName, displayPrice: product.displayPrice, price: price, freeTrialDays: trialDays
            ))
        }
        return infos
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

    // MARK: - Mapping

    /// The introductory free trial's length in days, when the product has one and this Apple Account is eligible for it.
    private static func eligibleFreeTrialDays(_ product: Product) async -> Int? {
        guard let subscription = product.subscription, let offer = subscription.introductoryOffer, offer.paymentMode == .freeTrial else {
            return nil
        }
        guard await subscription.isEligibleForIntroOffer else { return nil }
        let days: Int = days(in: offer.period) * max(1, offer.periodCount)
        return days > 0 ? days : nil
    }

    /// A subscription period in days (a week is 7; a month and a year, which Longroad's trial does not use, are 30 and 365).
    private static func days(in period: Product.SubscriptionPeriod) -> Int {
        switch period.unit {
        case .day: period.value
        case .week: period.value * 7
        case .month: period.value * 30
        case .year: period.value * 365
        @unknown default: 0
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
            isVerified: verified, signedDate: transaction.signedDate,
            expirationDate: transaction.expirationDate,
            isIntroductoryOffer: transaction.offer?.type == .introductory,
            isUpgraded: transaction.isUpgraded
        )
    }

    private static func mapStatus(_ status: Product.SubscriptionInfo.Status) -> EntitlementRenewal {
        let transaction: Transaction = status.transaction.unsafePayloadValue
        let renewal: Product.SubscriptionInfo.RenewalInfo = status.renewalInfo.unsafePayloadValue
        let verified: Bool
        switch (status.transaction, status.renewalInfo) {
        case (.verified, .verified): verified = true
        default: verified = false
        }
        return EntitlementRenewal(
            productID: renewal.currentProductID, state: renewalState(status.state), willAutoRenew: renewal.willAutoRenew,
            gracePeriodEndsAt: renewal.gracePeriodExpirationDate,
            ownership: transaction.ownershipType == .familyShared ? .familyShared : .purchased,
            isVerified: verified, signedDate: renewal.signedDate
        )
    }

    private static func renewalState(_ state: Product.SubscriptionInfo.RenewalState) -> EntitlementRenewal.State {
        switch state {
        case .subscribed: .subscribed
        case .expired: .expired
        case .inBillingRetryPeriod: .inBillingRetryPeriod
        case .inGracePeriod: .inGracePeriod
        case .revoked: .revoked
        default: .unknown
        }
    }
}
