import Foundation
import ModelEngine

/// AC 表的一组计数（阶段 7 Task 17，执行口径见计划 T17、裁定 R-P7-H9）：一种长期层推断设置下，空跑与「只有噪声」的长期层发现、
/// 空跑的推送、五个慢变化注入的同方向检出。8 周发现与同比分开数：(i)–(iv) 只看 8 周发现，同比另判（R-P7-H9「同比」）。
/// 一个用户或一群人合计。
public struct LongTermInferenceCounts: Sendable, Equatable {
    /// 生产口径空跑：长期层激活的天、8 周发现、同比发现。
    public var nullLongTermDays = 0
    public var nullFindings = 0
    public var nullYearOverYear = 0
    /// 空跑的推送：红色事件（7 天合并）与确认层激活的天；含误报的周报（8 周发现或行为层发现落在该周）与行为层激活的天；
    /// 另记连同比一起算的周数（同比进周报时的推送）。
    public var nullRedEvents = 0
    public var nullCusumDays = 0
    public var nullFindingWeeks = 0
    public var nullFindingWeeksWithYearOverYear = 0
    public var nullBehaviorDays = 0
    /// 「空假设·只有噪声」：长期层激活的天、ln rMSSD 的 8 周发现（两个方向）。
    public var noiseLongTermDays = 0
    public var noiseHRVFindings = 0
    /// 五个慢变化注入的同方向检出（窗 = 开始后 112 夜，`EffectEvaluator`）。
    public var detections: [EffectOutcome.Kind: DetectionTally] = [:]

    public init() {}

    public static func + (lhs: LongTermInferenceCounts, rhs: LongTermInferenceCounts) -> LongTermInferenceCounts {
        var sum = lhs
        sum.nullLongTermDays += rhs.nullLongTermDays
        sum.nullFindings += rhs.nullFindings
        sum.nullYearOverYear += rhs.nullYearOverYear
        sum.nullRedEvents += rhs.nullRedEvents
        sum.nullCusumDays += rhs.nullCusumDays
        sum.nullFindingWeeks += rhs.nullFindingWeeks
        sum.nullFindingWeeksWithYearOverYear += rhs.nullFindingWeeksWithYearOverYear
        sum.nullBehaviorDays += rhs.nullBehaviorDays
        sum.noiseLongTermDays += rhs.noiseLongTermDays
        sum.noiseHRVFindings += rhs.noiseHRVFindings
        for (kind, tally) in rhs.detections { sum.detections[kind] = (lhs.detections[kind] ?? DetectionTally()) + tally }
        return sum
    }

    /// 五个慢变化与各自的特征、方向（执行口径「检出」：缓慢 RHR 上升、ln rMSSD −0.12 / −0.24、+0.12、VO2 max 大幅度下降）。
    public static let targets: [(kind: EffectOutcome.Kind, key: FeatureKey, isImprovement: Bool)] = [
        (.restingHeartRateRise, .sleepRHR, false),
        (.hrvDecline, .lnRMSSD, false),
        (.hrvFastDecline, .lnRMSSD, false),
        (.hrvRise, .lnRMSSD, true),
        (.vo2MaxDecline, .vo2Max, false),
    ]

    /// 长期层发现（8 周）/ 长期层激活人年。
    public var longTermRate: Double? { NullTally.rate(nullFindings, perDays: nullLongTermDays) }
    public var yearOverYearRate: Double? { NullTally.rate(nullYearOverYear, perDays: nullLongTermDays) }
    /// 连同比一起的长期层发现 / 长期层激活人年（同比进周报时再判一次 (iii)）。
    public var longTermRateWithYearOverYear: Double? { NullTally.rate(nullFindings + nullYearOverYear, perDays: nullLongTermDays) }
    public var noiseHRVRate: Double? { NullTally.rate(noiseHRVFindings, perDays: noiseLongTermDays) }
    /// 无意义推送 / 人年 = 红色事件 / 确认层激活人年 + 含误报的周报 / 行为层激活人年（与 `AcuteVariantTally.pushRate` 同一口径）。
    public var pushRate: Double? {
        guard let red = NullTally.rate(nullRedEvents, perDays: nullCusumDays),
              let weeks = NullTally.rate(nullFindingWeeks, perDays: nullBehaviorDays) else { return nil }
        return red + weeks
    }
    public var pushRateWithYearOverYear: Double? {
        guard let red = NullTally.rate(nullRedEvents, perDays: nullCusumDays),
              let weeks = NullTally.rate(nullFindingWeeksWithYearOverYear, perDays: nullBehaviorDays) else { return nil }
        return red + weeks
    }

