import AppCore
import AppPresentation
import Foundation

/// 阶段 6 第 7.1 节：组合根遵守 `EntitlementPort`。只转发，不含判定（`entitlementProducts` / `purchase` / `restorePurchases` 在
/// `AppEnvironment+Entitlement.swift`）。
extension AppEnvironment: EntitlementPort {

    /// App Group 访问缓存在此刻的判读（权益未判定时场景按它预判，裁定 R-P6-23）；没有缓存为 nil。The purchase-free build answers
    /// `.unlocked` without reading the cache: a cache an earlier install left there says nothing about this build.
    func cachedEntitlement() -> EntitlementState? {
        guard purchasesAvailable else { return .unlocked }
        return EntitlementAccessCache.load(from: defaults)?.state(at: now())
    }
}
