import Foundation
import ModelEngine

/// 裁定 R-F3 的网格：长期层 ln rMSSD 的四个旋钮（`LongTermTrendSettings`）——趋势折扣 × 可信水平 × 节拍 × 幅度门。
///
/// 趋势折扣改的是专用滤波器的斜率后验，每个折扣让引擎在网格用到的七个场景上整段重跑（`UserReplay.run(longTermTrend:)`，
/// 建行、打标签、种子与校准预算全部相同；生产折扣直接用主回放的轨迹）；另三个旋钮只改「哪天读、怎么判」，在同一条轨迹的
/// `HRVTrendSample` 上离线重评（`HRVTrendReevaluation`），与引擎第 8 步是同一段代码。专用滤波器不进任何别的层，所以红色、
/// 感染检出、行为层与另三个特征的长期发现在全部网格点上逐位相同（报告核对，不假设）。
public enum HRVTuningGrid {
    public static let trendDiscounts: [Double] = [0.96, 0.97, 0.98, 0.985, 0.99]
    public static let credibleLevels: [Double] = [0.90, 0.85, 0.80]
    public static let evaluationIntervals: [Int] = [28, 14, 7]

    /// 主网格：全部组合（5 × 3 × 3 × 2 = 90 个）。
    public static let main: [LongTermTrendSettings] = product(
        discounts: trendDiscounts, levels: credibleLevels, intervals: evaluationIntervals
    )

    /// 加密：主网格上「约束边界、检出最高」的一带（折扣 0.97–0.98、可信水平 80–90%、节拍 28 / 14）补上中间值——折扣 0.975 的
    /// 3 × 2 × 2 = 12 个与可信水平 87.5% 在折扣 0.97 / 0.98 上的 2 × 2 × 2 = 8 个。确认主网格的格距没有漏掉更好的点。
    public static let refinement: [LongTermTrendSettings] = product(
        discounts: [0.975], levels: credibleLevels, intervals: [28, 14]
    ) + product(discounts: [0.97, 0.98], levels: [0.875], intervals: [28, 14])

    /// 第 15 节的整个网格（110 个），按 `LongTermTrendSettings` 的顺序。
    public static let full: [LongTermTrendSettings] = (main + refinement).sorted()

    static func product(discounts: [Double], levels: [Double], intervals: [Int]) -> [LongTermTrendSettings] {
        discounts.flatMap { discount in
            levels.flatMap { level in
                intervals.flatMap { interval in
                    LongTermTrendSettings.MagnitudeGate.allCases.map { gate in
                        LongTermTrendSettings(
                            trendDiscount: discount, credibleLevel: level, evaluationIntervalDays: interval, magnitudeGate: gate
                        )
                    }
                }
            }
        }
    }

    /// 网格用到的空跑口径：生产口径（约束 ≤ 0.40 / 激活人年、长期层合计、无意义推送）、只有噪声（对照）、月尺度慢波动（约束 ≤ 0.60）、
    /// 正弦慢波动（敏感性对照）。
    public static let nullVariants: [ReplayScenario.DataVariant] = [.production, .noiseOnly, .hrvWander, .hrvWanderSinusoid]
    /// 网格用到的注入场景。
    public static let injections: [ReplayScenario] = [.hrvDecline, .hrvFastDecline, .hrvRise]

    /// 配置里有的、网格要跑的场景（`.null` 总在）。
    static func scenarios(in configuration: ReplayConfiguration) -> [ReplayScenario] {
        (nullVariants.map { ReplayScenario(effects: .none, data: $0) } + injections).filter(configuration.scenarios.contains)
    }

    /// 以某个折扣跑引擎时用的设置：折扣取它，另三个取生产值（它们不影响轨迹，只影响引擎自己报的发现——`engineMismatches` 拿来核对）。
    public static func runSettings(trendDiscount: Double) -> LongTermTrendSettings {
        let production = LongTermTrendSettings.production
        return LongTermTrendSettings(
            trendDiscount: trendDiscount, credibleLevel: production.credibleLevel,
            evaluationIntervalDays: production.evaluationIntervalDays, magnitudeGate: production.magnitudeGate
        )
    }

