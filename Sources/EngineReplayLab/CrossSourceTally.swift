import Foundation
import Ingestion
import ModelEngine
import VitalsCore

/// X 表的跨源 RHR 行（阶段 7 Task 5；A5，裁定 R-P7-22）。可相加。
///
/// 每个用户、每种判据（`CrossSourceRule`：阶段 4 的固定带、生产的个人偏移、预注册备选）在同一次回放上逐日跑一遍生产的
/// `CrossSourceRHRCheck`（`days` → `differences` / `timeline`，逐日按当日可见的数据；状态机只看当天及以前，逐日 = 全量）：
///
/// - **空跑**：被抑制的天与段、重学次数、红色事件里开始夜被抑制的（= 挡掉的无意义推送）；学到的偏移、它对长程真值
///   （全程 D_d 的中位）的误差、带的半宽与下限生效的人数、异常偏移的人数。
/// - **急性注入**：检出的感染簇（窗内至少一个红夜）里窗内红夜全落在抑制日的——检出了，推送却全被挡（「悄悄静音」的代价）。
/// - **`.whoopStep`**（第 300 ± 30 夜起 WHOOP 睡眠 RHR +6 bpm，Apple 不变）：阶跃后 21 天内 / 112 夜内被判抑制的用户与延迟、
///   阶跃后 112 夜开始的红色事件里被挡的，对照成对空跑同窗。
///
/// 红色事件 = 7 天合并、按事件开始夜（`ConfounderTally.eventStarts`，与第 16 节 X 表同一口径）；夜 → 日历日 = 行的夜锚点日。
/// 实验室没有登记换设备，重起点恒空。
public struct CrossSourceTally: Sendable, Equatable {
    public var users = 0
    /// 长程真值 − 结构真值（个人偏移 − Apple 差；`DaytimeHeartModel`），bpm，每人一个（空跑有 D_d 的用户）。
    public var longRunMinusStructural: [Double] = []
    public var rules: [CrossSourceRule: CrossSourceCounts] = [:]

    public init() {}

    /// 阶跃后「21 天内」：阶跃那天为第 0 天，第 21 天及以前被判抑制（计划 Task 5 预注册）。
    public static let stepDetectionDays = 21
    static let postStepNights = EffectEvaluator.slowWindowNights

