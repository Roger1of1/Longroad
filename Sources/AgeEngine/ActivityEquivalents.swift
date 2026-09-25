import Foundation
import VitalsCore

/// 一个白天的「活动步数」：步数 + 非步数锻炼的步当量（阶段 7 Task 7，AgeEngine 3.5.0；裁定 R-P7-33）。纯值、确定性。
///
/// - **当量**：`nonAmbulatory`（骑行、游泳、划船、椭圆机、滑雪、手摇车）与 `wheelchair` 锻炼的分钟 × 每分钟步当量：
///   MET（元数据；缺时按类别的缺省值）< 3 → 0，3–6 → 100，≥ 6 → 130（`AgeParameters.Activity`）。走跑类不折（步数已计），低强度与其余不折。
/// - **不重复**：减去这些锻炼窗内手表已经计的步（轮椅使用者是推动）——窗内的计数被当量「替换」，只在当量更大时往上加，
///   不会让总量低于实测（永不改数据）：净当量 = max(0, Σ 当量 − 窗内已计)。
/// - **轮椅使用者**（HealthKit `wheelchairUse`）：以推动次数（1 次按 1 步）+ 净当量代替步数，全部标低置信。
/// - `total` 只在底数（步数，或轮椅使用者的推动次数）有值时有值：没有步数来源不拿当量顶替（缺就是缺）。
/// - 没有可折的锻炼、也不是轮椅使用者时 `total == steps`，逐位相同（纯步行的日子与 3.4.0 相同）。
///
/// `total` 进微生命步数项（`DailyMicrolifeSettler.settle(activity:…)`）与动作触发 2 的表岁当量（`ActionDay.yesterdayActivitySteps`），同一个数。
public struct ActivityEquivalents: Sendable, Equatable, Codable {
    /// 当日步数（Apple Watch + iPhone，`AppleDailyRecord.steps`）；轮椅使用者也照记，但不进 `total`。
    public let steps: Double?
    /// 净当量（已扣锻炼窗内已计的步 / 推动，≥ 0）。
    public let workoutEquivalents: Double
    /// 轮椅使用者的推动次数（× 1 步 / 次）；不是轮椅使用者为 nil。
    public let pushEquivalents: Double?
    /// 步数项的输入：底数 + 净当量；底数缺为 nil。
    public let total: Double?
    /// 轮椅使用者，或净当量占总量 > 50%。
    public let lowConfidence: Bool

    public init(steps: Double?, workoutEquivalents: Double, pushEquivalents: Double?, total: Double?, lowConfidence: Bool) {
        self.steps = steps
        self.workoutEquivalents = workoutEquivalents
        self.pushEquivalents = pushEquivalents
        self.total = total
        self.lowConfidence = lowConfidence
    }

    /// 只有步数、没有可折锻炼的一天（`total == steps`）。
    public static func stepsOnly(_ steps: Double?) -> ActivityEquivalents {
        ActivityEquivalents(steps: steps, workoutEquivalents: 0, pushEquivalents: nil, total: steps, lowConfidence: false)
    }

    /// - `steps`：当日步数；`pushCount`：当日推动次数（只对轮椅使用者有用）。
    /// - `workouts`：已裁到这个白天窗内的锻炼（调用方裁，这里按记录的起止算分钟）；不折的类别在这里跳过。
    /// - `stepsDuringWorkouts`：折当量的那些锻炼窗内手表已计的步（轮椅使用者传推动）。
    public static func compute(
        steps: Double?, stepsDuringWorkouts: Double, workouts: [WorkoutRecord], pushCount: Double?, usesWheelchair: Bool
    ) -> ActivityEquivalents {
        let gross = workouts.reduce(0.0) { $0 + equivalents(of: $1) }
        let counted = stepsDuringWorkouts.isFinite ? max(0, stepsDuringWorkouts) : 0
        let net = max(0, gross - counted)
        if usesWheelchair {
            let pushes = pushCount.map { $0 * AgeParameters.Activity.stepsPerPush }
            return ActivityEquivalents(
                steps: steps, workoutEquivalents: net, pushEquivalents: pushes, total: pushes.map { $0 + net }, lowConfidence: true
            )
        }
        guard net > 0 else { return .stepsOnly(steps) }
        let total = steps.map { $0 + net }
        let share = total.map { $0 > 0 ? net / $0 : 0 } ?? 0
        return ActivityEquivalents(
            steps: steps, workoutEquivalents: net, pushEquivalents: nil, total: total,
            lowConfidence: share > AgeParameters.Activity.lowConfidenceShare
        )
    }

    /// 一次锻炼的毛当量：分钟 × 每分钟步当量（按 MET 分档）；不折的类别、非正时长为 0。
    public static func equivalents(of workout: WorkoutRecord) -> Double {
        guard let kind = workout.activityKind, AgeParameters.Activity.creditedKinds.contains(kind) else { return 0 }
        let minutes = workout.duration / 60
        guard minutes > 0, minutes.isFinite else { return 0 }
        return minutes * stepsPerMinute(mets: workout.averageMETs ?? AgeParameters.Activity.defaultMETs(for: kind))
    }

    /// MET → 每分钟步当量：< 3（或未知）0，3–6 100，≥ 6 130。
    public static func stepsPerMinute(mets: Double?) -> Double {
        typealias A = AgeParameters.Activity
        guard let mets, mets.isFinite, mets >= A.moderateMinimumMETs else { return 0 }
        return mets >= A.vigorousMinimumMETs ? A.vigorousStepsPerMinute : A.moderateStepsPerMinute
    }

    /// 折当量的锻炼（`nonAmbulatory` 与 `wheelchair`）。
    public static func isCredited(_ workout: WorkoutRecord) -> Bool {
        workout.activityKind.map(AgeParameters.Activity.creditedKinds.contains) ?? false
    }

    /// 折当量的锻炼裁到白天窗 `window` 里（跨窗的锻炼只算窗内那一段，不会在相邻两天各算一整次），按 (开始, id) 升序。
    /// 裁出的是一份新的记录（起止换成交集），原记录不动。
    public static func credited(_ workouts: [WorkoutRecord], within window: Range<Date>) -> [WorkoutRecord] {
        workouts.filter(isCredited).compactMap { workout -> WorkoutRecord? in
            let start = max(workout.start, window.lowerBound)
            let end = min(workout.end, window.upperBound)
            guard end > start else { return nil }
            return WorkoutRecord(
                workoutID: workout.workoutID, start: start, end: end, sport: workout.sport, strain: workout.strain,
                zoneDurations: workout.zoneDurations, source: workout.source, activityKind: workout.activityKind,
                averageMETs: workout.averageMETs, weatherTemperatureCelsius: workout.weatherTemperatureCelsius,
                activeEnergyKilocalories: workout.activeEnergyKilocalories
            )
        }.sorted { ($0.start, $0.workoutID.rawValue) < ($1.start, $1.workoutID.rawValue) }
    }
}
