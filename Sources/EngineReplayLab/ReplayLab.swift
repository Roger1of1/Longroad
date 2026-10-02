import AgeEngine
import Foundation
import ModelEngine
import VitalsCore

/// 回放实验的入口：按配置生成合成人群、逐人逐场景回放、汇总。
///
/// 确定性：每个用户的结果只取决于 (总体种子, 序号, 配置)；并行版把用户分给任务组，收齐后按 (种子序, 用户序) 排序，
/// 与串行版逐位相同（测试钉住）。引擎本身不并发（全局约束）：一个用户的全部回放在同一个任务里串行跑。
public enum ReplayLab {

    /// 并行跑（命令行完整版）。`progress` 在每个用户完成时回调（已完成数, 总数），只用于显示。
    public static func run(
        _ configuration: ReplayConfiguration,
        progress: (@Sendable (Int, Int) -> Void)? = nil
    ) async -> ReplayResults {
        let jobs = jobs(for: configuration)
        let outcomes = await withTaskGroup(of: UserOutcome.self, returning: [UserOutcome].self) { group in
            for job in jobs {
                group.addTask {
                    evaluateUser(seedIndex: job.seedIndex, seed: job.seed, userIndex: job.userIndex, configuration: configuration)
                }
            }
            var collected: [UserOutcome] = []
            for await outcome in group {
                collected.append(outcome)
                progress?(collected.count, jobs.count)
            }
            return collected
        }
        return ReplayResults(configuration: configuration, outcomes: outcomes)
    }

    /// 串行跑（测试与对照）。
    public static func runSequentially(_ configuration: ReplayConfiguration) -> ReplayResults {
        let outcomes = jobs(for: configuration).map { job in
            evaluateUser(seedIndex: job.seedIndex, seed: job.seed, userIndex: job.userIndex, configuration: configuration)
        }
        return ReplayResults(configuration: configuration, outcomes: outcomes)
    }

    struct Job: Sendable {
        let seedIndex: Int
        let seed: UInt64
        let userIndex: Int
    }

    static func jobs(for configuration: ReplayConfiguration) -> [Job] {
        configuration.populationSeeds.enumerated().flatMap { seedIndex, seed in
            (0..<configuration.usersPerSeed).map { Job(seedIndex: seedIndex, seed: seed, userIndex: $0) }
        }
    }