    /// 一个用户的网格计数。`productionTraces` 是主回放（生产设置）的轨迹：生产折扣的网格点直接用它们，别的折扣各重跑一次。
    static func tallies(
        user: SyntheticUser, configuration: ReplayConfiguration, productionTraces: [ReplayScenario: UserRunTrace],
        memo: inout CalibrationMemo
    ) -> [LongTermTrendSettings: HRVTuningTally] {
        let grid = configuration.hrvTuningGrid
        guard !grid.isEmpty else { return [:] }
        let scenarios = scenarios(in: configuration)
        var result: [LongTermTrendSettings: HRVTuningTally] = [:]
        for discount in Set(grid.map(\.trendDiscount)).sorted() {
            let run = runSettings(trendDiscount: discount)
            var traces: [ReplayScenario: UserRunTrace] = [:]
            for scenario in scenarios {
                if run == .production, let trace = productionTraces[scenario] {
                    traces[scenario] = trace
                } else {
                    traces[scenario] = UserReplay.run(
                        user: user, scenario: scenario, effects: EffectSchedule.effects(for: scenario, user: user),
                        calibrationSimulations: configuration.calibrationSimulations, memo: &memo, longTermTrend: run
                    )
                }
            }
            for settings in grid where settings.trendDiscount == discount {
                result[settings] = HRVTuningTally(settings: settings, traces: traces, user: user, runSettings: run)
            }
        }
        return result
    }
}

/// 一个网格点（`LongTermTrendSettings`）的计数，可跨用户相加。
public struct HRVTuningTally: Sendable, Equatable {

    /// 一种空跑口径上的 ln rMSSD 长期发现。
    public struct NullCounts: Sendable, Equatable {
        public var worsening = 0
        public var improving = 0
        /// 长期层激活天数（率的分母）。
        public var longTermDays = 0
        /// 周报去重口径：同方向的上一条「送出」在 56 天内（`EngineParameters.Reporting.findingDedupDays`）的不计。
        public var digestDeduplicated = 0

        public init() {}

        public var total: Int { worsening + improving }

        public static func + (lhs: NullCounts, rhs: NullCounts) -> NullCounts {
            var sum = lhs
            sum.worsening += rhs.worsening
            sum.improving += rhs.improving
            sum.longTermDays += rhs.longTermDays
            sum.digestDeduplicated += rhs.digestDeduplicated
            return sum
        }
    }

    public var nulls: [ReplayScenario.DataVariant: NullCounts] = [:]
    /// 生产口径空跑里另三个特征（VO2 max、步速、睡眠 RHR）的长期发现（与设置无关）。
    public var otherLongTermFindings = 0
    /// 生产口径空跑里含误报的周：另三个特征的长期发现、本设置下的 ln rMSSD 发现、行为层发现至少一条落在该周（`NullTally.findingWeeks`
    /// 同一口径，ln rMSSD 换成本设置的）。
    public var findingWeeks = 0
    /// 生产口径空跑的红色事件（7 天合并）与暴露天数（无意义推送 = 红色事件 / 确认层人年 + 含误报的周 / 行为层人年）。
    public var redEvents = 0
    public var cusumDays = 0
    public var behaviorDays = 0
    /// 三个 ln rMSSD 注入的检出（同方向 ln rMSSD 发现，窗 = 开始后 112 夜；背景 = 同折扣、同设置的生产口径空跑同窗）。
    public var detections: [EffectOutcome.Kind: DetectionTally] = [:]
    /// 同上，逐个效应的检出与否（按用户序、效应序；跨用户相加时按 `ReplayResults` 的用户序拼接），给「对 2.11.0 成对比较」用：
    /// 同一用户同一次注入在所有设定下是同一个效应，各设定的这一列逐位对齐。
    public var detectionFlags: [EffectOutcome.Kind: [Bool]] = [:]
    /// 本设置 = 跑引擎时的设置时，逐日比对离线重评与引擎自己报的 ln rMSSD 长期发现：比了多少天、多少天不一致（应为 0）。
    public var engineComparedDays = 0
    public var engineMismatches = 0

    public init() {}

