import Foundation

/// 一条已投放动作的采纳窗口：窗口关闭之后才判采纳（阶段 4b 计划 Task 15 规则 A「窗口关闭」列）。由 `AdoptionJudge.window` 给出。
public enum AdoptionWindow: Sendable, Equatable {
    /// 到这一刻起可判：A = 决定当地日 20:00 + 2 h，D = 决定当地日 24:00 + 2 h，W = 送达 + 7 天。
    case closesAt(Date)
    /// 决定周期的下一夜（周期 t + 1 的主睡眠，即决定日当晚那一夜）有了记录才可判：B、C。
    /// 周期 t + 1 已结算却没有主睡眠 → 判 `unassessable`（不等更晚的夜，那已不是「今晚」）。
    case nextMainSleep
}
