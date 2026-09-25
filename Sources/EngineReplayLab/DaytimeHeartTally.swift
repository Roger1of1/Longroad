import Foundation
import Ingestion
import ModelEngine
import VitalsCore

/// X 表（阶段 7 Task 2；C3 = T13、A5 = T5 的现行基线）。可相加。
///
/// - 白天零步心率（`DaytimeHeartModel`）：有值天数占比；空跑里对自己的滞后基线（第 d−21…d−7 天的中位与 1.4826 × MAD，≥ 8 个值，
///   与夜间 `RobustBaseline` 同一窗形）的 z；感染簇首夜前 1–2 天 z ≥ 2 的比例（急性注入）对照饮酒次日与其余天（空跑）。
/// - 跨源 RHR（生产的 `CrossSourceRHRCheck`，固定带 [0, 10]、连续 14 天）：空跑里学到的偏移（前 56 个有 D 的日的中位，R-P7-22 的参考学习器）
///   对长程真值（全程 D 的中位）与结构真值（个人偏移 − Apple 差）；空跑被判「不一致」的天与段；`.whoopStep` 场景：+6 bpm 阶跃后多久被判、
///   阶跃后 112 夜里的红色事件有多少落在被判「不一致」（推送被挡）的日子，对照成对空跑。
public struct DaytimeHeartTally: Sendable, Equatable {
    public var users = 0
    public var nonRecordingUsers = 0
    public var offsets: [Double] = []
    public var days = 0
    public var validDays = 0
    /// 空跑零步心率对滞后基线的 z（上升为恶化）。
    public var z = ZMoments()
    public var infectionClusters = 0
    public var prodromeHits = 0
    public var drinkingDays = 0
    public var drinkingHits = 0
    public var otherDays = 0
    public var otherHits = 0
    /// 学到的偏移 − 长程真值；长程真值 − 结构真值（bpm，每人一个）。
    public var learnedMinusLongRun: [Double] = []
    public var longRunMinusStructural: [Double] = []
    public var crossSourceDays = 0
    public var inconsistentDays = 0
    public var inconsistentSegments = 0
    public var steps = 0
    public var stepsFlagged = 0
    public var stepFlagDelays: [Int] = []
    public var postStepDays = 0
    public var postStepFlaggedDays = 0
    public var postStepRedEvents = 0
    public var postStepRedEventsOnFlaggedDays = 0
    public var pairedNullPostStepRedEvents = 0

    public init() {}

    static let baselineWindow = EngineParameters.Baseline.lagEndDays...EngineParameters.Baseline.lagStartDays
    static let minimumBaselineValues = 8
    static let learningDays = 56
    static let postStepNights = EffectEvaluator.slowWindowNights

    public init(
        user: SyntheticUser, nullTrace: UserRunTrace, acuteTrace: UserRunTrace?, whoopStepTrace: UserRunTrace?
    ) {
        let null = DaytimeHeartModel.generate(user: user, effects: [])
        users = 1
        nonRecordingUsers = null.recordsHeartRate ? 0 : 1
        offsets = [null.offset]
        days = null.zeroStep.count
        validDays = null.zeroStep.compactMap { $0 }.count
        let nullZ = Self.laggedZ(null.zeroStep)
        for (day, value) in nullZ.enumerated() {
            guard let value else { continue }
            z.add(value, worseningIsNegative: false)
            if user.nights[day].drinks > 0 {
                drinkingDays += 1
                if value >= 2 { drinkingHits += 1 }
            } else {
                otherDays += 1
                if value >= 2 { otherHits += 1 }
            }
        }
        if let acuteTrace {
            let acute = DaytimeHeartModel.generate(user: user, effects: acuteTrace.effects)
            let acuteZ = Self.laggedZ(acute.zeroStep)
            for effect in acuteTrace.effects {
                guard case .acute(let cluster) = effect, cluster.kind == .infection else { continue }
                infectionClusters += 1
                let before = [cluster.startNight - 1, cluster.startNight - 2].filter(acuteZ.indices.contains)
                if before.contains(where: { (acuteZ[$0] ?? -.infinity) >= 2 }) { prodromeHits += 1 }
            }
        }

        let nullCross = Self.crossSource(nullTrace)
        crossSourceDays = nullCross.flags.count
        inconsistentDays = nullCross.flags.filter { $0 }.count
        inconsistentSegments = zip([false] + nullCross.flags, nullCross.flags).filter { !$0 && $1 }.count
        let differences = nullCross.differences.compactMap { $0 }
        if let longRun = Self.median(differences), let learned = Self.median(Array(differences.prefix(Self.learningDays))) {
            learnedMinusLongRun = [learned - longRun]
            longRunMinusStructural = [longRun - (null.offset - null.appleDelta)]
        }

        guard let whoopStepTrace,
              let step = whoopStepTrace.effects.compactMap({ effect -> WhoopStepChange? in
                  if case .whoopStep(let step) = effect { return step }
                  return nil
              }).first
        else { return }
        steps = 1
        let stepCross = Self.crossSource(whoopStepTrace)
        let window = step.startNight...(step.startNight + Self.postStepNights - 1)
        let dayIndexByNight = Self.dayIndexByNight(whoopStepTrace, keys: stepCross.keys)
        if let stepDay = window.lazy.compactMap({ dayIndexByNight[$0] }).first {
            let lastDay = window.reversed().lazy.compactMap { dayIndexByNight[$0] }.first ?? stepDay
            let post = (stepDay...max(stepDay, lastDay)).filter(stepCross.flags.indices.contains)
            postStepDays = post.count
            postStepFlaggedDays = post.filter { stepCross.flags[$0] }.count
            if let first = post.first(where: { stepCross.flags[$0] }) {
                stepsFlagged = 1
                stepFlagDelays = [first - stepDay]
            }
        }
        let stepReds = ConfounderTally.eventStarts(whoopStepTrace.days).reds.filter(window.contains)
        postStepRedEvents = stepReds.count
        postStepRedEventsOnFlaggedDays = stepReds.filter { night in
            dayIndexByNight[night].map { stepCross.flags.indices.contains($0) && stepCross.flags[$0] } ?? false
        }.count
        pairedNullPostStepRedEvents = ConfounderTally.eventStarts(nullTrace.days).reds.filter(window.contains).count
    }

