import Foundation
import Testing
import ModelEngine
@testable import AgeEngine

/// 规格 13「换算金标准测试」：k 与 Spiegelhalter 2012 对拍；行为项当量、截断、粒度。
@Suite("MicrolifeConverter")
struct MicrolifeConverterTests {

    // MARK: k

    @Test("k 校验 35 岁男 RLE 45 年 ≈ 1.07（= 17,532 / (45 × 365.25) = 48/45）")
    func kAtSpiegelhalterAnchor() {
        let k = MicrolifeConverter.k(ageYears: 35, sex: .male, lifeTable: makeSpiegelhalterTable())
        #expect(isApproximatelyEqual(k, 1.07, tolerance: 0.01))
        #expect(isApproximatelyEqual(k, 48.0 / 45.0, tolerance: 1e-12))
        // 内置 GB 表（Spiegelhalter 的英国口径）同样落在 1.07 附近
        let gb = try? LifeTable.bundled(region: "GB")
        #expect(gb != nil)
        if let gb {
            #expect(isApproximatelyEqual(MicrolifeConverter.k(ageYears: 35, sex: .male, lifeTable: gb), 1.07, tolerance: 0.04))
        }
    }

    @Test("k 在 25 岁与 45 岁落在原文 ±20% 区间——用内置 GB 表：25 岁 ≈ 0.89、45 岁 ≈ 1.23（规格 ≈ 0.85 / ≈ 1.2）")
    func kWithinTwentyPercentAcrossAges() throws {
        let gb = try LifeTable.bundled(region: "GB")
        let anchor = 48.0 / 45.0
        let k25 = MicrolifeConverter.k(ageYears: 25, sex: .male, lifeTable: gb)
        let k45 = MicrolifeConverter.k(ageYears: 45, sex: .male, lifeTable: gb)
        #expect(isApproximatelyEqual(k25, 48.0 / 53.93, tolerance: 1e-9))
        #expect(isApproximatelyEqual(k45, 0.9 * 48.0 / 34.98, tolerance: 1e-9))
        #expect(k25 >= anchor * 0.8 && k25 <= anchor * 1.2)
        #expect(k45 >= anchor * 0.8 && k45 <= anchor * 1.2)
        #expect(k25 < anchor && anchor < k45)
    }

    @Test("k 含收缩 s(age)：常数寿命表下 65 岁 = 0.7 × <45 岁；女性走女性列")
    func kUsesShrinkageAndSex() {
        let flat = makeFlatTable(rle: 48)
        #expect(isApproximatelyEqual(MicrolifeConverter.k(ageYears: 30, sex: .male, lifeTable: flat), 1.0, tolerance: 1e-12))
        #expect(isApproximatelyEqual(MicrolifeConverter.k(ageYears: 50, sex: .male, lifeTable: flat), 0.9, tolerance: 1e-12))
        #expect(isApproximatelyEqual(MicrolifeConverter.k(ageYears: 65, sex: .female, lifeTable: flat), 0.7, tolerance: 1e-12))
        let table = makeSpiegelhalterTable()
        #expect(isApproximatelyEqual(MicrolifeConverter.k(ageYears: 35, sex: .female, lifeTable: table), 1.0, tolerance: 1e-12))
    }

    /// Until AgeEngine 3.7.1 body age and microlives read the same s(age). 3.8.0 took it out of body age only: the daily number the figure
    /// and the notes go by must not move. The bit patterns are what 3.7.1's sources give for the same inputs, and a Python script that shares
    /// no code with the engine gives them too; nothing here calls the platform's math library.
    @Test("Bit for bit what they were: k and a day of 3,000 steps and 5.5 h of sleep, at 30, 50, 60 and 70")
    func unchangedByTheBodyAgeFormula() {
        let table = makeFlatTable(rle: 41.7)
        let golden: [(age: Double, k: UInt64, day: UInt64)] = [
            (30, 4_607_862_818_743_720_864, 13_831_193_383_601_928_081),   // 1.15108, −1.14187
            (50, 4_607_344_418_786_613_469, 13_830_679_130_844_477_545),   // 1.03597, −1.02768
            (60, 4_606_469_618_858_994_739, 13_827_494_340_707_988_262),   // 0.92086, −0.66026
            (70, 4_605_432_818_944_779_948, 13_826_750_955_169_496_257),   // 0.80576, −0.57773
        ]
        for row in golden {
            for sex in Sex.allCases {
                #expect(MicrolifeConverter.k(ageYears: row.age, sex: sex, lifeTable: table).bitPattern == row.k, "\(row.age)")
                let day = DailyMicrolifeSettler.settle(
                    steps: 3_000, totalSleepTime: 5.5 * 3_600, labels: [], profile: makeProfile(sex: sex, ageYears: row.age), lifeTable: table
                )
                #expect(day.value.bitPattern == row.day, "\(row.age): \(day.value)")
            }
        }
    }

