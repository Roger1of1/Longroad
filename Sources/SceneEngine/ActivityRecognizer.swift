import Foundation
import VitalsCore

/// 三态活动识别（静坐 / 走路 / 运动）+ 未知，与运动结束判定（规格 10.4）。
///
/// `step` 是一个确定性的桶级状态机，规则如下：
///
/// 1. 追踪最近一次有心率样本的桶起点（`state.lastHeartRateAt`）；本桶起点距其 ≥ `unknownAfterNoHR`（15 min）
///    → 输出 `.unknown`，**不动** `candidate` / `candidateBuckets` / `exitGraceRemaining`（规格「不改 candidate」）。
///    恢复有心率后必须重新走一遍候选累积才能进入任何一态——不能凭空断前累积的候选一桶复位，这就是
///   「恢复后需要重新进入」的含义。
/// 2. 否则按优先级 运动 > 走路 > 静坐 评估本桶「满足条件的最高态」`highest`（可能为 nil，例如慢走 20–100 步/5 min，
///    两态的入场条件都够不着）。
/// 3. `highest == current` → 保持，退出宽限回满，候选清空（当前态自己在成立，不需要候选）。
/// 4. `highest` 存在且优先级高于 `current`（`current == .unknown` 时任何非 nil 的 `highest` 都算更高）→
///    候选累积：与上一桶的候选相同则计数 +1，不同则重置为 1；累积到该态的 `enterBuckets` 即确认进入
///    （运动的「心率 ≥ base+30 持续 ≥2 桶」正是靠这套计数天然满足，不用额外代码）。
/// 5. 否则（`highest` 优先级低于 `current`，或 `highest == nil`）→ 消耗退出宽限；宽限耗尽后回落一层——
///    静坐没有更低层，永远保持；走路检查静坐条件是否成立；运动检查「运动结束」的量级是否成立（见下）。
///    都不成立则保持 `current` 不变——「慢走 20–100 步/5 min 保持上一态」是这条路径的自然结果，不是特判。
///
/// **运动的退出条件用「结束」量级，不是入场条件的反面**：规格把「运动结束的判定」（HR < base+15 且
/// steps < 100，供 10.5 会话收尾）紧跟在判定表后面给出，这里把它同时当成状态机里运动态的退出触发——
/// 入场条件（steps ≥ 650 或 HR ≥ base+30）失败但没到「结束」量级的桶（两次间歇之间的短暂心率回落、
/// 中场休息）仍按满宽限对待，不消耗退出宽限，避免运动中的正常起伏被误判成走路/静坐。这也是
/// `intermittentExitGraceBuckets`（断续宽限 20 min）真正生效的地方：宽限计数只在「结束」量级的桶上递减。
public enum ActivityRecognizer {

    // MARK: - 白天基线

    /// 窗内 `steps == 0`（不是 nil）且有心率的桶（「静止桶」）的心率中位数；这样的桶数 <
    /// `SceneConstants.Activity.Baseline.windowMinimumBuckets` 返回 nil。
    ///
    /// 日期窗口过滤（14 天 / 7 天、白天）由调用方做，本函数只对传入的桶取中位数；调用方逐级回退
    /// 14 天 → 7 天 → WHOOP 睡眠 RHR + 8 bpm（本函数不知道回退链，只回答「这一批桶够不够」）。
    public static func baseline(buckets: [ActivityBucket]) -> Double? {
        let resting = buckets.compactMap { bucket -> Double? in
            guard bucket.steps == 0, let heartRate = bucket.heartRate else { return nil }
            return heartRate
        }
        guard resting.count >= SceneConstants.Activity.Baseline.windowMinimumBuckets else { return nil }
        return DeterministicStats.median(resting)
    }

    // MARK: - 逐桶状态机

    @discardableResult
    public static func step(
        _ state: inout ActivityRecognizerState,
        bucket: ActivityBucket,
        baseline: Double,
        isIntermittentWorkout: Bool
    ) -> ActivityState {
        if let heartRate = bucket.heartRate, heartRate.isFinite {
            state.lastHeartRateAt = bucket.start
        }
        guard let lastHeartRateAt = state.lastHeartRateAt,
              bucket.start.timeIntervalSince(lastHeartRateAt) < SceneConstants.Activity.unknownAfterNoHR
        else {
            state.current = .unknown
            return .unknown
        }

        let highest = highestSatisfiedState(bucket: bucket, baseline: baseline)

        if highest == state.current {
            clearCandidate(&state)
            resetGrace(&state, for: state.current, isIntermittentWorkout: isIntermittentWorkout)
            return state.current
        }

        if let highest, highest.priority > state.current.priority {
            advanceCandidate(&state, toward: highest)
            enterIfReady(&state, bucketStart: bucket.start, isIntermittentWorkout: isIntermittentWorkout)
            return state.current
        }

        clearCandidate(&state)
        fallBack(&state, bucket: bucket, baseline: baseline, isIntermittentWorkout: isIntermittentWorkout)
        return state.current
    }

