import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// Task 7 报告疑虑 2：`hasExerciseEnded` 必须在本桶更新前的快照上调用；`ActivityRecognitionPhase` 把调用顺序封进一次 `advance`。
@Suite("ActivityRecognitionPhase")
struct ActivityRecognitionPhaseTests {

    private static let bucketLength = SceneConstants.Activity.bucketLength
    private static let start = Date(timeIntervalSince1970: 1_772_294_400)
    private static let baseline = 60.0

    private static func bucket(_ index: Int, steps: Double?, hrAboveBase: Double?) -> ActivityBucket {
        ActivityBucket(start: start.addingTimeInterval(Double(index) * bucketLength), steps: steps, heartRate: hrAboveBase.map { baseline + $0 })
    }

    @Test("跑步两桶进入运动，回落桶上 exerciseEnded 为真，且状态与「先 hasExerciseEnded 后 step」的手工顺序逐桶相同")
    func advanceMatchesCorrectManualOrder() {
        var phase = ActivityRecognitionPhase(state: .initial)
        var manual = ActivityRecognizerState.initial
        #expect(phase.state == .initial)
        #expect(!phase.exerciseEnded)

        let buckets = [
            Self.bucket(0, steps: 850, hrAboveBase: 50),
            Self.bucket(1, steps: 850, hrAboveBase: 50),
            Self.bucket(2, steps: 10, hrAboveBase: 5),    // 结束量级，宽限 1 桶 → 这一桶判定结束
            Self.bucket(3, steps: 10, hrAboveBase: 5),
        ]
        var endedFlags: [Bool] = []
        var returned: [ActivityState] = []
        for bucket in buckets {
            let manualEnded = ActivityRecognizer.hasExerciseEnded(manual, bucket: bucket, baseline: Self.baseline)
            let manualState = ActivityRecognizer.step(&manual, bucket: bucket, baseline: Self.baseline, isIntermittentWorkout: false)
            let current = phase.advance(bucket: bucket, baseline: Self.baseline, isIntermittentWorkout: false)
            returned.append(current)
            endedFlags.append(phase.exerciseEnded)
            #expect(phase.state == manual)
            #expect(phase.exerciseEnded == manualEnded)
            #expect(current == manualState)
            if case .advanced(let state, _) = phase {
                #expect(state == manual)
            } else {
                Issue.record("advance 后应处于 .advanced")
            }
        }
        #expect(returned == [.unknown, .exercising, .sedentary, .sedentary])
        #expect(endedFlags == [false, false, true, false])
        #expect(phase.state.current == .sedentary)
        #expect(phase.state.lastExerciseEnd == buckets[2].start)
    }

    @Test("错误顺序（先 step 再问）永远拿不到结束——状态机不暴露这条路径，只能经 advance 得到正确答案")
    func wrongOrderWouldMissTheEnd() {
        var wrong = ActivityRecognizerState.initial
        var phase = ActivityRecognitionPhase(state: .initial)
        let buckets = [Self.bucket(0, steps: 850, hrAboveBase: 50), Self.bucket(1, steps: 850, hrAboveBase: 50), Self.bucket(2, steps: 10, hrAboveBase: 5)]
        var wrongEnded: [Bool] = []
        var phaseEnded: [Bool] = []
        for bucket in buckets {
            _ = ActivityRecognizer.step(&wrong, bucket: bucket, baseline: Self.baseline, isIntermittentWorkout: false)
            wrongEnded.append(ActivityRecognizer.hasExerciseEnded(wrong, bucket: bucket, baseline: Self.baseline))
            phase.advance(bucket: bucket, baseline: Self.baseline, isIntermittentWorkout: false)
            phaseEnded.append(phase.exerciseEnded)
        }
        #expect(wrongEnded == [false, false, false])   // 顺序错了的调用方永远看不到结束
        #expect(phaseEnded == [false, false, true])
    }

    @Test("断续活动：宽限 4 桶，第 4 个回落桶才结束；exerciseEnded 只在那一桶为真")
    func intermittentGrace() {
        var phase = ActivityRecognitionPhase(state: .initial)
        phase.advance(bucket: Self.bucket(0, steps: 850, hrAboveBase: 50), baseline: Self.baseline, isIntermittentWorkout: true)
        phase.advance(bucket: Self.bucket(1, steps: 850, hrAboveBase: 50), baseline: Self.baseline, isIntermittentWorkout: true)
        #expect(phase.state.current == .exercising)
        var flags: [Bool] = []
        for index in 2..<7 {
            phase.advance(bucket: Self.bucket(index, steps: 10, hrAboveBase: 5), baseline: Self.baseline, isIntermittentWorkout: true)
            flags.append(phase.exerciseEnded)
        }
        #expect(flags == [false, false, false, true, false])
    }

    @Test("从持久化的状态续跑：awaiting 持有的就是传入的快照；Equatable")
    func resumesFromStoredState() {
        var stored = ActivityRecognizerState.initial
        stored.current = .walking
        stored.stateSince = Self.start
        let phase = ActivityRecognitionPhase(state: stored)
        #expect(phase == .awaiting(stored))
        #expect(phase.state == stored)
        var advanced = phase
        advanced.advance(bucket: Self.bucket(1, steps: 550, hrAboveBase: 15), baseline: Self.baseline, isIntermittentWorkout: false)
        #expect(advanced != phase)
        #expect(advanced.state.current == .walking)
    }
}
