import Foundation
import ModelEngine
import VitalsCore

/// The Apple acute-gap diagnosis (2 November 2026; lab only, no engine change). AC-1 (section 38, Linux preview) found that on
/// Apple Watch data a plain NightSignal-style rule detects more infection clusters than Longroad's production acute rule at the same
/// alert rate, while on WHOOP-format data Longroad is far ahead. This diagnosis asks where Longroad loses the clusters the plain rule
/// catches, on the same paired traces, and what the false reds look like. It selects nothing and adopts nothing; the candidate
/// changes it motivates are preregistered in `docs/plans/2026-11-02-apple-acute-gap-preregistration.md`.
///
/// Per user and panel it runs the production engine's null and acute runs (bitwise those of the lab's `.null`, `.acute`,
/// `.appleNull` and `.appleAcute` scenarios, as AC-1) and reads their traces:
/// - each infection cluster is placed in one `AcuteGapTally.ClusterGroup` (Longroad and the reference rule detected, either, neither);
/// - for a cluster Longroad missed, the furthest step its confirmation layer reached in the window (`MissStage`), the gate's
///   channels when the gate withheld it, what broke an unconfirmed over-threshold run, and what became of the reference's elevated
///   nights (fed, R1, R3, no baseline z) with their z, scale and deviations;
/// - offline removals of one gate at a time in the confirmation layer (`Rung`), recomputed on the same traces;
/// - the null run's red nights of both rules, by gate channel and look-alike.
///
/// Deterministic: a user's counts depend only on (seed, index, configuration); the parallel run sums them in (seed, user) order.
public enum AcuteGapDiagnostics {

    /// The reference rule per panel: AC-1's matched NightSignal-style cell on the tuning seeds (section 38.AC1, Linux preview of
    /// 2 November 2026): δ 6 bpm on 3 nights on WHOOP-format data, δ 5 bpm on 3 nights on Apple Watch data. The report rechecks the
    /// match on the run's own seeds.
    public static func reference(_ panel: ComparatorGrid.Panel) -> NightSignalArm.Settings {
        switch panel {
        case .whoop: NightSignalArm.Settings(redDelta: 6, nights: 3)
        case .appleWatch: NightSignalArm.Settings(redDelta: 5, nights: 3)
        }
    }

    /// A late Longroad red: within this many nights after a missed cluster's window.
    public static let lateRedNights = 5

    /// The arms whose AC-1 tallies the run recomputes (Longroad and both NightSignal-style families), for the matched-cell check.
    static let comparatorArms: [ComparatorArm] = [.longroad]
        + ComparatorArm.Family.nightSignalTwoNights.cells + ComparatorArm.Family.nightSignalThreeNights.cells

    // MARK: - Offline removals in the confirmation layer

    /// The confirmation layer recomputed on a trace with one part removed (or all four). `production` reproduces the engine's red
    /// nights bit for bit (`AcuteGapTally.parityMismatches` counts any run where it does not). The acute rules R0–R4, the residuals'
    /// baseline and the threshold h stay those of the trace: each removal touches only the confirmation layer's own reading of them.
    public enum Rung: String, Sendable, CaseIterable, Comparable {
        case production
        /// No secondary gate: a confirmation is red (ModelEngine 2.1.0's confirmation layer).
        case gateOpen
        /// The gate counts skin temperature on R4 hot nights too (ModelEngine 2.2.0's gate).
        case hotNightSkinCounted
        /// Nights the acute layer kept out of the confirmation layer (R1's EXOGENOUS, R3's TRANSIENT_IMMUNE) feed their baseline z.
        case droppedResidualsFed
        /// No R0 multiplier: context nights are judged against h (not h × 1.5, or × 1.25 for CLOCK_SHIFT alone).
        case contextMultiplierOff
        /// All four removals together.
        case all

