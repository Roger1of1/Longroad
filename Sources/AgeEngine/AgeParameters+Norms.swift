import Foundation
import ModelEngine
import VitalsCore

extension AgeParameters {

    // MARK: - 规格 6.3 The fitness reference (VO2 max)

    /// Cardio fitness of typical people, by age and sex: the FRIEND registry's treadmill medians (AgeEngine 3.8.0).
    ///
    /// Kaminsky LA, Arena R, Myers J. Reference Standards for Cardiorespiratory Fitness Measured With Cardiopulmonary Exercise Testing: Data
    /// From the Fitness Registry and the Importance of Exercise National Database. Mayo Clin Proc 2015;90(11):1515-1523,
    /// doi 10.1016/j.mayocp.2015.07.026, Table 3: treadmill, measured VO2max, 50th percentile, mL/kg/min.
    /// Checked 24 December 2026 against the author manuscript, read twice by script and compared cell by cell
    /// (docs/research/2026-12-24-fitness-reference-check.md). Confidence: high (the table); interpolation inside a decade is ours.
    /// It is the registry Apple names for its own Cardio Fitness levels. The registry's 2022 update has medians 1.5 to 4.6 lower; it
    /// was refused, because it would be in nearly everybody's favour (the preregistration of 25 December 2026, section 2).
    public enum Norms {

        /// Medians by sex and decade of age, anchored at the middle of the decade (20s → 25 … 70s → 75).
        public static let friend: [(anchorAge: Double, male: Double, female: Double)] = [
            (25, 48.0, 37.6),
            (35, 42.4, 30.2),
            (45, 37.8, 26.7),
            (55, 32.6, 23.4),
            (65, 28.2, 20.0),
            (75, 24.4, 18.3),
        ]

        /// 同龄同性别 VO2max 参照（mL/kg/min）：锚点间 `PiecewiseLinear`，首锚点以下 / 末锚点以上取端值，不外推（the 20s' value
        /// below 25, the 70s' above 75）。两端锚点就是 `friend` 的首末行，没有单独的常量。
        public static func vo2Max(sex: Sex, ageYears: Double) -> Double {
            friendColumns.value(sex: sex, ageYears: ageYears)
        }

        private static let friendColumns = Columns(friend)

        /// The reference until AgeEngine 3.7.1, for comparison only (`BaselineAgeCalculator.Legacy`).
        ///
        /// Loe, Rognmo, Saltin, Wisløff 2013, PLoS ONE 8(5): e64319，表 2「Physiological variables in the HUNT 3 Fitness study
        /// stratified by sex and age groups」，VO2max（mL·kg⁻¹·min⁻¹）算术均值。
        /// 核对：2026-09-19 对照 https://doi.org/10.1371/journal.pone.0064319 可打印版 PDF 逐格核对（简报给的回忆值有 10/12 格不符，已改正；
        /// 2013-11-07 的 Correction 只是 PDF 表 2 的列位错放，不改数值）。
        /// Norwegian adults, 5 to 12 mL/kg/min fitter at every age than the medians above: the typical wearer in the US read about two years
        /// older than they were.
        public enum Legacy {

            /// 按性别 × 十年龄段的 VO2peak 均值，段的锚点取十年段中点（20s → 25 … 70+ → 75）。
            /// 括号为原文 SD 与 n，只作文档：男 20s 54.4±8.4 (199)、30s 49.1±7.5 (324)、40s 47.2±7.7 (526)、50s 42.6±7.4 (466)、
            /// 60s 39.2±6.7 (300)、70+ 35.3±6.5 (76)；女 43.0±7.7 (215)、40.0±6.8 (359)、38.4±6.9 (493)、34.4±5.7 (428)、
            /// 31.1±5.1 (240)、28.3±5.2 (53)。
            public static let hunt: [(anchorAge: Double, male: Double, female: Double)] = [
                (25, 54.4, 43.0),
                (35, 49.1, 40.0),
                (45, 47.2, 38.4),
                (55, 42.6, 34.4),
                (65, 39.2, 31.1),
                (75, 35.3, 28.3),
            ]

            /// As `Norms.vo2Max(sex:ageYears:)`, from `hunt`.
            public static func vo2Max(sex: Sex, ageYears: Double) -> Double {
                huntColumns.value(sex: sex, ageYears: ageYears)
            }

            private static let huntColumns = Columns(hunt)
        }

        /// A table split into the columns the interpolation reads, once.
        private struct Columns: Sendable {
            let anchorAges: [Double]
            let male: [Double]
            let female: [Double]

            init(_ table: [(anchorAge: Double, male: Double, female: Double)]) {
                anchorAges = table.map(\.anchorAge)
                male = table.map(\.male)
                female = table.map(\.female)
            }

            func value(sex: Sex, ageYears: Double) -> Double {
                precondition(ageYears.isFinite && ageYears >= 0, "ageYears 必须是有限非负数")
                let values = switch sex {
                case .male: male
                case .female: female
                }
                return PiecewiseLinear.interpolate(xs: anchorAges, ys: values, at: ageYears)
            }
        }
    }

