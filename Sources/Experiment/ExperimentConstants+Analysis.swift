import Foundation
import VitalsCore

extension ExperimentConstants {

    /// 实验分析的全部常量（规格 9.3、15；阶段 4 计划 Task 9；核对日期 2026-09-24）。
    ///
    /// 规格没给数值的标 `// 裁定值，规格未给：<理由>`，并列入阶段 4 计划文末「需要真实数据校准的参数清单」（第 7、8 条）。
    public enum Analysis {

        // MARK: - 规格 9.3 序列监控

        /// 置信序列的 α（规格 9.3「α = 0.05」）。
        public static let alpha: Double = 0.05
        /// 置信序列最紧处的样本量 n*（Robbins 正态混合边界的 ρ 按它调）。取规格 9.3 / 15 的显示门槛 60：
        /// 三态从 n = 60 起才可能离开「还在观察」，边界在那里最紧最划算。
        // 裁定值，规格未给：规格只说「anytime-valid 置信序列」，没给混合尺度；取显示门槛（校准清单第 7 条）。
        public static let confidenceSequenceTargetN: Int = 60
        /// 固定样本量 95% 区间的分位数 Φ⁻¹(0.975)（只供方法页对照与调节分析，规格 9.3「不显示数值 CI」）。
        public static let fixedNQuantile: Double = 1.959963984540054

        // MARK: - 规格 9.3 显示三态、规格 15「实验最少合格日」

        /// 每个因子 < 60 个合格单元一律「还在观察 (n/60)」（规格 9.3；规格 9.2 末条：「合格日」读作「合格读段」）。
        public static let displayThreshold: Int = 60
        /// 调节（异质性）分析的门槛：因子 n ≥ 150 才出（规格 15「150（可考虑自适应）」；阶段 4 计划 Task 9 裁定：调节是次要分析）。
        public static let moderatorThreshold: Int = 150
        /// 三态离开「还在观察」、次要结局给方向，还要求回归里有单元的日历日（日聚合的簇）≥ 56 个，即带宽 / 簇数 (L+1)/D ≤ 1/7。
        ///
        /// 理由（Task 9 的零假设模拟，1,000 条序列、60–600 单元每 20 个看一次、每日约 3 个单元）：按规格的 n ≥ 60 一道门槛，
        /// 间隔因子在约 20 个日历日时就 n = 60，此时滞后 7 天的 Newey–West 只有约 20 个簇，方差估计噪声极大（fixed-b 区间：
        /// b = 8/20 = 0.4），β̂/SE 的 SD 约 1.4–1.6，误报率间隔 11.1%、走动 7.5%（名义 5%）。加这道门槛后 3.3% / 4.3%；
        /// 42 天时走动仍有 5.4%。公式（滞后 7、m(n)）不变，只是不在簇太少时下结论。
        // 裁定值，规格未给：规格 9.3 只给「每族 < 60 合格日」一道门槛；这里的 56 = 7 × (L + 1) = 两个 28 天窗，由模拟定（校准清单第 18 条；自评的日内相关与方差见第 8 条）。
        public static let minimumClaimDays: Int = 56

        // MARK: - 规格 9.3 方差

        /// Newey–West 的滞后（日历日；规格 9.3「Newey-West（滞后 7）」）。Bartlett 权重 1 − l / (L + 1)。
        public static let hacLagDays: Int = 7

        // MARK: - 规格 9.3 非平稳

        /// 「近 4 周」窗口：最后一个有单元的日往前共 28 个日历日（规格 9.3「每 28 天做一次分窗检验」）。
        public static let recentWindowDays: Int = 28
        /// 近窗至少这么多行才重拟（阶段 4 计划 Task 9）。
        // 裁定值，规格未给：10 列的模型在 15 行时残差自由度只剩 5，再少近窗估计只剩噪声。
        public static let recentMinimumUnits: Int = 15
        /// 首末单元跨度（末日 − 首日）至少这么多天才做分窗检验（阶段 4 计划 Task 9）。
        // 裁定值，规格未给：两个 28 天窗——近窗之外至少还有一整窗历史，全程估计才不等于近窗估计。
        public static let recentMinimumSpanDays: Int = 56
        /// 衰减判据：近窗估计反号，或绝对值不到全程的这个比例（阶段 4 计划 Task 9）。
        // 裁定值，规格未给：HeartSteps 的效应在 28–29 天衰减到零（规格 9.3 引）；减半即视为在衰减。
        public static let decayRatio: Double = 0.5

        // MARK: - 数值

        /// 逐列加入的 Cholesky 判线性相关的相对门槛：新列对已保留列的残差平方 ≤ 门槛 × 该列平方和时丢弃。
        // 裁定值，规格未给：双精度下 X'X 的消去误差约 1e-15 量级（≤ 16 维、量纲 O(1)），留 5 个数量级余量；
        // 真正有信息的列（哪怕 600 行里只有一行不同）比值 ≥ 1e-3。
        static let collinearityTolerance: Double = 1e-10

        /// 坡度档的数值编码：Go 0 / Steady 1 / Care 2 / Recover 3，缺失取 1（阶段 4 计划 Task 9）。
        /// 不用 `StatusTier.rawValue`（那是 recover 0 … go 3 的反序），这里「数越大坡越陡」。
        static func tierCode(_ tier: StatusTier?) -> Double {
            switch tier {
            case .go: 0
            case .steady, nil: 1
            case .care: 2
            case .recover: 3
            }
        }
    }
}