        public static func < (lhs: Rung, rhs: Rung) -> Bool {
            (allCases.firstIndex(of: lhs) ?? 0) < (allCases.firstIndex(of: rhs) ?? 0)
        }

        var opensGate: Bool { self == .gateOpen || self == .all }
        var countsHotNightSkin: Bool { self == .hotNightSkinCounted || self == .all }
        var feedsDroppedResiduals: Bool { self == .droppedResidualsFed || self == .all }
        var ignoresContext: Bool { self == .contextMultiplierOff || self == .all }

        public var title: String {
            switch self {
            case .production: "Production (ModelEngine 2.19.0)"
            case .gateOpen: "No secondary gate"
            case .hotNightSkinCounted: "Gate counts skin temperature on R4 hot nights"
            case .droppedResidualsFed: "R1 and R3 nights feed their z"
            case .contextMultiplierOff: "No R0 threshold multiplier"
            case .all: "All four removals"
            }
        }
    }

    /// The red rows (`DayTrace.row`) of the confirmation layer recomputed on `days` under `rung`. Same recursion as
    /// `UnivariateCUSUM.step` and `EngineRunner` step 5, and as `CUSUMVariant.current`: S = max(0, S + z − k); over = S > h × the
    /// R0 multiplier; two consecutive observed over-threshold nights confirm; a confirmation with the gate open is red and resets S;
    /// a confirmation with the gate shut is not red and resets nothing; a night without a residual leaves S and breaks the run, and
    /// more than 14 in a row reset S; `resetBeforeStep` resets S before the step.
    public static func redRows(in days: [DayTrace], rung: Rung) -> [Int] {
        var statistic = 0.0
        var run = 0
        var missing = 0
        var reds: [Int] = []
        for (index, day) in days.enumerated() {
            if day.resetBeforeStep {
                statistic = 0
                run = 0
            }
            guard day.layers.acuteCUSUM else { continue }
            let residual = rung.feedsDroppedResiduals ? (day.cusumResidual ?? day.rhrZ) : day.cusumResidual
            guard let z = residual else {
                missing += 1
                run = 0
                if missing > EngineParameters.ColdStart.detectorResetMissingDays {
                    statistic = 0
                }
                continue
            }
            missing = 0
            statistic = max(0, statistic + z - EngineParameters.CUSUM.k)
            let multiplier = rung.ignoresContext ? 1 : contextMultiplier(day)
            guard statistic > day.threshold * multiplier else {
                run = 0
                continue
            }
            run += 1
            if run >= EngineParameters.CUSUM.redConfirmationNights,
               rung.opensGate || gateEvidence(days, at: index, countsHotNightSkin: rung.countsHotNightSkin).isOpen {
                reds.append(day.row)
                statistic = 0
                run = 0
            }
        }
        return reds
    }

    /// The R0 multiplier the engine applied to the night's threshold: the largest of its R0 labels' multipliers
    /// (`EngineParameters.Labels.thresholdMultiplier`: 1.5, CLOCK_SHIFT 1.25 since phase 7 Task 15), 1 without one.
    /// `DayTrace.isOverThreshold` and `CUSUMVariant` use 1.5 on every R0 night, so on a night whose only R0 label is CLOCK_SHIFT they
    /// differ from the engine; this diagnosis follows the engine.
    public static func contextMultiplier(_ day: DayTrace) -> Double {
        guard day.hasContextLabel else { return 1 }
        return EngineParameters.Labels.thresholdMultiplier(labels: day.labels, r0Labels: EngineParameters.AcuteRules.contextLabels)
            ?? EngineParameters.AcuteRules.contextThresholdMultiplier
    }

    /// The night's statistic is over the threshold the engine applied (active layer, a residual, S > h × the R0 multiplier).
    public static func isOverThreshold(_ day: DayTrace) -> Bool {
        guard day.layers.acuteCUSUM, day.cusumResidual != nil else { return false }
        return day.cusumStatistic > day.threshold * contextMultiplier(day)
    }