    // MARK: - 规格 6.2 一致性检查（引擎测试，不是运行时路径）

    /// 5×5 人群相关矩阵 R 与各指标每 SD 的边际 ln HR。规格 15：「相关矩阵 R，文献相关系数拼接，置信 低」。
    ///
    /// **方向约定**：五个轴都按「有利方向」对齐（VO2 max ↑、睡眠 RHR ↓、步数 ↑、步速 ↑、SRI ↑），R 是对齐后的相关系数
    ///（因此 VO2 max–RHR 0.30 是 |r|），`marginalLnHRPerSD` 全为负。只有这样 R⁻¹β 才会出现规格 6.2 说的「RHR 符号翻转」；
    /// 若按原始符号（RHR 与 VO2 max 负相关、β 异号）求解，RHR 会被放大而不是翻转。
    public enum Correlation {

        /// 轴的顺序（规格 6.2 列出相关系数的顺序）。注意与 `AgeMetric.allCases` 不同：含步数。
        public enum Axis: Int, Sendable, Equatable, CaseIterable {
            case vo2Max = 0
            case sleepRHR
            case steps
            case walkingSpeed
            case sleepRegularity
        }

        /// 规格 6.2：VO2max–RHR 0.30、VO2max–步数 0.35、VO2max–步速 0.50、VO2max–SRI 0.10、RHR–步数 0.20、RHR–步速 0.15、
        /// RHR–SRI 0.10、步数–步速 0.30、步数–SRI 0.15、步速–SRI 0.05；对角 1。
        public static let matrix: [[Double]] = [
            [1.00, 0.30, 0.35, 0.50, 0.10],
            [0.30, 1.00, 0.20, 0.15, 0.10],
            [0.35, 0.20, 1.00, 0.30, 0.15],
            [0.50, 0.15, 0.30, 1.00, 0.05],
            [0.10, 0.10, 0.15, 0.05, 1.00],
        ]

        /// 裁定值，规格未给：各轴的人群 SD（指标单位），用来把「每单位 HR」换成「每 SD 的 ln HR」。
        /// VO2 7.0 mL/kg/min（= 2 MET；HUNT 各段 SD 5.1–8.4）、RHR 8 bpm、步数 3,500/日、步速 0.2 m/s、SRI 12 分。
        public static let populationSD: [Double] = [7.0, 8, 3_500, 0.2, 12]

        /// 裁定值，规格未给：步数没有「每单位 HR」，由规格 6.6 步数当量阶梯线性化 ——
        /// (−2.8 − 2.2) 岁 / 6,000 步 × b 0.09 = −0.075 ln HR / 1,000 步（有利方向）。
        public static let stepsLnHRPer1000Steps: Double = -0.075

        /// β_marg = ln(HR_unit) × SD / unit，按有利方向对齐（全为负）。
        /// VO2 ln(0.87)×7/3.5 = −0.27852；RHR −ln(1.12)×8/10 = −0.09066；步数 −0.075×3.5 = −0.2625；
        /// 步速 ln(0.88)×0.2/0.1 = −0.25567；SRI（3.4.0 起分段曲线，取 Q1→Q5 中位的端到端斜率）ln(0.70)/24.7×12 = −0.17328
        ///（3.3.0 的线性 ln(0.87)×12/10 = −0.16711）。
        public static let marginalLnHRPerSD: [Double] = [
            log(Metric.VO2Max.hazardRatioPerMET) * populationSD[0] * Metric.VO2Max.metPerMLKgMin,
            -log(Metric.SleepRHR.hazardRatioPer10bpm) * populationSD[1] / Metric.SleepRHR.unitBPM,
            stepsLnHRPer1000Steps * populationSD[2] / 1_000,
            log(Metric.WalkingSpeed.hazardRatioPer0_1MPS) * populationSD[3] / Metric.WalkingSpeed.unitMetersPerSecond,
            Metric.SleepRegularity.linearisedLnHazardRatioPerPoint * populationSD[4],
        ]

        /// 经验保留比（规格 15「保留比 r」，与 `Axis` 同序）：VO2 max 0.90；RHR 0.75；步数 0.50；步速 0.55；SRI 0.85。
        /// 就是 HR 表与步数当量表各自的 r mid，直接引用、不另抄一份。
        public static let empiricalRetention: [Double] = [
            Metric.VO2Max.retention.mid,
            Metric.SleepRHR.retention.mid,
            Microlife.Steps.retention.mid,
            Metric.WalkingSpeed.retention.mid,
            Metric.SleepRegularity.retention.mid,
        ]

        /// 规格 6.2：R⁻¹ 保留比与经验 r_i 偏差 >0.2 时以经验值为准并记录。
        public static let tolerance: Double = 0.2

        /// 规格 6.2：各保留比钳制在 [0.3, 1.0]。
        public static let jointRetentionClamp: ClosedRange<Double> = 0.3...1.0
    }
}
