import FocusSession
import Foundation

/// A 的投放进度（规格 8.2 载体表「每个走动段 5 或 10 分钟，当日走动段累计 ≥ N 即投放完成」；阶段 4b 计划规则 E）。
///
/// 只读 `FocusSessionState`：动作引擎不产生、不修改任何 `Rhythm`（走动段的长短归实验随机化，规格 9.2）。
/// 无会话的日子 A 只有字幕这一个载体（规格 8.2），进度为 0。
public enum WalkProgress {

    /// 当地日 `day` 内、读书会话里已开始的走动段分钟：每段截到 min(段尾, 会话 end, now)（`FocusSessionMachine.completedSegments`），
    /// 再与 `day` 取交（跨午夜的会话按当地日切）。运动会话不算。
    public static func walkedMinutes(sessions: [FocusSessionState], day: DateInterval, now: Date) -> Double {
        var seconds: TimeInterval = 0
        for session in sessions where session.kind == .reading {
            for segment in FocusSessionMachine.completedSegments(session, until: now) where segment.kind == .walking {
                let overlap = min(segment.end, day.end).timeIntervalSince(max(segment.start, day.start))
                if overlap > 0 { seconds += overlap }
            }
        }
        return seconds / ActionConstants.secondsPerMinute
    }

    /// 给 UI 画形状用（不出数字，规格 10.6「进度一律用形状」）：min(1, walked / N)；非 A 决定为 nil。
    public static func fraction(decision: DailyActionDecision, walkedMinutes: Double) -> Double? {
        guard decision.action == .walk, let minutes = decision.parameters.walkMinutes, minutes > 0 else { return nil }
        guard walkedMinutes.isFinite else { return 0 }
        return min(1, max(0, walkedMinutes / Double(minutes)))
    }
}
