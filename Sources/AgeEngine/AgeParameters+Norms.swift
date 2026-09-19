import Foundation
import ModelEngine

extension AgeParameters {

    // MARK: - 规格 6.3 HUNT 常模（VO2 max 参照）

    /// Loe, Rognmo, Saltin, Wisløff 2013, PLoS ONE 8(5): e64319，表 2「Physiological variables in the HUNT 3 Fitness study
    /// stratified by sex and age groups」，VO2max（mL·kg⁻¹·min⁻¹）算术均值。
    /// 核对：2026-09-19 对照 https://doi.org/10.1371/journal.pone.0064319 可打印版 PDF 逐格核对（简报给的回忆值有 10/12 格不符，已改正；
    /// 2013-11-07 的 Correction 只是 PDF 表 2 的列位错放，不改数值）。置信 高（表值）；段内插值方式为裁定。
    public enum Norms {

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

        /// 裁定值，规格未给：段内按锚点线性插值；低于首锚点（25 岁）取 20s 值、高于末锚点（75 岁）取 70+ 值，不外推。
        /// 理由：70+ 组覆盖 70–90 岁（n = 76 / 53），用它的均值代表 75 岁以上整体比按 −0.35/年外推更少假设。
        public static let interpolationLowerAnchor: Double = 25
        public static let interpolationUpperAnchor: Double = 75

        /// 同龄同性别 VO2peak 参照（mL/kg/min）。
        public static func vo2Max(sex: Sex, ageYears: Double) -> Double {
            precondition(ageYears.isFinite && ageYears >= 0, "ageYears 必须是有限非负数")
            func value(_ row: (anchorAge: Double, male: Double, female: Double)) -> Double {
                switch sex {
                case .male: row.male
                case .female: row.female
                }
            }
            guard let first = hunt.first, let last = hunt.last else {
                preconditionFailure("HUNT 常模表不能为空")
            }
            if ageYears <= first.anchorAge { return value(first) }
            if ageYears >= last.anchorAge { return value(last) }
            for index in 1..<hunt.count {
                let lower = hunt[index - 1]
                let upper = hunt[index]
                if ageYears <= upper.anchorAge {
                    let fraction = (ageYears - lower.anchorAge) / (upper.anchorAge - lower.anchorAge)
                    return value(lower) + fraction * (value(upper) - value(lower))
                }
            }
            return value(last)
        }
    }

    // MARK: - 规格 6.2 一致性检查（引擎测试，不是运行时路径）

    /// 5×5 人群相关矩阵 R 与各指标每 SD 的边际 ln HR。规格 15：「相关矩阵 R，文献相关系数拼接，置信 低」。
    ///
    /// **方向约定**：五个轴都按「有利方向」对齐（VO2 max ↑、睡眠 RHR ↓、步数 ↑、步速 ↑、SRI ↑），R 是对齐后的相关系数
    ///（因此 VO2 max–RHR 0.30 是 |r|），`marginalLnHRPerSD` 全为负。只有这样 R⁻¹β 才会出现规格 6.2 说的「RHR 符号翻转」；
    /// 若按原始符号（RHR 与 VO2 max 负相关、β 异号）求解，RHR 会被放大而不是翻转。
    public enum Correlation {

        /// 轴的顺序（规格 6.2 列出相关系数的顺序）。注意与 `AgeMetric.allCases` 不同：含步数、不含血压。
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
        /// 步速 ln(0.88)×0.2/0.1 = −0.25567；SRI ln(0.87)×12/10 = −0.16711。
        public static let marginalLnHRPerSD: [Double] = [
            log(Metric.VO2Max.hazardRatioPerMET) * populationSD[0] * Metric.VO2Max.metPerMLKgMin,
            -log(Metric.SleepRHR.hazardRatioPer10bpm) * populationSD[1] / Metric.SleepRHR.unitBPM,
            stepsLnHRPer1000Steps * populationSD[2] / 1_000,
            log(Metric.WalkingSpeed.hazardRatioPer0_1MPS) * populationSD[3] / Metric.WalkingSpeed.unitMetersPerSecond,
            log(Metric.SleepRegularity.hazardRatioPer10Points) * populationSD[4] / Metric.SleepRegularity.unitPoints,
        ]

        /// 经验保留比（规格 15「保留比 r」，与 `Axis` 同序）：VO2 max 0.90；RHR 0.75；步数 0.50；步速 0.55；SRI 0.85。
        public static let empiricalRetention: [Double] = [0.90, 0.75, 0.50, 0.55, 0.85]

        /// 规格 6.2：R⁻¹ 保留比与经验 r_i 偏差 >0.2 时以经验值为准并记录。
        public static let tolerance: Double = 0.2

        /// 规格 6.2：各保留比钳制在 [0.3, 1.0]。
        public static let jointRetentionClamp: ClosedRange<Double> = 0.3...1.0
    }
}