    public static func + (lhs: DaytimeHeartTally, rhs: DaytimeHeartTally) -> DaytimeHeartTally {
        var sum = lhs
        sum.users += rhs.users
        sum.nonRecordingUsers += rhs.nonRecordingUsers
        sum.offsets += rhs.offsets
        sum.days += rhs.days
        sum.validDays += rhs.validDays
        sum.z = sum.z + rhs.z
        sum.infectionClusters += rhs.infectionClusters
        sum.prodromeHits += rhs.prodromeHits
        sum.drinkingDays += rhs.drinkingDays
        sum.drinkingHits += rhs.drinkingHits
        sum.otherDays += rhs.otherDays
        sum.otherHits += rhs.otherHits
        sum.learnedMinusLongRun += rhs.learnedMinusLongRun
        sum.longRunMinusStructural += rhs.longRunMinusStructural
        sum.crossSourceDays += rhs.crossSourceDays
        sum.inconsistentDays += rhs.inconsistentDays
        sum.inconsistentSegments += rhs.inconsistentSegments
        sum.steps += rhs.steps
        sum.stepsFlagged += rhs.stepsFlagged
        sum.stepFlagDelays += rhs.stepFlagDelays
        sum.postStepDays += rhs.postStepDays
        sum.postStepFlaggedDays += rhs.postStepFlaggedDays
        sum.postStepRedEvents += rhs.postStepRedEvents
        sum.postStepRedEventsOnFlaggedDays += rhs.postStepRedEventsOnFlaggedDays
        sum.pairedNullPostStepRedEvents += rhs.pairedNullPostStepRedEvents
        return sum
    }

    // MARK: - 计算

    /// 逐日对滞后基线的 z：第 d−21…d−7 天的有值者 ≥ 8 个才算，刻度 1.4826 × MAD（MAD 为 0 时 nil）。
    public static func laggedZ(_ values: [Double?]) -> [Double?] {
        values.indices.map { day in
            guard let value = values[day] else { return nil }
            let window = (day - baselineWindow.upperBound)...(day - baselineWindow.lowerBound)
            let history = window.filter(values.indices.contains).compactMap { values[$0] }
            guard history.count >= minimumBaselineValues, let center = median(history) else { return nil }
            guard let mad = median(history.map { abs($0 - center) }), mad > 0 else { return nil }
            return (value - center) / (EngineParameters.Baseline.madToSigma * mad)
        }
    }

    static func median(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        let middle = sorted.count / 2
        return sorted.count.isMultiple(of: 2) ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
    }

    /// 生产的跨源检查逐日跑一遍：每个日历日的 D_d（没有为 nil）与「不一致」判定，以及日期键。
    static func crossSource(_ trace: UserRunTrace) -> (keys: [String], differences: [Double?], flags: [Bool]) {
        let days = CrossSourceRHRCheck.days(rows: trace.rows, appleDailies: trace.appleDailies)
        let history = CrossSourceRHRCheck.windowDays + CrossSourceRHRCheck.runDays + 4
        var differences: [Double?] = []
        var flags: [Bool] = []
        differences.reserveCapacity(days.count)
        flags.reserveCapacity(days.count)
        for index in days.indices {
            let status = CrossSourceRHRCheck.evaluate(days: Array(days[max(0, index - history)...index]))
            differences.append(status.recentDifferences.last ?? nil)
            flags.append(status.isInconsistent)
        }
        return (days.map(\.date), differences, flags)
    }

    /// 生活计划夜 → 跨源检查的日下标（行的夜锚点日，与 `CrossSourceRHRCheck` 同一口径）。
    static func dayIndexByNight(_ trace: UserRunTrace, keys: [String]) -> [Int: Int] {
        let index = Dictionary(keys.enumerated().map { ($0.element, $0.offset) }, uniquingKeysWith: { first, _ in first })
        var result: [Int: Int] = [:]
        for day in trace.days where trace.rows.indices.contains(day.row) {
            let row = trace.rows[day.row]
            let calendar = Calendar.deterministic(offset: row.timezoneOffset)
            let components = calendar.dateComponents([.year, .month, .day], from: row.nightAnchorDate(calendar: calendar))
            guard let year = components.year, let month = components.month, let dayOfMonth = components.day else { continue }
            if let position = index[dateKey(year: year, month: month, day: dayOfMonth)] { result[day.night] = position }
        }
        return result
    }

    /// `yyyy-MM-dd`（`CrossSourceRHRDay.date` 的格式）。
    static func dateKey(year: Int, month: Int, day: Int) -> String {
        func pad(_ value: Int, _ width: Int) -> String {
            let text = String(value)
            return String(repeating: "0", count: max(0, width - text.count)) + text
        }
        return pad(year, 4) + "-" + pad(month, 2) + "-" + pad(day, 2)
    }
}