    /// 一个用户的全部场景与统计。
    public static func evaluateUser(
        seedIndex: Int, seed: UInt64, userIndex: Int, configuration: ReplayConfiguration
    ) -> UserOutcome {
        let user = SyntheticUser.generate(
            populationSeed: seed, userIndex: userIndex, dayRange: configuration.dayRange, population: configuration.population
        )
        var memo = CalibrationMemo()
        var traces: [ReplayScenario: UserRunTrace] = [:]
        for scenario in configuration.scenarios {
            let effects = EffectSchedule.effects(for: scenario, user: user)
            traces[scenario] = UserReplay.run(
                user: user, scenario: scenario, effects: effects,
                calibrationSimulations: configuration.calibrationSimulations, memo: &memo
            )
        }
        guard let nullTrace = traces[.null] else {
            preconditionFailure("配置里必须有 .null（ReplayConfiguration.init 已检查）")
        }

        var nullTallies: [ReplayScenario: NullTally] = [:]
        var slopeTiers: [ReplayScenario: SlopeTierTally] = [:]
        for scenario in configuration.scenarios where scenario.isNull {
            if let trace = traces[scenario] {
                nullTallies[scenario] = NullTally(trace: trace, user: user)
                slopeTiers[scenario] = SlopeTierTally(trace: trace)
            }
        }
        let hrvChanges = [ReplayScenario.hrvDecline, .hrvFastDecline, .hrvRise].flatMap { scenario in
            traces[scenario].map { HRVChangeOutcome.outcomes(trace: $0, nullTrace: nullTrace) } ?? []
        }
        let hrvLongTerm = HRVLongTermTally(
            null: HRVLongTermTally.Counts(days: nullTrace.days),
            acute: traces[.acute].map { HRVLongTermTally.Counts(days: $0.days) } ?? HRVLongTermTally.Counts()
        )
        let cohort = user.traits.cohort
        let effectOutcomes = configuration.scenarios.filter { !$0.isNull }.flatMap { scenario -> [EffectOutcome] in
            guard let trace = traces[scenario], let paired = traces[scenario.pairedNull] else { return [] }
            return EffectEvaluator.outcomes(trace: trace, nullTrace: paired, cohort: cohort)
        }
        let nullTally = nullTallies[.null] ?? NullTally()
        var diagnostics: [ReplayScenario: ResidualDiagnostics] = [:]
        for scenario in configuration.scenarios where scenario.isNull {
            if let trace = traces[scenario] {
                diagnostics[scenario] = ResidualDiagnostics(days: trace.days)
            }
        }
        // 基线占比：确认层真正吃进残差的夜（红色只会出在这些夜里）。
        let residualNights = nullTrace.days.filter { $0.layers.acuteCUSUM && $0.cusumResidual != nil }
        // 阶段 7 的新表只在阶段 7 人群里算（阶段 6 人群的 `--preset rf3` 与改动前逐位相同）。
        let phase7 = user.traits.population == .phase7
        // Apple 单持（车道 I Task 29）：配置里有 `.appleWatch` 口径时记手表档与空跑口径的覆盖（AI 表）；没有时不取数、不多算。
        let hasApple = configuration.scenarios.contains { $0.data == .appleWatch }
        let appleOutput = hasApple
            ? AppleRecordAssembler.assemble(
                user: user, observations: PhysiologyModel.observe(user: user, effects: [], data: .appleWatch), effects: []
            )
            : nil
        let gates = AppleGateTally.tallies(traces: traces, nullTallies: nullTallies, user: user)

        return UserOutcome(
            seedIndex: seedIndex,
            userIndex: userIndex,
            cohort: cohort,
            drinkingNightsPerWeek: user.traits.lifestyle.drinkingNightsPerWeek,
            days: user.nights.count,
            nullTallies: nullTallies,
            diagnostics: diagnostics,
            redAttributions: nullTrace.days.filter(\.cusumIsRed).map { RedAttribution(day: $0, user: user) },
            nightAttributions: AttributionCounts(residualNights.map { RedAttribution(day: $0, user: user) }),
            calibrations: nullTrace.days.compactMap(\.calibration),
            effectOutcomes: effectOutcomes,
            acuteVariants: acuteVariants(traces: traces, nullTrace: nullTrace, nullTally: nullTally),
            longTermVariants: longTermVariants(traces: traces, nullTrace: nullTrace, nullTally: nullTally),
            behaviorVariants: behaviorVariants(traces: traces, nullTrace: nullTrace, nullTally: nullTally),
            bundles: bundles(traces: traces, nullTrace: nullTrace, nullTally: nullTally, user: user),
            freezeCapVariants: freezeCapVariants(user: user, configuration: configuration, memo: &memo),
            featureOutages: traces.mapValues(FeatureOutage.init(trace:)),
            slopeTiers: slopeTiers,
            hrvChanges: hrvChanges,
            hrvLongTerm: hrvLongTerm,
            hrvVariants: hrvVariants(traces: traces, nullTrace: nullTrace, nullTally: nullTally),
            hrvTuning: HRVTuningGrid.tallies(user: user, configuration: configuration, productionTraces: traces, memo: &memo),
            hrvWander: Dictionary(uniqueKeysWithValues: HRVWander.Shape.allCases.compactMap { shape in
                configuration.scenarios.contains(ReplayScenario(effects: .none, data: shape.dataVariant))
                    ? (shape, HRVWanderTally(wander: HRVWander.generate(for: user, shape: shape)))
                    : nil
            }),
            recordStatus: user.traits.recordStatus,
            sri: phase7 ? sriTally(user: user, configuration: configuration) : SRITally(),
            cyclePhases: phase7
                ? CyclePhaseTally(
                    status: user.traits.recordStatus, phase: user.cyclePhase(night:), nullTrace: nullTrace, acuteTrace: traces[.acute]
                )
                : CyclePhaseTally(),
            confounders: phase7
                ? ConfounderTally(user: user, nullTrace: nullTrace, altitudeTrace: traces[.altitudeTrips])
                : ConfounderTally(),
            daytimeHeart: phase7 ? DaytimeHeartTally(user: user, acuteTrace: traces[.acute]) : DaytimeHeartTally(),
            crossSource: phase7
                ? CrossSourceTally(user: user, nullTrace: nullTrace, acuteTrace: traces[.acute], whoopStepTrace: traces[.whoopStep])
                : CrossSourceTally(),
            behaviorTruth: phase7 ? BehaviorTruthTally(user: user, acuteEffects: traces[.acute]?.effects) : BehaviorTruthTally(),
            acuteDiagnostics: phase7 ? AcuteDiagnostics(user: user, traces: traces) : AcuteDiagnostics(),
            cardio: phase7
                ? CardioTally(
                    user: user, largeSlowEffects: traces[.slow(.large)]?.effects, nullTrace: nullTrace, slowTrace: traces[.slow(.large)]
                )
                : CardioTally(),
            covariates: traces.mapValues(CovariateTally.init(trace:)),
            tierPolicies: phase7 ? TierPolicyOutcome.outcomes(traces: traces, variants: TierPolicyVariant.catalog) : [:],
            appleDevice: appleOutput?.profile.deviceClass,
            appleCoverage: appleOutput.map(AppleCoverageTally.init(output:)) ?? AppleCoverageTally(),
            appleGates: gates.apple,
            whoopGateReference: gates.whoop,
            associations: phase7 ? AssociationTally(user: user, nullTrace: nullTrace) : AssociationTally(),
            sdnnSlope: SDNNSlopeTally(traces: traces, device: appleOutput?.profile.deviceClass),
            offSignals: phase7 ? OffSignalTally(traces: traces) : OffSignalTally(),
            appleTierPolicies: phase7 && hasApple
                ? TierPolicyOutcome.outcomes(traces: traces, variants: [.current, .production], data: .appleWatch)
                : [:],
            appleOffSignals: phase7 && hasApple
                ? OffSignalTally(traces: traces, data: .appleWatch, settings: [.likelyOnly, .production])
                : OffSignalTally()
        )
    }