    /// 推进一桶，并报告这一桶是否「运动结束」（规格 10.4「运动结束的判定」，供 10.5 运动会话收尾）。
    ///
    /// 结束只有一个真相来源：`step` 自己的转换——本桶之前是 `.exercising`，本桶之后落到走路或静坐。这正是
    /// `fallBackFromExercising` 宽限耗尽后的两条真转换分支，它们同时把 `lastExerciseEnd` 记成本桶起点。
    /// 下面两种桶**不算**结束：「结束」量级但既不是走路也不是静坐（20 ≤ steps < 100，或 HR ∈ (base+10, base+15)），
    /// `step` 回满宽限、仍是运动；无心率 15 分钟转 `.unknown`，识别不知道人在做什么，也不写 `lastExerciseEnd`。
    /// 不另设「结束」谓词，也就没有「必须在 step 之前问」的调用顺序约束。
    public static func advance(
        _ state: inout ActivityRecognizerState,
        bucket: ActivityBucket,
        baseline: Double,
        isIntermittentWorkout: Bool
    ) -> (state: ActivityState, exerciseEnded: Bool) {
        let wasExercising = state.current == .exercising
        let current = step(&state, bucket: bucket, baseline: baseline, isIntermittentWorkout: isIntermittentWorkout)
        let ended = wasExercising && (current == .walking || current == .sedentary)
        return (current, ended)
    }

    // MARK: - 每态的入场条件（同时是走路 / 静坐的退出条件；运动的退出条件见 `isExerciseEnded`）

    private static func isSedentary(bucket: ActivityBucket, baseline: Double) -> Bool {
        (bucket.steps ?? 0) < SceneConstants.Activity.Sedentary.maxSteps
            && hrAboveBase(bucket, baseline: baseline) <= SceneConstants.Activity.Sedentary.maxHRAboveBase
    }

    private static func isWalking(bucket: ActivityBucket, baseline: Double) -> Bool {
        (bucket.steps ?? 0) >= SceneConstants.Activity.Walking.minSteps
            && hrAboveBase(bucket, baseline: baseline) <= SceneConstants.Activity.Walking.maxHRAboveBase
    }

    private static func isExercising(bucket: ActivityBucket, baseline: Double) -> Bool {
        (bucket.steps ?? 0) >= SceneConstants.Activity.Exercise.minSteps
            || hrAboveBase(bucket, baseline: baseline) >= SceneConstants.Activity.Exercise.minHRAboveBase
    }

    /// 运动「结束」量级：心率回落到 base+15 以内，且步数 < 100（比入场条件的反面更严格，参见类型注释）。
    private static func isExerciseEnded(bucket: ActivityBucket, baseline: Double) -> Bool {
        hrAboveBase(bucket, baseline: baseline) < SceneConstants.Activity.Exercise.endHRAboveBase
            && (bucket.steps ?? 0) < SceneConstants.Activity.Exercise.endMaxSteps
    }

    /// 心率相对基线的差；没有心率样本时按 0 处理——既不会让「≤ 上限」类条件失败，也不会让「≥ 下限」类条件
    /// 白白达标，只是把该桶的判定交给步数路径。
    private static func hrAboveBase(_ bucket: ActivityBucket, baseline: Double) -> Double {
        guard let heartRate = bucket.heartRate else { return 0 }
        return heartRate - baseline
    }

    /// 本桶「满足条件的最高态」，优先级 运动 > 走路 > 静坐；都不满足（如慢走 20–100 步/5 min）返回 nil。
    private static func highestSatisfiedState(bucket: ActivityBucket, baseline: Double) -> ActivityState? {
        if isExercising(bucket: bucket, baseline: baseline) { return .exercising }
        if isWalking(bucket: bucket, baseline: baseline) { return .walking }
        if isSedentary(bucket: bucket, baseline: baseline) { return .sedentary }
        return nil
    }

    // MARK: - 候选累积（进入更高态）

    private static func advanceCandidate(_ state: inout ActivityRecognizerState, toward highest: ActivityState) {
        if state.candidate == highest {
            state.candidateBuckets += 1
        } else {
            state.candidate = highest
            state.candidateBuckets = 1
        }
    }