    /// The secondary gate's evidence at `index`: the night and the `secondaryGateNights − 1` nights before, respiratory-rate z ≥ 2
    /// or skin-temperature z ≥ 2 on a night the acute layer did not call an R4 hot night (`EngineRunner.secondaryGateOpen`).
    public struct GateEvidence: Sendable, Equatable {
        public let respiratory: Bool
        public let skin: Bool
        public var isOpen: Bool { respiratory || skin }
    }

    public static func gateEvidence(_ days: [DayTrace], at index: Int, countsHotNightSkin: Bool = false) -> GateEvidence {
        let gate = EngineParameters.CUSUM.secondaryGateZ
        let nights = gateWindow(index)
        let respiratory = nights.contains { days[$0].respiratoryZ.map { $0 >= gate } ?? false }
        let skin = nights.contains { position in
            (countsHotNightSkin || days[position].acute != .hotNight) && (days[position].skinTempZ.map { $0 >= gate } ?? false)
        }
        return GateEvidence(respiratory: respiratory, skin: skin)
    }

    /// The rows the gate reads at `index`.
    static func gateWindow(_ index: Int) -> ClosedRange<Int> {
        max(0, index - EngineParameters.CUSUM.secondaryGateNights + 1)...index
    }

    // MARK: - Runs

    /// One seed set's counts.
    public struct SeedSet: Sendable, Equatable {
        public let configuration: ReplayConfiguration
        public let panels: [ComparatorGrid.Panel: AcuteGapTally]
        /// Person-years of null nights, all rows.
        public let personYears: Double
    }

    private struct UserResult: Sendable {
        let seedIndex: Int
        let userIndex: Int
        let panels: [ComparatorGrid.Panel: AcuteGapTally]
        let nights: Int
    }

    /// One seed set, in parallel. `progress`: (users done, users in the set).
    public static func evaluate(_ configuration: ReplayConfiguration, progress: (@Sendable (Int, Int) -> Void)? = nil) async -> SeedSet {
        let jobs = ReplayLab.jobs(for: configuration)
        let collected = await withTaskGroup(of: UserResult.self, returning: [UserResult].self) { group in
            for job in jobs {
                group.addTask {
                    let (panels, nights) = evaluateUser(seed: job.seed, userIndex: job.userIndex, configuration: configuration)
                    return UserResult(seedIndex: job.seedIndex, userIndex: job.userIndex, panels: panels, nights: nights)
                }
            }
            var results: [UserResult] = []
            for await result in group {
                results.append(result)
                progress?(results.count, jobs.count)
            }
            return results
        }
        return sum(collected, configuration: configuration)
    }

    /// One seed set, sequentially (tests).
    public static func evaluateSequentially(_ configuration: ReplayConfiguration) -> SeedSet {
        let collected = ReplayLab.jobs(for: configuration).map { job in
            let (panels, nights) = evaluateUser(seed: job.seed, userIndex: job.userIndex, configuration: configuration)
            return UserResult(seedIndex: job.seedIndex, userIndex: job.userIndex, panels: panels, nights: nights)
        }
        return sum(collected, configuration: configuration)
    }

    private static func sum(_ results: [UserResult], configuration: ReplayConfiguration) -> SeedSet {
        var panels: [ComparatorGrid.Panel: AcuteGapTally] = [:]
        var nights = 0
        for result in results.sorted(by: { ($0.seedIndex, $0.userIndex) < ($1.seedIndex, $1.userIndex) }) {
            nights += result.nights
            for (panel, tally) in result.panels {
                panels[panel] = (panels[panel] ?? AcuteGapTally()) + tally
            }
        }
        return SeedSet(configuration: configuration, panels: panels, personYears: Double(nights) / 365.25)
    }