    public func detectionRate(_ kind: EffectOutcome.Kind) -> Double? {
        guard let tally = detections[kind], tally.total > 0 else { return nil }
        return Double(tally.detected) / Double(tally.total)
    }

    /// 目标：五个检出率的不加权平均（有缺的为 nil）。
    public var meanDetection: Double? {
        let rates = Self.targets.map { detectionRate($0.kind) }
        guard rates.allSatisfy({ $0 != nil }) else { return nil }
        return rates.compactMap { $0 }.reduce(0, +) / Double(rates.count)
    }

    /// 一个用户：生产口径空跑、只有噪声的空跑与各注入跑（配置里有的）。
    init(user: SyntheticUser, traces: [ReplayScenario: UserRunTrace]) {
        func week(of night: Int) -> Int? {
            user.nights.indices.contains(night) ? (user.nights[night].dayNumber + 3) / 7 : nil
        }
        if let null = traces[.null] {
            var weeks: Set<Int> = []
            var weeksWithYearOverYear: Set<Int> = []
            var lastRedRow: Int?
            for day in null.days {
                if day.layers.longTerm { nullLongTermDays += 1 }
                if day.layers.acuteCUSUM { nullCusumDays += 1 }
                if day.layers.behavior { nullBehaviorDays += 1 }
                if day.cusumIsRed {
                    if lastRedRow.map({ day.row - $0 > NullTally.redMergeRows }) ?? true { nullRedEvents += 1 }
                    lastRedRow = day.row
                }
                let eightWeek = day.longTermFindings.filter { !$0.isYearOverYear }
                let yearOverYear = day.longTermFindings.filter(\.isYearOverYear)
                nullFindings += eightWeek.count
                nullYearOverYear += yearOverYear.count
                guard let week = week(of: day.night) else { continue }
                if !eightWeek.isEmpty || !day.behaviorFindings.isEmpty { weeks.insert(week) }
                if !day.longTermFindings.isEmpty || !day.behaviorFindings.isEmpty { weeksWithYearOverYear.insert(week) }
            }
            nullFindingWeeks = weeks.count
            nullFindingWeeksWithYearOverYear = weeksWithYearOverYear.count
        }
        if let noise = traces[LongTermInferenceGrid.noiseOnly] {
            for day in noise.days {
                if day.layers.longTerm { noiseLongTermDays += 1 }
                noiseHRVFindings += day.longTermFindings.filter { $0.key == .lnRMSSD && !$0.isYearOverYear }.count
            }
        }
        for (scenario, trace) in traces where !scenario.isNull {
            for effect in trace.effects {
                guard let kind = EffectEvaluator.kind(of: effect),
                      let target = Self.targets.first(where: { $0.kind == kind }) else { continue }
                let events = trace.days.filter { day in
                    day.longTermFindings.contains { finding in
                        !finding.isYearOverYear && finding.key == target.key && finding.isImprovement == target.isImprovement
                    }
                }.map(\.night)
                detections[kind, default: DetectionTally()].record(
                    delay: EffectEvaluator.delay(eventNights: events, window: EffectEvaluator.window(of: effect)), backgroundHit: false
                )
            }
        }
    }
}

/// AC 表的执行（阶段 7 Task 17）：每个用户在每个候选下让引擎整段重跑空跑、「只有噪声」与五个慢变化注入（C1、C2 不做离线变体——
/// 长期层发现进快照的评估日状态，执行口径）。确定性：每个用户的结果只取决于 (种子, 序号, 配置, 候选)；并行收齐后按 (种子序, 用户序) 相加。
public enum LongTermInferenceGrid {