    // MARK: 步数当量

    @Test("步数当量结算版在 0–4000 为常数、≥10000 封顶；节点间线性")
    func stepsSettlementTable() {
        for steps in [0.0, 1_000, 2_500, 3_999, 4_000] {
            #expect(MicrolifeConverter.stepsYears(steps: steps, ageYears: 35) == 2.2, "\(steps) 步")
        }
        #expect(MicrolifeConverter.stepsYears(steps: 6_000, ageYears: 35) == 0)
        #expect(MicrolifeConverter.stepsYears(steps: 8_000, ageYears: 35) == -1.7)
        for steps in [10_000.0, 12_000, 30_000] {
            #expect(MicrolifeConverter.stepsYears(steps: steps, ageYears: 35) == -2.8, "\(steps) 步")
        }
        #expect(isApproximatelyEqual(MicrolifeConverter.stepsYears(steps: 5_000, ageYears: 35), 1.1, tolerance: 1e-12))
        #expect(isApproximatelyEqual(MicrolifeConverter.stepsYears(steps: 7_000, ageYears: 35), -0.85, tolerance: 1e-12))
        #expect(isApproximatelyEqual(MicrolifeConverter.stepsYears(steps: 9_000, ageYears: 35), -2.25, tolerance: 1e-12))
        // 59.99 岁仍用原表
        #expect(MicrolifeConverter.stepsYears(steps: 6_000, ageYears: 59.99) == 0)
    }

