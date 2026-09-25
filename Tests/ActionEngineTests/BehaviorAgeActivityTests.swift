import AgeEngine
import Foundation
import Testing
import VitalsCore
@testable import ActionEngine

private typealias F = ActionDayFixtures

/// 触发 2 读「活动步数」（阶段 7 Task 7，裁定 R-P7-33）：与微生命步数项同一个数；只换输入口径，决定逻辑不变、ActionEngine 不升版。
@Suite("触发 2：活动步数（非步数锻炼与轮椅）")
struct BehaviorAgeActivityTests {

    private static func ride(steps: Double) -> ActivityEquivalents {
        ActivityEquivalents.compute(
            steps: steps, stepsDuringWorkouts: 0,
            workouts: [WorkoutRecord(
                workoutID: WorkoutID("ride"), start: F.origin, end: F.origin.addingTimeInterval(3_600), sport: nil, strain: nil,
                zoneDurations: [], source: .appleWatch, activityKind: .nonAmbulatory, averageMETs: 8
            )],
            pushCount: nil, usesWheelchair: false
        )
    }

    private static func day(_ index: Int, steps: Double, activity: ActivityEquivalents?) -> ActionDay {
        let base = F.day(index) { $0.steps = steps }
        return ActionDay(
            cycleID: base.cycleID, dayIndex: base.dayIndex, labels: base.labels, isProvisional: base.isProvisional, engine: base.engine,
            yesterdaySteps: base.yesterdaySteps, lastNight: base.lastNight, precedingDayStrain: base.precedingDayStrain,
            microlives: base.microlives, microlivesEvaluable: base.microlivesEvaluable, yesterdayActivity: activity
        )
    }

    @Test("微生命步数项与触发 2 的表岁当量读同一 total（对拍）：骑行日 3,000 步 + 7,800 当量")
    func triggerReadsSameTotalAsMicrolife() throws {
        let activity = Self.ride(steps: 3_000)
        let total = try #require(activity.total)
        #expect(total == 10_800)
        let day = Self.day(0, steps: 3_000, activity: activity)
        #expect(day.yesterdayActivitySteps == total)
        let tst = try #require(day.lastNight?.totalSleepTime)
        let y = try #require(TriggerEvaluator.behaviorYears(day, ageYears: 40))
        // 表岁当量的步数项 = 微生命步数项用的同一张表在同一个 total 上。
        #expect(y == MicrolifeConverter.stepsYears(steps: total, ageYears: 40) + MicrolifeConverter.sleepYears(totalSleepTime: tst))
        #expect(y < 1.5, "3,000 步本来 Y = 2.2（≥ 1.5 会触发），骑了一小时就不再是「没动」")
        #expect((TriggerEvaluator.behaviorYears(Self.day(0, steps: 3_000, activity: nil), ageYears: 40) ?? 0) >= 1.5)
    }

    @Test("只对非步数锻炼日不同：没有活动记录的日子读 yesterdaySteps，与 Task 7 之前逐位相同；轮椅使用者推动缺 → 不可评估")
    func unchangedWithoutActivity() {
        for steps in [0.0, 3_000, 4_637, 9_000] {
            let plain = F.day(1) { $0.steps = steps }
            let withNil = Self.day(1, steps: steps, activity: nil)
            #expect(TriggerEvaluator.behaviorYears(plain, ageYears: 40) == TriggerEvaluator.behaviorYears(withNil, ageYears: 40))
            let stepsOnly = Self.day(1, steps: steps, activity: .stepsOnly(steps))
            #expect(TriggerEvaluator.behaviorYears(stepsOnly, ageYears: 40) == TriggerEvaluator.behaviorYears(plain, ageYears: 40))
        }
        let wheelchair = ActivityEquivalents.compute(steps: 200, stepsDuringWorkouts: 0, workouts: [], pushCount: nil, usesWheelchair: true)
        #expect(TriggerEvaluator.behaviorYears(Self.day(2, steps: 200, activity: wheelchair), ageYears: 40) == nil)
        // 动作 A 的典型步数仍读步数本身（走路）。
        #expect(Self.day(3, steps: 3_000, activity: Self.ride(steps: 3_000)).yesterdaySteps == 3_000)
    }

    @Test("旧 ActionDay JSON（没有 yesterdayActivity 键）解码为 nil")
    func legacyDecoding() throws {
        let day = F.day(4)
        var object = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(day)) as? [String: Any])
        #expect(object["yesterdayActivity"] == nil)
        object.removeValue(forKey: "yesterdayActivity")
        let decoded = try JSONDecoder().decode(ActionDay.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(decoded == day)
    }
}
