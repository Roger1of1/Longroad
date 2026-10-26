import Foundation

/// 美区 App Store 的两件非消耗型商品（阶段 5 B 线计划第 1、5 节）。
///
/// - `unlock`：$12.99 一次性全功能解锁。
/// - `trial`：$0 的「14-day Trial」（display name per guideline 3.1.1, "XX-day Trial."; Roger, 23 October 2026）——App Store 审核指南 3.1.1 允许非订阅 app 用一件 0 元的非消耗型商品提供限时免费试用；
///   试用窗口从第一次已验证的购买起 14 天（`AppCoreConstants.Entitlement.trialLength`），到期不自动扣费。
///
/// 商品号与 App Store Connect、`App/StoreKit/Longroad.storekit` 三处必须逐字相同（`EntitlementPolicyTests` 钉住字面量）。
public enum EntitlementProduct: String, Sendable, CaseIterable, Codable {
    case unlock = "com.longroad.app.unlock"
    case trial = "com.longroad.app.trial14"
}
