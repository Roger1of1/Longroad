import Foundation
import ModelEngine
import VitalsCore

/// RD-2's replay evaluation (lab only; design note docs/plans/2026-11-02-rd2-changepoint-shadow.md, "The replay evaluation"): the
/// shadow changepoint detector (`LevelShiftShadow`) beside the production engine, on unlabelled steps injected into the readings of
/// synthetic people, Apple Watch panel first, WHOOP-format data second. It selects and adopts nothing.
///
/// Per user and panel: the production null run (bitwise the lab's `.null` / `.appleNull`, as AC-1), then one production run per
/// injected step on the same rows with the step added from the user's start night (`ReadingShift`, `UserReplay.run(…, readingShift:)`).
/// The detector reads each run's rows with the labels the engine had on each night (`DayTrace.labels`). Counted:
/// - null alarms per series, by cycle-record status and Apple Watch class;
/// - per step: the detector's first same-signed alarm on the step's series within `horizonNights` (delay, ĉ's error), the same rule
///   on the null run at the same start (chance); the long-term layer's first same-signed finding on the step's key in the same
///   window (delay, chance); and over the `transitionNights` after the start, the nights whose sustained band position differs from
///   the null run's and the acute layer's red, yellow and withheld nights in both runs.
///
/// Deterministic: a user's counts depend only on (seed, index, configuration); the parallel run sums them in (seed, user) order.
public enum LevelShiftEvaluation {

    /// The panels, Apple Watch first.
    public static func panels(in configuration: ReplayConfiguration) -> [ComparatorGrid.Panel] {
        [ComparatorGrid.Panel.appleWatch, .whoop].filter { configuration.scenarios.contains($0.nullScenario) }
    }

    /// The scenarios the evaluation needs: both panels' null runs.
    public static let scenarios: [ReplayScenario] = [.null, .appleNull]

    /// One seed set's counts.
    public struct SeedSet: Sendable, Equatable {
        public let configuration: ReplayConfiguration
        public let panels: [ComparatorGrid.Panel: LevelShiftTally]
        /// Person-years of null nights, all rows.
        public let personYears: Double
    }

    private struct UserResult: Sendable {
        let seedIndex: Int
        let userIndex: Int
        let panels: [ComparatorGrid.Panel: LevelShiftTally]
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
        var panels: [ComparatorGrid.Panel: LevelShiftTally] = [:]
        var nights = 0
        for result in results.sorted(by: { ($0.seedIndex, $0.userIndex) < ($1.seedIndex, $1.userIndex) }) {
            nights += result.nights
            for (panel, tally) in result.panels {
                panels[panel] = (panels[panel] ?? LevelShiftTally()) + tally
            }
        }
        return SeedSet(configuration: configuration, panels: panels, personYears: Double(nights) / 365.25)
    }

    /// One user: per panel the production null run and one run per injected step (one calibration memo across them, as
    /// `ComparatorGrid`), the detector on each, and the counts.
    static func evaluateUser(
        seed: UInt64, userIndex: Int, configuration: ReplayConfiguration
    ) -> ([ComparatorGrid.Panel: LevelShiftTally], Int) {
        let user = SyntheticUser.generate(
            populationSeed: seed, userIndex: userIndex, dayRange: configuration.dayRange, population: configuration.population
        )
        let device = AppleDeviceProfile.sample(user: user).deviceClass
        let startNight = LevelShiftInjection.startNight(userIndex: userIndex)
        var memo = CalibrationMemo()
        var tallies: [ComparatorGrid.Panel: LevelShiftTally] = [:]
        for panel in panels(in: configuration) {
            let scenario = panel.nullScenario
            let effects = EffectSchedule.effects(for: scenario, user: user)
            let nullTrace = UserReplay.run(
                user: user, scenario: scenario, effects: effects, calibrationSimulations: configuration.calibrationSimulations, memo: &memo
            )
            var injected: [LevelShiftInjection: UserRunTrace] = [:]
            if canInject(trace: nullTrace, startNight: startNight) {
                for injection in LevelShiftInjection.allCases {
                    injected[injection] = UserReplay.run(
                        user: user, scenario: scenario, effects: effects, calibrationSimulations: configuration.calibrationSimulations,
                        memo: &memo, readingShift: injection.shift(startNight: startNight)
                    )
                }
            }
            tallies[panel] = tally(
                user: user, panel: panel, device: device, startNight: startNight, nullTrace: nullTrace, injected: injected
            )
        }
        return (tallies, user.nights.count)
    }