    @Test("≥60 岁阶梯整体左移 2000 步：6,000 步 = <60 岁的 8,000 步；≤2,000 常数、≥8,000 封顶")
    func stepsShiftOver60() {
        for steps in [0.0, 2_000, 4_000, 6_000, 8_000, 10_000, 5_000, 7_000] {
            #expect(
                MicrolifeConverter.stepsYears(steps: steps, ageYears: 60) == MicrolifeConverter.stepsYears(steps: steps + 2_000, ageYears: 35),
                "\(steps) 步"
            )
        }
        #expect(MicrolifeConverter.stepsYears(steps: 6_000, ageYears: 65) == -1.7)
        #expect(MicrolifeConverter.stepsYears(steps: 2_000, ageYears: 65) == 2.2)
        #expect(MicrolifeConverter.stepsYears(steps: 1_000, ageYears: 65) == 2.2)
        #expect(MicrolifeConverter.stepsYears(steps: 8_000, ageYears: 65) == -2.8)
        #expect(MicrolifeConverter.stepsYears(steps: 9_500, ageYears: 65) == -2.8)
        let knots = MicrolifeConverter.settlementKnots(ageYears: 70)
        #expect(knots.map(\.steps) == [2_000, 4_000, 6_000, 8_000])
        #expect(knots.map(\.years) == [2.2, 0, -1.7, -2.8])
    }

    @Test("画面版节点：首点 (0, +3.0) 加结算版四点；≥60 岁后四点平移、首点仍 0")
    func sceneKnots() {
        let young = MicrolifeConverter.sceneKnots(ageYears: 35)
        #expect(young.map(\.steps) == [0, 4_000, 6_000, 8_000, 10_000])
        #expect(young.map(\.years) == [3.0, 2.2, 0, -1.7, -2.8])
        let senior = MicrolifeConverter.sceneKnots(ageYears: 60)
        #expect(senior.map(\.steps) == [0, 2_000, 4_000, 6_000, 8_000])
        #expect(senior.map(\.years) == [3.0, 2.2, 0, -1.7, -2.8])
    }

    // MARK: 睡眠当量

    @Test("短睡 +1.3、6–8.5 h 为 0、长睡为 0")
    func sleepTable() {
        #expect(MicrolifeConverter.sleepYears(totalSleepTime: 0) == 1.3)
        #expect(MicrolifeConverter.sleepYears(totalSleepTime: 5.99 * 3_600) == 1.3)
        #expect(MicrolifeConverter.sleepYears(totalSleepTime: 6 * 3_600) == 0)
        #expect(MicrolifeConverter.sleepYears(totalSleepTime: 7.5 * 3_600) == 0)
        #expect(MicrolifeConverter.sleepYears(totalSleepTime: 8.5 * 3_600) == 0)
        #expect(MicrolifeConverter.sleepYears(totalSleepTime: 8.51 * 3_600) == 0)
        #expect(MicrolifeConverter.sleepYears(totalSleepTime: 12 * 3_600) == 0)
    }

    // MARK: Σ r·w·years

    @Test("behaviorDeltaYears = Σ r·w·years，缺失项记 0，三个保留比集合")
    func behaviorDelta() {
        // 2,000 步（+2.2）+ 5 h（+1.3）：mid = 0.5×0.5×2.2 + 0.85×0.4×1.3
        let mid = MicrolifeConverter.behaviorDeltaYears(steps: 2_000, totalSleepTime: 5 * 3_600, ageYears: 35, retention: .mid)
        #expect(isApproximatelyEqual(mid, 0.55 + 0.442, tolerance: 1e-12))
        let low = MicrolifeConverter.behaviorDeltaYears(steps: 2_000, totalSleepTime: 5 * 3_600, ageYears: 35, retention: .low)
        #expect(isApproximatelyEqual(low, 0.3 * 0.5 * 2.2 + 0.442, tolerance: 1e-12))
        let high = MicrolifeConverter.behaviorDeltaYears(steps: 2_000, totalSleepTime: 5 * 3_600, ageYears: 35, retention: .high)
        #expect(isApproximatelyEqual(high, 0.6 * 0.5 * 2.2 + 0.442, tolerance: 1e-12))
        // 缺失项记 0
        #expect(isApproximatelyEqual(
            MicrolifeConverter.behaviorDeltaYears(steps: nil, totalSleepTime: 5 * 3_600, ageYears: 35, retention: .mid), 0.442, tolerance: 1e-12
        ))
        #expect(isApproximatelyEqual(
            MicrolifeConverter.behaviorDeltaYears(steps: 10_000, totalSleepTime: nil, ageYears: 35, retention: .mid), -0.7, tolerance: 1e-12
        ))
        #expect(MicrolifeConverter.behaviorDeltaYears(steps: nil, totalSleepTime: nil, ageYears: 35, retention: .mid) == 0)
    }

    // MARK: 截断与粒度

    @Test("单日截断 ±5 与 0.5 粒度——含负数 half-away")
    func capAndGranule() {
        #expect(isApproximatelyEqual(MicrolifeConverter.microlives(deltaYears: -0.7, k: 48.0 / 45.0), 0.7466666666666666, tolerance: 1e-12))
        #expect(isApproximatelyEqual(MicrolifeConverter.microlives(deltaYears: 0.992, k: 48.0 / 45.0), -1.0581333333333334, tolerance: 1e-12))
        #expect(MicrolifeConverter.microlives(deltaYears: 0.992, k: 12) == -5)
        #expect(MicrolifeConverter.microlives(deltaYears: -0.7, k: 12) == 5)
        #expect(MicrolifeConverter.microlives(deltaYears: 0, k: 12) == 0)
        #expect(MicrolifeConverter.clampToDailyCap(-5.0001) == -5)
        #expect(MicrolifeConverter.clampToDailyCap(4.9999) == 4.9999)

        #expect(MicrolifeConverter.displayGranule(0.74) == 0.5)
        #expect(MicrolifeConverter.displayGranule(0.76) == 1.0)
        #expect(MicrolifeConverter.displayGranule(0.25) == 0.5)
        #expect(MicrolifeConverter.displayGranule(-0.25) == -0.5)
        #expect(MicrolifeConverter.displayGranule(-0.24) == 0)
        #expect(MicrolifeConverter.displayGranule(1.25) == 1.5)
        #expect(MicrolifeConverter.displayGranule(-1.25) == -1.5)
        #expect(MicrolifeConverter.displayGranule(2.75) == 3.0)
        #expect(MicrolifeConverter.displayGranule(-1.0581333333333334) == -1.0)
        #expect(MicrolifeConverter.displayGranule(-5) == -5)
    }
}
