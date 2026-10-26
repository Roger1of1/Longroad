import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// Nap-aware forecast (SceneEngine 3.8.0, LP1). Scenarios follow the preregistration
/// `docs/plans/2026-10-22-lp1-nap-aware-preregistration.md` section 4: P1–P4 port the archived prototype's structural checks
/// (`docs/research/experiments/2026-10-14-nap-aware-forecast/`), the rest cover the LP1 acceptance scenarios.
@Suite("Spirit forecast: completed daytime sleep known at issue time (3.8.0)")
struct DaytimeSleepTests {

    private static let hour: TimeInterval = 3_600
    private static let minute: TimeInterval = 60
    private static let p = ForecastParameters.initial
    /// Wake on day 0 at 07:00 local (GoldenDay).
    private static let wake = GoldenDay.at(day: 0, hour: 7)
    /// The prototype's nap: 14:00–14:30.
    private static let nap = SleepEpisode(start: GoldenDay.at(day: 0, hour: 14), end: GoldenDay.at(day: 0, hour: 14.5))

    /// `inputs` with `daytimeSleep` replaced (every other field copied).
    static func with(_ inputs: ForecastInputs, _ daytimeSleep: ObservedDaytimeSleep?) -> ForecastInputs {
        ForecastInputs(
            episodes: inputs.episodes, wakeTime: inputs.wakeTime, habitualWakeSecondsOfDay: inputs.habitualWakeSecondsOfDay,
            lastWorkoutEnd: inputs.lastWorkoutEnd, lastWorkoutIntensity: inputs.lastWorkoutIntensity,
            timezoneOffset: inputs.timezoneOffset, usesSteadyStateStart: inputs.usesSteadyStateStart, travel: inputs.travel,
            daytimeSleep: daytimeSleep
        )
    }

    static func observed(_ episodes: [(SleepEpisode, Date)], issuedAt: Date) -> ObservedDaytimeSleep {
        ObservedDaytimeSleep(
            issuedAt: issuedAt,
            episodes: episodes.map { ObservedSleepEpisode(start: $0.0.start, end: $0.0.end, availableAt: $0.1) }
        )
    }

    static func parts(_ inputs: ForecastInputs, at t: Date) -> (s: Double, c: Double, w: Double, e: Double, d: Double) {
        let s0 = TwoProcessModel.homeostaticAtWake(inputs: inputs, parameters: p)
        return TwoProcessModel.components(at: t, inputs: inputs, s0: s0, parameters: p)
    }

    static func resistance(_ inputs: ForecastInputs, at t: Date) -> Double {
        let s0 = TwoProcessModel.homeostaticAtWake(inputs: inputs, parameters: p)
        return TwoProcessModel.resistance(at: t, inputs: inputs, s0: s0, parameters: p)
    }

    static func sameBits(
        _ a: (s: Double, c: Double, w: Double, e: Double, d: Double), _ b: (s: Double, c: Double, w: Double, e: Double, d: Double)
    ) -> Bool {
        a.s.bitPattern == b.s.bitPattern && a.c.bitPattern == b.c.bitPattern && a.w.bitPattern == b.w.bitPattern
            && a.e.bitPattern == b.e.bitPattern && a.d.bitPattern == b.d.bitPattern
    }

    static func sameTimeline(_ a: [WeatherTransition], _ b: [WeatherTransition]) -> Bool {
        a.count == b.count && zip(a, b).allSatisfy { lhs, rhs in
            lhs.at.timeIntervalSince1970.bitPattern == rhs.at.timeIntervalSince1970.bitPattern && lhs.weather == rhs.weather
        }
    }

