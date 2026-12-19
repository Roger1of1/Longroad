import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

/// The first day's probe (UI plan lane 3; `AppleNightHistory`): the engine's gate and band rules counted on the Apple Watch's
/// nights, read only. Nights are one a day from hour 23 + 24k (UTC), eight hours long.
@Suite("Apple night history (the first day's probe)")
struct AppleNightHistoryTests {

    private static func h(_ hours: Double) -> Date { Date(timeIntervalSince1970: hours * 3600) }

    /// Night `k`: a sleep RHR (scored when synced), RMSSD and SDNN as given, on `product`.
    static func night(
        _ k: Int, sleepRHR: Double? = 52, rmssd: Double? = 48, sdnn: Double? = nil, product: String? = "Watch7,1",
        synced: Bool = true
    ) -> AppleNightRecord {
        let start = 23 + 24 * Double(k)
        let anchor = SleepSessionBuilder.anchorDay(start: h(start), offset: 0)
        let main = SleepSession(
            start: h(start), end: h(start + 8), timezoneOffset: 0, asleepTime: 7.5 * 3600,
            remTime: 5400, deepTime: 3600, awakeTime: 1800, anchorDay: anchor
        )
        // A little variation, so the band's SD is not zero.
        let wave = sin(Double(k) * 1.3)
        return AppleNightRecord(
            cycleID: AppleNightRecord.cycleID(anchorDay: anchor), main: main, naps: [],
            sleepRHR: sleepRHR.map { $0 + 2 * wave }, heartBucketCount: 90,
            hrvRMSSD: rmssd.map { $0 * exp(0.1 * wave) }, rmssdSampleCount: rmssd == nil ? 0 : 20,
            hrvSDNN: sdnn.map { $0 * exp(0.1 * wave) }, sdnnSampleCount: sdnn == nil ? 0 : 4,
            respiratoryRate: 14.5, wristTemperatureCelsius: 34.2, spo2Percentage: 96, watchProductType: product,
            isSyncedAfterWake: synced, fetchedAt: h(start + 9)
        )
    }

    static func nights(_ range: Range<Int>) -> [AppleNightRecord] { range.map { night($0) } }

    @Test("No nights: the empty summary")
    func empty() {
        #expect(AppleNightHistory.summary(of: []) == .empty)
    }

    @Test("The gate counts the scored nights before the latest one: 28 nights give 27, 29 give 28 (the band's threshold)")
    func gateBoundary() {
        let twentySeven = AppleNightHistory.summary(of: Self.nights(0..<27))
        #expect(twentySeven.scoredNightsBeforeLatest == 26)
        #expect(!twentySeven.bandExpectedOnLatestDay)
        let twentyEight = AppleNightHistory.summary(of: Self.nights(0..<28))
        #expect(twentyEight.nightsFound == 28)
        #expect(twentyEight.scoredNightsBeforeLatest == 27)
        #expect(twentyEight.latestNightScored)
        #expect(!twentyEight.bandExpectedOnLatestDay)
        let twentyNine = AppleNightHistory.summary(of: Self.nights(0..<29))
        #expect(twentyNine.scoredNightsBeforeLatest == 28)
        #expect(twentyNine.bandExpectedOnLatestDay)
        #expect(twentyNine.latestNightEnd == Self.h(23 + 24 * 28 + 8))
    }

    @Test("Order does not matter: the nights are sorted by their start")
    func unordered() {
        let ordered = Self.nights(0..<40)
        #expect(AppleNightHistory.summary(of: ordered.reversed()) == AppleNightHistory.summary(of: ordered))
    }

    @Test("A night without a sleep RHR is not scored and not counted; a night not yet synced neither")
    func unscoredNights() {
        var nights = Self.nights(0..<20)
        nights[5] = Self.night(5, sleepRHR: nil)
        nights[9] = Self.night(9, synced: false)
        let summary = AppleNightHistory.summary(of: nights)
        #expect(summary.nightsFound == 20)
        #expect(summary.scoredNightsBeforeLatest == 17)
        #expect(summary.latestNightScored)
    }

    @Test("Nights without HRV count for the gate but not for the band: 29 nights, 20 without rMSSD or SDNN, no band")
    func nightsWithoutHRV() {
        let nights = (0..<29).map { k in Self.night(k, rmssd: k < 20 ? nil : 48) }
        let summary = AppleNightHistory.summary(of: nights)
        #expect(summary.scoredNightsBeforeLatest == 28)
        #expect(!summary.bandExpectedOnLatestDay)
    }