    // MARK: - SRI 通道（阶段 7 Task 1；Task 6 加覆盖感知的变体）

    /// 一个用户的 SRI 周行（生产口径空跑）与作息不规律注入的周值响应，每个 `SRIVariant` 一份。观测与记录用同一组纯函数重算
    ///（与回放里喂给引擎的逐位相同），日历取家庭时区的固定偏移（周更的周界不随出行与夏令时移动；1 小时的夏令时差对 8 日窗可忽略）。
    /// 不跑引擎（SRI 不在 `ModelEngine` 里）。
    static func sriTally(user: SyntheticUser, configuration: ReplayConfiguration) -> SRITally {
        let calendar = Calendar.deterministic(offset: TimeInterval(user.traits.homeOffsetHours * 3600))
        func inputs(effects: [InjectedEffect]) -> (truth: [SleepTruth], observed: [SleepRecord]) {
            let observations = PhysiologyModel.observe(user: user, effects: effects)
            let records = RecordAssembler.assemble(user: user, observations: observations)
            return (SleepTruth.truths(user: user, observations: observations), records.sleeps)
        }
        let null = inputs(effects: [])
        var injected: [ReplayScenario.SlowMagnitude: (inputs: (truth: [SleepTruth], observed: [SleepRecord]), hold: ClosedRange<Int>)] = [:]
        for magnitude in ReplayScenario.SlowMagnitude.allCases where configuration.scenarios.contains(.slow(magnitude)) {
            let effects = EffectSchedule.slow(for: user, magnitude: magnitude)
            let irregularity = effects.compactMap { effect -> SlowChange? in
                guard case .slow(let change) = effect, change.kind == .sleepIrregularity else { return nil }
                return change
            }.first
            guard let irregularity else { continue }
            // 保持段：爬坡结束后的 8 周（开始后第 56–111 夜），周值的 9 夜整段落在里面。
            let hold = (irregularity.startNight + EffectSchedule.slowRampDays)...(irregularity.startNight + EffectEvaluator.slowWindowNights - 1)
            injected[magnitude] = (inputs(effects: effects), hold)
        }

        var tally = SRITally()
        let first = user.traits.firstNightDayNumber
        for variant in SRIVariant.allCases {
            let nullRows = SRITally.rows(truth: null.truth, observed: null.observed, calendar: calendar, variant: variant)
            tally.usersByVariant[variant] = [nullRows]
            let nullByWeek = Dictionary(uniqueKeysWithValues: nullRows.map { ($0.weekEndingDayNumber, $0) })
            for magnitude in ReplayScenario.SlowMagnitude.allCases {
                guard let (effectInputs, hold) = injected[magnitude] else { continue }
                var truth: [Double] = []
                var observed: [Double] = []
                let rows = SRITally.rows(truth: effectInputs.truth, observed: effectInputs.observed, calendar: calendar, variant: variant)
                for row in rows {
                    let nights = (row.weekEndingDayNumber - AgeParameters.Microlife.SRI.windowDays - 1 - first)...(row.weekEndingDayNumber - first)
                    guard hold.contains(nights.lowerBound), hold.contains(nights.upperBound), let paired = nullByWeek[row.weekEndingDayNumber] else {
                        continue
                    }
                    if let value = row.truthWeekly, let reference = paired.truthWeekly { truth.append(value - reference) }
                    if let value = row.observedWeekly, let reference = paired.observedWeekly { observed.append(value - reference) }
                }
                tally.irregularityTruthDeltasByVariant[variant, default: [:]][magnitude] = truth
                tally.irregularityObservedDeltasByVariant[variant, default: [:]][magnitude] = observed
            }
        }
        return tally
    }

