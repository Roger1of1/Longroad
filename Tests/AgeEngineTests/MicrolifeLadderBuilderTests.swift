import Foundation
import Testing
import ModelEngine
import VitalsCore
@testable import AgeEngine

/// 规格 10.1 位置阶梯：黄金 ML 与 u 六点、u 与年龄性别无关（计划附录 B 第 3 条）、≥60 岁平移、TST 缺失。
@Suite("MicrolifeLadderBuilder")
struct MicrolifeLadderBuilderTests {

    private let k = 48.0 / 45.0

    /// u = (ML − min) / (max − min)，规格 10.1 位置公式；Task 8 的 PositionMapper 用同式，这里在阶梯层先钉。
    private func u(_ ladder: MicrolifeLadder, steps: Double, sleepMicrolives: Double? = nil) -> Double {
        let ml = (sleepMicrolives ?? ladder.sleepMicrolives) + ladder.stepMicrolives(atSteps: steps)
        return (ml - ladder.minimum) / (ladder.maximum - ladder.minimum)
    }

    @Test("阶梯黄金 ML：35 岁男 k = 48/45，knots = −k × 0.25 × [3.0, 2.2, 0, −1.7, −2.8]，睡眠 −k × 0.34 × 1.3")
    func goldenMicrolives() {
        let ladder = MicrolifeLadderBuilder.ladder(profile: makeProfile(sex: .male, ageYears: 35), lifeTable: makeSpiegelhalterTable(), totalSleepTime: 7 * 3_600)
        #expect(ladder.stepKnots == [0, 4_000, 6_000, 8_000, 10_000])
        let expected = [-0.8, -0.5866666666666667, 0, 0.4533333333333333, 0.7466666666666666]
        #expect(ladder.microliveKnots.count == expected.count)
        for (actual, golden) in zip(ladder.microliveKnots, expected) {
            #expect(isApproximatelyEqual(actual, golden, tolerance: 1e-12))
        }
        #expect(ladder.sleepMicrolives == 0)
        #expect(isApproximatelyEqual(ladder.sleepMinimum, -0.4714666666666667, tolerance: 1e-12))
        #expect(isApproximatelyEqual(ladder.minimum, -1.2714666666666665, tolerance: 1e-12))
        #expect(isApproximatelyEqual(ladder.maximum, 0.7466666666666666, tolerance: 1e-12))
        #expect(ladder.stepCap == 10_000)

        // 短睡的阶梯：睡眠项 = 最低
        let short = MicrolifeLadderBuilder.ladder(profile: makeProfile(sex: .male, ageYears: 35), lifeTable: makeSpiegelhalterTable(), totalSleepTime: 5 * 3_600)
        #expect(short.sleepMicrolives == short.sleepMinimum)
        #expect(short.stepKnots == ladder.stepKnots && short.microliveKnots == ladder.microliveKnots)
    }

    @Test("阶梯黄金 u 六点：睡够 0 步 0.234；4,000 0.339；6,000 0.630；8,000 0.855；10,000 1.0；短睡 0 步 0")
    func goldenPositions() {
        let table = makeSpiegelhalterTable()
        let profile = makeProfile(sex: .male, ageYears: 35)
        let slept = MicrolifeLadderBuilder.ladder(profile: profile, lifeTable: table, totalSleepTime: 7 * 3_600)
        #expect(isApproximatelyEqual(u(slept, steps: 0), 0.234, tolerance: 0.001))
        #expect(isApproximatelyEqual(u(slept, steps: 4_000), 0.339, tolerance: 0.001))
        #expect(isApproximatelyEqual(u(slept, steps: 6_000), 0.630, tolerance: 0.001))
        #expect(isApproximatelyEqual(u(slept, steps: 8_000), 0.855, tolerance: 0.001))
        #expect(isApproximatelyEqual(u(slept, steps: 10_000), 1.0, tolerance: 1e-12))
        #expect(isApproximatelyEqual(u(slept, steps: 15_000), 1.0, tolerance: 1e-12))
        let short = MicrolifeLadderBuilder.ladder(profile: profile, lifeTable: table, totalSleepTime: 5 * 3_600)
        #expect(isApproximatelyEqual(u(short, steps: 0), 0, tolerance: 1e-12))
        #expect(isApproximatelyEqual(u(short, steps: 10_000), 1 - 0.442 / 1.892, tolerance: 1e-9))
    }