    public static let noiseOnly = ReplayScenario(effects: .none, data: .noiseOnly)

    /// 要跑的场景：空跑、只有噪声、VO2 大幅度（在 `.slow(.large)` 里）、缓慢 RHR 上升与三个 ln rMSSD 注入。
    public static let scenarios: [ReplayScenario] = [
        .null, noiseOnly, .slow(.large), .restingHeartRateRise, .hrvDecline, .hrvFastDecline, .hrvRise,
    ]

    public struct Result: Sendable {
        public let configuration: ReplayConfiguration
        public let tallies: [LongTermInferenceSettings: LongTermInferenceCounts]
    }

    /// 命令行 `--selected C1|C2` → 候选（留出时传调参种子选中的）；别的为 nil。
    public static func candidate(id: String?) -> LongTermInferenceSettings? {
        switch id {
        case "C1": LongTermInferenceSettings.candidates.first { $0.method == .hacOLS }
        case "C2": LongTermInferenceSettings.candidates.first { $0.method == .ar1GLS }
        default: nil
        }
    }

    public static var candidateCount: Int { LongTermInferenceSettings.candidates.count }

    public static func run(
        _ configuration: ReplayConfiguration, candidates: [LongTermInferenceSettings] = LongTermInferenceSettings.candidates,
        progress: (@Sendable (Int, Int) -> Void)? = nil
    ) async -> Result {
        let jobs = ReplayLab.jobs(for: configuration)
        struct UserResult: Sendable {
            let seedIndex: Int
            let userIndex: Int
            let tallies: [LongTermInferenceSettings: LongTermInferenceCounts]
        }
        let collected = await withTaskGroup(of: UserResult.self, returning: [UserResult].self) { group in
            for job in jobs {
                group.addTask {
                    UserResult(
                        seedIndex: job.seedIndex, userIndex: job.userIndex,
                        tallies: evaluateUser(seed: job.seed, userIndex: job.userIndex, configuration: configuration, candidates: candidates)
                    )
                }
            }
            var results: [UserResult] = []
            for await result in group {
                results.append(result)
                progress?(results.count, jobs.count)
            }
            return results
        }
        var totals: [LongTermInferenceSettings: LongTermInferenceCounts] = [:]
        for result in collected.sorted(by: { ($0.seedIndex, $0.userIndex) < ($1.seedIndex, $1.userIndex) }) {
            for (settings, counts) in result.tallies {
                totals[settings] = (totals[settings] ?? LongTermInferenceCounts()) + counts
            }
        }
        return Result(configuration: configuration, tallies: totals)
    }

    static func evaluateUser(
        seed: UInt64, userIndex: Int, configuration: ReplayConfiguration, candidates: [LongTermInferenceSettings]
    ) -> [LongTermInferenceSettings: LongTermInferenceCounts] {
        let user = SyntheticUser.generate(
            populationSeed: seed, userIndex: userIndex, dayRange: configuration.dayRange, population: configuration.population
        )
        var memo = CalibrationMemo()
        let scenarios = scenarios.filter { $0 == .null || configuration.scenarios.contains($0) }
        let effects = Dictionary(uniqueKeysWithValues: scenarios.map { ($0, EffectSchedule.effects(for: $0, user: user)) })
        var result: [LongTermInferenceSettings: LongTermInferenceCounts] = [:]
        for settings in candidates {
            var traces: [ReplayScenario: UserRunTrace] = [:]
            for scenario in scenarios {
                traces[scenario] = UserReplay.run(
                    user: user, scenario: scenario, effects: effects[scenario] ?? [],
                    calibrationSimulations: configuration.calibrationSimulations, memo: &memo, longTermInference: settings
                )
            }
            result[settings] = LongTermInferenceCounts(user: user, traces: traces)
        }
        return result
    }
}
