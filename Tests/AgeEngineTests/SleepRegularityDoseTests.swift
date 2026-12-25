import Foundation
import ModelEngine
import Testing
@testable import AgeEngine

/// SRI 剂量曲线（阶段 7 Task 6，AgeEngine 3.4.0，裁定 R-P7-8）：Windred 2024 五分位中位为节点的分段对数线性，两端平坦，参照队列中位 81。
@Suite("SleepRegularityDose：Windred 2024 五分位的分段剂量")
struct SleepRegularityDoseTests {

    private typealias R = AgeParameters.Metric.SleepRegularity
    private let b = AgeParameters.Gompertz.b

    private func years(_ sri: Double) -> Double {
        SleepRegularityDose.years(sri: sri, retention: R.retention.mid, weight: R.weight, b: b)
    }

    @Test("节点逐项钉住原文：Table 1 五分位中位 65.10 / 75.62 / 80.99 / 85.22 / 89.80，Table 2 全调整 HR 1 / 0.80 / 0.75 / 0.72 / 0.70，参照 81.0")
    func knotsMatchWindred() {
        #expect(SleepRegularityDose.knots.map(\.sri) == [65.10, 75.62, 80.99, 85.22, 89.80])
        #expect(SleepRegularityDose.knots.map(\.hazardRatio) == [1.00, 0.80, 0.75, 0.72, 0.70])
        #expect(R.knotHazardRatioCI == [1...1, 0.69...0.93, 0.64...0.88, 0.61...0.84, 0.59...0.83])
        #expect(SleepRegularityDose.referenceSRI == 81.0)
        for (knot, ci) in zip(R.knots, R.knotHazardRatioCI) {
            #expect(ci.contains(knot.hazardRatio))
        }
        #expect(R.spec.dose == .sleepRegularityCurve && R.spec.logLinear == nil)
    }

    @Test("剂量：Q5 中位以上 ln HR 不再下降（平坦），Q1 中位以下也平坦")
    func flatBeyondOuterKnots() {
        let q5 = SleepRegularityDose.lnHazardRatio(sri: 89.80)
        #expect(q5 == log(0.70))
        for sri in [89.81, 92, 95, 100] {
            #expect(SleepRegularityDose.lnHazardRatio(sri: sri) == q5, "\(sri)")
            #expect(years(sri) == years(89.80), "\(sri)")
        }
        for sri in [0, 40, 60, 65.09, 65.10] {
            #expect(SleepRegularityDose.lnHazardRatio(sri: sri) == 0, "\(sri)")
        }
    }

    @Test("剂量：参照 SRI 处年数为 0；低于参照为正（偏老）、高于为负（偏年轻）")
    func zeroAtReference() {
        #expect(years(81.0) == 0)
        for set in RetentionSet.allCases {
            for bValue in [0.085, 0.09, 0.10] {
                #expect(SleepRegularityDose.years(sri: 81.0, retention: R.retention[set], weight: R.weight, b: bValue) == 0)
            }
        }
        #expect(years(70) > 0 && years(88) < 0)
        // 70 分：ln HR 在 Q1–Q2 段内 (70 − 65.10)/(75.62 − 65.10) 处，参照在 Q3–Q4 段起点之后 0.01 分。
        let lnAt70 = log(0.80) * (70 - 65.10) / (75.62 - 65.10)
        let lnAtReference = log(0.75) + (log(0.72) - log(0.75)) * (81.0 - 80.99) / (85.22 - 80.99)
        // The factor is 0.8 since AgeEngine 3.8.0 (0.5 before: 0.868147 years, `SRITallyTests`); the curve and its reference are the same.
        #expect(isApproximatelyEqual(years(70), 0.85 * 0.8 * (lnAt70 - lnAtReference) / 0.09, tolerance: 1e-12))
        #expect(isApproximatelyEqual(years(70), 1.389035, tolerance: 1e-6))
    }

