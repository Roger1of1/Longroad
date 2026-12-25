import Foundation

extension AgeParameters {

    // MARK: - 规格 6.4 显示规则（核对日期 2026-09-19）

    /// 区间传播、整数滞后与「校准中」门的常量。
    public enum Display {

        // MARK: 区间传播（规格 6.4「区间 = 各 HR 的 95% CI ⊕ r 低/高集合 ⊕ b ∈ [0.085, 0.10] ⊕ 卡尔曼后验 ±1.96 SD ⊕ 传感器系统偏置」）

        /// 后验 SD 的正态 97.5 分位（±1.96 SD，规格 6.4）。
        public static let posteriorZ: Double = 1.96

        // HR CI 半宽规则（简报 `hrCIHalfWidthRule`：两侧取较大者）是算法不是参数，写在 `AgeIntervalPropagator.hrCIHalfWidth`。

        // MARK: 整数滞后（规格 6.4「后验均值越过 x.5 边界且连续 2 次周更仍在同侧，或累计变化 > 该指标 MDC95，才改显示整数」）

        /// 连续同侧的周更次数。`DisplayLagState` 只存上一次的 round(Δ)，「lastRounded 与候选在显示整数同一侧」恰好编码 2 次；
        /// 改这个值必须同时给状态加计数字段（`IntegerLagTests` 钉住 == 2）。
        public static let lagConsecutiveWeeks: Int = 2

        /// 单次 MDC95（规格第 15 节「MDC95 单次」，2.77 × SEM）：VO2 3.3 mL/kg/min、步速 0.22 m/s、RHR 4.7 bpm。
        /// SRI 规格未给单次 MDC95：裁定值取它的 MCID（规格 15「MCID」：SRI 5）。
        public static func mdc95(for metric: AgeMetric) -> Double {
            switch metric {
            case .vo2Max: 3.3
            case .sleepRHR: 4.7
            case .sleepRegularity: 5     // 裁定值，规格未给：= MCID 5
            case .walkingSpeed: 0.22
            }
        }

        // MARK: The floor (AgeEngine 3.8.0, the plan of 24 December 2026, 4.2)

        /// No body age below this many years (`BodyAgeFloor`).
        public static let youngestBodyAge: Int = 18

        // MARK: 校准中（规格 6.4、第 14 节「基准年龄解除校准中」）

        /// 解除条件：VO2 max ≥3 次合格估计、夜间 RHR/HRV ≥21 晚、SRI ≥4 个有效周、步速 ≥4 周。
        /// 调用方（Task 11）传入的 `vo2MaxSamples` / `walkingSpeedWeeks` 是**近 8 周窗内**的计数；VO2 max 另传累计条数，
        /// 门是「窗内 ≥1 且累计 ≥3」（每 8 周只有 1–2 条估计的用户否则永远校准中；2026-09-22 第二波裁定）。
        /// 这些门只判首次解除，解除后由 `WeeklyAgeUpdater` 锁存。
        ///
        /// Since AgeEngine 3.7.1 (25 December 2026, D-UI-25, the plan of 24 December, 4.3) there are two steps. A number exists from
        /// `firstNumberScoredNights` scored nights and one cardio fitness reading on, marked as early; the gate below ends "early".
        /// Without a fitness reading there is no number, so fitness is never waived any more; walking speed holds the gate only from
        /// age 50, where it counts, and only there is it still waived after `sampleWindowDays` without a single sample (no iPhone on
        /// the person's walks; appendix B, item 6).
        public enum CalibrationExit {
            /// Scored nights before there is a number at all (`BaselineAgeEstimate.Missing`): a week, as the page says.
            public static let firstNumberScoredNights: Int = 7
            public static let vo2MaxSamples: Int = 3
            public static let scoredNights: Int = 21
            public static let sriValidWeeks: Int = 4
            public static let walkingSpeedWeeks: Int = 4
            /// 裁定值，规格未给：「8 周内有过样本」的窗，也是步速豁免生效的最早时点（首个打分日起不足 8 周时 0 样本仍算校准中，
            /// 因为还不能断言该来源不存在）。
            public static let sampleWindowDays: Int = 56
        }
    }
}
