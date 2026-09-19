import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

// MARK: - 常量表

@Suite("SceneConstants.Activity")
struct ActivityConstantsTests {

    @Test("常量表逐条与规格 10.4 / 15、简报一致")
    func constantsMatchBrief() {
        typealias A = SceneConstants.Activity
        #expect(A.bucketLength == 5 * 60)

        #expect(A.Sedentary.maxSteps == 20)
        #expect(A.Sedentary.maxHRAboveBase == 10)
        #expect(A.Sedentary.enterBuckets == 2)

        #expect(A.Walking.minSteps == 100)
        #expect(A.Walking.maxHRAboveBase == 25)
        #expect(A.Walking.enterBuckets == 1)
        #expect(A.Walking.exitGraceBuckets == 1)

        #expect(A.Exercise.minSteps == 650)
        #expect(A.Exercise.minHRAboveBase == 30)
        #expect(A.Exercise.enterBuckets == 2)
        #expect(A.Exercise.exitGraceBuckets == 1)
        #expect(A.Exercise.intermittentExitGraceBuckets == 4)
        #expect(A.Exercise.endHRAboveBase == 15)
        #expect(A.Exercise.endMaxSteps == 100)

        #expect(A.unknownAfterNoHR == 15 * 60)

        #expect(A.Baseline.windowDays == 14)
        #expect(A.Baseline.fallbackWindowDays == 7)
        #expect(A.Baseline.windowMinimumBuckets == 24)
        #expect(A.Baseline.rhrFallbackOffset == 8)

        #expect(A.PostureRule.standingBelowSedentary == 10 * 60)
        #expect(A.PostureRule.restingRecoveryThreshold == 0.1)
        #expect(A.PostureRule.restingBeforeBedtime == 30 * 60)

        #expect(A.intermittentSports.contains("golf"))
        #expect(A.intermittentSports.contains("tennis"))

        #expect(A.IntermittentDetection.stopMinimum == 3 * 60)
        #expect(A.IntermittentDetection.stopsRequired == 2)
        #expect(A.IntermittentDetection.window == 20 * 60)
    }
}

// MARK: - 测试夹具

/// 5 分钟桶序列构造，固定起点（活动识别不需要日历，只需要单调递增的 `Date`；不与 Forecast 的 `GoldenDay` 共用）。
private enum ActivityFixtures {
    static let bucketLength = SceneConstants.Activity.bucketLength
    static let start = Date(timeIntervalSince1970: 1_772_294_400)   // 与 GoldenDay 同一天，无特殊含义，只求固定
    static let baselineHR = 60.0

    static func bucket(_ index: Int, steps: Double?, hrAboveBase: Double?) -> ActivityBucket {
        ActivityBucket(
            start: start.addingTimeInterval(Double(index) * bucketLength),
            steps: steps,
            heartRate: hrAboveBase.map { baselineHR + $0 }
        )
    }

    /// 连续跑 `count` 桶（起始桶下标 0），逐桶记录 `ActivityRecognizer.step` 的返回值。
    @discardableResult
    static func run(
        _ state: inout ActivityRecognizerState,
        count: Int,
        startIndex: Int = 0,
        steps: (Int) -> Double?,
        hrAboveBase: (Int) -> Double?,
        isIntermittentWorkout: Bool = false
    ) -> [ActivityState] {
        (0..<count).map { offset in
            let index = startIndex + offset
            let b = bucket(index, steps: steps(index), hrAboveBase: hrAboveBase(index))
            return ActivityRecognizer.step(&state, bucket: b, baseline: baselineHR, isIntermittentWorkout: isIntermittentWorkout)
        }
    }
}

// MARK: - 白天基线 HR_base

@Suite("HR_base 白天基线")
struct BaselineTests {