    @Test("阶梯的 u 与年龄性别无关：25 岁女 vs 45 岁男（<60 段）；62 岁女 vs 75 岁男（≥60 段）在同 knots 下 u 相等")
    func positionsAreIndependentOfKAgeAndSex() throws {
        let gb = try LifeTable.bundled(region: "GB")
        let cn = try LifeTable.bundled(region: "CN")
        let pairs: [(UserProfile, LifeTable, UserProfile, LifeTable)] = [
            (makeProfile(sex: .female, ageYears: 25), gb, makeProfile(sex: .male, ageYears: 45), cn),
            (makeProfile(sex: .female, ageYears: 62), cn, makeProfile(sex: .male, ageYears: 75), gb),
        ]
        for (profileA, tableA, profileB, tableB) in pairs {
            let a = MicrolifeLadderBuilder.ladder(profile: profileA, lifeTable: tableA, totalSleepTime: 7 * 3_600)
            let b = MicrolifeLadderBuilder.ladder(profile: profileB, lifeTable: tableB, totalSleepTime: 7 * 3_600)
            #expect(a.stepKnots == b.stepKnots)
            // k 不同（阶梯数值不同），u 相同
            #expect(a.microliveKnots != b.microliveKnots)
            for steps in stride(from: 0.0, through: 12_000, by: 500) {
                #expect(isApproximatelyEqual(u(a, steps: steps), u(b, steps: steps), tolerance: 1e-12), "\(steps) 步")
            }
            // 短睡起点都是 0
            #expect(isApproximatelyEqual(u(a, steps: 0, sleepMicrolives: a.sleepMinimum), 0, tolerance: 1e-12))
            #expect(isApproximatelyEqual(u(b, steps: 0, sleepMicrolives: b.sleepMinimum), 0, tolerance: 1e-12))
        }
    }

    @Test("≥60 岁阶梯：knots [0, 2000, 4000, 6000, 8000]，stepCap 8,000，6,000 步的 u 等于 <60 岁 8,000 步的 u")
    func seniorLadderShifts() {
        let flat = makeFlatTable(rle: 48)
        let senior = MicrolifeLadderBuilder.ladder(profile: makeProfile(sex: .male, ageYears: 60), lifeTable: flat, totalSleepTime: 7 * 3_600)
        let young = MicrolifeLadderBuilder.ladder(profile: makeProfile(sex: .male, ageYears: 35), lifeTable: flat, totalSleepTime: 7 * 3_600)
        #expect(senior.stepKnots == [0, 2_000, 4_000, 6_000, 8_000])
        #expect(senior.stepCap == 8_000)
        #expect(isApproximatelyEqual(u(senior, steps: 6_000), u(young, steps: 8_000), tolerance: 1e-12))
        #expect(isApproximatelyEqual(u(senior, steps: 1_000), u(young, steps: 2_000), tolerance: 1e-12))
        // 常数寿命表：k(60) = 0.8 × k(35)，阶梯数值按比例缩
        for (s, y) in zip(senior.microliveKnots, young.microliveKnots) {
            #expect(isApproximatelyEqual(s, y * 0.8, tolerance: 1e-12))
        }
    }

    @Test("TST 缺失时阶梯睡眠项为 0（按睡够），sleepMinimum 照常")
    func missingSleepDefaultsToSleptEnough() {
        let ladder = MicrolifeLadderBuilder.ladder(profile: makeProfile(sex: .male, ageYears: 35), lifeTable: makeSpiegelhalterTable(), totalSleepTime: nil)
        #expect(ladder.sleepMicrolives == 0)
        #expect(isApproximatelyEqual(ladder.sleepMinimum, -k * 0.34 * 1.3, tolerance: 1e-12))
        let slept = MicrolifeLadderBuilder.ladder(profile: makeProfile(sex: .male, ageYears: 35), lifeTable: makeSpiegelhalterTable(), totalSleepTime: 7 * 3_600)
        #expect(ladder == slept)
    }

    @Test("阶梯 Codable 往返（AgeEngine 产出、SceneEngine 消费的同一 payload）")
    func codable() throws {
        let ladder = MicrolifeLadderBuilder.ladder(profile: makeProfile(sex: .female, ageYears: 62), lifeTable: try LifeTable.bundled(region: "CN"), totalSleepTime: 5 * 3_600)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(ladder)
        #expect(try JSONDecoder().decode(MicrolifeLadder.self, from: data) == ladder)
    }
}