    /// One user: the production engine's null and acute runs per panel (one calibration memo across them, as `ReplayLab` and
    /// `ComparatorGrid`), then the diagnosis on each panel's traces.
    static func evaluateUser(
        seed: UInt64, userIndex: Int, configuration: ReplayConfiguration
    ) -> ([ComparatorGrid.Panel: AcuteGapTally], Int) {
        let user = SyntheticUser.generate(
            populationSeed: seed, userIndex: userIndex, dayRange: configuration.dayRange, population: configuration.population
        )
        let device = AppleDeviceProfile.sample(user: user).deviceClass
        var memo = CalibrationMemo()
        var tallies: [ComparatorGrid.Panel: AcuteGapTally] = [:]
        for panel in ComparatorGrid.panels(in: configuration) {
            let nullTrace = UserReplay.run(
                user: user, scenario: panel.nullScenario, effects: EffectSchedule.effects(for: panel.nullScenario, user: user),
                calibrationSimulations: configuration.calibrationSimulations, memo: &memo
            )
            let acuteTrace = UserReplay.run(
                user: user, scenario: panel.acuteScenario, effects: EffectSchedule.effects(for: panel.acuteScenario, user: user),
                calibrationSimulations: configuration.calibrationSimulations, memo: &memo
            )
            tallies[panel] = diagnose(
                user: user, device: device, reference: reference(panel), nullTrace: nullTrace, acuteTrace: acuteTrace
            )
        }
        return (tallies, user.nights.count)
    }

    // MARK: - One user's diagnosis

    /// The diagnosis of one user's paired runs on one panel.
    public static func diagnose(
        user: SyntheticUser, device: AppleDeviceClass, reference settings: NightSignalArm.Settings,
        nullTrace: UserRunTrace, acuteTrace: UserRunTrace
    ) -> AcuteGapTally {
        var tally = AcuteGapTally()
        tally.users = 1
        tally.comparator = ComparatorCounts(user: user, nullTrace: nullTrace, acuteTrace: acuteTrace, arms: comparatorArms)
        let reference = ComparatorArm.nightSignal(settings)
        let days = acuteTrace.days
        let referenceNights = (ComparatorRedRows.redRows(days: days, arms: [reference])[reference] ?? []).map { days[$0].night }
        let longroadNights = days.filter(\.cusumIsRed).map(\.night)
        let streaming = NightSignalArm.baselines(ComparatorNight.series(days))

        var referenceOnlyClusters: [ClosedRange<Int>] = []
        var infectionWindows: [ClosedRange<Int>] = []
        for effect in acuteTrace.effects {
            guard EffectEvaluator.kind(of: effect) == .infection else { continue }
            let window = EffectEvaluator.window(of: effect)
            infectionWindows.append(window)
            let rows = days.indices.filter { window.contains(days[$0].night) }
            let longroad = EffectEvaluator.delay(eventNights: longroadNights, window: window) != nil
            let byReference = EffectEvaluator.delay(eventNights: referenceNights, window: window) != nil
            let group: AcuteGapTally.ClusterGroup = switch (longroad, byReference) {
            case (true, true): .both
            case (false, true): .referenceOnly
            case (true, false): .longroadOnly
            case (false, false): .neither
            }
            tally.clusters[device, default: [:]][group, default: 0] += 1
            if group == .referenceOnly {
                referenceOnlyClusters.append(window)
            }
            recordVerdicts(&tally, rows: rows, days: days, group: group, device: device)
            recordVisibility(&tally, rows: rows, days: days, device: device)
            if group == .referenceOnly || group == .both {
                recordElevatedNights(&tally, rows: rows, days: days, streaming: streaming, settings: settings, group: group)
            }
            guard group == .referenceOnly || group == .neither else { continue }
            let stage = missStage(rows: rows, days: days)
            tally.stages[group, default: [:]][device, default: [:]][stage, default: 0] += 1
            let after = (window.upperBound + 1)...(window.upperBound + lateRedNights)
            if longroadNights.contains(where: after.contains) {
                tally.lateReds[group, default: 0] += 1
            }
            guard group == .referenceOnly else { continue }
            switch stage {
            case .gateWithheld: recordWithheld(&tally, rows: rows, days: days)
            case .notConfirmed: recordBreaks(&tally, rows: rows, days: days)
            case .neverOverThreshold, .noResidual, .inactive: break
            }
        }
        recordNullVisibility(&tally, days: nullTrace.days, device: device)
        recordLadder(
            &tally, nullTrace: nullTrace, acuteTrace: acuteTrace, infectionWindows: infectionWindows,
            referenceOnly: referenceOnlyClusters
        )
        recordFalseReds(&tally, user: user, nullDays: nullTrace.days, reference: reference)
        return tally
    }

