import Foundation

/// 把 WHOOP 的 cycle / sleep / recovery 三类记录组装成生理日。
public enum DayBoundary {

    /// 行为项的聚合窗口：周期开始 到 该周期内第一次主睡眠的入睡时刻。
    ///
    /// 返回 nil 表示该周期还没有对应的主睡眠（用户仍醒着，或数据尚未同步），
    /// 此时不应结算 —— 规格 4.4 要求缺失不插值。
    public static func behaviorWindow(for cycle: CycleRecord, sleeps: [SleepRecord]) -> Range<Date>? {
        let onset = sleeps
            .filter { $0.countsTowardNightlyTotal && $0.start > cycle.start }
            .min { $0.start < $1.start }?
            .start
        guard let onset, onset > cycle.start else { return nil }
        return cycle.start..<onset
    }

    /// 组装成按时间升序的生理日序列。没有完整行为窗口的周期被跳过。
    public static func assemble(
        cycles: [CycleRecord],
        sleeps: [SleepRecord],
        recoveries: [RecoveryRecord]
    ) -> [PhysiologicalDay] {
        let recoveryByCycle = Dictionary(
            recoveries.map { ($0.cycleID, $0) },
            uniquingKeysWith: { lhs, rhs in lhs.updatedAt >= rhs.updatedAt ? lhs : rhs }
        )
        return cycles
            .sorted { $0.start < $1.start }
            .compactMap { cycle in
                guard let window = behaviorWindow(for: cycle, sleeps: sleeps) else { return nil }
                return PhysiologicalDay(
                    cycleID: cycle.cycleID,
                    behaviorWindow: window,
                    morningRecovery: recoveryByCycle[cycle.cycleID],
                    timezoneOffset: cycle.timezoneOffset
                )
            }
    }
}
