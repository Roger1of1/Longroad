import AppCore
import Foundation

/// 一次性购买的权益（阶段 5 B 线）：付费墙、锁定叠层、设置购买节读写它（阶段 6 第 7.1 节）。
@MainActor
public protocol EntitlementPort: AnyObject {
    /// 本进程最近一次判定；nil = 还没判定（冷启动 ≤ 5 s，裁定 R-P6-23）。
    var entitlement: EntitlementState? { get }
    /// App Group 访问缓存在此刻的判读（未判定时预判用）；没有缓存为 nil。
    func cachedEntitlement() -> EntitlementState?
    /// 付费墙上的商品（显示名与本地化价格只来自 App Store）。
    func entitlementProducts() async throws -> [EntitlementProductInfo]
    func purchase(_ product: EntitlementProduct) async throws -> EntitlementPurchaseOutcome
    func restorePurchases() async throws
}