    /// The furthest step Longroad's confirmation layer reached on the window's rows.
    static func missStage(rows: [Int], days: [DayTrace]) -> AcuteGapTally.MissStage {
        let active = rows.filter { days[$0].layers.acuteCUSUM }
        if active.isEmpty { return .inactive }
        if active.contains(where: { days[$0].cusumGateWithheld }) { return .gateWithheld }
        if active.contains(where: { isOverThreshold(days[$0]) }) { return .notConfirmed }
        if active.contains(where: { days[$0].cusumResidual != nil }) { return .neverOverThreshold }
        return .noResidual
    }

    /// A withheld cluster: the best respiratory-rate z and the skin status over the gate's nights at every withheld night.
    static func recordWithheld(_ tally: inout AcuteGapTally, rows: [Int], days: [DayTrace]) {
        let gate = EngineParameters.CUSUM.secondaryGateZ
        let gateRows = Set(rows.filter { days[$0].cusumGateWithheld }.flatMap { Array(gateWindow($0)) }).sorted()
        let bestRespiratory = gateRows.compactMap { days[$0].respiratoryZ }.max()
        let counted = gateRows.filter { days[$0].acute != .hotNight }.compactMap { days[$0].skinTempZ }
        let hot = gateRows.filter { days[$0].acute == .hotNight }.compactMap { days[$0].skinTempZ }
        let skin: AcuteGapTally.SkinStatus
        if counted.isEmpty && hot.isEmpty {
            skin = .none
        } else if hot.contains(where: { $0 >= gate }) {
            skin = .vetoedHotNight
        } else if (counted.max() ?? -.infinity) >= 1.5 {
            skin = .from1_5To2
        } else {
            skin = .below1_5
        }
        tally.withheld[AcuteGapTally.RespiratoryBin(best: bestRespiratory), default: [:]][skin, default: 0] += 1
    }

    /// An unconfirmed cluster: what followed each over-threshold window night.
    static func recordBreaks(_ tally: inout AcuteGapTally, rows: [Int], days: [DayTrace]) {
        tally.notConfirmed += 1
        let over = rows.filter { isOverThreshold(days[$0]) }
        if over.count == 1 {
            tally.singleOverThresholdNight += 1
        }
        var kinds: Set<AcuteGapTally.ConfirmationBreak> = []
        for row in over {
            let next = row + 1
            guard rows.contains(next) else {
                kinds.insert(.windowEnd)
                continue
            }
            let day = days[next]
            if day.cusumResidual == nil {
                if day.rhr == nil {
                    kinds.insert(.missingNight)
                } else if day.rhrZ != nil {
                    kinds.insert(.droppedByLabel)
                } else {
                    kinds.insert(.noBaselineZ)
                }
            } else if day.hasContextLabel && day.cusumStatistic > day.threshold {
                kinds.insert(.contextMultiplier)
            } else {
                kinds.insert(.fellBelow)
            }
        }
        for kind in kinds {
            tally.breaks[kind, default: 0] += 1
        }
    }