    /// 只跑 SRI 通道（阶段 7 Task 6 的 `--sri-only`）：按配置生成同一批合成用户、逐人算 `sriTally`，不跑引擎。并行，按 (种子序, 用户序) 拼接，
    /// 与 `runSRISequentially` 逐位相同。
    public static func runSRI(
        _ configuration: ReplayConfiguration,
        progress: (@Sendable (Int, Int) -> Void)? = nil
    ) async -> SRITally {
        let jobs = jobs(for: configuration)
        let tallies = await withTaskGroup(of: (Int, SRITally).self, returning: [SRITally].self) { group in
            for (index, job) in jobs.enumerated() {
                group.addTask { (index, sriTally(job: job, configuration: configuration)) }
            }
            var collected: [(Int, SRITally)] = []
            for await result in group {
                collected.append(result)
                progress?(collected.count, jobs.count)
            }
            return collected.sorted { $0.0 < $1.0 }.map(\.1)
        }
        return tallies.reduce(SRITally(), +)
    }

    /// 串行版（测试与对照）。
    public static func runSRISequentially(_ configuration: ReplayConfiguration) -> SRITally {
        jobs(for: configuration).map { sriTally(job: $0, configuration: configuration) }.reduce(SRITally(), +)
    }

    private static func sriTally(job: Job, configuration: ReplayConfiguration) -> SRITally {
        let user = SyntheticUser.generate(
            populationSeed: job.seed, userIndex: job.userIndex, dayRange: configuration.dayRange, population: configuration.population
        )
        return sriTally(user: user, configuration: configuration)
    }

