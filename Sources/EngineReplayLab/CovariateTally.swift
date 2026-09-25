import Foundation

/// 阶段 7 Task 14（裁定 R-P7-23，缺陷 9）的 AF 表：一个用户一种回放（生产引擎）里协变量缺列的夜与 ln rMSSD / 睡眠 RHR 入滤波的夜。
/// 可跨用户相加。
///
/// 2.11.0 口径的入滤波夜 = 现在的入滤波夜 − 边缘化后才入的夜：两版在其余夜上的掩码逐位相同（冻结信号来自确认层，确认层不读 DLM；
/// TRAVEL、打分、EXOGENOUS 置空都只看行与急性层），差别只在「已建立而当夜缺列」的夜——2.11.0 在这些夜整条不入滤波。
public struct CovariateTally: Sendable, Equatable {
    /// 引擎推进的天数（行数，含占位行）。
    public var engineDays = 0
    /// 协变量的历史统计量未建立的天（冷启动前约 14 夜，及长时间缺失之后 60 日窗凑不满 14 个值的日子）。
    public var unestablishedDays = 0
    /// 已建立而当夜至少缺一列的天（含占位行：它们没有观测，本来就不入滤波）。
    public var marginalizedDays = 0
    /// 同上，按缺的列计（一夜可缺几列）：z(strain_{t−1})、z(TST_t)、bedtimeShift_t。
    public var missingStrainDays = 0
    public var missingSleepDays = 0
    public var missingOnsetDays = 0
    /// ln rMSSD 的观测进了主滤波器更新的夜，与其中缺列、经边缘化才进的夜。
    public var hrvUpdates = 0
    public var hrvMarginalizedUpdates = 0
    /// 睡眠 RHR 同上。
    public var rhrUpdates = 0
    public var rhrMarginalizedUpdates = 0

    public init() {}

    /// 一条回放轨迹的计数。
    public init(trace: UserRunTrace) {
        engineDays = trace.days.count
        for day in trace.days {
            guard let missing = day.missingCovariateColumns else {
                unestablishedDays += 1
                continue
            }
            let marginalized = !missing.isEmpty
            if marginalized {
                marginalizedDays += 1
                if missing.contains(0) { missingStrainDays += 1 }
                if missing.contains(1) { missingSleepDays += 1 }
                if missing.contains(2) { missingOnsetDays += 1 }
            }
            if day.lnRMSSDUpdated {
                hrvUpdates += 1
                if marginalized { hrvMarginalizedUpdates += 1 }
            }
            if day.rhrUpdated {
                rhrUpdates += 1
                if marginalized { rhrMarginalizedUpdates += 1 }
            }
        }
    }

    /// 2.11.0 口径下 ln rMSSD 入滤波的夜数。
    public var hrvUpdatesBefore: Int { hrvUpdates - hrvMarginalizedUpdates }
    /// 2.11.0 口径下睡眠 RHR 入滤波的夜数。
    public var rhrUpdatesBefore: Int { rhrUpdates - rhrMarginalizedUpdates }

    /// 入滤波夜数的相对增加（边缘化后才入的 ÷ 2.11.0 口径）；分母为 0 为 nil。
    public var hrvGain: Double? { Self.gain(hrvMarginalizedUpdates, over: hrvUpdatesBefore) }
    public var rhrGain: Double? { Self.gain(rhrMarginalizedUpdates, over: rhrUpdatesBefore) }

    static func gain(_ added: Int, over base: Int) -> Double? {
        base > 0 ? Double(added) / Double(base) : nil
    }

    public static func + (lhs: CovariateTally, rhs: CovariateTally) -> CovariateTally {
        var sum = lhs
        sum.engineDays += rhs.engineDays
        sum.unestablishedDays += rhs.unestablishedDays
        sum.marginalizedDays += rhs.marginalizedDays
        sum.missingStrainDays += rhs.missingStrainDays
        sum.missingSleepDays += rhs.missingSleepDays
        sum.missingOnsetDays += rhs.missingOnsetDays
        sum.hrvUpdates += rhs.hrvUpdates
        sum.hrvMarginalizedUpdates += rhs.hrvMarginalizedUpdates
        sum.rhrUpdates += rhs.rhrUpdates
        sum.rhrMarginalizedUpdates += rhs.rhrMarginalizedUpdates
        return sum
    }
}