    @Test("A watch that writes only SDNN: its nights carry the slope's HRV, so the band is expected")
    func sdnnOnlyWatch() {
        let nights = (0..<29).map { k in Self.night(k, rmssd: nil, sdnn: 60, product: "Watch6,1") }
        #expect(AppleNightHistory.summary(of: nights).bandExpectedOnLatestDay)
    }

    @Test("The latest night unscored: no band that day (the tier of an unscored day is nil)")
    func latestUnscored() {
        var nights = Self.nights(0..<40)
        nights[39] = Self.night(39, sleepRHR: nil)
        let summary = AppleNightHistory.summary(of: nights)
        #expect(!summary.latestNightScored)
        #expect(summary.scoredNightsBeforeLatest == 39)
        #expect(!summary.bandExpectedOnLatestDay)
        nights[39] = Self.night(39, synced: false)
        #expect(!AppleNightHistory.summary(of: nights).bandExpectedOnLatestDay)
    }

    @Test("More than 60 days without a scored night set the gate back to 0 (the cold-start reset); 60 do not")
    func coldStartReset() {
        // Nights 0..<30, then 61 days without one (30...90), then nights 91 and 92.
        let reset = AppleNightHistory.summary(of: Self.nights(0..<30) + Self.nights(91..<93))
        #expect(reset.scoredNightsBeforeLatest == 1)
        #expect(!reset.bandExpectedOnLatestDay)
        // 60 days without one (30...89): the 30 nights still count.
        let kept = AppleNightHistory.summary(of: Self.nights(0..<30) + Self.nights(90..<92))
        #expect(kept.scoredNightsBeforeLatest == 31)
        // Unscored nights in the gap are days without a scored night too.
        let unscored = (30..<91).map { Self.night($0, sleepRHR: nil) }
        #expect(AppleNightHistory.summary(of: Self.nights(0..<30) + unscored + Self.nights(91..<93)).scoredNightsBeforeLatest == 1)
    }

    @Test("A watch change in the window starts the band again: the nights before it and its calibrating nights do not count")
    func watchChange() {
        let nights = (0..<45).map { k in Self.night(k, product: k < 35 ? "Watch7,1" : "Watch7,5") }
        let summary = AppleNightHistory.summary(of: nights)
        #expect(!summary.bandExpectedOnLatestDay)
        #expect(summary.scoredNightsBeforeLatest == 44)
        // Long enough after the change (14 valid nights after its four calibrating ones), the band is back.
        let later = (0..<60).map { k in Self.night(k, product: k < 35 ? "Watch7,1" : "Watch7,5") }
        #expect(AppleNightHistory.summary(of: later).bandExpectedOnLatestDay)
    }

    @Test("Too few nights in the last week: no band (5 valid nights in the 7 days before day 56)")
    func rollingWindow() {
        // Day 49 is the latest; its week is days 43...49. Four of them without HRV leave 3 valid: no band before day 56.
        let sparse = (0..<50).map { k in Self.night(k, rmssd: (43...46).contains(k) ? nil : 48) }
        #expect(!AppleNightHistory.summary(of: sparse).bandExpectedOnLatestDay)
        // Two without HRV leave 5: the band.
        let enough = (0..<50).map { k in Self.night(k, rmssd: (43...44).contains(k) ? nil : 48) }
        #expect(AppleNightHistory.summary(of: enough).bandExpectedOnLatestDay)
        // From day 56, 3 valid nights in the week are enough.
        let late = (0..<60).map { k in Self.night(k, rmssd: (53...56).contains(k) ? nil : 48) }
        #expect(AppleNightHistory.summary(of: late).bandExpectedOnLatestDay)
    }

    /// 18:00 UTC on day `day`: a night starting now and tonight's both have `day` as their anchor day.
    static func evening(_ day: Int) -> Date { h(24 * Double(day) + 18) }

