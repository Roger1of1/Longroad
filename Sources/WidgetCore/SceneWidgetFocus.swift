import FocusSession
import Foundation
import Storage

/// 组件看到的进行中会话：只要种类、开始与兜底时刻——按钮显示「开始」还是「结束」就靠它（规格 10.5「组件按钮在会话中变为结束」）。
///
/// 来自 `ReadOnlyVitalsStore.activeFocusSession()`（`end == nil` 的最新一行）。会话行是按钮状态的真相，不看快照的姿态时刻表：
/// 会话开始时快照可能写不成（锁屏读不到 HealthKit），行却一定在——按快照判会让按钮停在「开始」，本人再也结束不了。
/// 过了兜底时刻而 app 还没醒来收尾的会话，组件在兜底时刻就把按钮换回「开始」（app 下次开会话前会先把它收尾）。
public struct SceneWidgetFocus: Sendable, Equatable {
    public let kind: FocusKind
    public let start: Date

    public init(kind: FocusKind, start: Date) {
        self.kind = kind
        self.start = start
    }

    /// 行 → 会话；已结束或种类解不开的行给 nil（按没有会话处理）。
    public init?(_ row: FocusSessionSnapshot) {
        guard row.end == nil, let kind = FocusKind(rawValue: row.kind) else { return nil }
        self.init(kind: kind, start: row.start)
    }

    /// 兜底时刻：读书 3 h、运动 4 h（`FocusKind.timeout`）。
    public var timeoutDate: Date {
        start.addingTimeInterval(kind.timeout)
    }

    /// `date` 时会话是否还在：开始之后、兜底之前（左闭右开）。
    public func isActive(at date: Date) -> Bool {
        date >= start && date < timeoutDate
    }
}
