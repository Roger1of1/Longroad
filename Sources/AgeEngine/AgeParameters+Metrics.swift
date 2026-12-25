import Foundation
import ModelEngine

extension AgeParameters {

    // MARK: - 规格 6.3 基准年龄 HR 表（核对日期 2026-09-19）

    /// 四个指标的 HR、CI、单位、权重、保留比、参照与截断。规格第 15 节置信：VO2 max 高、RHR 中、SRI 中、步速 中。
    ///
    /// **The second factor** (`weight`, next to the overlap r): since AgeEngine 3.8.0 (the preregistration of 25 December 2026) it says one
    /// thing for fitness, sleeping heart rate and sleep regularity, how well a watch reading stands for the true value: c = 0.8, 0.9, 0.8.
    /// It is our judgement, not a measured quantity, and Methods says so. Until 3.7.1 it was a general discount w = 0.6, 0.6, 0.5 on top
    /// of r, which already takes the overlap out (`Legacy.weight`). Walking speed's stays what it was, the evidence by age.
    ///
    /// 换算列黄金值（b = 0.09，见 `BaselineAgeCalculator.yearsPerUnit`）：
    /// VO2 −1.5474 岁/MET；RHR +0.12592 岁/bpm；步速 −14.204 岁/(m/s)。SRI 3.4.0 起是分段曲线（`SleepRegularityDose`），
    /// 没有「每分」的常数（3.3.0 的线性是 −0.15474 岁/分）。
    ///
    /// Systolic blood pressure (HR 1.4 per +20 mmHg, inferred from Lewington 2002, low confidence; w 0.5, × 0.75 from 60; r 1.0;
    /// reference 120 mmHg) was the fifth row until AgeEngine 3.6.0. 3.7.0 removed it (Roger, 2 November 2026; wellness wording audit
    /// F6, EU launch research): blood pressure stays out of body age.
    public enum Metric {

        /// 按指标取 HR 表行。
        public static func spec(for metric: AgeMetric) -> MetricHazardSpec {
            switch metric {
            case .vo2Max: VO2Max.spec
            case .sleepRHR: SleepRHR.spec
            case .sleepRegularity: SleepRegularity.spec
            case .walkingSpeed: WalkingSpeed.spec
            }
        }

        // MARK: VO2 max

        /// 来源：Kodama 2009（JAMA 301:2024）：每 +1 MET 心肺适能全因死亡 RR 0.87（95% CI 0.84–0.90）。置信 高。
        public enum VO2Max {
            /// 每 +1 MET 的 HR。
            public static let hazardRatioPerMET: Double = 0.87
            public static let hazardRatioCI: ClosedRange<Double> = 0.84...0.90
            /// 1 MET = 3.5 mL/kg/min（ACSM 约定）；deviation（mL/kg/min）× 此值 = MET。
            public static let metPerMLKgMin: Double = 1.0 / 3.5
            /// c, how well the watch's estimate stands for the measured value (type doc).
            public static let weight: Double = 0.8
            /// 规格 6.3：0.90（0.85–1.0）。依据：Cooper Center、Copenhagen Male Study、Belgian Fitness Study 互相调整队列。
            public static let retention = RetentionTriple(low: 0.85, mid: 0.90, high: 1.0)
            /// 裁定值，规格未给：Apple 估计的物理可信范围；HUNT 3816 人实测范围 18.6–76.5（Loe 2013 表 1），两端各留余量。
            public static let clampRange: ClosedRange<Double> = 15...80
            /// 规格 6.3：无实验室/跑步测试校准值时显示 ±2.6 岁偏置区间（Apple 估计系统低估约 6 mL/kg/min ≈ 1.7 MET）。Task 4 消费。
            public static let uncalibratedBiasYears: Double = 2.6
            /// 规格 6.4：VO2 max 超过 4 周无合格样本. Since AgeEngine 3.8.0 only the weekly outdoor-walk action reads it
            /// (`ActionConstants.Triggers.vo2StaleAfterDays`): it asks for a walk that brings a new estimate. Body age holds a reading for
            /// `bodyAgeHoldDays`; until 3.7.1 it left fitness out after these 28 days, and a winter without outdoor walks pulled people
            /// back to their real age.
            public static let staleAfterDays: Int = 28
            /// Days a cardio fitness reading counts in body age (AgeEngine 3.8.0): the mean of the last 60 days' readings, or, when there is
            /// none, the latest one of these. Nothing older: then there is no body age.
            public static let bodyAgeHoldDays: Int = 90

            /// AgeEngine 3.7.1's second factor. For comparison only (`BaselineAgeCalculator.Legacy`).
            public enum Legacy {
                public static let weight: Double = 0.6
            }

            public static let spec = MetricHazardSpec(
                hazardRatioPerUnit: hazardRatioPerMET,
                hazardRatioCI: hazardRatioCI,
                unitSize: 1,
                baseWeight: weight,
                retention: retention,
                clampRange: clampRange
            )
        }