    @Test("Tonight (lead's review A): judged for the day of tonight's night, assuming it is worn, scored and carries HRV")
    func tonight() {
        let nights = Self.nights(0..<40)
        // Right after the latest night: the gate counts all 40, the band holds.
        let next = AppleNightHistory.summary(of: nights, now: Self.evening(40))
        #expect(next.scoredNightsBeforeTonight == 40)
        #expect(next.bandExpectedAfterTonight)
        // One missed night: still 40 before tonight's day, and enough nights in its week.
        let oneMissed = AppleNightHistory.summary(of: nights, now: Self.evening(41))
        #expect(oneMissed.scoredNightsBeforeTonight == 40)
        #expect(oneMissed.bandExpectedAfterTonight)
        // Three missed nights before day 56: four valid nights in tonight's week (5 needed): no band.
        let threeMissed = AppleNightHistory.summary(of: Self.nights(0..<45), now: Self.evening(48))
        #expect(threeMissed.scoredNightsBeforeTonight == 45)
        #expect(!threeMissed.bandExpectedAfterTonight)
        // More than 60 days without a night: the gate starts again.
        let gap = AppleNightHistory.summary(of: nights, now: Self.evening(102))
        #expect(gap.scoredNightsBeforeTonight == 0)
        #expect(!gap.bandExpectedAfterTonight)
        // The latest day's answers are unchanged by `now`.
        #expect(gap.bandExpectedOnLatestDay == AppleNightHistory.summary(of: nights).bandExpectedOnLatestDay)
    }

    @Test("Tonight's day is the later of a night starting now and today's date; the band needs both")
    func tonightCandidates() {
        // 09:00 on day 48 (three nights missed): a night starting now would anchor on day 47, tonight's on day 48.
        let morning = AppleNightHistory.summary(of: Self.nights(0..<45), now: Self.h(24 * 48 + 9))
        #expect(!morning.bandExpectedAfterTonight)
        #expect(morning.scoredNightsBeforeTonight == 45)
    }

    @Test("Day numbers: days since 1970-01-01, across a leap day")
    func dayNumbers() {
        #expect(AppleNightHistory.dayNumber("1970-01-01") == 0)
        #expect(AppleNightHistory.dayNumber("1970-01-02") == 1)
        #expect(AppleNightHistory.dayNumber("1969-12-31") == -1)
        let before = AppleNightHistory.dayNumber("2024-02-28")
        #expect(AppleNightHistory.dayNumber("2024-02-29").map { $0 - (before ?? 0) } == 1)
        #expect(AppleNightHistory.dayNumber("2024-03-01").map { $0 - (before ?? 0) } == 2)
        #expect(AppleNightHistory.dayNumber("2026-11-21") == 20_778)
        #expect(AppleNightHistory.dayNumber("not-a-day") == nil)
    }
}

/// The probe against the real engine (UI plan lane 3): the same nights assembled, built into rows and replayed as production does
/// (`AppleNightAssembler`, `FeatureRowBuilder` with the detected watch changes, `EngineRunner.replay`); the probe must agree with
/// the engine on the gate's count before the latest night's day and on whether a band is drawn that day. Never more than the
/// engine: a band the probe promises is a band the engine draws.
@Suite("Apple night history against the engine")
struct AppleNightHistoryParityTests {

    static let profile = UserProfile(
        sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil, nightSource: .appleWatch,
        appleLoad: EngineParameters.Covariates.appleLoadProduction
    )
    static let seed: UInt64 = 20_261_124
    /// The Monte Carlo budget only sets the CUSUM thresholds; small to keep the test quick.
    static let simulations = 200

