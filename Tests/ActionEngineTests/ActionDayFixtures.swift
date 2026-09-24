import Foundation
import ModelEngine
import VitalsCore
@testable import ActionEngine

/// 浮点近似比较，容差显式写出（阶段 4 计划 Global Constraints「浮点断言」）。
func isApproximatelyEqual(_ a: Double?, _ b: Double, tolerance: Double = 1e-9) -> Bool {
    guard let a else { return false }
    return abs(a - b) <= tolerance
}

/// 动作引擎夹具：连续 `dayIndex` 的逐日输入。时刻全用「当地日零点 + 分钟」的秒级算术，不经日历。
///
/// 缺省的一天是「平常日」：无标签、引擎健康（带内、无急性、无发现）、昨日 8,000 步、23:00 入睡睡 7.5 h（TST 7 h、需求 7 h 15 min）、
/// 前一白天 strain 10、微生命 +0.5 可评估。各测试只改它关心的字段（`day(_:_:)` 的闭包）。
enum ActionDayFixtures {

    /// 2026-03-01 00:00（+08:00）= 下标 0 那一夜的当地日零点。
    static let origin = Date(timeIntervalSince1970: 1_772_294_400)
    /// 居住地偏移 +08:00。
    static let offset: TimeInterval = 8 * 3_600
    /// 各层全开（冷启动已过）。
    static let allLayers = ActiveLayers(acuteRules: true, acuteCUSUM: true, longTerm: true, behavior: true, swcBand: true)

    /// 一天输入的草稿；缺省即「平常日」。
    struct DayDraft {
        var labels: Set<ContextLabel> = []
        var isProvisional = false
        var engine: EngineSlice? = ActionDayFixtures.engine()
        var steps: Double? = 8_000
        /// 入睡的当地钟点分钟；≥ 12:00 记在当晚，< 12:00 记在次日凌晨。nil = 没有主睡眠。
        var onset: Int? = 23 * 60
        var inBed: TimeInterval = 7.5 * 3_600
        var tst: TimeInterval? = 7 * 3_600
        var need: TimeInterval? = 7.25 * 3_600
        var offset: TimeInterval = ActionDayFixtures.offset
        var strain: Double? = 10
        var microlives: Double? = 0.5
        var microlivesEvaluable = true
    }

    /// 下标 `index` 的一天。
    static func day(_ index: Int, _ configure: (inout DayDraft) -> Void = { _ in }) -> ActionDay {
        var draft = DayDraft()
        configure(&draft)
        return ActionDay(
            cycleID: "cycle-\(index)",
            dayIndex: index,
            labels: draft.labels,
            isProvisional: draft.isProvisional,
            engine: draft.engine,
            yesterdaySteps: draft.steps,
            lastNight: draft.onset.map {
                night(day: index, onset: $0, inBed: draft.inBed, tst: draft.tst, need: draft.need, offset: draft.offset)
            },
            precedingDayStrain: draft.strain,
            microlives: draft.microlives,
            microlivesEvaluable: draft.microlivesEvaluable
        )
    }

    /// 下标区间内每天一条，闭包按下标改草稿。
    static func series(_ range: ClosedRange<Int>, _ configure: (Int, inout DayDraft) -> Void = { _, _ in }) -> [ActionDay] {
        range.map { index in day(index) { configure(index, &$0) } }
    }

    /// 下标 `day` 那一夜所在当地日（按 `offset`）的零点。
    static func localMidnight(day: Int, offset: TimeInterval = offset) -> Date {
        origin.addingTimeInterval(Double(day) * 86_400 + (Self.offset - offset))
    }