    /// The reference's elevated nights in the window (RHR ≥ δ above the streaming median, on active rows): fate and scale.
    static func recordElevatedNights(
        _ tally: inout AcuteGapTally, rows: [Int], days: [DayTrace], streaming: [Double?], settings: NightSignalArm.Settings,
        group: AcuteGapTally.ClusterGroup
    ) {
        var nights = tally.elevated[group] ?? AcuteGapTally.ElevatedNights()
        for row in rows where days[row].layers.acuteCUSUM {
            let day = days[row]
            guard let rhr = day.rhr, let median = streaming[row], rhr - median >= settings.redDelta else { continue }
            nights.streamingDeviation.append(rhr - median)
            if let lagged = day.rhrMedian, let mad = day.rhrMAD {
                nights.sigma.append(EngineParameters.Baseline.madToSigma * mad)
                nights.laggedDeviation.append(rhr - lagged)
            }
            let fate: AcuteGapTally.NightFate
            if let z = day.cusumResidual {
                fate = day.hasContextLabel ? .fedWithContext : .fed
                nights.z.append(z)
                nights.threshold.append(day.threshold)
            } else if day.labels.contains(.exogenous) {
                fate = .exogenous
            } else if day.labels.contains(.transientImmune) {
                fate = .transientImmune
            } else if day.rhrZ == nil {
                fate = .noBaselineZ
            } else {
                fate = .other
            }
            nights.fates[fate, default: 0] += 1
        }
        tally.elevated[group] = nights
    }

    /// The acute layer's verdicts on the window's rows.
    static func recordVerdicts(
        _ tally: inout AcuteGapTally, rows: [Int], days: [DayTrace], group: AcuteGapTally.ClusterGroup, device: AppleDeviceClass
    ) {
        var verdicts = AcuteGapTally.WindowVerdicts()
        for row in rows {
            let day = days[row]
            verdicts.nights += 1
            switch day.acute {
            case .exogenousSingleNight: verdicts.exogenous += 1
            case .hotNight: verdicts.hotNight += 1
            case .illnessCandidate: verdicts.candidate += 1
            case .none: break
            }
            if day.hasContextLabel { verdicts.context += 1 }
        }
        tally.verdicts[group, default: [:]][device] = (tally.verdicts[group]?[device] ?? AcuteGapTally.WindowVerdicts()) + verdicts
    }

    /// An infection window: does the gate's evidence show on any of its nights?
    static func recordVisibility(_ tally: inout AcuteGapTally, rows: [Int], days: [DayTrace], device: AppleDeviceClass) {
        let gate = EngineParameters.CUSUM.secondaryGateZ
        var visibility = tally.visibility[device] ?? AcuteGapTally.GateVisibility()
        visibility.infectionWindows += 1
        let respiratory = rows.contains { days[$0].respiratoryZ.map { $0 >= gate } ?? false }
        let skin = rows.contains { days[$0].acute != .hotNight && (days[$0].skinTempZ.map { $0 >= gate } ?? false) }
        let vetoed = rows.contains { days[$0].acute == .hotNight && (days[$0].skinTempZ.map { $0 >= gate } ?? false) }
        if respiratory { visibility.windowsWithRespiratory += 1 }
        if skin { visibility.windowsWithSkin += 1 }
        if vetoed && !skin { visibility.windowsWithVetoedSkinOnly += 1 }
        if respiratory || skin { visibility.windowsWithEvidence += 1 }
        tally.visibility[device] = visibility
    }

    /// The null run's exposure nights: would the gate be open (the night and the two before)?
    static func recordNullVisibility(_ tally: inout AcuteGapTally, days: [DayTrace], device: AppleDeviceClass) {
        var visibility = tally.visibility[device] ?? AcuteGapTally.GateVisibility()
        for index in days.indices where days[index].layers.acuteCUSUM {
            let evidence = gateEvidence(days, at: index)
            visibility.nullNights += 1
            if evidence.respiratory { visibility.nullNightsWithRespiratory += 1 }
            if evidence.skin { visibility.nullNightsWithSkin += 1 }
            if evidence.isOpen { visibility.nullNightsWithEvidence += 1 }
        }
        tally.visibility[device] = visibility
    }

