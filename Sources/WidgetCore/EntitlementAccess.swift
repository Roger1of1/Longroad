import Foundation

/// 主 app 最近一次判定的权益在组件进程里的读法（阶段 5 B 线，裁定 R-P5-B6）。
///
/// 主 app 的 `AppCore.EntitlementAccessCache` 整份 JSON 存在 App Group 的 `defaultsKey`；组件不链接 AppCore，这里只解其中三个键
///（`access`、`expiresAt`、`renews`）。两边是同一份 JSON，由 WidgetCoreTests 用真的 `EntitlementAccessCache` 核对。
///
/// 没存过（这一版之前装的、主 app 还没判定过）或解不开 → nil，组件按没锁画（主 app 下一次判定就写上；锁定是 app 侧流水线的事，
/// 组件只负责不在锁定后继续显示数据）。
///
/// Subscriptions (three tiers, 20 November 2026): a plan that does not renew (auto-renew off, or a billing grace period) is
/// `.until(endsAt:)`, and the widget locks itself at that moment without waiting for the app. A plan that renews is drawn as
/// `.unlocked`: it almost always renews, the widget cannot see the renewal, and the app rewrites the cache the next time it runs
/// (foreground or background), locking the widget then if the plan lapsed.
public enum EntitlementAccess: Sendable, Equatable {
    /// For good (the lifetime purchase), or a subscription that renews.
    case unlocked
    /// Access to `endsAt` (a subscription that does not renew): 组件的时间线在那一刻自己换成锁定条目（不等主 app 运行）。
    case until(endsAt: Date)
    case locked

    /// 与 `AppCore.AppCoreConstants.Entitlement.accessDefaultsKey` 相同（WidgetCoreTests 核对）。
    public static let defaultsKey = "entitlement.access"

    private struct Stored: Decodable {
        let access: String?
        let expiresAt: Double?
        let renews: Bool?
    }

    public static func load(from defaults: UserDefaults) -> EntitlementAccess? {
        guard let data = defaults.data(forKey: defaultsKey),
              let stored = try? JSONDecoder().decode(Stored.self, from: data) else {
            return nil
        }
        switch stored.access {
        case "unlocked":
            return .unlocked
        case "locked":
            return .locked
        case "subscribed":
            if stored.renews == true { return .unlocked }
            return stored.expiresAt.map { .until(endsAt: Date(timeIntervalSince1970: $0)) } ?? .locked
        default:
            return nil
        }
    }

    /// What the widget draws by: the app's cached judgement (`load`, read through `cached`) in a build with the purchase; `.unlocked`
    /// in the purchase-free build (the Beta and Internal configurations, decision of 27 October 2026) without reading the cache. The
    /// app in that build writes none, and a cache an earlier install left behind (locked, or a plan that has since ended) says nothing
    /// about this one. `purchasesAvailable` is the widget's compile-time variant (read in the widget target, `WidgetStoreAccess`).
    public static func current(purchasesAvailable: Bool, cached: () -> EntitlementAccess?) -> EntitlementAccess? {
        purchasesAvailable ? cached() : .unlocked
    }

    /// 此刻是否锁定。
    public func isLocked(at now: Date) -> Bool {
        switch self {
        case .unlocked: false
        case .until(let endsAt): now >= endsAt
        case .locked: true
        }
    }
}