    /// 夜 `day` 的主睡眠：当地 `onset` 分钟入睡（≥ 12:00 记在当晚，< 12:00 记在次日凌晨），在床 `inBed` 秒。
    static func night(
        day: Int,
        onset: Int,
        inBed: TimeInterval = 7.5 * 3_600,
        tst: TimeInterval? = 7 * 3_600,
        need: TimeInterval? = 7.25 * 3_600,
        offset: TimeInterval = offset
    ) -> SleepNight {
        let minutes = onset >= 12 * 60 ? onset : onset + 24 * 60
        let start = localMidnight(day: day, offset: offset).addingTimeInterval(Double(minutes) * 60)
        return SleepNight(
            onset: start, end: start.addingTimeInterval(inBed), timezoneOffset: offset, totalSleepTime: tst, sleepNeeded: need
        )
    }

    /// 引擎切片：经 `DailyEngineOutput` 构造（走 `EngineSlice.init(output:)` 的真实映射）。
    static func engine(
        yellow: Bool = false,
        red: Bool = false,
        band: BandPosition = .within,
        kiviniemi: Bool = false,
        deviation: Double? = 0.02,
        stepsDecline: Bool = false,
        longTermFindings: [LongTermFinding] = [],
        layers: ActiveLayers = allLayers
    ) -> EngineSlice {
        EngineSlice(output: output(
            yellow: yellow, red: red, band: band, kiviniemi: kiviniemi, deviation: deviation,
            stepsDecline: stepsDecline, longTermFindings: longTermFindings, layers: layers
        ))
    }

    /// 与 `engine(...)` 同参的引擎输出。
    static func output(
        yellow: Bool = false,
        red: Bool = false,
        band: BandPosition = .within,
        kiviniemi: Bool = false,
        deviation: Double? = 0.02,
        stepsDecline: Bool = false,
        longTermFindings: [LongTermFinding] = [],
        layers: ActiveLayers = allLayers
    ) -> DailyEngineOutput {
        DailyEngineOutput(
            cycleID: CycleID("cycle"), dayIndex: 0, activeLayers: layers, labels: [],
            features: deviation.map {
                [.lnRMSSD: FeatureDailyOutput(
                    level: 4.2, levelInterval: 4.1...4.3, deviationFromLevel: $0, standardizedInnovation: nil, logPredictiveDensity: nil
                )]
            } ?? [:],
            baselineZ: [:], acute: yellow ? .illnessCandidate : .none, acuteIsYellow: yellow,
            cusumStatistic: red ? 6 : 0, cusumIsRed: red, band: band, kiviniemiTrigger: kiviniemi,
            longTermFindings: longTermFindings,
            behaviorFindings: stepsDecline
                ? [BehaviorFinding(key: .steps, slopePerWeek: -300, probabilityDeclining: 0.99, cumulativeChange: -2_100, weeks: 8)]
                : [],
            degradations: []
        )
    }

    /// 触发上下文；缺省 = 40 岁、冷启动全过、规格阈值、无 R3 改标。
    static func context(
        ageYears: Double = 40,
        daysSinceFirstScored: Int = 200,
        scoredNights: Int = 200,
        hrvNights: Int = 200,
        thresholds: TriggerThresholds = .spec,
        revised: Set<Int> = []
    ) -> TriggerContext {
        TriggerContext(
            ageYears: ageYears, daysSinceFirstScored: daysSinceFirstScored, scoredNights: scoredNights,
            hrvNights: hrvNights, thresholds: thresholds, revisedTransientDays: revised
        )
    }

    /// 以序列最后一天为今天、其余为历史做判定。
    static func evaluate(_ days: [ActionDay], context: TriggerContext = context()) -> TriggerEvaluation {
        guard let today = days.last else {
            preconditionFailure("夹具序列不能为空")
        }
        return TriggerEvaluator.evaluate(today: today, history: Array(days.dropLast()), context: context)
    }

    /// 序列里下标为 `index` 的那天换成「平常日 + 闭包」（位置与其余日子不动）。
    static func replacing(_ days: [ActionDay], at index: Int, _ configure: (inout DayDraft) -> Void) -> [ActionDay] {
        days.map { $0.dayIndex == index ? day(index, configure) : $0 }
    }

    /// 秒：小时 + 分钟。
    static func duration(hours: Double, minutes: Double = 0) -> TimeInterval {
        hours * 3_600 + minutes * 60
    }
}
