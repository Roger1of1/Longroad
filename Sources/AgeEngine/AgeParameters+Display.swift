import Foundation

extension AgeParameters {

    // MARK: - 规格 6.4 显示规则（核对日期 2026-09-19）

    /// 区间传播、整数滞后与「校准中」门的常量。
    public enum Display {

        // MARK: 区间传播（规格 6.4「区间 = 各 HR 的 95% CI ⊕ r 低/高集合 ⊕ b ∈ [0.085, 0.10] ⊕ 卡尔曼后验 ±1.96 SD ⊕ 传感器系统偏置」）

        /// 后验 SD 的正态 97.5 分位（±1.96 SD，规格 6.4）。
        public static let posteriorZ: Double = 1.96

        /// HR CI 半宽规则（简报 `hrCIHalfWidthRule`）：每指标取 |years(HR_hi) − years(HR_mid)| 与 |years(HR_lo) − years(HR_mid)| 的较大者。
        /// ln 是凹函数，两侧不对称，取较大者偏保守。实现在 `AgeIntervalPropagator.hrCIHalfWidth`。
        public static let hrCIHalfWidthTakesLargerSide = true

        // MARK: 整数滞后（规格 6.4「后验均值越过 x.5 边界且连续 2 次周更仍在同侧，或累计变化 > 该指标 MDC95，才改显示整数」）

        /// 连续同侧的周更次数。`DisplayLagState` 只存上一次的 round(Δ)，「lastRounded == 候选」恰好编码 2 次；
        /// 改这个值必须同时给状态加计数字段（`IntegerLagTests` 钉住 == 2）。
        public static let lagConsecutiveWeeks: Int = 2

        /// 单次 MDC95（规格第 15 节「MDC95 单次」，2.77 × SEM）：VO2 3.3 mL/kg/min、步速 0.22 m/s、RHR 4.7 bpm。
        /// SRI 与 SBP 规格未给单次 MDC95：裁定值取各自的 MCID（规格 15「MCID」：SRI 5、SBP 5 mmHg）。
        public static func mdc95(for metric: AgeMetric) -> Double {
            switch metric {
            case .vo2Max: 3.3
            case .sleepRHR: 4.7
            case .sleepRegularity: 5     // 裁定值，规格未给：= MCID 5
            case .walkingSpeed: 0.22
            case .systolicBP: 5          // 裁定值，规格未给：= MCID 5 mmHg
            }
        }

        // MARK: 校准中（规格 6.4、第 14 节「基准年龄解除校准中」）

        /// 解除条件：VO2 max ≥3 次合格估计、夜间 RHR/HRV ≥21 晚、SRI ≥4 个有效周、步速 ≥4 周。
        /// 计划附录 B 第 6 条裁定：VO2 max 与步速的门只在该指标近 `sampleWindowDays` 内有过 ≥1 个样本时生效——
        /// 无 iPhone 步态数据（或从不出门跑步）的用户否则永远校准中；无样本视为「不可用」并在贡献里标灰。
        /// 调用方（Task 11）传入的 `vo2MaxSamples` / `walkingSpeedWeeks` 因此是**近 8 周窗内**的计数，不是累计。
        public enum CalibrationExit {
            public static let vo2MaxSamples: Int = 3
            public static let scoredNights: Int = 21
            public static let sriValidWeeks: Int = 4
            public static let walkingSpeedWeeks: Int = 4
            /// 裁定值，规格未给：「8 周内有过样本」的窗，也是豁免生效的最早时点（首个打分日起不足 8 周时 0 样本仍算校准中，
            /// 因为还不能断言该来源不存在）。
            public static let sampleWindowDays: Int = 56
        }
    }
}
