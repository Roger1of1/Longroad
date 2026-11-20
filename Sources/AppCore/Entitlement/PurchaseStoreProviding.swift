import Foundation

/// App Store 的抽象（阶段 5 B 线）：生产实现是 app target 的 `StoreKitPurchaseStore`（StoreKit 2），AppCore 不 import StoreKit，
/// 测试注入假对象。适配器只做映射与调用，判定全在 `EntitlementPolicy`。
public protocol PurchaseStoreProviding: Sendable {
    /// `Transaction.all` 的全部交易（含已撤销、含未验证，`EntitlementTransaction.isVerified` 标明），本机缓存、不弹登录。
    func transactions() async throws -> [EntitlementTransaction]
    /// The subscription group's statuses (`Product.SubscriptionInfo.status(for:)`: renewal state, billing grace period, auto-renew),
    /// unverified ones included and marked; empty when the person never subscribed. A failure keeps the statuses read before.
    func subscriptionStatuses() async throws -> [EntitlementRenewal]
    /// `AppTransaction.shared` 的签名时刻（已验证才有；拿不到为 nil）。回拨时钟的下限之一（R-P5-B2）。
    func appTransactionSignedDate() async -> Date?
    /// 购买一件商品（弹 App Store 的确认页；for the yearly plan Apple's sheet shows the free trial to an eligible Apple Account）。
    /// 已验证的交易由适配器 `finish()`。
    func purchase(_ product: EntitlementProduct) async throws -> EntitlementPurchaseOutcome
    /// 恢复购买（`AppStore.sync()`，可能弹 Apple ID 登录）。
    func restore() async throws
    /// The three products' display names, localized prices and the yearly plan's free trial when this Apple Account is eligible
    /// (the paywall's).
    func products() async throws -> [EntitlementProductInfo]
    /// `Transaction.updates`：每来一笔（续订、退款、在别的设备上买的、Ask to Buy 批准）交出一次；适配器先 `finish()`
    /// 已验证的交易。流只在进程里开一次（`EntitlementService.listenForUpdates()`，组合根在启动时调）。
    func updates() -> AsyncStream<Void>
}