    /// Observations that must not count: in progress at issue time (already available, so only the completion guard excludes it),
    /// available only after it, ending at or before the main wake, zero-length, inverted, and an empty list.
    static func nonQualifying(issuedAt: Date) -> [ObservedDaytimeSleep] {
        let inProgress = SleepEpisode(start: issuedAt.addingTimeInterval(-20 * minute), end: issuedAt.addingTimeInterval(10 * minute))
        let early = SleepEpisode(start: issuedAt.addingTimeInterval(-60 * minute), end: issuedAt.addingTimeInterval(-30 * minute))
        let beforeWake = SleepEpisode(start: wake.addingTimeInterval(-2 * hour), end: wake)
        let zero = SleepEpisode(start: issuedAt.addingTimeInterval(-30 * minute), end: issuedAt.addingTimeInterval(-30 * minute))
        let inverted = SleepEpisode(start: issuedAt.addingTimeInterval(-10 * minute), end: issuedAt.addingTimeInterval(-40 * minute))
        return [
            ObservedDaytimeSleep(issuedAt: issuedAt, episodes: []),
            observed([(inProgress, issuedAt)], issuedAt: issuedAt),
            observed([(early, issuedAt.addingTimeInterval(1))], issuedAt: issuedAt),
            observed([(beforeWake, beforeWake.end)], issuedAt: issuedAt),
            observed([(zero, issuedAt), (inverted, issuedAt)], issuedAt: issuedAt),
        ]
    }

    // MARK: - P1 no-nap invariance

    @Test("P1: with no qualifying daytime sleep every component and R equal 3.6.0 bitwise (6 sleep lengths, 5-minute grid, 16 h)")
    func noNapInvariance() {
        var checks = 0
        for sleepHours in [5.0, 6.0, 7.0, 7.25, 8.0, 9.0] {
            let base = GoldenDay.inputs(lastNightHours: sleepHours)
            let issuedAt = Self.wake.addingTimeInterval(8 * Self.hour)
            let variants = Self.nonQualifying(issuedAt: issuedAt).map { Self.with(base, $0) }
            for minutes in stride(from: 0, through: 16 * 60, by: 5) {
                let t = Self.wake.addingTimeInterval(Double(minutes) * Self.minute)
                let reference = Self.parts(base, at: t)
                for variant in variants {
                    #expect(Self.sameBits(Self.parts(variant, at: t), reference))
                    #expect(Self.resistance(variant, at: t).bitPattern == Self.resistance(base, at: t).bitPattern)
                    checks += 1
                }
            }
            for variant in variants {
                #expect(Self.sameTimeline(GoldenDay.timeline(variant, fromHour: 5, toHour: 30), GoldenDay.timeline(base, fromHour: 5, toHour: 30)))
            }
        }
        #expect(checks == 6 * 193 * 5)
    }

    @Test("P1: the recorded-fingerprint routine gives the same hash with and without a non-qualifying observation")
    func fingerprintParity() {
        let scenarios: [ForecastInputs] = [
            GoldenDay.inputs(), GoldenDay.inputs(lastNightHours: 9), GoldenDay.inputs(wakeHour: 9, habitualWakeHour: 7),
            GoldenDay.inputs(nap: SleepEpisode(start: GoldenDay.at(day: -1, hour: 14), end: GoldenDay.at(day: -1, hour: 15))),
            GoldenDay.inputs(lastNightHours: 3, usesSteadyStateStart: true),
        ]
        for base in scenarios {
            let reference = ForecastVersionParityTests.fingerprint(base)
            for observation in Self.nonQualifying(issuedAt: GoldenDay.at(day: 0, hour: 15)) {
                let now = ForecastVersionParityTests.fingerprint(Self.with(base, observation))
                #expect(now.hash == reference.hash && now.transitions == reference.transitions)
            }
        }
    }

    @Test("Before the first known daytime sleep starts, S, W and R are the 3.6.0 values bitwise")
    func unchangedBeforeTheNap() {
        let base = GoldenDay.inputs()
        let napAware = Self.with(base, Self.observed([(Self.nap, Self.nap.end)], issuedAt: Self.nap.end))
        for minutes in stride(from: 0, through: 7 * 60, by: 5) {
            let t = Self.wake.addingTimeInterval(Double(minutes) * Self.minute)
            #expect(t <= Self.nap.start)
            #expect(Self.sameBits(Self.parts(napAware, at: t), Self.parts(base, at: t)))
        }
        #expect(Self.parts(napAware, at: Self.nap.start.addingTimeInterval(60)).s < Self.parts(base, at: Self.nap.start.addingTimeInterval(60)).s)
    }

