import Foundation

/// WHOOP 的 cycle / sleep / recovery 三类记录之间的日边界：周期的主睡眠与它自己的白天窗口。
///
/// 周期模型见 `CycleSelection` 的文档注释（规格 4.3）：周期从主睡眠入睡开始，
/// recovery 属周期首那一觉，白天在睡醒之后、下次入睡之前（最长 18 小时，见 `maximumDaytimeLength`）。所有「一天」以 `cycle_id` 为键，不用日历日；
/// 「今晨的状态」与「今天的行为」属于同一个周期，「昨天的行为」是上一个周期的白天。
public enum DayBoundary {

    /// 主睡眠入睡时刻与 `cycle.start` 之间允许的最大偏差，秒。
    ///
    /// 规格 4.3 / 阶段 2 计划 R-1-1 裁定值（规格未给数值）：WHOOP 文档只说周期由
    /// 「开始它的那次睡眠」定义，没有承诺两者的时间戳逐秒相等。30 分钟足以吸收
    /// WHOOP 事后修订入睡边界的常见幅度，又不会把前一晚的主睡眠（相距 ≥ 20 小时）
    /// 或当天的小睡错配进来。
    public static let onsetTolerance: TimeInterval = 1800

    /// 白天窗的上限：起床后 18 小时（2026-09-24 裁定，控制者采纳回放报告 4.4 的「一行的白天字段只代表一个清醒日」）。
    ///
    /// 为什么要上限：WHOOP 没记录到的夜不开新周期，前一周期一直延到下一次记录到的入睡（实机第 0 项待核的假设，
    /// `docs/field-validation.md`），[主睡眠 end, cycle.end) 于是跨两三个白天，步数、站立按窗累加进一行（翻倍），
    /// 流进 DLM 的步数特征、行为层、微生命与年龄。
    ///
    /// 为什么是 18 h（固定时长，不用「当地次日某时刻」）：
    /// - **下限**——正常的一天不能截：清醒时长 = 24 h − 睡眠时长。成年人夜间睡眠绝大多数在 6–9 h，清醒 15–18 h；
    ///   睡不足 6 h 的夜只截掉起床 18 h 之后的深夜尾巴（01:00 以后的步数很少），`heartSampleCount` 的「≥ 120 桶 = 10 h」佩戴门槛照样够得着。
    /// - **上限**——不能跨进下一个清醒日：没戴 WHOOP 的那一夜人照样睡了，下一次起床在起床后约 24 h − 睡眠时长；
    ///   周末晚起、周一早起（社会时差 2–4 h）时可早到起床后约 20 h。18 h 留出 ≥ 2 h 余量，也在「清醒 ≤ 18 h」与「下一次起床 ≥ 20 h」之间。
    /// - 固定时长与时区无关：出行跨时区时「当地次日 04:00」会随偏移跳动，早班起床（03:30）的人还会被截在当天清晨。
    /// 截掉的那几天不归任何行（占位行不承接，理由见 `FeatureRowBuilder`）：缺失不插值（规格 4.4）。
    public static let maximumDaytimeLength: TimeInterval = 18 * 3600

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

    /// 本周期自己的白天：[主睡眠 end, min(cycle.end, 主睡眠 end + `maximumDaytimeLength`))——起床到下一次入睡，
    /// 最长 18 小时，只含起床那一个清醒日。Apple 行为项（步数、站立、步速）在这里聚合。
    ///
    /// 周期未闭合时返回 nil —— 白天还没结束，不能聚合（规格 4.3）。截短的窗在周期闭合前就已经过完，但这里仍等闭合：
    /// 闭合才知道 cycle.end 是否早于上限，调用方（结算的上一周期、回填的已闭合周期）本来也只拿已闭合的周期。
    /// 主睡眠结束不早于周期结束（数据异常）时也返回 nil，不构造空区间或倒置区间。
    public static func daytimeWindow(for cycle: CycleRecord, mainSleep: SleepRecord) -> Range<Date>? {
        guard let end = cycle.end, mainSleep.end < end else { return nil }
        return mainSleep.end..<min(end, mainSleep.end.addingTimeInterval(maximumDaytimeLength))
    }
}
