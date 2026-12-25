import FocusSession
import Foundation

/// 读段里「· then walk N min」的 N（Field Notebook 会话条目；D-UI-10 第 23 条：A2 只禁计时的数字，接下来走几分钟是计划、不是计时）。
/// 纯函数，只 import 纯包（例外 E10：云端的探测包里编、跑它的测试）；`FocusPanelState.nextWalkMinutes` 由它填。
///
/// 读书会话此刻在读段里、预排段表里紧接着的是走动段 → 那一段的分钟数（预排段是整分钟；被三小时兜底截短的末段按截短后的长度，
/// 四舍五入、至少 1）。读段后面没有走动段（末段读段被兜底截断）、此刻在走动段、运动会话、已结束或过了兜底 → nil（不写这半句）。
public enum NextWalk {

    public static func minutes(in session: FocusSessionState, at date: Date) -> Int? {
        guard session.kind == .reading, case .reading(_, let index) = FocusSessionMachine.phase(of: session, at: date) else { return nil }
        let nextIndex = index + 1
        guard nextIndex < session.plannedSegments.count else { return nil }
        let next = session.plannedSegments[nextIndex]
        guard next.kind == .walking else { return nil }
        let minutes = next.minutes
        guard minutes.isFinite, minutes > 0 else { return nil }
        return max(1, Int(minutes.rounded()))
    }

    /// Whether the session goes back to focusing after the walk of `date` ("Then back to it"). Not after the last walk before the
    /// three-hour limit: the session ends with it, as on every ordinary day's 40 and 5 minutes, which fill the limit with four pairs.
    /// False off a walk.
    public static func returnsToFocus(in session: FocusSessionState, at date: Date) -> Bool {
        guard session.kind == .reading, case .walking(_, let index) = FocusSessionMachine.phase(of: session, at: date) else { return false }
        return session.plannedSegments.dropFirst(index + 1).first?.kind == .reading
    }
}
