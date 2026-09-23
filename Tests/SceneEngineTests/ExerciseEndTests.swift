import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// 运动结束的判定（规格 10.4，供 10.5 会话收尾）：`ActivityRecognizer.advance` 只认 `step` 自己的转换——
/// 之前是运动、之后落到走路或静坐（同时 `lastExerciseEnd` 记成本桶起点）。没有独立的「结束」谓词，也就没有调用顺序约束。
@Suite("ActivityRecognizer.advance：运动结束")
struct ExerciseEndTests {

    private static let bucketLength = SceneConstants.Activity.bucketLength
    private static let start = Date(timeIntervalSince1970: 1_772_294_400)
    private static let baseline = 60.0

    private static func bucket(_ index: Int, steps: Double?, hrAboveBase: Double?) -> ActivityBucket {
        ActivityBucket(start: start.addingTimeInterval(Double(index) * bucketLength), steps: steps, heartRate: hrAboveBase.map { baseline + $0 })
    }

    /// 两桶跑步进入运动之后的状态。
    private static func exercisingState(isIntermittentWorkout: Bool = false) -> ActivityRecognizerState {
        var state = ActivityRecognizerState.initial
        for index in 0..<2 {
            _ = ActivityRecognizer.step(&state, bucket: bucket(index, steps: 850, hrAboveBase: 50), baseline: baseline, isIntermittentWorkout: isIntermittentWorkout)
        }
        return state
    }

    @Test("跑步两桶进入运动，回落桶上 exerciseEnded 为真；状态与单独调 step 逐桶相同，结束那一桶记下 lastExerciseEnd")
    func advanceMatchesStepAndFlagsTheTransition() {
        var advanced = ActivityRecognizerState.initial
        var stepped = ActivityRecognizerState.initial
        let buckets = [
            Self.bucket(0, steps: 850, hrAboveBase: 50),
            Self.bucket(1, steps: 850, hrAboveBase: 50),
            Self.bucket(2, steps: 10, hrAboveBase: 5),    // 结束量级，宽限 1 桶 → 这一桶判定结束
            Self.bucket(3, steps: 10, hrAboveBase: 5),
        ]
        var endedFlags: [Bool] = []
        var returned: [ActivityState] = []
        for bucket in buckets {
            let result = ActivityRecognizer.advance(&advanced, bucket: bucket, baseline: Self.baseline, isIntermittentWorkout: false)
            let stepState = ActivityRecognizer.step(&stepped, bucket: bucket, baseline: Self.baseline, isIntermittentWorkout: false)
            returned.append(result.state)
            endedFlags.append(result.exerciseEnded)
            #expect(advanced == stepped, "advance 不改变 step 的状态推进")
            #expect(result.state == stepState)
        }
        #expect(returned == [.unknown, .exercising, .sedentary, .sedentary])
        #expect(endedFlags == [false, false, true, false])
        #expect(advanced.lastExerciseEnd == buckets[2].start)
    }

    @Test("「结束」量级但既不是走路也不是静坐的桶（40 步、+12 bpm）：仍是运动，不报结束；宽限回满后再来同样的桶也不报")
    func endMagnitudeButNeitherWalkingNorSedentaryIsNotAnEnd() {
        var state = Self.exercisingState()
        #expect(state.current == .exercising)
        // 等红灯：steps 40（< 100，但 ≥ 20 不算静坐）、HR base+12（< +15，但 > +10 不算静坐）。
        var flags: [Bool] = []
        for index in 2..<6 {
            let result = ActivityRecognizer.advance(&state, bucket: Self.bucket(index, steps: 40, hrAboveBase: 12), baseline: Self.baseline, isIntermittentWorkout: false)
            flags.append(result.exerciseEnded)
            #expect(result.state == .exercising)
        }
        #expect(flags == [false, false, false, false])
        #expect(state.lastExerciseEnd == nil, "没有真结束就不记结束时刻")

        // 真正的回落桶才报结束。
        let real = ActivityRecognizer.advance(&state, bucket: Self.bucket(6, steps: 10, hrAboveBase: 5), baseline: Self.baseline, isIntermittentWorkout: false)
        #expect(real.exerciseEnded)
        #expect(real.state == .sedentary)
        #expect(state.lastExerciseEnd == Self.bucket(6, steps: nil, hrAboveBase: nil).start)
    }

    @Test("运动中 15 分钟无心率转未知：落在「结束」量级的那一桶也不报结束、不记结束时刻")
    func unknownGateIsNotAnEnd() {
        var state = Self.exercisingState()
        // 手表心率断了，iPhone 步数还在：两桶步数路径保持运动（最近心率停在第 1 桶）。
        for index in 2..<4 {
            let result = ActivityRecognizer.advance(&state, bucket: Self.bucket(index, steps: 850, hrAboveBase: nil), baseline: Self.baseline, isIntermittentWorkout: false)
            #expect(result.state == .exercising)
            #expect(!result.exerciseEnded)
        }
        // 第 4 桶距最近心率已满 15 分钟 → 未知；这一桶本身是「结束」量级（10 步、无心率按 +0）。
        let gated = ActivityRecognizer.advance(&state, bucket: Self.bucket(4, steps: 10, hrAboveBase: nil), baseline: Self.baseline, isIntermittentWorkout: false)
        #expect(gated.state == .unknown)
        #expect(!gated.exerciseEnded)
        #expect(state.lastExerciseEnd == nil)
    }

    @Test("断续活动：宽限 4 桶，第 4 个回落桶才结束；exerciseEnded 只在那一桶为真")
    func intermittentGrace() {
        var state = Self.exercisingState(isIntermittentWorkout: true)
        #expect(state.current == .exercising)
        var flags: [Bool] = []
        for index in 2..<7 {
            flags.append(ActivityRecognizer.advance(&state, bucket: Self.bucket(index, steps: 10, hrAboveBase: 5), baseline: Self.baseline, isIntermittentWorkout: true).exerciseEnded)
        }
        #expect(flags == [false, false, false, true, false])
    }

    @Test("从持久化的状态续跑：走路态不经过运动，永不报结束")
    func resumesFromStoredState() {
        var stored = ActivityRecognizerState.initial
        stored.current = .walking
        stored.stateSince = Self.start
        stored.lastHeartRateAt = Self.start
        let result = ActivityRecognizer.advance(&stored, bucket: Self.bucket(1, steps: 550, hrAboveBase: 15), baseline: Self.baseline, isIntermittentWorkout: false)
        #expect(result.state == .walking)
        #expect(!result.exerciseEnded)
    }
}