    private static func enterBuckets(for activityState: ActivityState) -> Int {
        switch activityState {
        case .unknown: 0
        case .sedentary: SceneConstants.Activity.Sedentary.enterBuckets
        case .walking: SceneConstants.Activity.Walking.enterBuckets
        case .exercising: SceneConstants.Activity.Exercise.enterBuckets
        }
    }

    private static func enterIfReady(_ state: inout ActivityRecognizerState, bucketStart: Date, isIntermittentWorkout: Bool) {
        guard let candidate = state.candidate, state.candidateBuckets >= enterBuckets(for: candidate) else { return }
        state.current = candidate
        state.stateSince = bucketStart
        state.candidate = nil
        state.candidateBuckets = 0
        resetGrace(&state, for: candidate, isIntermittentWorkout: isIntermittentWorkout)
    }

    private static func clearCandidate(_ state: inout ActivityRecognizerState) {
        state.candidate = nil
        state.candidateBuckets = 0
    }

    private static func resetGrace(_ state: inout ActivityRecognizerState, for activityState: ActivityState, isIntermittentWorkout: Bool) {
        switch activityState {
        case .unknown, .sedentary:
            state.exitGraceRemaining = 0
        case .walking:
            state.exitGraceRemaining = SceneConstants.Activity.Walking.exitGraceBuckets
        case .exercising:
            state.exitGraceRemaining = isIntermittentWorkout
                ? SceneConstants.Activity.Exercise.intermittentExitGraceBuckets
                : SceneConstants.Activity.Exercise.exitGraceBuckets
        }
    }

    // MARK: - 回落（当前态条件不满足、且没有更高态满足）

    private static func fallBack(_ state: inout ActivityRecognizerState, bucket: ActivityBucket, baseline: Double, isIntermittentWorkout: Bool) {
        switch state.current {
        case .unknown:
            return   // highest == nil 且已经是未知：没有候选可累积，保持。
        case .sedentary:
            return   // 最低层，没有更低态；慢走等只是没能满足更高态，保持。
        case .walking:
            fallBackFromWalking(&state, bucket: bucket, baseline: baseline)
        case .exercising:
            fallBackFromExercising(&state, bucket: bucket, baseline: baseline, isIntermittentWorkout: isIntermittentWorkout)
        }
    }

    private static func fallBackFromWalking(_ state: inout ActivityRecognizerState, bucket: ActivityBucket, baseline: Double) {
        state.exitGraceRemaining -= 1
        guard state.exitGraceRemaining <= 0 else { return }
        if isSedentary(bucket: bucket, baseline: baseline) {
            state.current = .sedentary
            state.stateSince = bucket.start
            resetGrace(&state, for: .sedentary, isIntermittentWorkout: false)
        } else {
            // 否则保持（例如慢走 20–100 步/5 min）；宽限重新给满，避免下一桶立刻又被判定「耗尽」。
            resetGrace(&state, for: .walking, isIntermittentWorkout: false)
        }
    }

    private static func fallBackFromExercising(
        _ state: inout ActivityRecognizerState, bucket: ActivityBucket, baseline: Double, isIntermittentWorkout: Bool
    ) {
        guard isExerciseEnded(bucket: bucket, baseline: baseline) else {
            // 入场条件的反面成立，但还没到「结束」量级（例如两次间歇之间的短暂回落）：不消耗宽限，按满宽限对待。
            resetGrace(&state, for: .exercising, isIntermittentWorkout: isIntermittentWorkout)
            return
        }
        state.exitGraceRemaining -= 1
        guard state.exitGraceRemaining <= 0 else { return }
        // 宽限耗尽：回到上一层。按简报顺序先看走路再看静坐；在当前阈值下「结束」要求 steps < 100，
        // 与走路入场 steps ≥ 100 互斥，故 isWalking 分支在数值上不可达——仍保留检查，为未来调整常量留口子。
        if isWalking(bucket: bucket, baseline: baseline) {
            state.current = .walking
            state.stateSince = bucket.start
            state.lastExerciseEnd = bucket.start
            resetGrace(&state, for: .walking, isIntermittentWorkout: false)
        } else if isSedentary(bucket: bucket, baseline: baseline) {
            state.current = .sedentary
            state.stateSince = bucket.start
            state.lastExerciseEnd = bucket.start
            resetGrace(&state, for: .sedentary, isIntermittentWorkout: false)
        } else {
            // 否则保持：current 仍是 .exercising，没有真的结束，宽限重新给满等下一桶再判定。
            resetGrace(&state, for: .exercising, isIntermittentWorkout: isIntermittentWorkout)
        }
    }
}