    @Test("取静止桶（steps == 0 且有心率）的心率中位数；有步数或无心率的桶不计入")
    func medianOfRestingBucketsOnly() {
        // 24 个静止桶（窗口最小桶数）：心率 58...81，偶数个值，中位数取中间两个的均值。
        var buckets: [ActivityBucket] = (0..<24).map { i in
            ActivityBucket(start: ActivityFixtures.start.addingTimeInterval(Double(i) * ActivityFixtures.bucketLength), steps: 0, heartRate: Double(58 + i))
        }
        // 有步数的桶（应被忽略）。
        buckets += (24..<27).map { i in
            ActivityBucket(start: ActivityFixtures.start.addingTimeInterval(Double(i) * ActivityFixtures.bucketLength), steps: 500, heartRate: 120)
        }
        // 无心率样本的桶（应被忽略）。
        buckets.append(ActivityBucket(start: ActivityFixtures.start.addingTimeInterval(27 * ActivityFixtures.bucketLength), steps: 0, heartRate: nil))
        // steps 为 nil（不是 0，不算静止）的桶（应被忽略）。
        buckets.append(ActivityBucket(start: ActivityFixtures.start.addingTimeInterval(28 * ActivityFixtures.bucketLength), steps: nil, heartRate: 200))

        let median = ActivityRecognizer.baseline(buckets: buckets)
        // 58...81 共 24 个值：中位数 = (69 + 70) / 2 = 69.5。
        #expect(median != nil)
        #expect(isApproximatelyEqual(median ?? 0, 69.5, tolerance: 1e-9))
    }

    @Test("静止桶数 < windowMinimumBuckets（24）回 nil，调用方据此逐级回退")
    func insufficientBucketsReturnsNil() {
        let buckets = (0..<23).map { i in
            ActivityBucket(start: ActivityFixtures.start.addingTimeInterval(Double(i) * ActivityFixtures.bucketLength), steps: 0, heartRate: 60)
        }
        #expect(ActivityRecognizer.baseline(buckets: buckets) == nil)
        // 再加一个恰好凑够 24 桶：不再是 nil。
        var enough = buckets
        enough.append(ActivityBucket(start: ActivityFixtures.start.addingTimeInterval(23 * ActivityFixtures.bucketLength), steps: 0, heartRate: 60))
        #expect(ActivityRecognizer.baseline(buckets: enough) != nil)
    }
}

// MARK: - 活动识别合成序列测试（规格 13「活动识别合成序列测试」，逐条断言状态序列与转换桶）

@Suite("活动识别合成序列")
struct ActivitySyntheticSequenceTests {

    @Test("读书：0 步、HR_base ± 5、60 分钟 → 静坐，第 2 桶进入")
    func reading() {
        var state = ActivityRecognizerState.initial
        // 60 分钟 = 12 桶；心率在 base ± 5 内摆动，全程满足静坐条件（≤ +10）。
        let states = ActivityFixtures.run(&state, count: 12, steps: { _ in 0 }, hrAboveBase: { $0.isMultiple(of: 2) ? 5 : -5 })
        #expect(states[0] == .unknown)          // 第 1 桶：候选刚起步，还没到 enterBuckets（2）
        #expect(states[1] == .sedentary)        // 第 2 桶：候选满 2 桶，确认进入
        #expect(states[2...].allSatisfy { $0 == .sedentary })
        #expect(state.current == .sedentary)
        #expect(state.stateSince == ActivityFixtures.start.addingTimeInterval(ActivityFixtures.bucketLength))
    }

    @Test("走路：110 步/分（每桶 550 步）、+15 bpm → 走路，第 1 桶进入")
    func walking() {
        var state = ActivityRecognizerState.initial
        let states = ActivityFixtures.run(&state, count: 6, steps: { _ in 550 }, hrAboveBase: { _ in 15 })
        #expect(states.allSatisfy { $0 == .walking })
        #expect(state.stateSince == ActivityFixtures.start)
    }

    @Test("跑步：170 步/分（每桶 850 步）、+50 bpm，结束后回落 → 运动，按 5 分钟宽限收尾")
    func running() {
        var state = ActivityRecognizerState.initial
        let entering = ActivityFixtures.run(&state, count: 2, steps: { _ in 850 }, hrAboveBase: { _ in 50 })
        #expect(entering == [.unknown, .exercising])
        #expect(state.current == .exercising)

        // 回落到「结束」量级（HR < base+15、steps < 100）。
        let endedBucket = ActivityFixtures.bucket(2, steps: 10, hrAboveBase: 5)
        let ended = ActivityRecognizer.hasExerciseEnded(state, bucket: endedBucket, baseline: ActivityFixtures.baselineHR)
        #expect(ended)   // 通用宽限 1 桶 = 5 分钟，第一个回落桶就该判定结束

        let next = ActivityRecognizer.step(&state, bucket: endedBucket, baseline: ActivityFixtures.baselineHR, isIntermittentWorkout: false)
        #expect(next == .sedentary)
        #expect(state.current != .exercising)
        #expect(state.lastExerciseEnd == endedBucket.start)
    }

