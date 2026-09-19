import Foundation
import ModelEngine

extension AgeParameters {

    // MARK: - 规格 6.3 基准年龄 HR 表（核对日期 2026-09-19）

    /// 五个指标的 HR、CI、单位、权重、保留比、参照与截断。规格第 15 节置信：VO2 max 高、RHR 中、SRI 中、步速 中、血压 低。
    ///
    /// 换算列黄金值（b = 0.09，见 `BaselineAgeCalculator.yearsPerUnit`）：
    /// VO2 −1.5474 岁/MET；RHR +0.12592 岁/bpm；SRI −0.15474 岁/分；步速 −14.204 岁/(m/s)；SBP +0.18693 岁/mmHg。
    public enum Metric {

        /// 按指标取 HR 表行。
        public static func spec(for metric: AgeMetric) -> MetricHazardSpec {
            switch metric {
            case .vo2Max: VO2Max.spec
            case .sleepRHR: SleepRHR.spec
            case .sleepRegularity: SleepRegularity.spec
            case .walkingSpeed: WalkingSpeed.spec
            case .systolicBP: SystolicBP.spec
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
            public static let weight: Double = 0.6
            /// 规格 6.3：0.90（0.85–1.0）。依据：Cooper Center、Copenhagen Male Study、Belgian Fitness Study 互相调整队列。
            public static let retention = RetentionTriple(low: 0.85, mid: 0.90, high: 1.0)
            /// 裁定值，规格未给：Apple 估计的物理可信范围；HUNT 3816 人实测范围 18.6–76.5（Loe 2013 表 1），两端各留余量。
            public static let clampRange: ClosedRange<Double> = 15...80
            /// 规格 6.3：无实验室/跑步测试校准值时显示 ±2.6 岁偏置区间（Apple 估计系统低估约 6 mL/kg/min ≈ 1.7 MET）。Task 4 消费。
            public static let uncalibratedBiasYears: Double = 2.6
            /// 规格 6.4：VO2 max 超过 4 周无合格样本时该项贡献标灰。调用方据此设 `MetricObservation.isStale`。
            public static let staleAfterDays: Int = 28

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
            public static let weight: Double = 0.6
            /// 规格 6.3：0.75（0.65–1.0）。静息心率加入心肺适能后 ln(HR) 保留 55–100%。
            public static let retention = RetentionTriple(low: 0.65, mid: 0.75, high: 1.0)
            /// 规格 6.3 参照 60 bpm（男）/ 64 bpm（女）。规格 16.4：来自 WHOOP healthspan 阈值而非人群中位数，设置页可调
            ///（`AgeInputs.sleepRHRReferenceOverride`）。
            public static let referenceMale: Double = 60
            public static let referenceFemale: Double = 64
            /// 裁定值，规格未给：夜间 RHR 的生理可信范围（运动员 40，显著心动过速 90）。
            public static let clampRange: ClosedRange<Double> = 40...90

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

        /// 来源：Windred 2024（Sleep 47:zsad253，UK Biobank 60,977 人）五分位全因死亡线性化为每 +10 分 HR 0.87。
        /// 单队列、62 岁人群。置信 中。
        public enum SleepRegularity {
            /// 每 +10 分的 HR。
            public static let hazardRatioPer10Points: Double = 0.87
            /// 裁定值，规格未给：对称 ±0.04，与 VO2 max 的 CI 半宽同量级。
            public static let hazardRatioCI: ClosedRange<Double> = 0.83...0.91
            public static let unitPoints: Double = 10
            public static let weight: Double = 0.5
            /// 规格 6.3：0.85（0.80–0.90）。Windred 2024 调时长后保留 83%，SRI 与时长 r = 0.13。
            public static let retention = RetentionTriple(low: 0.80, mid: 0.85, high: 0.90)
            /// 规格 6.3 参照 80。
            public static let reference: Double = 80
            /// 规格 6.3：截断 [60, 95]。
            public static let clampRange: ClosedRange<Double> = 60...95

            public static let spec = MetricHazardSpec(
                hazardRatioPerUnit: hazardRatioPer10Points,
                hazardRatioCI: hazardRatioCI,
                unitSize: unitPoints,
                baseWeight: weight,
                retention: retention,
                clampRange: clampRange
            )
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

        // MARK: 收缩压

        /// 来源：由 Lewington 2002（Lancet 360:1903）血管死亡每 +20 mmHg 约 ×2 推断全因 ≈ 1.4；仅袖带数据。置信 低。
        public enum SystolicBP {
            /// 每 +20 mmHg 的 HR。
            public static let hazardRatioPer20mmHg: Double = 1.4
            /// 裁定值，规格未给：低置信推断，取宽区间 ±0.2。
            public static let hazardRatioCI: ClosedRange<Double> = 1.2...1.6
            public static let unitMMHg: Double = 20
            public static let weight: Double = 0.5
            /// 规格 6.3：≥60 岁再乘 0.75（高龄血压与死亡的关系变平）。
            public static let seniorWeightFactor: Double = 0.75
            public static let seniorAge: Double = 60
            /// 规格 6.3：r = 1.0（血压与其余四项独立）。
            public static let retention = RetentionTriple(low: 1.0, mid: 1.0, high: 1.0)
            /// 规格 6.3 参照 120 mmHg。
            public static let reference: Double = 120
            /// 裁定值，规格未给：袖带读数的可信范围（低于 90 或高于 200 多为测量问题）。
            public static let clampRange: ClosedRange<Double> = 90...200

            public static let spec = MetricHazardSpec(
                hazardRatioPerUnit: hazardRatioPer20mmHg,
                hazardRatioCI: hazardRatioCI,
                unitSize: unitMMHg,
                baseWeight: weight,
                retention: retention,
                clampRange: clampRange
            )
        }
    }
}
