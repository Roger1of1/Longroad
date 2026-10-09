import Foundation
import VitalsCore

/// App Group 里最近一次判定的权益（`AppCoreConstants.Entitlement.accessDefaultsKey`，`CanonicalJSON`）：组件据它画锁定（R-P5-B6），
/// 主 app 冷启动时 StoreKit 还没答复就先按它判（R-P5-B8）。**不是真相**：每次判定都覆盖；不进加密备份（重算得出来）。
///
/// 组件不链接 AppCore，只解其中两个键（`access`、`trialEndsAt`，见 `WidgetCore.EntitlementAccess`）；两边是同一份 JSON，
/// 由 WidgetCoreTests 用真的 `EntitlementAccessCache` 核对。
public struct EntitlementAccessCache: Sendable, Equatable, Codable {
    /// 组件只看这三种。
    public enum Access: String, Sendable, Equatable, Codable {
        case unlocked
        /// 试用中：组件在 `trialEndsAt` 那一刻自己换成锁定（不等主 app 运行）。
        case trial
        case locked
    }

    public let access: Access
    /// 试用结束时刻（`timeIntervalSince1970`，秒）；只有 `access == .trial` 时有。存成数字，组件不用关心日期解码策略。
    public let trialEndsAt: Double?
    /// 完整状态（主 app 冷启动的提示用）。
    public let state: EntitlementState
    public let recordedAt: Date

    public init(state: EntitlementState, recordedAt: Date) {
        self.state = state
        self.recordedAt = recordedAt
        switch state {
        case .unlocked:
            access = .unlocked
            trialEndsAt = nil
        case .trialActive(let until):
            access = .trial
            trialEndsAt = until.timeIntervalSince1970
        case .trialAvailable, .trialExpired, .revoked:
            access = .locked
            trialEndsAt = nil
        }
    }

    /// 读回；没存过或解不开为 nil。
    public static func load(from defaults: SharedDefaults) -> EntitlementAccessCache? {
        guard let data = defaults.data(forKey: AppCoreConstants.Entitlement.accessDefaultsKey) else { return nil }
        return try? CanonicalJSON.decode(EntitlementAccessCache.self, from: data)
    }

    public func save(to defaults: SharedDefaults) throws {
        defaults.set(try CanonicalJSON.encode(self), forKey: AppCoreConstants.Entitlement.accessDefaultsKey)
    }

    /// 缓存按此刻读出的状态：试用中而已过结束时刻的，读作试用已结束。
    public func state(at now: Date) -> EntitlementState {
        if case .trialActive(let until) = state, now >= until {
            return .trialExpired(endedAt: until)
        }
        return state
    }
}