    /// What the engine says on the latest night's day: the gate's scored nights before it, and whether a band is drawn (a band
    /// position and a scored day).
    static func engine(_ nights: [AppleNightRecord]) -> (gate: Int, band: Bool) {
        let assembled = AppleNightAssembler.assemble(nights)
        let rows = FeatureRowBuilder.rows(
            cycles: assembled.cycles, sleeps: assembled.sleeps, recoveries: assembled.recoveries, appleDailies: [:], labels: [:],
            hardwareChanges: assembled.deviceChanges
        )
        let before = EngineRunner.replay(
            rows: Array(rows.dropLast()), profile: profile, seed: seed, calibrationSimulations: simulations
        )
        let gate = before.snapshot.filters[EngineParameters.Runner.gateFeatureKey]?.scoredNightCount ?? 0
        let full = EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations)
        let last = full.outputs.last
        let band = last.map { $0.band != .unavailable } == true && rows.last?.isScored == true
        return (gate, band)
    }

    static func check(_ nights: [AppleNightRecord], _ comment: Comment) {
        let summary = AppleNightHistory.summary(of: nights)
        let engine = engine(nights)
        #expect(summary.scoredNightsBeforeLatest == engine.gate, comment)
        #expect(summary.bandExpectedOnLatestDay == engine.band, comment)
    }

    @Test("27, 28 and 29 nights: the gate's boundary")
    func gateBoundary() {
        for count in [27, 28, 29, 30] {
            Self.check(AppleNightHistoryTests.nights(0..<count), "\(count) nights")
        }
    }

    @Test("61 and 60 days without a scored night")
    func coldStartReset() {
        Self.check(AppleNightHistoryTests.nights(0..<30) + AppleNightHistoryTests.nights(91..<93), "a 61-day gap")
        Self.check(AppleNightHistoryTests.nights(0..<30) + AppleNightHistoryTests.nights(90..<92), "a 60-day gap")
        Self.check(AppleNightHistoryTests.nights(0..<40) + AppleNightHistoryTests.nights(102..<135), "a 61-day gap, then 33 nights")
    }

    @Test("Nights without HRV; a watch that writes only SDNN")
    func withoutHRV() {
        Self.check((0..<29).map { AppleNightHistoryTests.night($0, rmssd: $0 < 20 ? nil : 48) }, "20 of 29 without HRV")
        Self.check((0..<40).map { AppleNightHistoryTests.night($0, rmssd: $0 < 20 ? nil : 48) }, "20 of 40 without HRV")
        Self.check((0..<29).map { AppleNightHistoryTests.night($0, rmssd: nil, sdnn: 60, product: "Watch6,1") }, "SDNN only")
    }

    @Test("The latest night unscored")
    func latestUnscored() {
        var nights = AppleNightHistoryTests.nights(0..<40)
        nights[39] = AppleNightHistoryTests.night(39, sleepRHR: nil)
        Self.check(nights, "the latest without a sleep RHR")
        nights[39] = AppleNightHistoryTests.night(39, synced: false)
        Self.check(nights, "the latest not yet synced")
    }

    /// Tonight's answers against the engine with tonight's assumed night appended.
    static func checkTonight(_ nights: [AppleNightRecord], day: Int, _ comment: Comment) {
        let summary = AppleNightHistory.summary(of: nights, now: AppleNightHistoryTests.evening(day))
        guard let latest = nights.last else {
            Issue.record("no nights")
            return
        }
        let engine = engine(nights + [AppleNightHistory.tonight(day: day, like: latest, offset: 0)])
        #expect(summary.scoredNightsBeforeTonight == engine.gate, comment)
        #expect(summary.bandExpectedAfterTonight == engine.band, comment)
    }

    @Test("Tonight: right after, one missed night, three missed before day 56, a gap over 60 days")
    func tonight() {
        Self.checkTonight(AppleNightHistoryTests.nights(0..<40), day: 40, "right after")
        Self.checkTonight(AppleNightHistoryTests.nights(0..<40), day: 41, "one missed night")
        Self.checkTonight(AppleNightHistoryTests.nights(0..<45), day: 48, "three missed nights before day 56")
        Self.checkTonight(AppleNightHistoryTests.nights(0..<40), day: 102, "a gap over 60 days")
        Self.checkTonight(AppleNightHistoryTests.nights(0..<27), day: 28, "27 nights, then tonight's")
        Self.checkTonight(AppleNightHistoryTests.nights(0..<28), day: 29, "28 nights, one missed, then tonight's")
    }

    @Test("The last week and a watch change")
    func weekAndWatch() {
        Self.check((0..<50).map { AppleNightHistoryTests.night($0, rmssd: (43...46).contains($0) ? nil : 48) }, "3 valid in the week")
        Self.check((0..<50).map { AppleNightHistoryTests.night($0, rmssd: (43...44).contains($0) ? nil : 48) }, "5 valid in the week")
        Self.check((0..<45).map { AppleNightHistoryTests.night($0, product: $0 < 35 ? "Watch7,1" : "Watch7,5") }, "a watch change")
        Self.check((0..<60).map { AppleNightHistoryTests.night($0, product: $0 < 35 ? "Watch7,1" : "Watch7,5") }, "25 nights after it")
    }
}