    public init(user: SyntheticUser, nullTrace: UserRunTrace, acuteTrace: UserRunTrace?, whoopStepTrace: UserRunTrace?) {
        users = 1
        let nullDays = CrossSourceRHRCheck.days(rows: nullTrace.rows, appleDailies: nullTrace.appleDailies)
        let nullRestarts = CrossSourceRHRCheck.restartDays(rows: nullTrace.rows)
        let nullNights = Self.dayIndexByNight(nullTrace, keys: nullDays.map(\.date))
        let longRun = Self.median(CrossSourceRHRCheck.differences(days: nullDays, restarts: nullRestarts).compactMap { $0 })
        if let longRun {
            let model = DaytimeHeartModel.generate(user: user, effects: [])
            longRunMinusStructural = [longRun - (model.offset - model.appleDelta)]
        }
        let nullReds = ConfounderTally.eventStarts(nullTrace.days).reds

        let acute = acuteTrace.map { trace in
            let days = CrossSourceRHRCheck.days(rows: trace.rows, appleDailies: trace.appleDailies)
            return (trace: trace, days: days, restarts: CrossSourceRHRCheck.restartDays(rows: trace.rows),
                    nights: Self.dayIndexByNight(trace, keys: days.map(\.date)))
        }
        let step = whoopStepTrace.flatMap { trace -> (trace: UserRunTrace, change: WhoopStepChange, days: [CrossSourceRHRDay],
                                                       restarts: [String], nights: [Int: Int])? in
            guard let change = trace.effects.compactMap({ effect -> WhoopStepChange? in
                if case .whoopStep(let step) = effect { return step }
                return nil
            }).first else { return nil }
            let days = CrossSourceRHRCheck.days(rows: trace.rows, appleDailies: trace.appleDailies)
            return (trace, change, days, CrossSourceRHRCheck.restartDays(rows: trace.rows), Self.dayIndexByNight(trace, keys: days.map(\.date)))
        }

        for rule in CrossSourceRule.allCases {
            var counts = CrossSourceCounts()
            func suppressed(_ night: Int, _ flags: [Bool], _ nights: [Int: Int]) -> Bool {
                nights[night].map { flags.indices.contains($0) && flags[$0] } ?? false
            }

            // 空跑。
            let null = rule.evaluate(days: nullDays, restarts: nullRestarts)
            counts.days = null.suppressed.count
            counts.suppressedDays = null.suppressed.filter { $0 }.count
            counts.suppressedSegments = zip([false] + null.suppressed, null.suppressed).filter { !$0 && $1 }.count
            counts.nullRedEvents = nullReds.count
            counts.nullRedEventsBlocked = nullReds.filter { suppressed($0, null.suppressed, nullNights) }.count
            if let statuses = null.statuses {
                let kinds = statuses.map(\.state.kind)
                counts.relearnings = zip([CrossSourceRHRState.Kind.learning] + kinds, kinds)
                    .filter { $0 != .relearning && $1 == .relearning }.count
                counts.unusualUsers = statuses.contains(where: \.unusualOffset) ? 1 : 0
                if let first = statuses.firstIndex(where: { $0.offset != nil }),
                   let offset = statuses[first].offset, let band = statuses[first].band {
                    let tuning: CrossSourceRHRTuning = rule == .production ? .production : .preregisteredFallback
                    let half = (band.upperBound - band.lowerBound) / 2
                    counts.learnedUsers = 1
                    counts.learningDays = [first]
                    counts.learnedOffsets = [offset]
                    counts.learnedMinusLongRun = longRun.map { [offset - $0] } ?? []
                    counts.halfWidths = [half]
                    counts.floorBindingUsers = abs(half - tuning.bandFloor) < 1e-9 ? 1 : 0
                }
            }

            // 急性注入：检出的感染簇里推送全被挡的。
            if let acute {
                let flags = rule.evaluate(days: acute.days, restarts: acute.restarts).suppressed
                for effect in acute.trace.effects {
                    guard case .acute(let cluster) = effect, cluster.kind == .infection else { continue }
                    let window = EffectEvaluator.window(of: effect)
                    let reds = acute.trace.days.filter { $0.cusumIsRed && window.contains($0.night) }.map(\.night)
                    guard !reds.isEmpty else { continue }
                    counts.detectedInfections += 1
                    if reds.allSatisfy({ suppressed($0, flags, acute.nights) }) { counts.blockedInfections += 1 }
                }
            }

            // WHOOP 阶跃。
            if let step {
                counts.steps = 1
                let flags = rule.evaluate(days: step.days, restarts: step.restarts).suppressed
                let window = step.change.startNight...(step.change.startNight + Self.postStepNights - 1)
                if let stepDay = window.lazy.compactMap({ step.nights[$0] }).first {
                    let lastDay = window.reversed().lazy.compactMap { step.nights[$0] }.first ?? stepDay
                    let post = (stepDay...max(stepDay, lastDay)).filter(flags.indices.contains)
                    counts.postStepDays = post.count
                    counts.postStepSuppressedDays = post.filter { flags[$0] }.count
                    if let first = post.first(where: { flags[$0] }) {
                        counts.stepsFlagged = 1
                        counts.stepFlagDelays = [first - stepDay]
                        counts.stepsFlaggedWithin21Days = first - stepDay <= Self.stepDetectionDays ? 1 : 0
                    }
                }
                let stepReds = ConfounderTally.eventStarts(step.trace.days).reds.filter(window.contains)
                counts.postStepRedEvents = stepReds.count
                counts.postStepRedEventsBlocked = stepReds.filter { suppressed($0, flags, step.nights) }.count
                counts.pairedNullPostStepRedEvents = nullReds.filter(window.contains).count
            }
            rules[rule] = counts
        }
    }

    public static func + (lhs: CrossSourceTally, rhs: CrossSourceTally) -> CrossSourceTally {
        var sum = lhs
        sum.users += rhs.users
        sum.longRunMinusStructural += rhs.longRunMinusStructural
        sum.rules.merge(rhs.rules) { $0 + $1 }
        return sum
    }

    // MARK: - 计算

    static func median(_ values: [Double]) -> Double? {
        DeterministicStats.median(values)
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
