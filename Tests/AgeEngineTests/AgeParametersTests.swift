import Foundation
import Testing
@testable import AgeEngine

/// 规格 13「版本化常量回归测试」：r、R、b、HR 表逐条钉死（避免阶段 2 审查发现的「只钉三行」）。
@Suite("AgeParameters 常量回归")
struct AgeParametersTests {

    @Test("Gompertz b = 0.09，敏感性区间 [0.085, 0.10]")
    func gompertz() {
        #expect(AgeParameters.Gompertz.b == 0.09)
        #expect(AgeParameters.Gompertz.bRange == 0.085...0.10)
        #expect(AgeParameters.Gompertz.bRange.contains(AgeParameters.Gompertz.b))
    }

    @Test("收缩表四段：<45 1.0、45–54 0.9、55–64 0.8、≥65 0.7")
    func shrinkageTable() {
        let table = AgeParameters.Shrinkage.byAge
        #expect(table.count == 4)
        #expect(table[0].lowerAge == 0 && table[0].factor == 1.0)
        #expect(table[1].lowerAge == 45 && table[1].factor == 0.9)
        #expect(table[2].lowerAge == 55 && table[2].factor == 0.8)
        #expect(table[3].lowerAge == 65 && table[3].factor == 0.7)
    }

    @Test("总偏移截断 ±10；高血压事件区间上界 +2、90 日窗")
    func clampAndHypertension() {
        #expect(AgeParameters.Clamp.totalDeltaYears == -10...10)
        #expect(AgeParameters.Hypertension.upperExtensionYears == 2)
        #expect(AgeParameters.Hypertension.recentWindowDays == 90)
    }

    // MARK: HR 表每一个数值

    @Test("VO2 max 行：HR 0.87/MET（CI 0.84–0.90）、1 MET = 3.5、w 0.6、r 0.85/0.90/1.0、截断 [15, 80]、偏置 2.6 岁、28 日过期")
    func vo2MaxRow() {
        typealias V = AgeParameters.Metric.VO2Max
        #expect(V.hazardRatioPerMET == 0.87)
        #expect(V.hazardRatioCI == 0.84...0.90)
        #expect(isApproximatelyEqual(V.metPerMLKgMin, 1.0 / 3.5, tolerance: 1e-15))
        #expect(V.weight == 0.6)
        #expect(V.retention == RetentionTriple(low: 0.85, mid: 0.90, high: 1.0))
        #expect(V.clampRange == 15...80)
        #expect(V.uncalibratedBiasYears == 2.6)
        #expect(V.staleAfterDays == 28)
        let spec = AgeParameters.Metric.spec(for: .vo2Max)
        #expect(spec.logLinear?.hazardRatioPerUnit == 0.87 && spec.logLinear?.unitSize == 1 && spec.baseWeight == 0.6)
    }

    @Test("睡眠 RHR 行：HR 1.12/10 bpm（裁定 CI 1.09–1.17）、w 0.6、r 0.65/0.75/1.0、参照 60 男 / 64 女、截断 [40, 90]")
    func sleepRHRRow() {
        typealias S = AgeParameters.Metric.SleepRHR
        #expect(S.hazardRatioPer10bpm == 1.12)
        #expect(S.hazardRatioCI == 1.09...1.17)
        #expect(S.unitBPM == 10)
        #expect(S.weight == 0.6)
        #expect(S.retention == RetentionTriple(low: 0.65, mid: 0.75, high: 1.0))
        #expect(S.referenceMale == 60 && S.referenceFemale == 64)
        #expect(S.reference(for: .male) == 60 && S.reference(for: .female) == 64)
        #expect(S.clampRange == 40...90)
        let spec = AgeParameters.Metric.spec(for: .sleepRHR)
        #expect(spec.logLinear?.hazardRatioPerUnit == 1.12 && spec.logLinear?.unitSize == 10 && spec.baseWeight == 0.6)
    }

