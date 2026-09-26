import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import AgeEngine

/// 非步数活动的步当量（阶段 7 Task 7，AgeEngine 3.5.0，裁定 R-P7-33）与身体年龄的呈现类别。
@Suite("ActivityEquivalents：骑行、游泳与轮椅")
struct ActivityEquivalentsTests {

    private static let start = Date(timeIntervalSince1970: 1_788_220_800)   // 2026-09-01 00:00 UTC

    private static func workout(
        _ id: String, kind: WorkoutActivityKind?, minutes: Double, mets: Double? = nil, startMinute: Double = 600
    ) -> WorkoutRecord {
        let begin = start.addingTimeInterval(startMinute * 60)
        return WorkoutRecord(
            workoutID: WorkoutID(id), start: begin, end: begin.addingTimeInterval(minutes * 60), sport: nil, strain: nil,
            zoneDurations: [], source: .appleWatch, activityKind: kind, averageMETs: mets
        )
    }

    @Test("骑行 60 分、8 MET → +7800 步当量（130 × 60）")
    func cyclingVigorous() {
        let result = ActivityEquivalents.compute(
            steps: 6_000, stepsDuringWorkouts: 0, workouts: [Self.workout("ride", kind: .nonAmbulatory, minutes: 60, mets: 8)],
            pushCount: nil, usesWheelchair: false
        )
        #expect(result.workoutEquivalents == 7_800)
        #expect(result.total == 13_800)
        #expect(result.pushEquivalents == nil)
        #expect(result.lowConfidence == true, "7800 / 13800 = 57% > 50%")
        // 中等 5 MET → 100 / 分；< 3 MET 不折。
        #expect(ActivityEquivalents.stepsPerMinute(mets: 5) == 100)
        #expect(ActivityEquivalents.stepsPerMinute(mets: 6) == 130)
        #expect(ActivityEquivalents.stepsPerMinute(mets: 2.9) == 0)
        #expect(ActivityEquivalents.stepsPerMinute(mets: nil) == 0)
    }

    @Test("游泳 30 分、缺 METs → Compendium 缺省（非步数类 5.0 MET → 100 步 / 分 = 3000）；轮椅锻炼缺省 4.0 → 100 步 / 分")
    func swimmingDefaultMETs() {
        #expect(AgeParameters.Activity.defaultMETs(for: .nonAmbulatory) == 5.0)
        #expect(AgeParameters.Activity.defaultMETs(for: .wheelchair) == 4.0)
        #expect(ActivityEquivalents.equivalents(of: Self.workout("swim", kind: .nonAmbulatory, minutes: 30)) == 3_000)
        #expect(ActivityEquivalents.equivalents(of: Self.workout("push", kind: .wheelchair, minutes: 20)) == 2_000)
    }

    @Test("瑜伽不加；步行锻炼不加（步已计）；WHOOP 的锻炼（没有类别）不加")
    func uncreditedKinds() {
        for kind in [WorkoutActivityKind.lowIntensity, .ambulatory, .other] {
            #expect(ActivityEquivalents.equivalents(of: Self.workout("w", kind: kind, minutes: 60, mets: 8)) == 0, "\(kind)")
        }
        #expect(ActivityEquivalents.equivalents(of: Self.workout("whoop", kind: nil, minutes: 60, mets: 8)) == 0)
        let walkDay = ActivityEquivalents.compute(
            steps: 9_000, stepsDuringWorkouts: 4_000,
            workouts: [Self.workout("walk", kind: .ambulatory, minutes: 45, mets: 4), Self.workout("yoga", kind: .lowIntensity, minutes: 30)],
            pushCount: nil, usesWheelchair: false
        )
        #expect(walkDay == .stepsOnly(9_000))
    }

    @Test("锻炼窗内手表已计的步从当量里扣掉（不重复）；扣完不会低于实测步数")
    func stepsDuringWorkoutsAreNotDoubleCounted() {
        let ride = Self.workout("ride", kind: .nonAmbulatory, minutes: 60, mets: 8)
        let result = ActivityEquivalents.compute(steps: 10_000, stepsDuringWorkouts: 1_200, workouts: [ride], pushCount: nil, usesWheelchair: false)
        #expect(result.workoutEquivalents == 6_600)
        #expect(result.total == 16_600)
        // 窗内计的步比当量还多（椭圆机手臂摆动）：净当量 0，总量就是步数，不往下扣。
        let elliptical = Self.workout("elliptical", kind: .nonAmbulatory, minutes: 10, mets: 5)
        let over = ActivityEquivalents.compute(steps: 8_000, stepsDuringWorkouts: 1_500, workouts: [elliptical], pushCount: nil, usesWheelchair: false)
        #expect(over == .stepsOnly(8_000))
    }

    @Test("当量占比 > 50% → lowConfidence；≤ 50% 不标")
    func lowConfidenceShare() {
        let ride = Self.workout("ride", kind: .nonAmbulatory, minutes: 30, mets: 5)   // 3000
        let half = ActivityEquivalents.compute(steps: 3_000, stepsDuringWorkouts: 0, workouts: [ride], pushCount: nil, usesWheelchair: false)
        #expect(half.total == 6_000 && !half.lowConfidence, "恰 50% 不标")
        let most = ActivityEquivalents.compute(steps: 2_999, stepsDuringWorkouts: 0, workouts: [ride], pushCount: nil, usesWheelchair: false)
        #expect(most.lowConfidence)
        // 没有步数来源：总量缺，不拿当量顶替。
        let noSteps = ActivityEquivalents.compute(steps: nil, stepsDuringWorkouts: 0, workouts: [ride], pushCount: nil, usesWheelchair: false)
        #expect(noSteps.total == nil && noSteps.workoutEquivalents == 3_000)
    }

