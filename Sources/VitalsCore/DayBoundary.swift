import Foundation

/// 把 WHOOP 的 cycle / sleep / recovery 三类记录组装成生理日。
///
/// 周期模型见 `CycleSelection` 的文档注释（规格 4.3）：周期从主睡眠入睡开始，
/// recovery 属周期首那一觉，白天在睡醒之后、下次入睡之前。
public enum DayBoundary {

    /// 主睡眠入睡时刻与 `cycle.start` 之间允许的最大偏差，秒。
    ///
    /// 规格 4.3 / 阶段 2 计划 R-1-1 裁定值（规格未给数值）：WHOOP 文档只说周期由
    /// 「开始它的那次睡眠」定义，没有承诺两者的时间戳逐秒相等。30 分钟足以吸收
    /// WHOOP 事后修订入睡边界的常见幅度，又不会把前一晚的主睡眠（相距 ≥ 20 小时）
    /// 或当天的小睡错配进来。
    public static let onsetTolerance: TimeInterval = 1800

    /// 该周期的主睡眠。
    ///
    /// 1. 有 recovery 且它的 `sleepID` 在候选里：精确配对，这是 WHOOP 自己给的答案。
    /// 2. 否则（没有 recovery，或它指向的睡眠不在回看窗口里）：非小睡、且
    ///    |sleep.start − cycle.start| ≤ `onsetTolerance` 之中入睡时刻最接近的一条；
    ///    距离相同时按 `sleepID` 字典序取，保证结果与数组顺序无关。
    /// 3. 都没有返回 nil —— 调用方此时不应结算（规格 4.4 不插值）。
    ///
    /// 第 2 条不要求 `scoreState.hasScore`：主睡眠尚未打分时也要能认出来，
    /// 否则 PENDING 重试节奏（`RetrySchedule`）无从按 `mainSleep.end` 计算。
    public static func mainSleep(
        for cycle: CycleRecord, recovery: RecoveryRecord?, in sleeps: [SleepRecord]
    ) -> SleepRecord? {
        if let recovery, let paired = sleeps.first(where: { $0.sleepID == recovery.sleepID }) {
            return paired
        }
        return sleeps
            .filter { !$0.isNap && abs($0.start.timeIntervalSince(cycle.start)) <= onsetTolerance }
            .min { lhs, rhs in
                let lhsDistance = abs(lhs.start.timeIntervalSince(cycle.start))
                let rhsDistance = abs(rhs.start.timeIntervalSince(cycle.start))
                return (lhsDistance, lhs.sleepID.rawValue) < (rhsDistance, rhs.sleepID.rawValue)
            }
    }

    /// 本周期自己的白天：[主睡眠 end, cycle.end)。Apple 行为项（步数、站立、步速）在这里聚合。
    ///
    /// 周期未闭合时返回 nil —— 白天还没结束，不能聚合（规格 4.3）。
    /// 主睡眠结束不早于周期结束（数据异常）时也返回 nil，不构造空区间或倒置区间。
    public static func daytimeWindow(for cycle: CycleRecord, mainSleep: SleepRecord) -> Range<Date>? {
        guard let end = cycle.end, mainSleep.end < end else { return nil }
        return mainSleep.end..<end
    }

    /// 组装成按时间升序的生理日序列。进行中的周期与找不到主睡眠的周期被跳过。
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
                let recovery = recoveryByCycle[cycle.cycleID]
                guard let mainSleep = mainSleep(for: cycle, recovery: recovery, in: sleeps),
                      let window = daytimeWindow(for: cycle, mainSleep: mainSleep) else { return nil }
                return PhysiologicalDay(
                    cycleID: cycle.cycleID,
                    daytimeWindow: window,
                    morningRecovery: recovery,
                    timezoneOffset: cycle.timezoneOffset
                )
            }
    }
}
