import Foundation
import Testing
import ModelEngine
import VitalsCore
@testable import AgeEngine

/// 规格 6.6 的每日结算：中心值、四角区间、分项、TRAVEL、部分标志、28 天滚动均值。
@Suite("DailyMicrolifeSettler")
struct DailyMicrolifeSettlerTests {

    /// 35 岁男、k = 48/45。
    private let profile = makeProfile(sex: .male, ageYears: 35)
    private let table = makeSpiegelhalterTable()
    private let k = 48.0 / 45.0

    private func settle(steps: Double?, hours: Double?, labels: Set<ContextLabel> = [], profile: UserProfile? = nil, table: LifeTable? = nil) -> DailyMicrolives {
        DailyMicrolifeSettler.settle(
            steps: steps, totalSleepTime: hours.map { $0 * 3_600 }, labels: labels,
            profile: profile ?? self.profile, lifeTable: table ?? self.table
        )
    }

    @Test("中心值与分项：10,000 步 + 7 h → +0.7467（步数项）；2,000 步 + 5 h → −0.4715 睡眠 + −0.5867 步数 = −1.0581")
    func centerAndComponents() {
        let good = settle(steps: 10_000, hours: 7)
        #expect(isApproximatelyEqual(good.value, 0.7466666666666666, tolerance: 1e-12))
        #expect(good.sleepComponent == 0)
        #expect(isApproximatelyEqual(good.stepsComponent, 0.7466666666666666, tolerance: 1e-12))
        #expect(!good.isPartial && good.isEvaluable)

        let poor = settle(steps: 2_000, hours: 5)
        #expect(isApproximatelyEqual(poor.sleepComponent, -k * 0.85 * 0.4 * 1.3, tolerance: 1e-12))
        #expect(isApproximatelyEqual(poor.stepsComponent, -k * 0.5 * 0.5 * 2.2, tolerance: 1e-12))
        #expect(isApproximatelyEqual(poor.value, -1.0581333333333334, tolerance: 1e-12))
        #expect(isApproximatelyEqual(poor.value, poor.sleepComponent + poor.stepsComponent, tolerance: 1e-12))

        // 7,000 步在 6,000–8,000 段中点：years −0.85 → +0.2267
        #expect(isApproximatelyEqual(settle(steps: 7_000, hours: 7).value, 0.22666666666666666, tolerance: 1e-12))
    }

    @Test("四角区间包含中心且经截断：r ∈ {0.3, 0.6} × b ∈ {0.085, 0.10}")
    func cornersContainCenterAndClamp() {
        let good = settle(steps: 10_000, hours: 7)
        // 步数项 Δ(r) = r × 0.5 × (−2.8)；ML = −k × Δ × 0.09/b：最小 r 0.3 / b 0.10，最大 r 0.6 / b 0.085
        #expect(isApproximatelyEqual(good.lower, k * 0.3 * 0.5 * 2.8 * 0.9, tolerance: 1e-12))
        #expect(isApproximatelyEqual(good.upper, k * 0.6 * 0.5 * 2.8 * 0.09 / 0.085, tolerance: 1e-12))
        #expect(good.lower <= good.value && good.value <= good.upper)

        let poor = settle(steps: 2_000, hours: 5)
        #expect(isApproximatelyEqual(poor.lower, -k * (0.6 * 0.5 * 2.2 + 0.442) * 0.09 / 0.085, tolerance: 1e-12))
        #expect(isApproximatelyEqual(poor.upper, -k * (0.3 * 0.5 * 2.2 + 0.442) * 0.9, tolerance: 1e-12))
        #expect(poor.lower <= poor.value && poor.value <= poor.upper)

        // 只有睡眠项时 r 不变（0.85 三端同值），区间只来自 b
        let sleepOnly = settle(steps: nil, hours: 5)
        #expect(isApproximatelyEqual(sleepOnly.lower, -k * 0.442 * 0.09 / 0.085, tolerance: 1e-12))
        #expect(isApproximatelyEqual(sleepOnly.upper, -k * 0.442 * 0.9, tolerance: 1e-12))

        // 截断：常数寿命表 RLE 4 年 → k = 12，2,000 步 + 5 h 的中心与两端都到 −5；10,000 步 + 7 h 上端到 5、下端 4.536 未截
        let capped = settle(steps: 2_000, hours: 5, table: makeFlatTable(rle: 4))
        #expect(capped.value == -5 && capped.lower == -5 && capped.upper == -5)
        #expect(isApproximatelyEqual(capped.sleepComponent, -12 * 0.442, tolerance: 1e-12), "分项不截断")
        #expect(isApproximatelyEqual(capped.stepsComponent, -12 * 0.55, tolerance: 1e-12), "分项不截断")
        let cappedGood = settle(steps: 10_000, hours: 7, table: makeFlatTable(rle: 4))
        #expect(cappedGood.value == 5 && cappedGood.upper == 5)
        #expect(isApproximatelyEqual(cappedGood.lower, 4.536, tolerance: 1e-9))
        #expect(isApproximatelyEqual(cappedGood.stepsComponent, 8.4, tolerance: 1e-12))
    }