        // MARK: 睡眠 RHR

        /// 来源：Zhang 2016（CMAJ 188:E53）全因死亡每 +10 bpm RR 1.09 与 Johansen 2013（Eur Heart J 34:1732）夜间 HR 每 +10 bpm HR 1.17
        /// 的几何中值 √(1.09 × 1.17) ≈ 1.13；规格取 1.12。置信 中。方法页注明「夜间 HR 口径」。
        public enum SleepRHR {
            /// 每 +10 bpm 的 HR。
            public static let hazardRatioPer10bpm: Double = 1.12
            /// 裁定值，规格未给：不是真正的 95% CI，取 Zhang（1.09）与 Johansen（1.17）两端作区间。
            public static let hazardRatioCI: ClosedRange<Double> = 1.09...1.17
            public static let unitBPM: Double = 10
            /// c, how well the watch's reading stands for the true value (type doc).
            public static let weight: Double = 0.9
            /// 规格 6.3：0.75（0.65–1.0）。静息心率加入心肺适能后 ln(HR) 保留 55–100%。
            public static let retention = RetentionTriple(low: 0.65, mid: 0.75, high: 1.0)
            /// 规格 6.3 参照 60 bpm（男）/ 64 bpm（女）。规格 16.4：来自 WHOOP healthspan 阈值而非人群中位数，设置页可调
            ///（`AgeInputs.sleepRHRReferenceOverride`）。
            public static let referenceMale: Double = 60
            public static let referenceFemale: Double = 64
            /// 裁定值，规格未给：夜间 RHR 的生理可信范围（运动员 40，显著心动过速 90）。
            public static let clampRange: ClosedRange<Double> = 40...90

            /// AgeEngine 3.7.1's second factor. For comparison only (`BaselineAgeCalculator.Legacy`).
            public enum Legacy {
                public static let weight: Double = 0.6
            }

            public static func reference(for sex: Sex) -> Double {
                switch sex {
                case .male: referenceMale
                case .female: referenceFemale
                }
            }

            public static let spec = MetricHazardSpec(
                hazardRatioPerUnit: hazardRatioPer10bpm,
                hazardRatioCI: hazardRatioCI,
                unitSize: unitBPM,
                baseWeight: weight,
                retention: retention,
                clampRange: clampRange
            )
        }

        // MARK: 睡眠规律性 SRI

        /// 来源：Windred DP, Burns AC, Lane JM, et al. Sleep regularity is a stronger predictor of mortality risk than sleep duration:
        /// A prospective cohort study. Sleep 2024;47(1):zsad253. doi:10.1093/sleep/zsad253（UK Biobank 60,977 人加速度计，62 岁）。
        /// 置信 中（单队列；SRI 的绝对刻度依赖处理方式——Cribb 2023 同一队列中位 60、Fischer 2021 最多偏量程 16%）。
        ///
        /// 阶段 7 Task 6（AgeEngine 3.4.0，裁定 R-P7-8，审计第 1 项）：剂量由「每 +10 分 HR 0.87、参照 80」的线性改为**五分位节点的
        /// 分段对数线性**，Q1 中位以下与 Q5 中位以上平坦（不外推：原文 Q4→Q5 已变平，线性在中位以上高估「年轻」）。求值在 `SleepRegularityDose`。
        /// 原文数字 2026-09-25 从期刊 PDF 逐项抄录、两次核对（Table 1 第 5 页、Table 2 第 6 页、正文第 4 页）。
        public enum SleepRegularity {
            /// 节点：Table 1（p. 5）「SRI · Median (IQR)」按 SRI 百分位组 0–20% … 80–100% 的中位——65.10、75.62、80.99、85.22、89.80；
            /// HR：Table 2（p. 6）全因死亡、**Full** 模型（调年龄、性别、族裔、体力活动、社会经济、社交、吸烟、城乡、轮班、降脂 / 降压药；N = 46,721）
            /// 各组对 0–20% 组——0.80、0.75、0.72、0.70（Q1 = 1）。
            public static let knots: [(sri: Double, hazardRatio: Double)] = [
                (65.10, 1.00),
                (75.62, 0.80),
                (80.99, 0.75),
                (85.22, 0.72),
                (89.80, 0.70),
            ]
            /// 同一张表的 95% CI（Table 2 Full 模型，p. 6）：Q2 0.69–0.93、Q3 0.64–0.88、Q4 0.61–0.84、Q5 0.59–0.83；Q1 是参照组（恒 1）。
            /// 区间的「HR CI」一项用它们连成的下沿 / 上沿两条曲线（裁定 R-P7-A3）。
            public static let knotHazardRatioCI: [ClosedRange<Double>] = [
                1.00...1.00,
                0.69...0.93,
                0.64...0.88,
                0.61...0.84,
                0.59...0.83,
            ]
            /// 参照点 = 队列中位 SRI（正文 p. 4「median (IQR) of 81.0 (73.8–86.3)」；R-P7-8：Δ = 0 处）。
            public static let reference: Double = 81.0
            /// 区间的处理方式项：节点横坐标整体平移 ±5 分的两条曲线取端（计划裁定 R-P7-8 的值；Fischer 2021 入睡后清醒可让 SRI 偏移达量程 16%、
            /// Cribb 2023 同一队列不同处理中位 60 vs 81——我们的 SRI 与 Windred 的刻度之间有未知的平移）。参照点跟着节点一起平移，
            /// 所以等价于「在 SRI ∓ 5 处求值、参照不动」（`SleepRegularityDose.years(sri:retention:weight:b:shift:)`）。
            public static let processingShift: Double = 5
            /// c, how well sleep and wake times from a watch stand for the regularity measured in the cohort (type doc).
            public static let weight: Double = 0.8
            /// 规格 6.3：0.85（0.80–0.90）。Windred 2024 调时长后保留 83%，SRI 与时长 r = 0.13。
            public static let retention = RetentionTriple(low: 0.80, mid: 0.85, high: 0.90)
            /// 规格 6.3：截断 [60, 95]。3.4.0 起只作展示护栏（4 周平滑值的截断，`AgeParameters.Microlife.SRI.clamp`）：剂量曲线在 65.10 以下与
            /// 89.80 以上本来就平坦，截断不改年数。
            public static let clampRange: ClosedRange<Double> = 60...95
            /// 规格 6.2 一致性检查（引擎测试、不是运行时路径）要的「每分 ln HR」：Q1 中位到 Q5 中位的端到端斜率 ln(0.70) / (89.80 − 65.10)
            /// = −0.014440 / 分（旧线性 ln 0.87 / 10 = −0.013926 / 分）。年龄换算不读它。
            public static var linearisedLnHazardRatioPerPoint: Double {
                let first = knots[0], last = knots[knots.count - 1]
                return (log(last.hazardRatio) - log(first.hazardRatio)) / (last.sri - first.sri)
            }