    /// Every rung on both runs; the production rung is checked against the engine's red nights.
    static func recordLadder(
        _ tally: inout AcuteGapTally, nullTrace: UserRunTrace, acuteTrace: UserRunTrace, infectionWindows: [ClosedRange<Int>],
        referenceOnly: [ClosedRange<Int>]
    ) {
        let nightOfRow = Dictionary(uniqueKeysWithValues: acuteTrace.days.map { ($0.row, $0.night) })
        for rung in Rung.allCases {
            var ladder = AcuteGapTally.LadderTally()
            let nullReds = redRows(in: nullTrace.days, rung: rung)
            let acuteReds = redRows(in: acuteTrace.days, rung: rung)
            if rung == .production {
                if nullReds != nullTrace.days.filter(\.cusumIsRed).map(\.row) { tally.parityMismatches += 1 }
                if acuteReds != acuteTrace.days.filter(\.cusumIsRed).map(\.row) { tally.parityMismatches += 1 }
            }
            ladder.exposureDays = nullTrace.days.filter(\.layers.acuteCUSUM).count
            ladder.redEvents = NullTally.mergedCount(rows: nullReds, windowRows: NullTally.redMergeRows)
            let acuteNights = acuteReds.compactMap { nightOfRow[$0] }
            for window in infectionWindows {
                ladder.infections.record(delay: EffectEvaluator.delay(eventNights: acuteNights, window: window), backgroundHit: false)
            }
            ladder.recoveredReferenceOnly = referenceOnly.filter { EffectEvaluator.delay(eventNights: acuteNights, window: $0) != nil }.count
            let starts = NullTally.mergedStarts(rows: acuteReds, windowRows: NullTally.redMergeRows)
            ladder.acuteRedEvents = starts.count
            ladder.acuteRedEventsInInfection = starts.filter { row in
                guard let night = nightOfRow[row] else { return false }
                return infectionWindows.contains { $0.contains(night) }
            }.count
            tally.ladder[rung] = ladder
        }
    }

    /// The null run's red nights: Longroad's by the gate channel that let them through, the reference's by what Longroad saw.
    static func recordFalseReds(_ tally: inout AcuteGapTally, user: SyntheticUser, nullDays: [DayTrace], reference: ComparatorArm) {
        var reds = tally.falseReds
        for index in nullDays.indices where nullDays[index].cusumIsRed {
            let evidence = gateEvidence(nullDays, at: index)
            reds.longroadNights += 1
            switch (evidence.respiratory, evidence.skin) {
            case (true, false): reds.longroadRespiratoryOnly += 1
            case (false, true): reds.longroadSkinOnly += 1
            case (true, true): reds.longroadBoth += 1
            case (false, false): break
            }
            if nullDays[index].hasContextLabel { reds.longroadContext += 1 }
            if RedAttribution(day: nullDays[index], user: user).multiNightDrinking { reds.longroadMultiNightDrinking += 1 }
        }
        for index in ComparatorRedRows.redRows(days: nullDays, arms: [reference])[reference] ?? [] {
            let day = nullDays[index]
            let evidence = gateEvidence(nullDays, at: index)
            reds.referenceNights += 1
            switch (evidence.respiratory, evidence.skin) {
            case (true, false): reds.referenceRespiratoryOnly += 1
            case (false, true): reds.referenceSkinOnly += 1
            case (true, true): reds.referenceBoth += 1
            case (false, false): break
            }
            if isOverThreshold(day) { reds.referenceLongroadOver += 1 }
            if day.acute == .exogenousSingleNight { reds.referenceExogenous += 1 }
            if day.hasContextLabel { reds.referenceContext += 1 }
            if RedAttribution(day: day, user: user).multiNightDrinking { reds.referenceMultiNightDrinking += 1 }
        }
        tally.falseReds = reds
    }
}