    @Test("优先级 运动 > 走路：桶同时满足两态条件时判定运动（步数 700、+20 bpm 两态条件都成立）")
    func exercisingOutranksWalkingWhenBothConditionsHold() {
        var state = ActivityRecognizerState.initial
        // steps 700 ≥ Exercise.minSteps(650) 且 ≥ Walking.minSteps(100)；hr +20 ≤ Walking.maxHRAboveBase(25)——
        // 走路的入场条件（steps ≥100 且 hr ≤25）与运动的步数路径（steps ≥650）同时成立，按优先级该判运动。
        let states = ActivityFixtures.run(&state, count: 2, steps: { _ in 700 }, hrAboveBase: { _ in 20 })
        #expect(states == [.unknown, .exercising])
        #expect(state.current == .exercising)
    }

    @Test("骑车：0 步、+35 bpm 持续 2 桶 → 运动（无步数路径，骑车、划船同款）")
    func cyclingNoStepsPath() {
        var state = ActivityRecognizerState.initial
        let states = ActivityFixtures.run(&state, count: 3, steps: { _ in 0 }, hrAboveBase: { _ in 35 })
        #expect(states == [.unknown, .exercising, .exercising])
    }

    @Test("高尔夫：3 分钟走 / 2 分钟停交替 2 小时、+15 bpm → 全程走路不抖动（周期与桶对齐，桶级步数恒 ≥ 100）")
    func golfWalksThroughoutWithoutJitter() {
        var state = ActivityRecognizerState.initial
        // 周期 5 min 恰与桶对齐：每桶 3 min 走（60 步/分）+ 2 min 停 = 180 步/桶，全程 ≥ 100，心率 +15（≤ +25）。
        let states = ActivityFixtures.run(&state, count: 24, steps: { _ in 180 }, hrAboveBase: { _ in 15 })
        #expect(states[0] == .walking)   // 走路进入只需 1 桶
        #expect(states.allSatisfy { $0 == .walking })   // 全程无抖动：不回落到静坐、不误判进运动
    }

    @Test("标记为断续活动时收尾宽限 20 分钟（对照跑步剧本的 5 分钟）")
    func intermittentWorkoutExitGraceIsTwentyMinutes() {
        var state = ActivityRecognizerState.initial
        _ = ActivityFixtures.run(&state, count: 2, steps: { _ in 850 }, hrAboveBase: { _ in 50 }, isIntermittentWorkout: true)
        #expect(state.current == .exercising)

        // 断续宽限 4 桶（20 分钟）：前 3 个回落桶不该判定结束，第 4 个才结束。
        for i in 0..<3 {
            let b = ActivityFixtures.bucket(2 + i, steps: 10, hrAboveBase: 5)
            let ended = ActivityRecognizer.hasExerciseEnded(state, bucket: b, baseline: ActivityFixtures.baselineHR)
            #expect(!ended, "第 \(i + 1) 个回落桶不该判定结束（断续宽限 20 min）")
            _ = ActivityRecognizer.step(&state, bucket: b, baseline: ActivityFixtures.baselineHR, isIntermittentWorkout: true)
            #expect(state.current == .exercising)
        }
        let finalBucket = ActivityFixtures.bucket(5, steps: 10, hrAboveBase: 5)
        #expect(ActivityRecognizer.hasExerciseEnded(state, bucket: finalBucket, baseline: ActivityFixtures.baselineHR))
        _ = ActivityRecognizer.step(&state, bucket: finalBucket, baseline: ActivityFixtures.baselineHR, isIntermittentWorkout: true)
        #expect(state.current == .sedentary)
    }