    // MARK: - 冻结上限（引擎按各 L 重跑）

    /// 冻结上限影响的只有这三个场景的对照：空跑（误报、推送）、急性注入（感染检出与基线保护）、缓慢 RHR 上升（长期层检出）。
    /// 慢变化场景不跑：上限只动五个 WHOOP 生理特征的水平，VO2 max、步数与作息的 DLM 与行为层都不看它。
    static let freezeCapScenarios: [ReplayScenario] = [.null, .acute, .restingHeartRateRise]

    static func freezeCapVariants(
        user: SyntheticUser, configuration: ReplayConfiguration, memo: inout CalibrationMemo
    ) -> [LevelFreezeCapVariant: FreezeCapTally] {
        let scenarios = freezeCapScenarios.filter(configuration.scenarios.contains)
        var tracesByVariant: [LevelFreezeCapVariant: [ReplayScenario: UserRunTrace]] = [:]
        for variant in configuration.levelFreezeCaps {
            var traces: [ReplayScenario: UserRunTrace] = [:]
            for scenario in scenarios {
                traces[scenario] = UserReplay.run(
                    user: user, scenario: scenario, effects: EffectSchedule.effects(for: scenario, user: user),
                    calibrationSimulations: configuration.calibrationSimulations, memo: &memo, freezeCap: variant
                )
            }
            tracesByVariant[variant] = traces
        }
        // 数值完好子集：所有评估的 L 下该场景的睡眠 RHR 都一天不缺（见 `FreezeCapTally`）。
        let intact = Set(scenarios.filter { scenario in
            tracesByVariant.values.allSatisfy { traces in traces[scenario].map(FreezeCapTally.isRHRIntact) ?? false }
        })
        // 与 ∞ 逐个上升效应成对比较（同一用户、同一注入）。
        let unbounded = tracesByVariant[LevelFreezeCapVariant(capDays: nil)]?[.restingHeartRateRise].map(FreezeCapTally.riseDetected)
        var result: [LevelFreezeCapVariant: FreezeCapTally] = [:]
        for (variant, traces) in tracesByVariant {
            var tally = FreezeCapTally(variant: variant, traces: traces, user: user, intact: intact)
            if let unbounded, let detected = traces[.restingHeartRateRise].map(FreezeCapTally.riseDetected) {
                for (mine, reference) in zip(detected, unbounded) {
                    if mine, !reference { tally.riseGainedVersusUnbounded += 1 }
                    if !mine, reference { tally.riseLostVersusUnbounded += 1 }
                }
            }
            result[variant] = tally
        }
        return result
    }

    // MARK: - 反事实

    static func acuteVariants(
        traces: [ReplayScenario: UserRunTrace], nullTrace: UserRunTrace, nullTally: NullTally
    ) -> [CUSUMVariant: VariantTally] {
        var result: [CUSUMVariant: VariantTally] = [:]
        for variant in CUSUMVariant.catalog {
            var tally = VariantTally()
            let nullReds = variant.redRows(in: nullTrace.days)
            tally.nullEvents = nullReds.count
            tally.nullMergedEvents = NullTally.mergedCount(rows: nullReds, windowRows: NullTally.redMergeRows)
            tally.nullExposureDays = nullTally.cusumDays
            let nullRedNights = nullReds.map { nullTrace.days[$0].night }
            for (scenario, trace) in traces.sorted(by: { $0.key < $1.key }) where scenario == .acute {
                let redNights = variant.redRows(in: trace.days).map { trace.days[$0].night }
                for effect in trace.effects {
                    guard let kind = EffectEvaluator.kind(of: effect) else { continue }
                    let window = EffectEvaluator.window(of: effect)
                    let group = EffectGroup(kind: kind, scenario: scenario)
                    tally.detections[group, default: DetectionTally()].record(
                        delay: EffectEvaluator.delay(eventNights: redNights, window: window),
                        backgroundHit: EffectEvaluator.delay(eventNights: nullRedNights, window: window) != nil
                    )
                }
            }
            result[variant] = tally
        }
        return result
    }