    /// A step is injected only when the run holds its whole horizon after the start night.
    static func canInject(trace: UserRunTrace, startNight: Int) -> Bool {
        (trace.days.last?.night ?? 0) >= startNight + LevelShiftInjection.horizonNights
    }

    /// The detector over a run: its rows, with the labels the engine had on each night.
    public static func detector(on trace: UserRunTrace) -> LevelShiftShadow.Result {
        LevelShiftShadow.run(rows: trace.rows, labels: trace.days.map(\.labels))
    }

    // MARK: - One user's counts

    /// The counts of one user's runs on one panel.
    static func tally(
        user: SyntheticUser, panel: ComparatorGrid.Panel, device: AppleDeviceClass, startNight: Int, nullTrace: UserRunTrace,
        injected: [LevelShiftInjection: UserRunTrace]
    ) -> LevelShiftTally {
        var tally = LevelShiftTally()
        let nullResult = detector(on: nullTrace)
        var groups: [LevelShiftTally.Group] = [.all, .record(user.traits.recordStatus)]
        if panel == .appleWatch { groups.append(.device(device)) }
        let days = nullTrace.days
        func drinking(_ row: Int) -> Bool {
            let night = days[row].night
            return user.nights.indices.contains(night) && user.nights[night].drinks > 0
        }
        func training(_ row: Int) -> Bool { days[row].labels.contains(.training) }
        for series in LevelShiftShadow.Series.allCases {
            let nights = nullResult.nights[series] ?? []
            var rate = LevelShiftTally.NullRate()
            rate.people = 1
            let running = nights.filter { $0.status == .running }.map(\.day)
            rate.runningNights = running.count
            rate.drinkingNights = running.filter(drinking).count
            rate.trainingNights = running.filter(training).count
            let alarms = nights.compactMap(\.alarm)
            rate.alarms = alarms.count
            rate.peopleWithAlarm = alarms.isEmpty ? 0 : 1
            rate.shiftsInSDs = alarms.map { abs($0.shift) / $0.scale }
            for alarm in alarms {
                let segment = max(0, alarm.changeStart)...alarm.day
                rate.alarmSegmentNights += segment.count
                rate.alarmSegmentDrinkingNights += segment.filter(drinking).count
                rate.alarmSegmentTrainingNights += segment.filter(training).count
            }
            for group in groups {
                tally.null[series, default: [:]][group] = rate
            }
        }
        guard let startRow = nullTrace.days.first(where: { $0.night >= startNight })?.row, !injected.isEmpty else { return tally }
        var strata: [LevelShiftTally.Stratum] = [.all]
        if panel == .appleWatch { strata.append(device.hasRMSSD ? .rmssd : .sdnnOnly) }
        for (injection, trace) in injected.sorted(by: { $0.key < $1.key }) {
            let response = Self.response(
                injection: injection, startNight: startNight, startRow: startRow, nullTrace: nullTrace, nullResult: nullResult,
                trace: trace, result: detector(on: trace)
            )
            for stratum in strata {
                tally.responses[injection, default: [:]][stratum] = response
            }
        }
        return tally
    }