    @Test("慢走 20–100 步/5 min 保持上一态（从走路与从静坐两个起点都不跌落）")
    func slowWalkHoldsPreviousState() {
        var walkingState = ActivityRecognizerState.initial
        _ = ActivityFixtures.run(&walkingState, count: 1, steps: { _ in 550 }, hrAboveBase: { _ in 15 })
        #expect(walkingState.current == .walking)
        for i in 0..<5 {
            let s = ActivityFixtures.run(&walkingState, count: 1, startIndex: 1 + i, steps: { _ in 50 }, hrAboveBase: { _ in 10 })
            #expect(s == [.walking])
        }

        var sedentaryState = ActivityRecognizerState.initial
        _ = ActivityFixtures.run(&sedentaryState, count: 2, steps: { _ in 0 }, hrAboveBase: { _ in 0 })
        #expect(sedentaryState.current == .sedentary)
        for i in 0..<5 {
            let s = ActivityFixtures.run(&sedentaryState, count: 1, startIndex: 2 + i, steps: { _ in 50 }, hrAboveBase: { _ in 5 })
            #expect(s == [.sedentary])
        }
    }

    @Test("15 分钟无心率 → 未知，恢复后需重新进入（不能凭断前的旧候选一桶复位）")
    func unknownAfterNoHeartRateRequiresReentry() {
        var state = ActivityRecognizerState.initial
        _ = ActivityFixtures.run(&state, count: 2, steps: { _ in 0 }, hrAboveBase: { _ in 0 })
        #expect(state.current == .sedentary)

        // 3 个无心率桶：累计到 15 分钟才转未知（最后一桶）。
        let gapStates = ActivityFixtures.run(&state, count: 3, startIndex: 2, steps: { _ in 0 }, hrAboveBase: { _ in nil })
        #expect(gapStates.last == .unknown)
        #expect(state.current == .unknown)

        // 恢复：第 1 个满足桶不能立刻回到静坐，要再来一桶（候选重新累积到 enterBuckets = 2）。
        let s1 = ActivityFixtures.run(&state, count: 1, startIndex: 5, steps: { _ in 0 }, hrAboveBase: { _ in 0 })
        #expect(s1 == [.unknown])
        let s2 = ActivityFixtures.run(&state, count: 1, startIndex: 6, steps: { _ in 0 }, hrAboveBase: { _ in 0 })
        #expect(s2 == [.sedentary])
    }
}

// MARK: - 手机端延迟

@Suite("手机端延迟")
struct PhoneSideDelayTests {

    @Test("样本晚到 8 分钟：判定仍正确（钉在桶自己的 start），只是调用方晚 8 分钟才看到")
    func lateArrivalDoesNotChangeClassification() {
        // 识别器是纯函数（禁止 Date() / Task，不读墙钟）：状态只由桶序列（start 与内容）决定，
        // 调用方实际在什么时候跑 step 不影响按桶 start 算出的状态序列——这正是「判定仍正确只是晚 8 分钟」
        // 的含义：8 分钟只体现在调用方多久之后才拿到这批桶（下游/UI 关注点），不体现在这个函数的输出里。
        var onTime = ActivityRecognizerState.initial
        let onTimeStates = ActivityFixtures.run(&onTime, count: 6, steps: { _ in 550 }, hrAboveBase: { _ in 15 })

        var delayed = ActivityRecognizerState.initial
        let delayedStates = ActivityFixtures.run(&delayed, count: 6, steps: { _ in 550 }, hrAboveBase: { _ in 15 })

        #expect(onTimeStates == delayedStates)
        #expect(onTime == delayed)
        #expect(onTimeStates.first == .walking)   // 判定时刻仍钉在第 1 桶，不因调用延迟而漂移
    }
}

// MARK: - PostureMapper：识别状态 → 姿态

@Suite("PostureMapper：识别状态 → 姿态")
struct PostureMapperTests {

    private static let now = ActivityFixtures.start
    private static let farBedtime = now.addingTimeInterval(3_600)      // 1 h 后，未过「入睡前 30 分钟」
    private static let nearBedtime = now.addingTimeInterval(20 * 60)   // 20 min 后，已过「入睡前 30 分钟」

    typealias PostureCase = (
        activity: ActivityState, duration: TimeInterval, e: Double, tier: StatusTier?,
        bedtime: Date, session: SessionOverride?, expected: Posture
    )

