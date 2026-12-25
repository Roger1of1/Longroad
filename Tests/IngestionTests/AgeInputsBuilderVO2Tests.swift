import AgeEngine
import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

/// VO2 max 高温剔除与个体单样本 SD（阶段 7 Task 7，AgeEngine 3.5.0，裁定 R-P7-34，缺陷 16）。
@Suite("AgeInputsBuilder：VO2 max 高温剔除与个体 SD")
struct AgeInputsBuilderVO2Tests {

    private static let now = Date(timeIntervalSince1970: 1_790_000_000)

    private static func day(_ offset: Double) -> Date { now.addingTimeInterval(offset * 86_400) }

    private static func run(end: Date, celsius: Double?) -> WorkoutRecord {
        WorkoutRecord(
            workoutID: WorkoutID("run-\(end.timeIntervalSince1970)"), start: end.addingTimeInterval(-3_600), end: end, sport: "running",
            strain: nil, zoneDurations: [], source: .appleWatch, activityKind: .ambulatory, averageMETs: 9,
            weatherTemperatureCelsius: celsius
        )
    }

    @Test("VO2 高温：31 °C 锻炼后 1 h 的样本剔除；29 °C 保留；无气温元数据保留；锻炼结束 2 h 之外的样本保留")
    func heatExclusion() {
        let hotEnd = Self.day(-10)
        let warmEnd = Self.day(-8)
        let unknownEnd = Self.day(-6)
        let samples: [(date: Date, value: Double)] = [
            (hotEnd.addingTimeInterval(3_600), 41),
            (hotEnd.addingTimeInterval(3 * 3_600), 44),          // 同一次热跑 3 h 后：窗外
            (warmEnd.addingTimeInterval(3_600), 45),
            (unknownEnd.addingTimeInterval(1_800), 46),
        ]
        let workouts = [Self.run(end: hotEnd, celsius: 31), Self.run(end: warmEnd, celsius: 29), Self.run(end: unknownEnd, celsius: nil)]
        let exclusions = AgeInputsBuilder.heatExcluded(samples: samples, workouts: workouts)
        #expect(exclusions == [AgeInputsBuilder.VO2Exclusion(
            reason: .heat, sampleDate: hotEnd.addingTimeInterval(3_600), workoutEnd: hotEnd, temperatureCelsius: 31
        )])
        // 恰 30 °C 算热；恰 2 h 在窗内。
        let edge = AgeInputsBuilder.heatExcluded(
            samples: [(hotEnd.addingTimeInterval(2 * 3_600), 40)], workouts: [Self.run(end: hotEnd, celsius: 30)]
        )
        #expect(edge.count == 1)
        // 输入顺序无关。
        #expect(AgeInputsBuilder.heatExcluded(samples: samples.reversed(), workouts: workouts.reversed()) == exclusions)
    }

    @Test("VO2 SD：7 个样本 → 1.2；8 个样本起按人估（相邻差的 1.4826 × MAD / √2）；相邻差 MAD 大 → 夹 3.0；太稳 → 夹 1.2")
    func individualSampleSD() {
        func samples(_ values: [Double]) -> [(date: Date, value: Double)] {
            values.enumerated().map { (Self.day(Double($0.offset) * 7 - 170), $0.element) }
        }
        #expect(AgeInputsBuilder.vo2SampleSD(samples: samples([40, 44, 38, 45, 39, 46, 40])) == 1.2)
        // 相邻差 [+6, −7, +5, −8, +9, −6, +7]：中位 +5，|d − 5| = [1, 12, 0, 13, 4, 11, 2] → MAD 4 → 1.4826 × 4 / √2 = 4.19 → 夹 3.0。
        #expect(AgeInputsBuilder.vo2SampleSD(samples: samples([40, 46, 39, 44, 36, 45, 39, 46])) == 3.0)
        // 相邻差 [+3, −2, +4, −1, +2, −4, +1]：中位 +1，|d − 1| = [2, 3, 3, 2, 1, 5, 0] → MAD 2 → 2.0968（不夹）。
        let moderate = AgeInputsBuilder.vo2SampleSD(samples: samples([40, 43, 41, 45, 44, 46, 42, 43]))
        #expect(abs(moderate - 1.4826 * 2 / 2.0.squareRoot()) < 1e-12)
        #expect(AgeInputsBuilder.vo2SampleSD(samples: samples(Array(repeating: 42, count: 10))) == 1.2)
        // 慢漂移不进噪声：线性上升 0.5 / 周，相邻差恒 0.5 → MAD 0 → 夹 1.2。
        #expect(AgeInputsBuilder.vo2SampleSD(samples: samples((0..<12).map { 40 + 0.5 * Double($0) })) == 1.2)
    }

    @Test("VO2 剔除只影响 60 日均值的样本集，不改任何样本值（永不改数据）；校准门的计数不看剔除；个体 SD 只动区间")
    func exclusionOnlyTouchesMeanSampleSet() throws {
        let hotEnd = Self.day(-5)
        var samples: [(date: Date, value: Double)] = (0..<10).map { (Self.day(Double($0) * 5 - 55), 46 + Double($0 % 2)) }
        samples.append((hotEnd.addingTimeInterval(1_800), 38))   // 热跑后低估的那一条
        let original = samples.map(\.value)
        let hot = [Self.run(end: hotEnd, celsius: 34)]
        let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        func build(_ workouts: [WorkoutRecord]) -> (inputs: AgeInputs, gate: CalibrationGateInputs) {
            AgeInputsBuilder.inputs(
                profile: profile, settings: ProfileSettings(), outputs: [], nights: [], scoredNights: 30, firstScoredCycleStart: Self.day(-60),
                appleDailies: [], vo2MaxSamples: samples, sleeps: [], workouts: workouts, now: Self.now,
                calendar: Calendar.deterministic(offset: 0)
            )
        }
        let excluded = build(hot)
        let kept = build([])
        let meanWithout = try #require(excluded.inputs.metrics[.vo2Max]).value
        let meanWith = try #require(kept.inputs.metrics[.vo2Max]).value
        #expect(meanWithout > meanWith, "低估的那条不进均值")
        let expected = samples.filter { $0.date != hotEnd.addingTimeInterval(1_800) && $0.date >= Self.day(-60) }.map(\.value)
        #expect(abs(meanWithout - expected.reduce(0, +) / Double(expected.count)) < 1e-12)
        #expect(samples.map(\.value) == original, "样本值一个不改")
        #expect(excluded.gate == kept.gate, "校准门的计数不看剔除")
        // 证据：剔除 1 条、SD 用剔除后的样本（10 个 ≥ 8，按人估；交替 46 / 47 的相邻差 MAD 为 0 → 夹 1.2）。
        let evidence = AgeInputsBuilder.vo2Evidence(samples: samples, workouts: hot, now: Self.now)
        #expect(evidence.exclusions.count == 1 && evidence.consideredSamples == 11 && evidence.sdSamples == 10)
        #expect(evidence.sampleSD == 1.2)
        #expect(try #require(excluded.inputs.metrics[.vo2Max]).posteriorSD == evidence.sampleSD / Double(10).squareRoot())
    }

    @Test("增量 = 全量：VO2 证据只取决于样本与锻炼的集合（顺序无关、重复调用逐位相同）")
    func evidenceIsOrderIndependent() {
        // A loop with explicitly typed steps: the one-expression `map` took about 2.9 s in the Linux type checker
        // (tools/linux-check/typecheck-time.py).
        var samples: [(date: Date, value: Double)] = []
        for index in 0..<14 {
            let date: Date = Self.day(Double(index) * 11 - 160)
            let value: Double = 40 + Double((index * 7) % 5)
            samples.append((date, value))
        }
        let workouts = (0..<5).map { Self.run(end: Self.day(Double($0) * 30 - 150).addingTimeInterval(-1_200), celsius: 28 + Double($0)) }
        let forward = AgeInputsBuilder.vo2Evidence(samples: samples, workouts: workouts, now: Self.now)
        let backward = AgeInputsBuilder.vo2Evidence(samples: samples.reversed(), workouts: workouts.reversed(), now: Self.now)
        #expect(forward == backward)
        #expect(forward.sampleSD.bitPattern == backward.sampleSD.bitPattern)
    }
}