    // MARK: - P2 issue-time availability, delayed import

    @Test("P2: a nap available only after the issue time leaves that forecast unchanged; once available it applies")
    func issueTimeAvailability() {
        let base = GoldenDay.inputs(lastNightHours: 7.25)
        let delayedAt = Self.nap.end.addingTimeInterval(15 * Self.minute)
        let target = Self.wake.addingTimeInterval(9 * Self.hour)
        for issue in [Self.nap.start.addingTimeInterval(-Self.hour), Self.nap.end.addingTimeInterval(5 * Self.minute)] {
            let withRecord = Self.with(base, Self.observed([(Self.nap, delayedAt)], issuedAt: issue))
            #expect(Self.resistance(withRecord, at: target).bitPattern == Self.resistance(base, at: target).bitPattern)
            #expect(DaytimeSleep.knownIntervals(inputs: withRecord).isEmpty)
            #expect(Self.sameTimeline(GoldenDay.timeline(withRecord), GoldenDay.timeline(base)))
        }
        let known = Self.with(base, Self.observed([(Self.nap, delayedAt)], issuedAt: delayedAt))
        #expect(Self.resistance(known, at: target) < Self.resistance(base, at: target))
    }

    @Test("Delayed import: recomputing an earlier issue time with today's full record set reproduces the earlier forecast")
    func delayedImportDoesNotRewriteEarlierForecast() {
        let base = GoldenDay.inputs()
        let issuedEarly = Self.nap.end.addingTimeInterval(10 * Self.minute)
        let importedLate = Self.nap.end.addingTimeInterval(3 * Self.hour)
        let atIssue = Self.with(base, nil)   // what the app knew at 14:40: nothing
        let recomputed = Self.with(base, Self.observed([(Self.nap, importedLate)], issuedAt: issuedEarly))
        for minutes in stride(from: 0, through: 10 * 60, by: 5) {
            let t = Self.wake.addingTimeInterval(Double(minutes) * Self.minute)
            #expect(Self.sameBits(Self.parts(recomputed, at: t), Self.parts(atIssue, at: t)))
        }
    }

    // MARK: - P3 duplicates, overlap, out-of-order updates

    @Test("P3: duplicate and overlapping records merge; order and repetition do not change the result (bitwise)")
    func duplicatesAndOverlap() {
        let base = GoldenDay.inputs(lastNightHours: 7.25)
        let shifted = SleepEpisode(start: Self.nap.start.addingTimeInterval(600), end: Self.nap.end.addingTimeInterval(600))
        let at = Self.wake.addingTimeInterval(10 * Self.hour)
        let x = Self.with(base, Self.observed([(Self.nap, Self.nap.end), (shifted, shifted.end)], issuedAt: at))
        let y = Self.with(base, Self.observed([(shifted, shifted.end), (Self.nap, Self.nap.end), (Self.nap, Self.nap.end)], issuedAt: at))
        #expect(Self.resistance(x, at: at).bitPattern == Self.resistance(y, at: at).bitPattern)
        let intervals = DaytimeSleep.knownIntervals(inputs: y)
        #expect(intervals.count == 1)
        #expect(intervals.first?.start == Self.nap.start && intervals.first?.end == shifted.end)
        // Touching intervals merge too; a gap keeps two.
        let touching = SleepEpisode(start: Self.nap.end, end: Self.nap.end.addingTimeInterval(600))
        #expect(DaytimeSleep.knownIntervals(inputs: Self.with(base, Self.observed([(touching, at), (Self.nap, at)], issuedAt: at))).count == 1)
        let later = SleepEpisode(start: Self.nap.end.addingTimeInterval(60), end: Self.nap.end.addingTimeInterval(600))
        #expect(DaytimeSleep.knownIntervals(inputs: Self.with(base, Self.observed([(later, at), (Self.nap, at)], issuedAt: at))).count == 2)
    }

