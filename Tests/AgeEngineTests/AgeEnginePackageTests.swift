import Foundation
import ModelEngine
import Testing
@testable import AgeEngine

@Suite("AgeEngine 包立项")
struct AgeEnginePackageTests {
    @Test("版本号按计划「命名与版本」表")
    func versionMatchesPlan() {
        #expect(AgeEngine.version == "3.8.0")
    }

    @Test("Which stored numbers are the formula's in force: 3.8.0 and later, compared as numbers; none from before the version was stored")
    func currentFormula() {
        for version in ["3.8.0", "3.8.1", "3.10.0", "4.0.0", AgeEngine.version] {
            #expect(AgeEngine.usesCurrentFormula(version), "\(version)")
        }
        for version in ["", "3.0.0", "3.7.0", "3.7.1", "2.19.0"] {
            #expect(!AgeEngine.usesCurrentFormula(version), "\(version)")
        }
    }

    /// A person without sleep regularity and a second one whose sleep regularity is exactly the reference.
    private static let goldenProfile = makeProfile(sex: .male, ageYears: 52)
    private static let goldenMetrics: [AgeMetric: MetricObservation] = [
        .vo2Max: MetricObservation(value: 47, posteriorSD: 1.1),
        .sleepRHR: MetricObservation(value: 57, posteriorSD: 0.9),
        .walkingSpeed: MetricObservation(value: 1.35, posteriorSD: 0.04),
    ]

    /// 阶段 7 Task 6 的版本纪律：3.4.0 只改 SRI 一项（周值的栅格与覆盖、剂量曲线、它的区间）。改动触及不到的输入上与 3.3.0 逐位相同。
    /// 金标准是 3.3.0（main 3252a45）在同一输入上算出的位模式。
    /// AgeEngine 3.7.0 removed blood pressure (the systolic metric and the hypertension notification's +2 years); on inputs without
    /// either, as here, the centre stays bit for bit that of 3.3.0–3.7.1.
    ///
    /// Since AgeEngine 3.8.0 the golden value holds the comparison arithmetic (`BaselineAgeCalculator.Legacy`): the "before" column of the
    /// table on which 3.8.0 is decided is what the app has computed, bit for bit. The old range has no comparison arithmetic; nothing shows
    /// it any more.
    @Test("The comparison arithmetic is 3.3.0–3.7.1's bit for bit, on inputs without sleep regularity and with it at the reference")
    func legacyIsWhatTheAppComputed() {
        // 3.3.0：center −0.9073379121100638（没有 SRI）。
        let goldenCenter: UInt64 = 13_829_719_829_765_808_238
        let noSRI = AgeInputs(profile: Self.goldenProfile, metrics: Self.goldenMetrics)
        #expect(BaselineAgeCalculator.Legacy.center(noSRI).bitPattern == goldenCenter)
        // SRI 恰在参照（3.3.0 是 80、3.4.0 是 81）：该项恰为 0 年，中心与 3.3.0 在 SRI 80 上的中心逐位相同。
        #expect(BaselineAgeCalculator.Legacy.center(Self.goldenAtTheSleepReference).bitPattern == goldenCenter)
    }

    private static var goldenAtTheSleepReference: AgeInputs {
        var metrics = goldenMetrics
        metrics[.sleepRegularity] = MetricObservation(value: AgeParameters.Metric.SleepRegularity.reference, posteriorSD: 2.5)
        return AgeInputs(profile: goldenProfile, metrics: metrics)
    }

    /// AgeEngine 3.8.0's own golden values: the bit patterns to change with the next version that changes a number (docs/architecture.md,
    /// section 6), beside the values an independent Python script gives.
    ///
    /// The bit patterns were read on Linux. They take the same nine logarithms as 3.3.0's golden centre and range did, which were the same
    /// on the Mac and on Linux, and otherwise only +, −, ×, ÷ and one square root, so the Mac is expected to give them too. Should it not,
    /// its values are the ones that count (`PlatformFingerprint`).
    @Test("AgeEngine 3.8.0's golden centre and range, bit for bit: a man of 52 with fitness 47, heart rate 57 and 1.35 m/s")
    func goldenValues() throws {
        let noSRI = AgeInputs(profile: Self.goldenProfile, metrics: Self.goldenMetrics)
        let center = BaselineAgeCalculator.center(noSRI)
        let interval = AgeIntervalPropagator.interval(noSRI)
        #expect(isApproximatelyEqual(center, -4.459312862919457, tolerance: 1e-12))
        #expect(isApproximatelyEqual(interval.lower, -9.190404453225515, tolerance: 1e-12))
        #expect(isApproximatelyEqual(interval.upper, 0.09526600120110951, tolerance: 1e-12))
        #expect(center.bitPattern == 13_840_078_795_219_106_844)
        #expect(interval.lower.bitPattern == 13_844_735_392_668_400_529)
        #expect(interval.upper.bitPattern == 4_591_529_059_503_331_232)

        // Sleep regularity at its reference adds exactly nothing.
        #expect(BaselineAgeCalculator.center(Self.goldenAtTheSleepReference).bitPattern == center.bitPattern)
        let contributions = BaselineAgeCalculator.contributions(Self.goldenAtTheSleepReference, b: AgeParameters.Gompertz.b, retention: .mid)
        let sri = try #require(contributions.first { $0.metric == .sleepRegularity })
        #expect(sri.years == 0 && sri.deviation == 0 && !sri.isGreyed)
    }
}
