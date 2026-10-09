import Foundation

/// 长期层专用趋势滤波器所评估的特征（`EngineParameters.LongTerm.trendFilterKeys`，即夜间 ln rMSSD）的四个旋钮（规格 7.2；裁定 R-F2 定值；
/// 裁定 R-F3（2026-09-25）按 `docs/replay-results.md` 第 15 节的网格回放保留这组值——约束内最好的设定只比它多检出 8 个百分点，
/// 不到任务书的 10 个百分点门槛）。另三个长期层对象（VO2 max、步速、睡眠 RHR）不读它：它们照规格 7.2 原文（主滤波器的趋势块、
/// 90% 可信区间、每 4 周、|Δ̂| > max(MDC95_week, MCID)）。
///
/// - `trendDiscount`：专用滤波器首块（局部线性趋势）的折扣。越接近 1 记忆越长、斜率后验越窄，也越迟钝。
/// - `credibleLevel`：8 周累计变化 Δ̂ = 56·β̂ 的可信区间水平（Student-t，自由度 = DLM 的 n_t），区间不含 0 才报。
/// - `evaluationIntervalDays`：节拍。长期层每 `EngineParameters.LongTerm.evaluationIntervalDays`（28）天整体评估一次；这些键另在
///   「距上次整体评估的天数」是节拍整数倍的日子加评一次（28 = 只在整体评估日；14 = 另加第 14 天；7 = 另加第 7、14、21 天）。
///   相位跟着整体评估走，不另存状态：快照布局不变，增量 = 全量照旧（同一条快照逐日推进时必须始终传同一份设置）。
/// - `magnitudeGate`：幅度门（「最少证据」）。见 `MagnitudeGate`。
///
/// 生产取 `production`（常量在 `EngineParameters.LongTerm`）；别的值只给回放实验室的网格与测试。`rulingF2` 是 2.11.0 的四个值，
/// R-F3 保留它们，所以 `production == rulingF2`；把设置做成参数这一改动本身不改任何数值（`LongTermTrendTuningTests` 钉住 2.11.0 源码的指纹，
/// ModelEngine 版本不变）。
public struct LongTermTrendSettings: Sendable, Hashable, Comparable {

    /// 幅度门：可信区间不含 0 之外，|Δ̂| 还要超过的门。
    public enum MagnitudeGate: String, Sendable, Hashable, CaseIterable, Comparable {
        /// 规格 7.2 原文：|Δ̂| > max(MDC95_week, MCID)，MDC95_week = MDC95_single / √n_week（周有效样本折算）。
        case mdcAndMCID
        /// 只要 |Δ̂| > MCID：可信区间已承担统计证据（它由 56 天窗里全部观测估出），MDC95_week 把「单次测量」的 MDC 按每周样本数折算，
        /// 对 8 周趋势是重复计的保守门。
        case mcidOnly

        public static func < (lhs: MagnitudeGate, rhs: MagnitudeGate) -> Bool {
            (allCases.firstIndex(of: lhs) ?? 0) < (allCases.firstIndex(of: rhs) ?? 0)
        }
    }

    public let trendDiscount: Double
    public let credibleLevel: Double
    public let evaluationIntervalDays: Int
    public let magnitudeGate: MagnitudeGate

    /// 折扣与可信水平必须在 (0, 1)；节拍必须是正数且整除长期层的整体节拍（28），否则相位对不上整体评估日。
    public init(trendDiscount: Double, credibleLevel: Double, evaluationIntervalDays: Int, magnitudeGate: MagnitudeGate) {
        precondition(trendDiscount > 0 && trendDiscount < 1, "趋势折扣必须在 (0, 1)，收到 \(trendDiscount)")
        precondition(credibleLevel > 0 && credibleLevel < 1, "可信水平必须在 (0, 1)，收到 \(credibleLevel)")
        precondition(
            evaluationIntervalDays > 0 && EngineParameters.LongTerm.evaluationIntervalDays % evaluationIntervalDays == 0,
            "节拍必须整除 \(EngineParameters.LongTerm.evaluationIntervalDays) 天，收到 \(evaluationIntervalDays)"
        )
        self.trendDiscount = trendDiscount
        self.credibleLevel = credibleLevel
        self.evaluationIntervalDays = evaluationIntervalDays
        self.magnitudeGate = magnitudeGate
    }

    /// 生产设置（裁定 R-F3：保留 R-F2 的四个值；常量与依据见 `EngineParameters.LongTerm` 的 `trendFilter*`）。
    public static let production = LongTermTrendSettings(
        trendDiscount: EngineParameters.LongTerm.trendFilterDiscount,
        credibleLevel: EngineParameters.LongTerm.trendFilterCredibleLevel,
        evaluationIntervalDays: EngineParameters.LongTerm.trendFilterEvaluationIntervalDays,
        magnitudeGate: EngineParameters.LongTerm.trendFilterMagnitudeGate
    )

    /// 2.11.0（裁定 R-F2）的四个值：折扣 0.97（与睡眠 RHR 同）、90% 可信区间、每 28 天、|Δ̂| > max(MDC95_week, MCID)。
    public static let rulingF2 = LongTermTrendSettings(
        trendDiscount: 0.97, credibleLevel: 0.90, evaluationIntervalDays: 28, magnitudeGate: .mdcAndMCID
    )

    /// 可信区间上尾概率：0.5 + 水平 / 2（90% → 0.95）。
    public var credibleUpperTailProbability: Double {
        0.5 + credibleLevel / 2
    }

    /// 这些键当天要不要评估：`daysSinceLayerEvaluation` = t − 长期层最近一次整体评估的日子（整体评估当天为 0），是节拍的整数倍即评。
    /// 负数（不会发生）不评。
    public func isEvaluationDay(daysSinceLayerEvaluation days: Int) -> Bool {
        days >= 0 && days % evaluationIntervalDays == 0
    }

    /// 网格与报告的排序：折扣、可信水平（高在前）、节拍（长在前）、幅度门。
    public static func < (lhs: LongTermTrendSettings, rhs: LongTermTrendSettings) -> Bool {
        (lhs.trendDiscount, -lhs.credibleLevel, -lhs.evaluationIntervalDays, lhs.magnitudeGate)
            < (rhs.trendDiscount, -rhs.credibleLevel, -rhs.evaluationIntervalDays, rhs.magnitudeGate)
    }
}
