import AgeEngine
import Foundation
import Testing
import VitalsCore
@testable import ActionEngine

private typealias F = ActionDayFixtures

@Suite("触发 2：昨日行为项表岁当量（规格 8.1；R-A1）")
struct BehaviorAgeTests {

    /// Y = 2.2（≥ 1.5）的步数。
    static let highSteps: Double = 3_000
    /// Y < 0（< 1.5）的步数。
    static let lowSteps: Double = 9_000
    static let pauseLabels: [ContextLabel] = [.training, .travel, .exogenous, .transientImmune]

    static func years(_ steps: Double?, _ hours: Double?, age: Double = 40) -> Double? {
        TriggerEvaluator.behaviorTableYears(steps: steps, totalSleepTime: hours.map { $0 * 3_600 }, ageYears: age)
    }

    static func behaviorAge(_ days: [ActionDay], threshold: Double = 1.5, age: Double = 40) -> Bool? {
        guard let today = days.last else { return nil }
        return TriggerEvaluator.behaviorAgeActive(
            today: today, history: Array(days.dropLast()), threshold: threshold, ageYears: age
        )
    }

    @Test("behaviorAge 表口径黄金值：4,000 步 + 睡 7 h = 2.2；5,000 步 + 睡 5 h = 2.4；65 岁 3,000 步 + 睡 7 h = 1.1（节点平移 −2,000）")
    func tableYearsGolden() {
        #expect(isApproximatelyEqual(Self.years(4_000, 7), 2.2))
        #expect(isApproximatelyEqual(Self.years(5_000, 5), 2.4))
        #expect(isApproximatelyEqual(Self.years(3_000, 7, age: 65), 1.1))
        // 同一步数 < 60 岁是 2.2（首点以下为常数），≥ 60 岁节点整体左移 2,000 步。
        #expect(isApproximatelyEqual(Self.years(3_000, 7, age: 59), 2.2))
        // 长睡不惩罚、达标步数为负当量。
        #expect(isApproximatelyEqual(Self.years(10_000, 9), -2.8))
        // 任一项缺为 nil（不按 0 补）。
        #expect(Self.years(nil, 7) == nil)
        #expect(Self.years(4_000, nil) == nil)
        #expect(Self.years(.nan, 7) == nil)

        // 可达性（R-A1）：< 60 岁睡够时约 ≤ 4,640 步、短睡时约 ≤ 5,820 步即 ≥ 1.5。
        #expect((Self.years(4_636, 7) ?? 0) >= 1.5 && (Self.years(4_637, 7) ?? 2) < 1.5)
        #expect((Self.years(5_818, 5) ?? 0) >= 1.5 && (Self.years(5_819, 5) ?? 2) < 1.5)
    }

    @Test("R-A1 钉住：r·w 加权口径中心集合上界 0.99、最宽角 1.17，都 < 1.5")
    func weightedFormCannotReachThreshold() {
        let worstSteps: Double = 0
        let shortSleep: TimeInterval = 5 * 3_600
        func weighted(_ retention: RetentionSet) -> Double {
            MicrolifeConverter.stepsTermYears(steps: worstSteps, ageYears: 40, retention: retention)
                + MicrolifeConverter.sleepTermYears(totalSleepTime: shortSleep, retention: retention)
        }
        // 中心集合：0.5 · 0.5 · 2.2 + 0.85 · 0.4 · 1.3 = 0.992。
        let center = weighted(.mid)
        #expect(isApproximatelyEqual(center, 0.992, tolerance: 1e-12))
        // 最宽角：r 取高端、b 取低端（岁当量按 b = 0.09 换算，换 b 整体乘 0.09 / b）：(0.6 · 0.5 · 2.2 + 0.442) · 0.09 / 0.085 ≈ 1.167。
        let widest = weighted(.high) * AgeParameters.Gompertz.b / AgeParameters.Gompertz.bRange.lowerBound
        #expect(isApproximatelyEqual(widest, 1.1668, tolerance: 1e-3))
        let threshold = TriggerThresholds.spec.behaviorAgeYears
        #expect(center < threshold && widest < threshold)

        // 表口径的上界 2.2 + 1.3 = 3.5：阈值可达。
        let tableMax = TriggerEvaluator.behaviorTableYears(steps: worstSteps, totalSleepTime: shortSleep, ageYears: 40)
        #expect(isApproximatelyEqual(tableMax, 3.5))
        #expect((tableMax ?? 0) >= threshold)
    }