    @Test("TRAVEL 日不可评估但数值仍算；其他标签照常结算")
    func travelIsNotEvaluable() {
        let travel = settle(steps: 10_000, hours: 7, labels: [.travel, .late])
        let plain = settle(steps: 10_000, hours: 7)
        #expect(!travel.isEvaluable)
        #expect(travel.value == plain.value && travel.lower == plain.lower && travel.upper == plain.upper)
        #expect(travel.stepsComponent == plain.stepsComponent)
        for label in [ContextLabel.exogenous, .training, .transientImmune, .late, .weekend, .luteal] {
            #expect(settle(steps: 10_000, hours: 7, labels: [label]).isEvaluable, "\(label)")
        }
    }

    @Test("步数或睡眠缺失标部分，缺失项记 0")
    func partialDays() {
        let noSteps = settle(steps: nil, hours: 5)
        #expect(noSteps.isPartial && noSteps.stepsComponent == 0)
        #expect(isApproximatelyEqual(noSteps.value, -k * 0.442, tolerance: 1e-12))
        let noSleep = settle(steps: 10_000, hours: nil)
        #expect(noSleep.isPartial && noSleep.sleepComponent == 0)
        #expect(isApproximatelyEqual(noSleep.value, k * 0.7, tolerance: 1e-12))
        let nothing = settle(steps: nil, hours: nil)
        #expect(nothing.isPartial && nothing.value == 0 && nothing.lower == 0 && nothing.upper == 0)
    }

    @Test("≥60 岁结算用平移表并含收缩：65 岁男 6,000 步 = 常数表下 35 岁 8,000 步 × 0.7")
    func seniorUsesShiftedTableAndShrinkage() {
        let flat = makeFlatTable(rle: 48)
        let senior = settle(steps: 6_000, hours: 7, profile: makeProfile(sex: .male, ageYears: 65), table: flat)
        let young = settle(steps: 8_000, hours: 7, profile: makeProfile(sex: .male, ageYears: 35), table: flat)
        #expect(isApproximatelyEqual(senior.value, young.value * 0.7, tolerance: 1e-12))
        #expect(isApproximatelyEqual(young.value, 0.25 * 1.7, tolerance: 1e-12))
    }

    // MARK: 28 天滚动均值

    private func day(_ value: Double, evaluable: Bool = true) -> DailyMicrolives {
        DailyMicrolives(
            value: value, lower: value - 0.1, upper: value + 0.1,
            sleepComponent: 0, stepsComponent: value, isEvaluable: evaluable, isPartial: false
        )
    }

    @Test("28 天均值只计可评估日且不足 14 天为 nil")
    func rollingMeanSkipsTravelAndNeedsFourteen() throws {
        // 28 天：14 天 +1、14 天 −0.5 → 均值 0.25
        let plain = Array(repeating: day(1), count: 14) + Array(repeating: day(-0.5), count: 14)
        let plainMean = try #require(DailyMicrolifeSettler.rollingMean28(plain))
        #expect(isApproximatelyEqual(plainMean, 0.25, tolerance: 1e-12))

        // 14 天 TRAVEL（值 −4，若被计入会把均值拉到负）+ 14 天 +1 → 只计 14 个可评估日 = 1.0
        let withTravel = Array(repeating: day(-4, evaluable: false), count: 14) + Array(repeating: day(1), count: 14)
        let travelMean = try #require(DailyMicrolifeSettler.rollingMean28(withTravel))
        #expect(isApproximatelyEqual(travelMean, 1.0, tolerance: 1e-12))

        // 15 天 TRAVEL + 13 天可评估 → nil（不补零、不记负）
        let tooFew = Array(repeating: day(-4, evaluable: false), count: 15) + Array(repeating: day(1), count: 13)
        #expect(DailyMicrolifeSettler.rollingMean28(tooFew) == nil)
        #expect(DailyMicrolifeSettler.rollingMean28([]) == nil)
        #expect(DailyMicrolifeSettler.rollingMean28(Array(repeating: day(2), count: 13)) == nil)
        #expect(DailyMicrolifeSettler.rollingMean28(Array(repeating: day(2), count: 14)) == 2)
    }

    @Test("是均值不是求和；多于 28 条只取最近 28 条")
    func rollingMeanIsMeanNotSum() {
        let days = Array(repeating: day(0.5), count: 28)
        #expect(DailyMicrolifeSettler.rollingMean28(days) == 0.5)
        // 前面塞 10 天 +5：若没截到最近 28 条，均值会变大
        let longer = Array(repeating: day(5), count: 10) + days
        #expect(DailyMicrolifeSettler.rollingMean28(longer) == 0.5)
    }

    @Test("DailyMicrolives Codable 往返")
    func codable() throws {
        let value = settle(steps: 2_000, hours: 5, labels: [.travel])
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(value)
        #expect(try JSONDecoder().decode(DailyMicrolives.self, from: data) == value)
        let json = try #require(String(data: data, encoding: .utf8))
        #expect(json.contains("\"isEvaluable\":false"))
        #expect(json.contains("\"isPartial\":false"))
    }
}