    /// Two coexisting versions (for example copies from two sources with different IDs). A same-ID WHOOP revision replaces the row in
    /// `VitalsStore` (`ingest(sleep:)` upserts by sleep ID), so only cross-source copies reach the engine side by side.
    @Test("Out-of-order updates: a revised copy counts only from its availability; both versions then merge to the revised span")
    func outOfOrderUpdates() {
        let base = GoldenDay.inputs()
        let first = SleepEpisode(start: Self.nap.start, end: Self.nap.start.addingTimeInterval(20 * Self.minute))
        let revised = SleepEpisode(start: Self.nap.start, end: Self.nap.end)
        let firstAt = first.end.addingTimeInterval(5 * Self.minute)
        let revisedAt = Self.nap.end.addingTimeInterval(30 * Self.minute)
        let records: [(SleepEpisode, Date)] = [(revised, revisedAt), (first, firstAt)]
        let early = Self.with(base, Self.observed(records, issuedAt: Self.nap.end.addingTimeInterval(10 * Self.minute)))
        #expect(DaytimeSleep.knownIntervals(inputs: early).map { $0.end } == [first.end])
        let late = Self.with(base, Self.observed(records, issuedAt: revisedAt))
        let onlyRevised = Self.with(base, Self.observed([(revised, revisedAt)], issuedAt: revisedAt))
        let t = revisedAt.addingTimeInterval(Self.hour)
        #expect(Self.resistance(late, at: t).bitPattern == Self.resistance(onlyRevised, at: t).bitPattern)
    }

    // MARK: - P4 nap structure

