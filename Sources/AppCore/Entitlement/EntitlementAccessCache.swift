import Foundation
import VitalsCore

/// App Group 里最近一次判定的权益（`AppCoreConstants.Entitlement.accessDefaultsKey`，`CanonicalJSON`）：组件据它画锁定（R-P5-B6），
/// 主 app 冷启动时 StoreKit 还没答复就先按它判（R-P5-B8）。**不是真相**：每次判定都覆盖；不进加密备份（重算得出来）。
///
/// 组件不链接 AppCore，只解其中三个键（`access`、`expiresAt`、`renews`，见 `WidgetCore.EntitlementAccess`）；两边是同一份 JSON，
/// 由 WidgetCoreTests 用真的 `EntitlementAccessCache` 核对。
///
/// Subscriptions (20 November 2026): a subscription carries the end of its access (`expiresAt`, the period's end or the billing
/// grace period's) and whether it renews (`renews`: auto-renew on and no billing problem). The widget locks itself at `expiresAt`
/// only when the plan does not renew; a renewing plan stays drawn until the app, the next time it runs (foreground or background),
/// reads the renewal or the lapse from StoreKit and rewrites this cache.
public struct EntitlementAccessCache: Sendable, Equatable, Codable {
    /// 组件只看这三种。
    public enum Access: String, Sendable, Equatable, Codable {
        /// For good (the lifetime purchase).
        case unlocked
        /// A subscription, to `expiresAt`.
        case subscribed
        case locked
    }

    public let access: Access
    /// When access ends unless something renews it (`timeIntervalSince1970`, seconds); only with `access == .subscribed`. A number,
    /// so the widget needs no date decoding strategy.
    public let expiresAt: Double?
    /// The subscription renews at `expiresAt` (auto-renew on, not in a billing grace period); only with `access == .subscribed`.
    public let renews: Bool?
    /// 完整状态（主 app 冷启动的提示用）。
    public let state: EntitlementState
    public let recordedAt: Date

    public init(state: EntitlementState, recordedAt: Date) {
        self.state = state
        self.recordedAt = recordedAt
        switch state {
        case .unlocked:
            access = .unlocked
            expiresAt = nil
            renews = nil
        case .subscribed(let subscription):
            access = .subscribed
            expiresAt = subscription.accessEndsAt.timeIntervalSince1970
            renews = subscription.willRenew == true && !subscription.inGracePeriod
        case .neverSubscribed, .expired, .revoked:
            access = .locked
            expiresAt = nil
            renews = nil
        }
    }

    /// 读回；没存过或解不开为 nil（a cache written before the three tiers no longer decodes, and counts as none).
    public static func load(from defaults: SharedDefaults) -> EntitlementAccessCache? {
        guard let data = defaults.data(forKey: AppCoreConstants.Entitlement.accessDefaultsKey) else { return nil }
        return try? CanonicalJSON.decode(EntitlementAccessCache.self, from: data)
    }

    public func save(to defaults: SharedDefaults) throws {
        defaults.set(try CanonicalJSON.encode(self), forKey: AppCoreConstants.Entitlement.accessDefaultsKey)
    }

    /// 缓存按此刻读出的状态：a subscription whose access has ended reads as expired, renewing or not. The app reads the cache only
    /// while StoreKit has not answered (fail-closed, as with no cache at all); the first answer corrects it.
    public func state(at now: Date) -> EntitlementState {
        if case .subscribed(let subscription) = state, now >= subscription.accessEndsAt {
            return .expired(endedAt: subscription.accessEndsAt, wasTrial: subscription.isTrial)
        }
        return state
    }
}