    static func bundles(
        traces: [ReplayScenario: UserRunTrace], nullTrace: UserRunTrace, nullTally: NullTally, user: SyntheticUser,
        catalog: [ReplayBundle] = ReplayBundle.catalog
    ) -> [ReplayBundle: BundleTally] {
        func week(of night: Int) -> Int? {
            user.nights.indices.contains(night) ? (user.nights[night].dayNumber + 3) / 7 : nil
        }
        let longTermWeeks = nullTrace.days.filter { !$0.longTermFindings.isEmpty }.compactMap { week(of: $0.night) }
        var result: [ReplayBundle: BundleTally] = [:]
        for bundle in catalog {
            var tally = BundleTally()
            let nullReds = bundle.acute.redRows(in: nullTrace.days)
            tally.reds = nullReds.count
            tally.redEvents = NullTally.mergedCount(rows: nullReds, windowRows: NullTally.redMergeRows)
            tally.cusumDays = nullTally.cusumDays
            tally.behaviorDays = nullTally.behaviorDays
            // 行为层「红色后 14 天屏蔽」跟组合自己的红色走（组合少报了红色，被屏蔽的周也跟着少）。
            let nullBehavior = bundle.behavior.events(rows: nullTrace.rows, days: nullTrace.days, redRows: Set(nullReds))
            tally.findingWeeks = Set(longTermWeeks + nullBehavior.compactMap { week(of: $0.night) }).count
            let nullRedNights = nullReds.map { nullTrace.days[$0].night }
            for (scenario, trace) in traces.sorted(by: { $0.key < $1.key }) where !scenario.isNull && scenario.data == .production {
                let reds = bundle.acute.redRows(in: trace.days)
                let redNights = reds.map { trace.days[$0].night }
                // 行为层的检出只在慢变化场景里有对象（急性注入、缓慢 RHR 上升都不注入行为变化），其余场景不重评。
                let behaviorEvents: [DetectionEvent]
                if case .slow = scenario.effects {
                    behaviorEvents = bundle.behavior.events(rows: trace.rows, days: trace.days, redRows: Set(reds))
                } else {
                    behaviorEvents = []
                }
                for effect in trace.effects {
                    guard let kind = EffectEvaluator.kind(of: effect) else { continue }
                    let window = EffectEvaluator.window(of: effect)
                    let events: [Int]
                    let background: [Int]
                    switch kind {
                    case .infection, .vaccine:
                        events = redNights
                        background = nullRedNights
                    case .stepsDecline, .sleepIrregularity:
                        events = DetectionEvent.nights(for: kind, in: behaviorEvents)
                        background = DetectionEvent.nights(for: kind, in: nullBehavior)
                    case .vo2MaxDecline, .restingHeartRateRise, .hrvDecline, .hrvFastDecline, .hrvRise:
                        continue
                    }
                    tally.detections[EffectGroup(kind: kind, scenario: scenario), default: DetectionTally()].record(
                        delay: EffectEvaluator.delay(eventNights: events, window: window),
                        backgroundHit: EffectEvaluator.delay(eventNights: background, window: window) != nil
                    )
                }
            }
            result[bundle] = tally
        }
        return result
    }

    /// 长期层与行为层的反事实只在生产口径上评估（空跑背景也是生产口径）。
    static func slowEffectTraces(_ traces: [ReplayScenario: UserRunTrace]) -> [(ReplayScenario, UserRunTrace)] {
        traces.sorted { $0.key < $1.key }.filter { !$0.key.isNull && $0.key.data == .production }.map { ($0.key, $0.value) }
    }