    @Test("SRI 行（3.4.0 起分段曲线）：剂量 `.sleepRegularityCurve`、w 0.5、r 0.80/0.85/0.90、参照 81.0、截断 [60, 95]（展示护栏）、平移 ±5")
    func sleepRegularityRow() {
        typealias R = AgeParameters.Metric.SleepRegularity
        #expect(R.weight == 0.5)
        #expect(R.retention == RetentionTriple(low: 0.80, mid: 0.85, high: 0.90))
        #expect(R.reference == 81.0)
        #expect(R.clampRange == 60...95)
        #expect(R.processingShift == 5)
        let spec = AgeParameters.Metric.spec(for: .sleepRegularity)
        #expect(spec.dose == .sleepRegularityCurve && spec.logLinear == nil && spec.baseWeight == 0.5)
        // 3.3.0 的线性只留作对照。
        #expect(R.Legacy.hazardRatioPer10Points == 0.87 && R.Legacy.unitPoints == 10 && R.Legacy.reference == 80)
        // 一致性检查的端到端斜率：ln(0.70) / (89.80 − 65.10)。
        #expect(isApproximatelyEqual(R.linearisedLnHazardRatioPerPoint, log(0.70) / 24.7, tolerance: 1e-15))
    }

    @Test("步速行：HR 0.88/0.1 m/s（CI 0.87–0.90）、w 0/0.3/0.5 按 50、65 分段、r 0.50/0.55/0.70、参照 1.3、截断 [0.8, 1.6]")
    func walkingSpeedRow() {
        typealias W = AgeParameters.Metric.WalkingSpeed
        #expect(W.hazardRatioPer0_1MPS == 0.88)
        #expect(W.hazardRatioCI == 0.87...0.90)
        #expect(W.unitMetersPerSecond == 0.1)
        #expect(W.weightUnder50 == 0 && W.weight50To64 == 0.3 && W.weightFrom65 == 0.5)
        #expect(W.weightAge50 == 50 && W.weightAge65 == 65)
        #expect(W.retention == RetentionTriple(low: 0.50, mid: 0.55, high: 0.70))
        #expect(W.reference == 1.3)
        #expect(W.clampRange == 0.8...1.6)
        let spec = AgeParameters.Metric.spec(for: .walkingSpeed)
        #expect(spec.logLinear?.hazardRatioPerUnit == 0.88 && spec.logLinear?.unitSize == 0.1 && spec.baseWeight == 0.5)
    }

    @Test("血压行：HR 1.4/20 mmHg（裁定 CI 1.2–1.6）、w 0.5、≥60 岁 ×0.75、r 1.0/1.0/1.0、参照 120、截断 [90, 200]")
    func systolicBPRow() {
        typealias B = AgeParameters.Metric.SystolicBP
        #expect(B.hazardRatioPer20mmHg == 1.4)
        #expect(B.hazardRatioCI == 1.2...1.6)
        #expect(B.unitMMHg == 20)
        #expect(B.weight == 0.5)
        #expect(B.seniorWeightFactor == 0.75 && B.seniorAge == 60)
        #expect(B.retention == RetentionTriple(low: 1.0, mid: 1.0, high: 1.0))
        #expect(B.reference == 120)
        #expect(B.clampRange == 90...200)
        let spec = AgeParameters.Metric.spec(for: .systolicBP)
        #expect(spec.logLinear?.hazardRatioPerUnit == 1.4 && spec.logLinear?.unitSize == 20 && spec.baseWeight == 0.5)
    }

    @Test("每行 HR 点估计落在自己的 CI 内，截断区间包含参照点")
    func rowsAreInternallyConsistent() {
        for metric in AgeMetric.allCases {
            guard let linear = AgeParameters.Metric.spec(for: metric).logLinear else {
                #expect(metric == .sleepRegularity, "只有 SRI 是曲线剂量")
                continue
            }
            #expect(linear.hazardRatioCI.contains(linear.hazardRatioPerUnit), "\(metric)")
        }
        #expect(AgeParameters.Metric.SleepRHR.clampRange.contains(60) && AgeParameters.Metric.SleepRHR.clampRange.contains(64))
        #expect(AgeParameters.Metric.SleepRegularity.clampRange.contains(81))
        #expect(AgeParameters.Metric.WalkingSpeed.clampRange.contains(1.3))
        #expect(AgeParameters.Metric.SystolicBP.clampRange.contains(120))
        // HUNT 常模全部落在 VO2 max 截断区间内
        for row in AgeParameters.Norms.hunt {
            #expect(AgeParameters.Metric.VO2Max.clampRange.contains(row.male) && AgeParameters.Metric.VO2Max.clampRange.contains(row.female))
        }
    }