    @Test("P4: 15/30/60/90-minute naps: S in [0, 1]; C, E, D unchanged; W restarts at W₀; R lower from 90 minutes after waking")
    func napStructure() {
        let base = GoldenDay.inputs(lastNightHours: 7.25)
        var checks = 0
        for napMinutes in [15.0, 30.0, 60.0, 90.0] {
            let event = SleepEpisode(start: Self.nap.start, end: Self.nap.start.addingTimeInterval(napMinutes * Self.minute))
            for afterMinutes in [0.0, 5.0, 30.0, 90.0, 180.0] {
                let t = event.end.addingTimeInterval(afterMinutes * Self.minute)
                let aware = Self.with(base, Self.observed([(event, event.end)], issuedAt: t))
                let original = Self.parts(base, at: t)
                let proposed = Self.parts(aware, at: t)
                #expect((0...1).contains(proposed.s))
                #expect(proposed.c.bitPattern == original.c.bitPattern && proposed.e.bitPattern == original.e.bitPattern)
                #expect(proposed.d.bitPattern == original.d.bitPattern)
                #expect(proposed.s < original.s, "the nap lowers sleep pressure")
                if afterMinutes == 0 { #expect(proposed.w == Self.p.w0) }
                if afterMinutes >= 90 { #expect(Self.resistance(aware, at: t) < Self.resistance(base, at: t)) }
                checks += 2
            }
        }
        #expect(checks == 40)
    }

    @Test("Inertia is transient: right after a short nap R can be higher than without it, and it decays with τ_W")
    func transientInertia() {
        let base = GoldenDay.inputs()
        let short = SleepEpisode(start: Self.nap.start, end: Self.nap.start.addingTimeInterval(15 * Self.minute))
        let aware = Self.with(base, Self.observed([(short, short.end)], issuedAt: short.end))
        #expect(Self.resistance(aware, at: short.end) > Self.resistance(base, at: short.end), "W₀ outweighs a 15-minute drop in S")
        let w30 = Self.parts(aware, at: short.end.addingTimeInterval(30 * Self.minute)).w
        #expect(isApproximatelyEqual(w30, Self.p.w0 * exp(-1), tolerance: 1e-12))
    }

    @Test("S is continuous across nap boundaries and follows the asleep decay inside the nap")
    func continuityAndDecay() {
        let base = GoldenDay.inputs()
        let aware = Self.with(base, Self.observed([(Self.nap, Self.nap.end)], issuedAt: Self.nap.end))
        let sStart = Self.parts(aware, at: Self.nap.start).s
        let inside = Self.parts(aware, at: Self.nap.start.addingTimeInterval(10 * Self.minute)).s
        #expect(isApproximatelyEqual(inside, sStart * exp(-(10.0 / 60) / Self.p.tauDecayHours), tolerance: 1e-12))
        let atEnd = Self.parts(aware, at: Self.nap.end).s
        #expect(isApproximatelyEqual(atEnd, sStart * exp(-0.5 / Self.p.tauDecayHours), tolerance: 1e-12))
        // One second after waking S has risen by (1 − S)/τ_r ≈ 1e-5 and keeps the awake law from the value at the end.
        let oneSecond = Self.parts(aware, at: Self.nap.end.addingTimeInterval(1)).s
        #expect(oneSecond > atEnd && oneSecond - atEnd < 2e-5)
        #expect(isApproximatelyEqual(oneSecond, 1 - (1 - atEnd) * exp(-1 / (Self.p.tauRiseHours * Self.hour)), tolerance: 1e-15))
        // During the nap no new inertia starts: W is the main-wake value.
        #expect(Self.parts(aware, at: Self.nap.start.addingTimeInterval(10 * Self.minute)).w
            == Self.parts(base, at: Self.nap.start.addingTimeInterval(10 * Self.minute)).w)
    }

    @Test("Two naps: S chains through both; during the second, the first nap's inertia keeps decaying")
    func twoNaps() {
        let base = GoldenDay.inputs()
        let first = SleepEpisode(start: GoldenDay.at(day: 0, hour: 11), end: GoldenDay.at(day: 0, hour: 11.25))
        let second = SleepEpisode(start: GoldenDay.at(day: 0, hour: 11.5), end: GoldenDay.at(day: 0, hour: 12))
        let issued = GoldenDay.at(day: 0, hour: 13)
        let both = Self.with(base, Self.observed([(second, second.end), (first, first.end)], issuedAt: issued))
        let segments = DaytimeSleep.segments(inputs: both, s0: TwoProcessModel.homeostaticAtWake(inputs: both, parameters: Self.p), parameters: Self.p)
        #expect(segments.count == 2 && segments[1].previousEnd == first.end)
        let during = second.start.addingTimeInterval(10 * Self.minute)
        #expect(isApproximatelyEqual(Self.parts(both, at: during).w, Self.p.w0 * exp(-(25.0 / 60) / Self.p.tauWHours), tolerance: 1e-12))
        let onlyFirst = Self.with(base, Self.observed([(first, first.end)], issuedAt: issued))
        #expect(Self.parts(both, at: issued).s < Self.parts(onlyFirst, at: issued).s)
    }

    // MARK: - Cross-midnight, shift work, timezone change, missing records

    @Test("Cross-midnight sleep after an afternoon wake (shift work) propagates continuously past local midnight")
    func crossMidnightShiftWork() {
        let base = GoldenDay.inputs(wakeHour: 15, habitualWakeHour: 15)
        let evening = SleepEpisode(start: GoldenDay.at(day: 0, hour: 23.5), end: GoldenDay.at(day: 0, hour: 24.75))
        let issued = GoldenDay.at(day: 0, hour: 25)
        let aware = Self.with(base, Self.observed([(evening, evening.end)], issuedAt: issued))
        let sStart = Self.parts(aware, at: evening.start).s
        #expect(Self.parts(aware, at: evening.start).s.bitPattern == Self.parts(base, at: evening.start).s.bitPattern)
        let afterMidnight = GoldenDay.at(day: 0, hour: 24.5)
        #expect(isApproximatelyEqual(Self.parts(aware, at: afterMidnight).s, sStart * exp(-1 / Self.p.tauDecayHours), tolerance: 1e-12))
        #expect(Self.resistance(aware, at: GoldenDay.at(day: 0, hour: 27)) < Self.resistance(base, at: GoldenDay.at(day: 0, hour: 27)))
    }

    @Test("Timezone change: a nap recorded at another offset counts by absolute time; S and W ignore offsets; travel moves C alone")
    func timezoneChange() throws {
        let settled = GoldenDay.inputs()
        let travel = CircadianTravel(start: GoldenDay.at(day: -1, hour: 7), initialLag: 6 * Self.hour, transitionDays: 6)
        let landed = ForecastInputs(
            episodes: settled.episodes, wakeTime: settled.wakeTime, habitualWakeSecondsOfDay: settled.habitualWakeSecondsOfDay,
            lastWorkoutEnd: nil, timezoneOffset: settled.timezoneOffset, usesSteadyStateStart: false, travel: travel
        )
        // The same nap recorded at the home offset (+8 h, like the main sleep) and at UTC-5 after travel, through the data-path rule.
        let main = Self.record("main", start: GoldenDay.at(day: -1, hour: 23), end: Self.wake, isNap: false)
        let napHome = Self.record("nap", start: Self.nap.start, end: Self.nap.end, isNap: true)
        let napAway = Self.record("nap", start: Self.nap.start, end: Self.nap.end, isNap: true, offsetHours: -5)
        let home = try #require(ObservedDaytimeSleep.observed(sleeps: [main, napHome], wakeTime: Self.wake, issuedAt: Self.nap.end))
        let observation = try #require(ObservedDaytimeSleep.observed(sleeps: [main, napAway], wakeTime: Self.wake, issuedAt: Self.nap.end))
        #expect(observation == home)
        #expect(observation == Self.observed([(Self.nap, Self.nap.end)], issuedAt: Self.nap.end))
        #expect(DaytimeSleep.knownIntervals(inputs: Self.with(landed, observation)).map { [$0.start, $0.end] } == [[Self.nap.start, Self.nap.end]])
        let t = Self.nap.end.addingTimeInterval(2 * Self.hour)
        let a = Self.parts(Self.with(settled, observation), at: t)
        let b = Self.parts(Self.with(landed, observation), at: t)
        #expect(a.s.bitPattern == b.s.bitPattern && a.w.bitPattern == b.w.bitPattern)
        #expect(a.c != b.c)
        #expect(b.c.bitPattern == Self.parts(landed, at: t).c.bitPattern)
    }

    @Test("A record that started before the main wake is clipped at the wake; one that ended at the wake is ignored")
    func clippedAtMainWake() {
        let base = GoldenDay.inputs()
        let straddling = SleepEpisode(start: Self.wake.addingTimeInterval(-10 * Self.minute), end: Self.wake.addingTimeInterval(20 * Self.minute))
        let aware = Self.with(base, Self.observed([(straddling, straddling.end)], issuedAt: GoldenDay.at(day: 0, hour: 9)))
        let intervals = DaytimeSleep.knownIntervals(inputs: aware)
        #expect(intervals.count == 1 && intervals.first?.start == Self.wake && intervals.first?.end == straddling.end)
        #expect(Self.parts(aware, at: Self.wake).s.bitPattern == Self.parts(base, at: Self.wake).s.bitPattern)
    }

    @Test("Timeline: identical to 3.6.0 until the clear window reaches the nap; R after the nap follows the new path")
    func timelineReactsAfterNapOnly() {
        let base = GoldenDay.inputs(lastNightHours: 6)
        let long = SleepEpisode(start: GoldenDay.at(day: 0, hour: 14), end: GoldenDay.at(day: 0, hour: 15.5))
        let aware = Self.with(base, Self.observed([(long, long.end)], issuedAt: long.end))
        // R is identical up to the nap start, but the clear rule reads R over [t, t + sunnyMinimumWindow], so timeline points within
        // that window before the nap can change (preregistration addendum, 23 October 2026).
        let cutoff = long.start.addingTimeInterval(-Self.p.sunnyMinimumWindow)
        let old = GoldenDay.timeline(base).filter { $0.at <= cutoff }
        let new = GoldenDay.timeline(aware).filter { $0.at <= cutoff }
        #expect(Self.sameTimeline(old, new))
        let s0 = TwoProcessModel.homeostaticAtWake(inputs: aware, parameters: Self.p)
        let t = long.end.addingTimeInterval(2 * Self.hour)
        let evaluator = TwoProcessModel.Evaluator(inputs: aware, s0: s0, parameters: Self.p)
        #expect(evaluator.resistance(at: t).bitPattern == Self.resistance(aware, at: t).bitPattern)
        #expect(evaluator.resistance(at: t) < Self.resistance(base, at: t))
    }

    // MARK: - Data path rule and encoding

    static func record(
        _ id: String, start: Date, end: Date, isNap: Bool, updatedAt: Date? = nil, offsetHours: Double = 8
    ) -> SleepRecord {
        SleepRecord(
            sleepID: SleepID(id), start: start, end: end, timezoneOffset: offsetHours * hour, isNap: isNap, scoreState: .scored,
            totalSleepTime: nil, remTime: nil, slowWaveTime: nil, awakeTime: nil, respiratoryRate: nil, sleepNeeded: nil,
            updatedAt: updatedAt ?? end
        )
    }

    @Test("Data path: naps that ended after the wake and by the issue time; non-nap, in-progress and pre-wake records excluded")
    func observedFromRecords() throws {
        let issued = GoldenDay.at(day: 0, hour: 16)
        let main = Self.record("main", start: GoldenDay.at(day: -1, hour: 23), end: Self.wake, isNap: false)
        let yesterdayNap = Self.record("y", start: GoldenDay.at(day: -1, hour: 14), end: GoldenDay.at(day: -1, hour: 15), isNap: true)
        // WHOOP-style: the server revision time (`updatedAt`) is shortly after the end, long before the store read at `issued`.
        let nap = Self.record("nap", start: Self.nap.start, end: Self.nap.end, isNap: true, updatedAt: Self.nap.end.addingTimeInterval(60))
        let laterMain = Self.record("shift", start: GoldenDay.at(day: 0, hour: 9), end: GoldenDay.at(day: 0, hour: 12), isNap: false)
        let inProgress = Self.record("open", start: GoldenDay.at(day: 0, hour: 15.75), end: GoldenDay.at(day: 0, hour: 16.5), isNap: true)
        let revisedLater = Self.record(
            "rev", start: GoldenDay.at(day: 0, hour: 15), end: GoldenDay.at(day: 0, hour: 15.25), isNap: true,
            updatedAt: GoldenDay.at(day: 0, hour: 17)
        )
        let observed = try #require(ObservedDaytimeSleep.observed(
            sleeps: [revisedLater, inProgress, laterMain, nap, yesterdayNap, main], wakeTime: Self.wake, issuedAt: issued
        ))
        #expect(observed.issuedAt == issued)
        #expect(observed.episodes == [
            ObservedSleepEpisode(start: Self.nap.start, end: Self.nap.end, availableAt: issued),
            ObservedSleepEpisode(start: revisedLater.start, end: revisedLater.end, availableAt: issued),
        ])
        #expect(ObservedDaytimeSleep.observed(sleeps: [main, yesterdayNap, laterMain], wakeTime: Self.wake, issuedAt: issued) == nil)
        #expect(ObservedDaytimeSleep.observed(sleeps: [], wakeTime: Self.wake, issuedAt: issued) == nil)
        // Store order does not matter.
        #expect(ObservedDaytimeSleep.observed(sleeps: [main, nap, revisedLater], wakeTime: Self.wake, issuedAt: issued)
            == ObservedDaytimeSleep.observed(sleeps: [revisedLater, nap, main], wakeTime: Self.wake, issuedAt: issued))
    }

    @Test("Data path: WHOOP and Apple copies of one nap merge into a single interval in the engine")
    func duplicateSourcesMerge() throws {
        let issued = GoldenDay.at(day: 0, hour: 16)
        let whoop = Self.record("w", start: Self.nap.start, end: Self.nap.end, isNap: true)
        let apple = Self.record("a", start: Self.nap.start.addingTimeInterval(120), end: Self.nap.end.addingTimeInterval(240), isNap: true)
        let observed = try #require(ObservedDaytimeSleep.observed(sleeps: [whoop, apple], wakeTime: Self.wake, issuedAt: issued))
        let intervals = DaytimeSleep.knownIntervals(inputs: Self.with(GoldenDay.inputs(), observed))
        #expect(intervals.count == 1 && intervals.first?.end == apple.end)
    }

    // MARK: - Forecast labels: daytime sleep cut at the reference time

    @Test("Labels: a nap that ended after the reference time does not reach the weather class there through the clear window")
    func labelCutAtReferenceTime() throws {
        // Last night 5 h, wake 07:00; a reading segment ends 08:15, a nap 08:30–10:00 follows, the segment is rated at 10:05.
        let base = GoldenDay.inputs(lastNightHours: 5)
        let reference = GoldenDay.at(day: 0, hour: 8.25)
        let lateNap = SleepEpisode(start: GoldenDay.at(day: 0, hour: 8.5), end: GoldenDay.at(day: 0, hour: 10))
        let ratedAt = GoldenDay.at(day: 0, hour: 10) + 5 * Self.minute
        let atRating = Self.with(base, Self.observed([(lateNap, ratedAt)], issuedAt: ratedAt))
        let leaked = ForecastLabel.sessionRating(3, referenceTime: reference, inputs: atRating)
        let plain = ForecastLabel.sessionRating(3, referenceTime: reference, inputs: base)
        let leakedOrdinal = try #require(ForecastCalibrator.weatherOrdinal(label: leaked, parameters: Self.p))
        let plainOrdinal = try #require(ForecastCalibrator.weatherOrdinal(label: plain, parameters: Self.p))
        #expect(leakedOrdinal != plainOrdinal, "premise: without the cut the later nap changes the class at the reference time")
        let cut = atRating.daytimeSleepEnded(by: reference)
        #expect(cut == base && cut.daytimeSleep == nil, "nothing left: the 3.6.0 inputs and bytes")
        #expect(ForecastCalibrator.weatherOrdinal(label: ForecastLabel.sessionRating(3, referenceTime: reference, inputs: cut), parameters: Self.p)
            == plainOrdinal)
    }

    @Test("Labels: a nap that ended by the reference time is kept with the store-read issue and availability times")
    func labelKeepsEarlierNap() throws {
        let base = GoldenDay.inputs()
        let issued = GoldenDay.at(day: 0, hour: 16)
        let later = SleepEpisode(start: GoldenDay.at(day: 0, hour: 15), end: GoldenDay.at(day: 0, hour: 15.5))
        let inProgressAtReference = SleepEpisode(start: GoldenDay.at(day: 0, hour: 14.25), end: GoldenDay.at(day: 0, hour: 14.75))
        let atRating = Self.with(base, Self.observed([(Self.nap, issued), (later, issued), (inProgressAtReference, issued)], issuedAt: issued))
        let reference = Self.nap.end.addingTimeInterval(5 * Self.minute)
        let cut = try #require(atRating.daytimeSleepEnded(by: reference).daytimeSleep)
        #expect(cut == Self.observed([(Self.nap, issued)], issuedAt: issued))
        // Reference time at or after every end (a check-in, reference = rating time): unchanged.
        #expect(atRating.daytimeSleepEnded(by: issued) == atRating)
        #expect(base.daytimeSleepEnded(by: reference) == base)
    }

    @Test("Encoding is additive: nil is not encoded (old bytes), old JSON decodes nil, a present value round-trips")
    func additiveEncoding() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let plain = GoldenDay.inputs()
        let data = try encoder.encode(plain)
        #expect(!(String(decoding: data, as: UTF8.self).contains("daytimeSleep")))
        let decoded = try JSONDecoder().decode(ForecastInputs.self, from: data)
        #expect(decoded == plain && decoded.daytimeSleep == nil)
        let aware = Self.with(plain, Self.observed([(Self.nap, Self.nap.end)], issuedAt: Self.nap.end))
        #expect(try JSONDecoder().decode(ForecastInputs.self, from: encoder.encode(aware)) == aware)
        let label = ForecastLabel(outcome: .energy, referenceTime: Self.nap.end, rating: 3, inputs: aware)
        #expect(try JSONDecoder().decode(ForecastLabel.self, from: encoder.encode(label)) == label)
    }
}