    @Test("behaviorAge：连续两个计数日 ≥ θ 成立；中间夹 TRAINING / TRAVEL / EXOGENOUS / TRANSIENT_IMMUNE 日暂停不清零；夹一个 < θ 的计数日清零；上一个计数日远于 14 天断链")
    func countingPausesAndResets() {
        let t = 100
        let base = F.series(70...t) { _, draft in draft.steps = Self.lowSteps }
        func high(_ days: [ActionDay], _ indices: Int...) -> [ActionDay] {
            indices.reduce(days) { F.replacing($0, at: $1) { $0.steps = Self.highSteps } }
        }

        // 连续两个计数日。
        #expect(Self.behaviorAge(high(base, t - 1, t)) == true)
        #expect(F.evaluate(high(base, t - 1, t)).sources.contains(.behaviorAge))
        // 只有今天。
        #expect(Self.behaviorAge(high(base, t)) == false)
        // 只有昨天（今天可评估但 < θ）。
        #expect(Self.behaviorAge(high(base, t - 1)) == false)

        // 中间夹暂停日（它自己的 Y 低也不算数）：跳过、不清零。
        for label in Self.pauseLabels {
            let paused = F.replacing(high(base, t - 2, t), at: t - 1) { draft in
                draft.steps = Self.lowSteps
                draft.labels = [label]
            }
            #expect(Self.behaviorAge(paused) == true, "\(label)")
        }
        // 连着两个暂停日、再加一个输入不齐的日子（Y 缺不是计数日）也一样。
        var gapped = high(base, t - 4, t)
        gapped = F.replacing(gapped, at: t - 3) { $0.labels = [.training] }
        gapped = F.replacing(gapped, at: t - 2) { $0.labels = [.exogenous, .late] }
        gapped = F.replacing(gapped, at: t - 1) { $0.steps = nil }
        #expect(Self.behaviorAge(gapped) == true)

        // 夹一个 < θ 的计数日：清零。
        let reset = F.replacing(high(base, t - 2, t), at: t - 1) { $0.steps = Self.lowSteps }
        #expect(Self.behaviorAge(reset) == false)

        // 断链：上一个计数日在 t − 14 还连得上，t − 15 就断了（中间缺结算或暂停都一样）。
        for previous in [t - 14, t - 15] {
            let missing = high(base, previous, t).filter { !((previous + 1)...(t - 1)).contains($0.dayIndex) }
            let paused = ((previous + 1)...(t - 1)).reduce(high(base, previous, t)) { days, index in
                F.replacing(days, at: index) { $0.labels = [.travel] }
            }
            #expect(Self.behaviorAge(missing) == (previous == t - 14), "缺结算，上一个计数日 \(previous)")
            #expect(Self.behaviorAge(paused) == (previous == t - 14), "暂停，上一个计数日 \(previous)")
        }

        // 今天 Y 缺：不可评估。
        let noSleep = F.replacing(high(base, t - 1), at: t) { $0.tst = nil }
        #expect(Self.behaviorAge(noSleep) == nil)
        #expect(F.evaluate(noSleep).notEvaluable.contains(.behaviorAge))
        #expect(!F.evaluate(noSleep).sources.contains(.behaviorAge))
        // 阈值来自上下文（校准值）。
        #expect(Self.behaviorAge(high(base, t - 1, t), threshold: 2.3) == false)
        let strict = TriggerThresholds(behaviorAgeYears: 2.3, microlifeMargin: 1.0)
        #expect(!F.evaluate(high(base, t - 1, t), context: F.context(thresholds: strict)).sources.contains(.behaviorAge))
    }

    @Test("派生触发：暂停日当天不成立（LATE、WEEKEND、LUTEAL 不暂停）")
    func pauseDayItself() {
        let t = 100
        // 触发 2 与触发 3 同时满足的序列：昨天、今天都 3,000 步；最近 7 天微生命 −1.5（60 日中位 0.5）。
        let firing = F.series(40...t) { index, draft in
            draft.steps = index >= t - 1 ? Self.highSteps : Self.lowSteps
            draft.microlives = index > t - 7 ? -1.5 : 0.5
        }
        let baseline = F.evaluate(firing)
        #expect(baseline.countedDay)
        #expect(baseline.sources.contains(.behaviorAge) && baseline.sources.contains(.microlifeDip))

        func withTodayLabels(_ labels: Set<ContextLabel>) -> [ActionDay] {
            F.replacing(firing, at: t) { draft in
                draft.steps = Self.highSteps
                draft.microlives = -1.5
                draft.labels = labels
            }
        }
        for label in Self.pauseLabels {
            let days = withTodayLabels([label])
            let evaluation = F.evaluate(days)
            #expect(!evaluation.countedDay, "\(label)")
            #expect(Self.behaviorAge(days) == false, "\(label)")
            #expect(TriggerEvaluator.microlifeDipActive(today: days[days.count - 1], history: Array(days.dropLast()), margin: 1.0) == false)
            #expect(!evaluation.sources.contains(.behaviorAge) && !evaluation.sources.contains(.microlifeDip), "\(label)")
            #expect(!TriggerEvaluator.isCountedDay(days[days.count - 1]))
        }
        for label in [ContextLabel.late, .weekend, .luteal] {
            let evaluation = F.evaluate(withTodayLabels([label]))
            #expect(evaluation.countedDay, "\(label)")
            #expect(evaluation.sources.contains(.behaviorAge) && evaluation.sources.contains(.microlifeDip), "\(label)")
        }
    }
}