    // MARK: 相关矩阵与边际 ln HR

    @Test("相关矩阵 5×5：对角 1、对称、十个非对角值逐个钉死")
    func correlationMatrix() {
        typealias C = AgeParameters.Correlation
        let r = C.matrix
        #expect(r.count == 5 && r.allSatisfy { $0.count == 5 })
        for i in 0..<5 {
            #expect(r[i][i] == 1)
            for j in 0..<5 { #expect(r[i][j] == r[j][i]) }
        }
        let vo2 = C.Axis.vo2Max.rawValue, rhr = C.Axis.sleepRHR.rawValue, steps = C.Axis.steps.rawValue
        let speed = C.Axis.walkingSpeed.rawValue, sri = C.Axis.sleepRegularity.rawValue
        #expect(r[vo2][rhr] == 0.30)
        #expect(r[vo2][steps] == 0.35)
        #expect(r[vo2][speed] == 0.50)
        #expect(r[vo2][sri] == 0.10)
        #expect(r[rhr][steps] == 0.20)
        #expect(r[rhr][speed] == 0.15)
        #expect(r[rhr][sri] == 0.10)
        #expect(r[steps][speed] == 0.30)
        #expect(r[steps][sri] == 0.15)
        #expect(r[speed][sri] == 0.05)
        #expect(C.Axis.allCases.map(\.rawValue) == [0, 1, 2, 3, 4])
    }

    @Test("边际 ln HR/SD 按有利方向对齐（全负）：−0.27852、−0.09066、−0.2625、−0.25567、−0.17328（SRI 3.4.0 起取曲线端到端斜率）")
    func marginalLnHRPerSD() {
        typealias C = AgeParameters.Correlation
        #expect(C.populationSD == [7.0, 8, 3_500, 0.2, 12])
        #expect(C.stepsLnHRPer1000Steps == -0.075)
        let beta = C.marginalLnHRPerSD
        #expect(beta.count == 5)
        #expect(beta.allSatisfy { $0 < 0 })
        // ln(0.87) × 2 = −0.278524；−ln(1.12) × 0.8 = −0.090663；−0.075 × 3.5 = −0.2625；ln(0.88) × 2 = −0.255667；
        // ln(0.70) / (89.80 − 65.10) × 12 = −0.173283（3.3.0 的线性 ln(0.87) × 1.2 = −0.167114）
        #expect(isApproximatelyEqual(beta[0], -0.278524, tolerance: 1e-5))
        #expect(isApproximatelyEqual(beta[1], -0.090663, tolerance: 1e-5))
        #expect(isApproximatelyEqual(beta[2], -0.2625, tolerance: 1e-12))
        #expect(isApproximatelyEqual(beta[3], -0.255667, tolerance: 1e-5))
        #expect(isApproximatelyEqual(beta[4], -0.173283, tolerance: 1e-5))
    }

    @Test("经验保留比向量 [0.90, 0.75, 0.50, 0.55, 0.85]、容差 0.2、钳制 [0.3, 1.0]")
    func empiricalRetentionAndTolerance() {
        typealias C = AgeParameters.Correlation
        #expect(C.empiricalRetention == [0.90, 0.75, 0.50, 0.55, 0.85])
        #expect(C.tolerance == 0.2)
        #expect(C.jointRetentionClamp == 0.3...1.0)
        // 经验向量直接引用 HR 表与步数当量表的 r mid（上面钉的是值），轴序与 `Axis` 一致：
        #expect(C.empiricalRetention[C.Axis.steps.rawValue] == AgeParameters.Microlife.Steps.retention.mid)
    }
}
