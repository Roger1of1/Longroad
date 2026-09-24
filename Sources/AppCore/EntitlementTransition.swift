import Foundation

/// 权益状态的一次变化（`EntitlementService` 交给组合根的转换回调）。组合根据 `from` / `to` 的放行与否做副作用
///（锁定：撤未发出的通知、取消 BG、reload 组件；放行：按 `lockedSince` 决定要不要重开回填，重新提交 BG，走一次触发 2）。
public struct EntitlementTransition: Sendable, Equatable {
    /// 上一次报告的状态；nil = 本进程第一次判定。
    public let from: EntitlementState?
    public let to: EntitlementState
    /// 从锁定转为放行时：这一段锁定从何时起（持久化在 App Group，跨进程）；其余转换为 nil。
    public let lockedSince: Date?
    /// 判定时刻（注入的时钟）。
    public let at: Date

    public init(from: EntitlementState?, to: EntitlementState, lockedSince: Date?, at: Date) {
        self.from = from
        self.to = to
        self.lockedSince = lockedSince
        self.at = at
    }

    /// 从锁定（或本进程第一次判定）变为放行。
    public var becameAdmitted: Bool {
        to.admitsPipelines && !(from?.admitsPipelines ?? false)
    }

    /// 从放行（或本进程第一次判定）变为锁定。
    public var becameLocked: Bool {
        !to.admitsPipelines && (from?.admitsPipelines ?? true)
    }

    /// 放行时要不要重开首次回填（R-P5-B7）：锁定至少 `AppCoreConstants.Entitlement.rearmAfterLock`。
    public var requiresCatchUpBackfill: Bool {
        guard becameAdmitted, let lockedSince else { return false }
        return at.timeIntervalSince(lockedSince) >= AppCoreConstants.Entitlement.rearmAfterLock
    }
}