    @Test("剂量：Q1–Q5 之间单调不增、分段线性（段中点 = 两端均值）、节点处连续")
    func monotonePiecewiseLinearContinuous() {
        var previous = Double.infinity
        for step in 0...400 {
            let sri = 60 + Double(step) * 0.1
            let value = SleepRegularityDose.lnHazardRatio(sri: sri)
            #expect(value <= previous + 1e-15, "\(sri)")
            previous = value
        }
        let knots = SleepRegularityDose.knots
        for index in 0..<(knots.count - 1) {
            let left = knots[index], right = knots[index + 1]
            let mid = SleepRegularityDose.lnHazardRatio(sri: (left.sri + right.sri) / 2)
            #expect(isApproximatelyEqual(mid, (log(left.hazardRatio) + log(right.hazardRatio)) / 2, tolerance: 1e-12))
        }
        for knot in knots {
            let exact = SleepRegularityDose.lnHazardRatio(sri: knot.sri)
            #expect(isApproximatelyEqual(exact, log(knot.hazardRatio), tolerance: 1e-15))
            #expect(isApproximatelyEqual(SleepRegularityDose.lnHazardRatio(sri: knot.sri - 1e-9), exact, tolerance: 1e-9))
            #expect(isApproximatelyEqual(SleepRegularityDose.lnHazardRatio(sri: knot.sri + 1e-9), exact, tolerance: 1e-9))
        }
        // CI 的两条曲线同样单调、夹住点估计。
        for step in 0...40 {
            let sri = 60 + Double(step)
            let point = SleepRegularityDose.lnHazardRatio(sri: sri, curve: .point)
            #expect(SleepRegularityDose.lnHazardRatio(sri: sri, curve: .lowerConfidence) <= point + 1e-15)
            #expect(SleepRegularityDose.lnHazardRatio(sri: sri, curve: .upperConfidence) >= point - 1e-15)
        }
    }

    @Test("处理方式平移：节点与参照整体右移 s ⇔ 在 SRI − s 处求值、参照不动")
    func shiftEquivalence() {
        for sri in [66.0, 72, 81, 84, 90] {
            let shifted = SleepRegularityDose.years(sri: sri, retention: 0.85, weight: 0.5, b: b, curve: .point, shift: 5)
            #expect(shifted == SleepRegularityDose.years(sri: sri - 5, retention: 0.85, weight: 0.5, b: b), "\(sri)")
        }
        // 参照处 s = ±5 不为 0（刻度之差本身就是不确定性）。
        #expect(SleepRegularityDose.years(sri: 81, retention: 0.85, weight: 0.5, b: b, curve: .point, shift: 5) > 0)
        #expect(SleepRegularityDose.years(sri: 81, retention: 0.85, weight: 0.5, b: b, curve: .point, shift: -5) < 0)
    }

    @Test("3.3.0 的线性剂量逐位保留（只供对照）：r · w · ln(0.87)/b/10 · (截断 SRI − 80)")
    func legacyLinearYears() {
        let yearsPerPoint = log(0.87) / 0.09 / 10
        #expect(SleepRegularityDose.legacyLinearYears(sri: 70, retention: 0.85, weight: 0.5, b: 0.09) == 0.85 * 0.5 * yearsPerPoint * -10)
        #expect(SleepRegularityDose.legacyLinearYears(sri: 80, retention: 0.85, weight: 0.5, b: 0.09) == 0)
        #expect(SleepRegularityDose.legacyLinearYears(sri: 40, retention: 0.85, weight: 0.5, b: 0.09)
            == SleepRegularityDose.legacyLinearYears(sri: 60, retention: 0.85, weight: 0.5, b: 0.09))
        // 中位以上：旧线性一直往下走（95 分 −1.97 岁），新曲线在 89.80 处就平了。
        #expect(SleepRegularityDose.legacyLinearYears(sri: 95, retention: 0.85, weight: 0.5, b: 0.09) < years(95))
    }
}