    /// The detector's first alarm on `series` with the step's sign, fired within the horizon: (night of the alarm, night of ĉ).
    static func firstAlarm(
        _ result: LevelShiftShadow.Result, series: LevelShiftShadow.Series, rise: Bool, startRow: Int, startNight: Int,
        days: [DayTrace]
    ) -> (night: Int, changeNight: Int)? {
        let horizon = startNight + LevelShiftInjection.horizonNights
        for alarm in result.nights[series]?.compactMap(\.alarm) ?? [] where alarm.day >= startRow && alarm.isRise == rise {
            let night = days[alarm.day].night
            guard night <= horizon else { return nil }
            return (night, days[max(0, min(alarm.changeStart, days.count - 1))].night)
        }
        return nil
    }

    /// The long-term layer's first finding on `key` with the step's sign within the horizon: its night.
    static func firstFinding(_ days: [DayTrace], key: FeatureKey, rise: Bool, startRow: Int, startNight: Int) -> Int? {
        let horizon = startNight + LevelShiftInjection.horizonNights
        for day in days[startRow...] {
            guard day.night <= horizon else { return nil }
            if day.longTermFindings.contains(where: { $0.key == key && ($0.cumulativeChange > 0) == rise }) {
                return day.night
            }
        }
        return nil
    }

    static func response(
        injection: LevelShiftInjection, startNight: Int, startRow: Int, nullTrace: UserRunTrace, nullResult: LevelShiftShadow.Result,
        trace: UserRunTrace, result: LevelShiftShadow.Result
    ) -> LevelShiftTally.Response {
        var response = LevelShiftTally.Response()
        response.people = 1
        let rise = injection.isRise
        let alarm = firstAlarm(result, series: injection.series, rise: rise, startRow: startRow, startNight: startNight, days: trace.days)
        if let alarm {
            response.detected = 1
            response.delays = [alarm.night - startNight]
            response.startErrors = [alarm.changeNight - startNight]
        }
        if firstAlarm(nullResult, series: injection.series, rise: rise, startRow: startRow, startNight: startNight, days: nullTrace.days) != nil {
            response.chance = 1
        }
        let finding = firstFinding(trace.days, key: injection.longTermKey, rise: rise, startRow: startRow, startNight: startNight)
        if let finding {
            response.longTermCaught = 1
            response.longTermDelays = [finding - startNight]
        }
        if firstFinding(nullTrace.days, key: injection.longTermKey, rise: rise, startRow: startRow, startNight: startNight) != nil {
            response.longTermChance = 1
        }
        switch (alarm?.night, finding) {
        case let (detector?, longTerm?):
            response.bothCaught = 1
            if detector < longTerm { response.detectorEarlier = 1 }
            if longTerm < detector { response.longTermEarlier = 1 }
        case (.some, nil): response.detectorOnly = 1
        case (nil, .some): response.longTermOnly = 1
        case (nil, nil): break
        }
        // Production during the transition: rows whose night lies in [start, start + transitionNights).
        let end = startNight + LevelShiftInjection.transitionNights
        var tierChanged = false
        for row in startRow..<min(trace.days.count, nullTrace.days.count) {
            let shifted = trace.days[row]
            let null = nullTrace.days[row]
            guard shifted.night < end else { break }
            response.transitionNights += 1
            if shifted.sustainedBand != null.sustainedBand {
                response.tierNightsChanged += 1
                tierChanged = true
                if shifted.sustainedBand == (rise ? .above : .below) { response.tierNightsTowardStep += 1 }
            }
            if shifted.cusumIsRed { response.injectedRedNights += 1 }
            if null.cusumIsRed { response.nullRedNights += 1 }
            if shifted.isYellow { response.injectedYellowNights += 1 }
            if null.isYellow { response.nullYellowNights += 1 }
            if shifted.cusumGateWithheld { response.injectedWithheldNights += 1 }
            if null.cusumGateWithheld { response.nullWithheldNights += 1 }
        }
        response.peopleWithTierChange = tierChanged ? 1 : 0
        return response
    }
}