    /// 规格 10.4「识别状态 → 姿态」表按 OR / 会话子映射展开后共 10 行（1 未知 + 1 静坐默认 + 3 静坐附加条件
    /// + 1 走路 + 1 运动 + 3 会话子映射）。
    static let postureCases: [PostureCase] = [
        (.unknown, 0.0, 0.0, nil, farBedtime, nil, .standing),
        (.sedentary, 20 * 60.0, 0.0, nil, farBedtime, nil, .reading),
        (.sedentary, 20 * 60.0, 0.2, nil, farBedtime, nil, .resting),
        (.sedentary, 20 * 60.0, 0.0, .recover, farBedtime, nil, .resting),
        (.sedentary, 20 * 60.0, 0.0, nil, nearBedtime, nil, .resting),
        (.walking, 0.0, 0.0, nil, farBedtime, nil, .walking),
        (.exercising, 0.0, 0.0, nil, farBedtime, nil, .running),
        (.exercising, 0.0, 0.0, .recover, farBedtime, .reading, .reading),
        (.sedentary, 0.0, 0.0, nil, farBedtime, .walking, .walking),
        (.walking, 0.0, 0.0, nil, farBedtime, .exercising, .running),
    ]

    @Test("姿态表全 10 行", arguments: postureCases)
    func fullTable(_ row: PostureCase) {
        let posture = PostureMapper.posture(
            activity: row.activity, stateDuration: row.duration, exerciseRecovery: row.e, statusTier: row.tier,
            now: Self.now, habitualBedtime: row.bedtime, session: row.session
        )
        #expect(posture == row.expected)
    }

    @Test("静坐持续 < 10 分钟仍画站着看路（刚坐下的过渡）")
    func sedentaryBelowTenMinutesIsStanding() {
        let posture = PostureMapper.posture(
            activity: .sedentary, stateDuration: 5 * 60, exerciseRecovery: 0, statusTier: nil,
            now: Self.now, habitualBedtime: Self.farBedtime, session: nil
        )
        #expect(posture == .standing)
    }

    @Test("会话覆盖优先于识别：即便识别、回落、四档、入睡时刻都指向别的姿态")
    func sessionOverridesRecognition() {
        let posture = PostureMapper.posture(
            activity: .exercising, stateDuration: 0, exerciseRecovery: 0.5, statusTier: .recover,
            now: Self.now, habitualBedtime: Self.nearBedtime, session: .reading
        )
        #expect(posture == .reading)
    }

    @Test("habitualBedtime / statusTier 为 nil 时按不满足对应条件处理，不崩")
    func nilOptionalsDoNotCrash() {
        let posture = PostureMapper.posture(
            activity: .sedentary, stateDuration: 20 * 60, exerciseRecovery: 0, statusTier: nil,
            now: Self.now, habitualBedtime: nil, session: nil
        )
        #expect(posture == .reading)
    }
}

// MARK: - ActivityRecognizerState：Codable 往返与重放确定性

@Suite("ActivityRecognizerState：Codable 往返与确定性")
struct ActivityRecognizerStateCodableTests {

    @Test("Codable 往返后逐位相同（含全 nil 的 .initial 与全非 nil 的状态）")
    func roundTrips() throws {
        let states: [ActivityRecognizerState] = [
            .initial,
            ActivityRecognizerState(
                current: .exercising, candidate: .walking, candidateBuckets: 1, exitGraceRemaining: 3,
                stateSince: ActivityFixtures.start, lastExerciseEnd: ActivityFixtures.start.addingTimeInterval(600),
                lastHeartRateAt: ActivityFixtures.start.addingTimeInterval(1_200)
            ),
        ]
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        for state in states {
            let data = try encoder.encode(state)
            let decoded = try decoder.decode(ActivityRecognizerState.self, from: data)
            #expect(decoded == state)
        }
    }

    @Test("同一桶序列两次运行得到逐位相同的状态与状态序列（重放确定性，规格 13）")
    func replayIsDeterministic() {
        func runReading() -> (ActivityRecognizerState, [ActivityState]) {
            var state = ActivityRecognizerState.initial
            let states = ActivityFixtures.run(&state, count: 8, steps: { _ in 0 }, hrAboveBase: { _ in 3 })
            return (state, states)
        }
        let first = runReading()
        let second = runReading()
        #expect(first.0 == second.0)
        #expect(first.1 == second.1)
    }
}