    /// 一个用户在一组轨迹（同一折扣）上的计数。
    init(settings: LongTermTrendSettings, traces: [ReplayScenario: UserRunTrace], user: SyntheticUser, runSettings: LongTermTrendSettings) {
        var nullEventsByVariant: [ReplayScenario.DataVariant: [DetectionEvent]] = [:]
        for variant in HRVTuningGrid.nullVariants {
            guard let trace = traces[ReplayScenario(effects: .none, data: variant)] else { continue }
            let events = HRVTrendReevaluation.events(in: trace.days, settings: settings)
            nullEventsByVariant[variant] = events
            var counts = NullCounts()
            counts.longTermDays = trace.days.filter(\.layers.longTerm).count
            counts.worsening = events.filter { !$0.isImprovement }.count
            counts.improving = events.filter(\.isImprovement).count
            counts.digestDeduplicated = Self.digestDeduplicatedCount(events)
            nulls[variant] = counts
        }
        if let null = traces[.null] {
            let hrvEvents = nullEventsByVariant[.production] ?? []
            var weeks: Set<Int> = []
            func week(of night: Int) -> Int? {
                user.nights.indices.contains(night) ? (user.nights[night].dayNumber + 3) / 7 : nil
            }
            for day in null.days {
                let other = day.longTermFindings.filter { $0.key != .lnRMSSD }
                otherLongTermFindings += other.count
                if !other.isEmpty || !day.behaviorFindings.isEmpty, let week = week(of: day.night) {
                    weeks.insert(week)
                }
                if day.layers.acuteCUSUM { cusumDays += 1 }
                if day.layers.behavior { behaviorDays += 1 }
            }
            for event in hrvEvents {
                if let week = week(of: event.night) { weeks.insert(week) }
            }
            findingWeeks = weeks.count
            redEvents = NullTally.mergedCount(rows: null.days.filter(\.cusumIsRed).map(\.row), windowRows: NullTally.redMergeRows)
            for scenario in HRVTuningGrid.injections {
                guard let trace = traces[scenario] else { continue }
                let events = HRVTrendReevaluation.events(in: trace.days, settings: settings)
                for effect in trace.effects {
                    let kind = EffectEvaluator.kind(of: effect)
                    guard HRVChangeOutcome.kinds.contains(kind) else { continue }
                    let window = EffectEvaluator.window(of: effect)
                    let delay = EffectEvaluator.delay(eventNights: DetectionEvent.nights(for: kind, in: events), window: window)
                    detections[kind, default: DetectionTally()].record(
                        delay: delay,
                        backgroundHit: EffectEvaluator.delay(
                            eventNights: DetectionEvent.nights(for: kind, in: hrvEvents), window: window
                        ) != nil
                    )
                    detectionFlags[kind, default: []].append(delay != nil)
                }
            }
        }
        if settings == runSettings {
            for trace in traces.values {
                for day in trace.days where day.hrvTrend != nil {
                    engineComparedDays += 1
                    let engine = day.longTermFindings.filter { $0.key == .lnRMSSD }
                    let offline = HRVTrendReevaluation.finding(on: day, settings: settings).map { [$0] } ?? []
                    if engine != offline { engineMismatches += 1 }
                }
            }
        }
    }

    /// 周报去重口径的条数：按天序，同方向上一条计入的在 56 天内则不计（规格 7.4，`WeeklyDigestPolicy` 同一窗）。
    static func digestDeduplicatedCount(_ events: [DetectionEvent]) -> Int {
        var lastCounted: [Bool: Int] = [:]
        var count = 0
        for event in events {
            if let last = lastCounted[event.isImprovement], event.row - last <= EngineParameters.Reporting.findingDedupDays {
                continue
            }
            count += 1
            lastCounted[event.isImprovement] = event.row
        }
        return count
    }

    public static func + (lhs: HRVTuningTally, rhs: HRVTuningTally) -> HRVTuningTally {
        var sum = lhs
        sum.nulls.merge(rhs.nulls, uniquingKeysWith: +)
        sum.otherLongTermFindings += rhs.otherLongTermFindings
        sum.findingWeeks += rhs.findingWeeks
        sum.redEvents += rhs.redEvents
        sum.cusumDays += rhs.cusumDays
        sum.behaviorDays += rhs.behaviorDays
        sum.detections.merge(rhs.detections, uniquingKeysWith: +)
        sum.detectionFlags.merge(rhs.detectionFlags, uniquingKeysWith: +)
        sum.engineComparedDays += rhs.engineComparedDays
        sum.engineMismatches += rhs.engineMismatches
        return sum
    }

