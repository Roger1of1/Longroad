import Foundation
import ModelEngine
import Testing
@testable import AgeEngine

@Suite("AgeEngine 包立项")
struct AgeEnginePackageTests {
    @Test("版本号按计划「命名与版本」表")
    func versionMatchesPlan() {
        #expect(AgeEngine.version == "3.7.0")
    }

    /// 阶段 7 Task 6 的版本纪律：3.4.0 只改 SRI 一项（周值的栅格与覆盖、剂量曲线、它的区间）。改动触及不到的输入上与 3.3.0 逐位相同。
    /// 金标准是 3.3.0（main 3252a45）在同一输入上算出的位模式。
    /// AgeEngine 3.7.0 removed blood pressure (the systolic metric and the hypertension notification's +2 years); on inputs without
    /// either, as here, the centre and the interval stay bit for bit those of 3.3.0–3.6.0.
    @Test("AgeEngine 3.4.0 起在无漏戴、SRI 恰为参照值的输入上与 3.3.0 的年龄逐位相同；没有 SRI 时中心与区间都逐位相同（3.5.0 不动基准年龄的式子；3.7.0 在没有血压的输入上也不动）")
    func unchangedWhereTheChangeCannotReach() throws {
        let base: [AgeMetric: MetricObservation] = [
            .vo2Max: MetricObservation(value: 47, posteriorSD: 1.1),
            .sleepRHR: MetricObservation(value: 57, posteriorSD: 0.9),
            .walkingSpeed: MetricObservation(value: 1.35, posteriorSD: 0.04),
        ]
        let profile = makeProfile(sex: .male, ageYears: 52)
        // 3.3.0：center −0.9073379121100638，区间 [−4.251204971312153, 2.372530977812668]（没有 SRI）。
        let goldenCenter: UInt64 = 13_829_719_829_765_808_238
        let noSRI = AgeInputs(profile: profile, metrics: base)
        #expect(BaselineAgeCalculator.center(noSRI).bitPattern == goldenCenter)
        let interval = AgeIntervalPropagator.interval(noSRI)
        #expect(interval.lower.bitPattern == 13_839_844_486_563_332_965)
        #expect(interval.upper.bitPattern == 4_612_524_883_613_818_453)
        // SRI 恰在参照（3.3.0 是 80、3.4.0 是 81）：该项恰为 0 年，中心与 3.3.0 在 SRI 80 上的中心逐位相同。
        var atReference = base
        atReference[.sleepRegularity] = MetricObservation(value: AgeParameters.Metric.SleepRegularity.reference, posteriorSD: 2.5)
        let inputs = AgeInputs(profile: profile, metrics: atReference)
        #expect(BaselineAgeCalculator.center(inputs).bitPattern == goldenCenter)
        let sri = try #require(BaselineAgeCalculator.contributions(inputs, b: AgeParameters.Gompertz.b, retention: .mid)
            .first { $0.metric == .sleepRegularity })
        #expect(sri.years == 0 && sri.deviation == 0 && !sri.isGreyed)
    }
}
