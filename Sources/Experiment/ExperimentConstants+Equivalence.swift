import Foundation

extension ExperimentConstants {

    /// 等价判定与所需单元的估算（规格 9.3；阶段 7 计划 Task 9，裁定 R-P7-11、缺陷 11；核对日期 2026-09-25）。
    ///
    /// 规格没给数值的标 `// 裁定值，规格未给：<理由>（裁定 R-P7-<n>）`，并列入阶段 7 计划第 9 节校准清单第 51 条。
    public enum Equivalence {
        /// 等价界：主效应的置信序列整个落在 (−0.5, +0.5) 分内 → 「大概没差别」。
        // 裁定值，规格未给：±0.5 = 五点量表半档，与规格 9.2 的效应先验（走动 10 对 5 分钟 ≤ 0.5 分）同一尺度（Lakens 2017 最小有意义效应；
        // 裁定 R-P7-11）。自评残差 SD 中位 > 1.3 时界不变、所需单元随之增加（校准清单第 51 条；不因 SD 改界）。
        public static let margin: Double = 0.5

        /// 所需单元的搜索范围：从显示门槛 60 到 2,000（一年约 1,000 个读段，2,000 = 两年；再多就说「一年内分不出」）。
        // 裁定值，规格未给：下界是三态离开「还在观察」的门槛；上界只是防止无界搜索（裁定 R-P7-B8）。
        public static let forecastUnitRange: ClosedRange<Int> = Analysis.displayThreshold...2_000

        /// 本人自评残差 SD 不可得时的缺省 σ（1–5 量表上约一档；阶段 7 计划 T9 接口「未知时 1.0」）。
        public static let defaultResidualSD: Double = 1.0

        /// 「开始前要多少天」用的功效：80%（与规格 9.3 功效段同一口径）。
        public static let defaultPower: Double = 0.8
    }
}