            public static let spec = MetricHazardSpec(
                dose: .sleepRegularityCurve,
                baseWeight: weight,
                retention: retention,
                clampRange: clampRange
            )

            /// AgeEngine 3.3.0 的线性剂量（每 +10 分 HR 0.87、裁定 CI 0.83–0.91、参照 80）。**只供对照**：回放实验室 U 表的「现行」行与
            /// lr-inspect 第 8 节的新旧之差（`SleepRegularityDose.legacyLinearYears`）；年龄换算不读它。
            /// `weight` is the second factor of every version up to 3.7.1: the replay lab's SRI tables were made with it
            /// (`SRIVariant.itemYears`), and `BaselineAgeCalculator.Legacy` compares with it.
            public enum Legacy {
                public static let hazardRatioPer10Points: Double = 0.87
                public static let unitPoints: Double = 10
                public static let reference: Double = 80
                public static let weight: Double = 0.5
            }
        }

        // MARK: 步速

        /// 来源：Studenski 2011（JAMA 305:50）九队列汇总，每 +0.1 m/s 生存 HR 0.88（95% CI 0.87–0.90）；≥65 岁临床步速。置信 中。
        public enum WalkingSpeed {
            /// 每 +0.1 m/s 的 HR。
            public static let hazardRatioPer0_1MPS: Double = 0.88
            public static let hazardRatioCI: ClosedRange<Double> = 0.87...0.90
            public static let unitMetersPerSecond: Double = 0.1
            /// 规格 6.3：w 按年龄三段 —— <50 岁 0（只展示趋势）、50–64 岁 0.3、≥65 岁 0.5。规格 16.3：HR 来自 ≥65 岁临床步速。
            public static let weightUnder50: Double = 0
            public static let weight50To64: Double = 0.3
            public static let weightFrom65: Double = 0.5
            /// 权重段的年龄下界。
            public static let weightAge50: Double = 50
            public static let weightAge65: Double = 65
            /// 规格 6.3：0.55（0.50–0.70）。步速与 VO2peak r ≈ −0.5 且调体力活动后不显著。
            public static let retention = RetentionTriple(low: 0.50, mid: 0.55, high: 0.70)
            /// 规格 6.3 参照 1.3 m/s。
            public static let reference: Double = 1.3
            /// 规格 6.3：截断 [0.8, 1.6] m/s。
            public static let clampRange: ClosedRange<Double> = 0.8...1.6

            /// `spec.baseWeight` 取最大档 0.5；年龄分段在 `BaselineAgeCalculator.weight(for:profile:)`。
            public static let spec = MetricHazardSpec(
                hazardRatioPerUnit: hazardRatioPer0_1MPS,
                hazardRatioCI: hazardRatioCI,
                unitSize: unitMetersPerSecond,
                baseWeight: weightFrom65,
                retention: retention,
                clampRange: clampRange
            )
        }
    }
}