    static func longTermVariants(
        traces: [ReplayScenario: UserRunTrace], nullTrace: UserRunTrace, nullTally: NullTally
    ) -> [LongTermVariant: VariantTally] {
        var result: [LongTermVariant: VariantTally] = [:]
        for variant in LongTermVariant.catalog {
            result[variant] = tally(
                nullEvents: variant.events(in: nullTrace.days), exposureDays: nullTally.longTermDays,
                kinds: [.vo2MaxDecline], traces: slowEffectTraces(traces), events: { variant.events(in: $0.days) }
            )
        }
        return result
    }

    /// 长期层 ln rMSSD 的反事实（裁定 R-F2）：空跑与急性注入的发现数、三个 ln rMSSD 注入场景的检出（背景 = 空跑同窗同判据）。
    static func hrvVariants(
        traces: [ReplayScenario: UserRunTrace], nullTrace: UserRunTrace, nullTally: NullTally
    ) -> [HRVLongTermVariant: HRVVariantTally] {
        var result: [HRVLongTermVariant: HRVVariantTally] = [:]
        for variant in HRVLongTermVariant.catalog {
            let base = tally(
                nullEvents: variant.events(in: nullTrace.days), exposureDays: nullTally.longTermDays,
                kinds: [.hrvDecline, .hrvFastDecline, .hrvRise], traces: slowEffectTraces(traces), events: { variant.events(in: $0.days) }
            )
            var hrv = HRVVariantTally()
            hrv.nullEvents = base.nullEvents
            hrv.nullExposureDays = base.nullExposureDays
            hrv.detections = base.detections
            if let acute = traces[.acute] {
                hrv.acuteEvents = variant.events(in: acute.days).count
                hrv.acuteExposureDays = acute.days.filter(\.layers.longTerm).count
            }
            result[variant] = hrv
        }
        return result
    }

    static func behaviorVariants(
        traces: [ReplayScenario: UserRunTrace], nullTrace: UserRunTrace, nullTally: NullTally
    ) -> [BehaviorVariant: VariantTally] {
        var result: [BehaviorVariant: VariantTally] = [:]
        for variant in BehaviorVariant.catalog {
            result[variant] = tally(
                nullEvents: variant.events(rows: nullTrace.rows, days: nullTrace.days), exposureDays: nullTally.behaviorDays,
                kinds: [.stepsDecline, .sleepIrregularity], traces: slowEffectTraces(traces),
                events: { variant.events(rows: $0.rows, days: $0.days) }
            )
        }
        return result
    }

    /// 空跑事件数 + 注入跑里指定种类效应的检出（背景 = 空跑同窗同判据）。
    static func tally(
        nullEvents: [DetectionEvent], exposureDays: Int, kinds: [EffectOutcome.Kind],
        traces: [(ReplayScenario, UserRunTrace)], events: (UserRunTrace) -> [DetectionEvent]
    ) -> VariantTally {
        var tally = VariantTally()
        tally.nullEvents = nullEvents.count
        tally.nullExposureDays = exposureDays
        for (scenario, trace) in traces {
            // 没有这几类效应的注入跑不重评（结果相同，只省时间：急性注入、缓慢 RHR 上升对行为层与 VO2 没有注入）。
            let hasKind = trace.effects.contains { effect in
                guard let kind = EffectEvaluator.kind(of: effect) else { return false }
                return kinds.contains(kind)
            }
            guard hasKind else { continue }
            let runEvents = events(trace)
            for effect in trace.effects {
                guard let kind = EffectEvaluator.kind(of: effect), kinds.contains(kind) else { continue }
                let window = EffectEvaluator.window(of: effect)
                tally.detections[EffectGroup(kind: kind, scenario: scenario), default: DetectionTally()].record(
                    delay: EffectEvaluator.delay(eventNights: DetectionEvent.nights(for: kind, in: runEvents), window: window),
                    backgroundHit: EffectEvaluator.delay(
                        eventNights: DetectionEvent.nights(for: kind, in: nullEvents), window: window
                    ) != nil
                )
            }
        }
        return tally
    }
}