    @Test("轮椅：推动 + 当量（扣窗内推动），全部 lowConfidence；推动缺 → 总量缺")
    func wheelchair() {
        let session = Self.workout("roll", kind: .wheelchair, minutes: 30, mets: 6.5)   // 3900
        let result = ActivityEquivalents.compute(
            steps: 120, stepsDuringWorkouts: 900, workouts: [session], pushCount: 4_000, usesWheelchair: true
        )
        #expect(result.pushEquivalents == 4_000)
        #expect(result.workoutEquivalents == 3_000)
        #expect(result.total == 7_000, "步数不进总量，推动代替")
        #expect(result.lowConfidence)
        let noWorkout = ActivityEquivalents.compute(steps: 50, stepsDuringWorkouts: 0, workouts: [], pushCount: 2_500, usesWheelchair: true)
        #expect(noWorkout.total == 2_500 && noWorkout.lowConfidence)
        #expect(ActivityEquivalents.compute(steps: 50, stepsDuringWorkouts: 0, workouts: [], pushCount: nil, usesWheelchair: true).total == nil)
    }

    @Test("跨白天窗的锻炼只算窗内那一段；不折的类别不进裁剪结果；原记录不动")
    func clippingToDaytimeWindow() {
        let window = Self.start.addingTimeInterval(600 * 60)..<Self.start.addingTimeInterval(630 * 60)
        let ride = Self.workout("ride", kind: .nonAmbulatory, minutes: 60, mets: 8, startMinute: 590)   // 590–650 分
        let walk = Self.workout("walk", kind: .ambulatory, minutes: 60, mets: 4, startMinute: 600)
        let clipped = ActivityEquivalents.credited([walk, ride], within: window)
        #expect(clipped.count == 1)
        #expect(clipped.first?.start == window.lowerBound && clipped.first?.end == window.upperBound)
        #expect(ActivityEquivalents.equivalents(of: clipped[0]) == 130 * 30)
        #expect(ride.duration == 3_600)
        #expect(ActivityEquivalents.credited([ride], within: window.upperBound..<window.upperBound.addingTimeInterval(3_600)).first?.duration == 1_200)
    }

    @Test("纯步行的日子与 3.4.0 逐位相同：没有可折锻炼时活动步数 == 步数，微生命逐位相同")
    func stepsOnlyDaysAreUnchanged() {
        let table = makeFlatTable(rle: 40)
        let profile = makeProfile(ageYears: 38)
        for steps in [nil, 0, 3_200.5, 7_123, 12_000] as [Double?] {
            let activity = ActivityEquivalents.compute(steps: steps, stepsDuringWorkouts: 0, workouts: [], pushCount: nil, usesWheelchair: false)
            #expect(activity.total == steps)
            let viaActivity = DailyMicrolifeSettler.settle(
                activity: activity, totalSleepTime: 7 * 3_600, labels: [], profile: profile, lifeTable: table
            )
            let viaSteps = DailyMicrolifeSettler.settle(steps: steps, totalSleepTime: 7 * 3_600, labels: [], profile: profile, lifeTable: table)
            #expect(viaActivity == viaSteps)
            #expect(viaActivity.value.bitPattern == viaSteps.value.bitPattern)
        }
    }

    @Test("骑行日：微生命步数项读活动步数（同一剂量表），比只看步数的多")
    func microlifeReadsActivityTotal() throws {
        let table = makeFlatTable(rle: 40)
        let profile = makeProfile(ageYears: 38)
        let ride = Self.workout("ride", kind: .nonAmbulatory, minutes: 60, mets: 8)
        let activity = ActivityEquivalents.compute(steps: 3_000, stepsDuringWorkouts: 0, workouts: [ride], pushCount: nil, usesWheelchair: false)
        let settled = DailyMicrolifeSettler.settle(activity: activity, totalSleepTime: 7 * 3_600, labels: [], profile: profile, lifeTable: table)
        let total = try #require(activity.total)
        let expected = DailyMicrolifeSettler.settle(
            steps: total, totalSleepTime: 7 * 3_600, labels: [], profile: profile, lifeTable: table
        )
        #expect(settled == expected)
        let stepsOnly = DailyMicrolifeSettler.settle(steps: 3_000, totalSleepTime: 7 * 3_600, labels: [], profile: profile, lifeTable: table)
        #expect(settled.stepsComponent > stepsOnly.stepsComponent)
    }

    @Test("呈现：显示 Δ = −4 / −5 / +4 / +5 的分类", arguments: [
        (-6, BodyAgePresentation.youngerThanPeers), (-5, .youngerThanPeers), (-4, .onParWithPeers), (0, .onParWithPeers),
        (4, .onParWithPeers), (5, .olderThanPeers), (8, .olderThanPeers),
    ])
    func presentation(delta: Int, expected: BodyAgePresentation) {
        #expect(BodyAgePresentation.classify(displayDelta: delta) == expected)
    }

    @Test("AgeEngine 3.6.0（3.5.0 起的版本号断言沿用这里）")
    func version() {
        #expect(AgeEngine.version == "3.6.0")
    }
}