    // MARK: - 率

    /// 某空跑口径的 ln rMSSD 发现 / 激活人年。
    public func nullRate(_ variant: ReplayScenario.DataVariant) -> Double? {
        nulls[variant].flatMap { NullTally.rate($0.total, perDays: $0.longTermDays) }
    }

    /// 同上，周报去重口径（同方向 56 天内的第二条不计）。
    public func deduplicatedNullRate(_ variant: ReplayScenario.DataVariant) -> Double? {
        nulls[variant].flatMap { NullTally.rate($0.digestDeduplicated, perDays: $0.longTermDays) }
    }

    /// 长期层合计 / 激活人年（生产口径空跑：另三个特征 + 本设置的 ln rMSSD）。
    public var longTermTotalRate: Double? {
        nulls[.production].flatMap { NullTally.rate(otherLongTermFindings + $0.total, perDays: $0.longTermDays) }
    }

    /// 与 `reference` 逐个效应成对比较某类效应的检出：(本设定检出而参照没检出, 参照检出而本设定没检出)——McNemar 的两个不一致格。
    /// 两边的效应列必须对齐（同一配置、同一批用户）；对不齐时 nil。
    public func discordance(versus reference: HRVTuningTally, kind: EffectOutcome.Kind) -> (gained: Int, lost: Int)? {
        let mine = detectionFlags[kind] ?? []
        let theirs = reference.detectionFlags[kind] ?? []
        guard mine.count == theirs.count else { return nil }
        var gained = 0
        var lost = 0
        for (a, b) in zip(mine, theirs) {
            if a, !b { gained += 1 }
            if !a, b { lost += 1 }
        }
        return (gained, lost)
    }

    /// 无意义推送 / 人年 = 红色事件 / 确认层人年 + 含误报的周 / 行为层人年（结论表同一口径）。
    public var falsePushRate: Double? {
        guard let red = NullTally.rate(redEvents, perDays: cusumDays),
              let weeks = NullTally.rate(findingWeeks, perDays: behaviorDays)
        else { return nil }
        return red + weeks
    }
}

/// 裁定 R-F3 的约束（任务书）：选「−0.12 缓慢下降检出最高」的设定，但必须同时满足这四条；红色、感染检出与缓慢 RHR 上升的指标
/// 本来就与设定无关（专用滤波器不进别的层），报告的前几张表照样核对。
public enum HRVTuningConstraints {
    /// ln rMSSD 误报 / 长期层激活人年，生产口径空跑（2.11.0 为 0.21）。
    public static let standardNullMaximum = 0.40
    /// ln rMSSD 误报 / 长期层激活人年，月尺度慢波动空跑（`HRVWander.Shape.weeklyAR1`）。
    public static let wanderNullMaximum = 0.60
    /// 长期层合计 / 激活人年（规格 7.4 长期 ≤ 2）。
    public static let longTermTotalMaximum = 2.0
    /// 无意义推送 / 人年（规格 2 的 ≤ 6，留 0.1 的余量）。
    public static let falsePushMaximum = 5.9

    /// 该设定的合计是否四条都满足（缺数据视为不满足）。`deduplicated` = 两条 ln rMSSD 误报按周报去重口径数（敏感性读法；
    /// 任务书与 2.11.0 的 0.21 都按发现条数，约束以条数为准）；长期层合计与推送两条不变。
    public static func isSatisfied(by tally: HRVTuningTally, deduplicated: Bool = false) -> Bool {
        let standard = deduplicated ? tally.deduplicatedNullRate(.production) : tally.nullRate(.production)
        let wander = deduplicated ? tally.deduplicatedNullRate(.hrvWander) : tally.nullRate(.hrvWander)
        guard let standard, let wander, let longTerm = tally.longTermTotalRate, let pushes = tally.falsePushRate else { return false }
        return standard <= standardNullMaximum && wander <= wanderNullMaximum
            && longTerm <= longTermTotalMaximum && pushes <= falsePushMaximum
    }
}
