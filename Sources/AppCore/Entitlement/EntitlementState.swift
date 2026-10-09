import Foundation

/// 一次性购买的权益状态（阶段 5 B 线计划第 1 节的表）。由 `EntitlementPolicy.evaluate` 从已验证交易与此刻算出，不持久化为真相
///（StoreKit 是唯一真相；App Group 里只有给组件看的缓存，R-P5-B8）。
public enum EntitlementState: Sendable, Equatable, Codable {
    /// 从没开始过试用、也没买：锁定（R-P5-B3——免费使用的唯一入口是显式开始试用）。
    case trialAvailable
    /// 试用中，到 `until`（不含）为止。
    case trialActive(until: Date)
    /// 试用窗口在 `endedAt` 结束：锁定。
    case trialExpired(endedAt: Date)
    /// 已解锁。
    case unlocked
    /// 没有访问，且有已验证的交易在 `at` 被撤销（退款、家庭共享移除）：锁定（R-P5-B4）。
    case revoked(at: Date)

    /// 流水线（WHOOP 拉取、结算、引擎、回填、场景刷新）是否放行：只有已解锁与试用中（R-P5-B3、B5）。
    public var admitsPipelines: Bool {
        switch self {
        case .unlocked, .trialActive: true
        case .trialAvailable, .trialExpired, .revoked: false
        }
    }

    /// 呈现锁（组件、app 屏、通知、新的专注会话）：与流水线同一判据。
    public var isLocked: Bool { !admitsPipelines }

    /// 这一段锁定从何时起（能从状态里读出来的：试用结束、撤销）；其余锁定状态为 nil，调用方用第一次观察到的时刻。
    public var lockStart: Date? {
        switch self {
        case .trialExpired(let endedAt): endedAt
        case .revoked(let at): at
        case .trialAvailable, .trialActive, .unlocked: nil
        }
    }
}
