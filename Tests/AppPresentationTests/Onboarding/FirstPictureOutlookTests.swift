import Foundation
import Ingestion
import Testing
@testable import AppPresentation

/// The first day's words come from one model (UI plan lane 3): the onboarding's last page, Home's first-run page and its line.
/// Pure: also built and run on Linux.
@Suite("FirstPictureOutlook: what the first day holds")
struct FirstPictureOutlookTests {

    static let now = Date(timeIntervalSince1970: 1_800_000_000)

    static func inputs(
        found: Int = 64, before: Int, latestScored: Bool = true, endedHoursAgo: Double? = 3, band: Bool = false
    ) -> FirstPictureOutlook.Inputs {
        FirstPictureOutlook.Inputs(
            nightsFound: found, scoredNightsBeforeLatest: before, latestNightScored: latestScored,
            latestNightEnd: endedHoursAgo.map { now.addingTimeInterval(-$0 * 3600) }, bandExpected: band
        )
    }

    static func make(_ inputs: FirstPictureOutlook.Inputs?, reading: FirstPictureOutlook.ReadingInput = .done) -> FirstPictureOutlook {
        FirstPictureOutlook.make(inputs, reading: reading, now: now, needed: 28)
    }

    @Test("No answer yet: checking; no scored night: no history")
    func checkingAndNone() {
        #expect(Self.make(nil) == .checking)
        #expect(Self.make(.init(nightsFound: 0, scoredNightsBeforeLatest: 0, latestNightScored: false, latestNightEnd: nil, bandExpected: false)) == .noHistory)
        // Nights, none scored (no sleep RHR): nothing to draw from, today's page.
        #expect(Self.make(Self.inputs(found: 3, before: 0, latestScored: false)) == .noHistory)
    }

    @Test("19 nights so far gives 10 more: the band is first drawn the morning after the night that makes 28 before it")
    func nightsToGo() {
        let outlook = Self.make(Self.inputs(before: 18))
        #expect(outlook.history?.scoredNights == 19)
        #expect(outlook.history?.second == .nightsToGo(10))
        // The latest not scored: 18 before it, 18 so far, 11 more (tonight's night is the first of them).
        #expect(Self.make(Self.inputs(before: 18, latestScored: false)).history?.second == .nightsToGo(11))
        #expect(Self.make(Self.inputs(before: 18, latestScored: false)).history?.scoredNights == 18)
    }

    @Test("The boundary: 26 before and the latest gives 2 more, 27 before gives 1, never 0")
    func boundary() {
        #expect(Self.make(Self.inputs(before: 26)).history?.second == .nightsToGo(2))
        #expect(Self.make(Self.inputs(before: 27)).history?.second == .nightsToGo(1))
        #expect(Self.make(Self.inputs(before: 27, latestScored: false)).history?.second == .nightsToGo(2))
        #expect(Self.make(Self.inputs(before: 1)).history?.second == .nightsToGo(27))
    }

    @Test("The band expected: own normal from today; the gate open without it: no count is promised")
    func ownNormalAndWhenEnough() {
        #expect(Self.make(Self.inputs(before: 63, band: true)).history?.second == .ownNormal)
        #expect(Self.make(Self.inputs(before: 28)).history?.second == .whenEnough)
        #expect(Self.make(Self.inputs(before: 40, latestScored: false)).history?.second == .whenEnough)
    }

    @Test("Last night on record within 20 hours; older, the first picture waits for tonight")
    func lastNight() {
        #expect(Self.make(Self.inputs(before: 30, endedHoursAgo: 3)).history?.hasLastNight == true)
        #expect(Self.make(Self.inputs(before: 30, endedHoursAgo: 20)).history?.hasLastNight == true)
        #expect(Self.make(Self.inputs(before: 30, endedHoursAgo: 20.1)).history?.hasLastNight == false)
        #expect(Self.make(Self.inputs(before: 30, endedHoursAgo: 72)).picturesToday == false)
        #expect(Self.make(Self.inputs(before: 30, endedHoursAgo: 3)).picturesToday)
    }

    @Test("Last night: scored is today; inside the window but unscored is incomplete (not today); outside it, none")
    func lastNightStates() {
        #expect(Self.make(Self.inputs(before: 30, endedHoursAgo: 3)).history?.lastNight == .scored)
        #expect(Self.make(Self.inputs(before: 30, latestScored: false, endedHoursAgo: 3)).history?.lastNight == .incomplete)
        #expect(Self.make(Self.inputs(before: 30, latestScored: false, endedHoursAgo: 3)).picturesToday == false)
        #expect(Self.make(Self.inputs(before: 30, endedHoursAgo: 30)).history?.lastNight == FirstPictureOutlook.LastNight.none)
        #expect(Self.make(Self.inputs(before: 30, endedHoursAgo: 3)).firstPictureDay == .today)
        #expect(Self.make(Self.inputs(before: 30, latestScored: false, endedHoursAgo: 3)).firstPictureDay == .tomorrow)
        #expect(Self.make(nil).firstPictureDay == nil)
    }

    @Test("Without last night the second stop is judged for tonight's day: the band only when expected after tonight; the count from tonight")
    func judgedForTonight() {
        // The latest day's band does not carry over to a first picture days later (lead's review A).
        let staleBand = FirstPictureOutlook.Inputs(
            nightsFound: 40, scoredNightsBeforeLatest: 39, latestNightScored: true, latestNightEnd: Self.now.addingTimeInterval(-72 * 3600),
            bandExpected: true, scoredNightsBeforeTonight: 40, bandExpectedAfterTonight: false
        )
        #expect(Self.make(staleBand).history?.second == .whenEnough)
        let staleStillBand = FirstPictureOutlook.Inputs(
            nightsFound: 40, scoredNightsBeforeLatest: 39, latestNightScored: true, latestNightEnd: Self.now.addingTimeInterval(-72 * 3600),
            bandExpected: true, scoredNightsBeforeTonight: 40, bandExpectedAfterTonight: true
        )
        #expect(Self.make(staleStillBand).history?.second == .ownNormal)
        // 19 scored nights, no reset: tonight's gate counts 19; 10 more nights counting tonight.
        let nineteen = FirstPictureOutlook.Inputs(
            nightsFound: 21, scoredNightsBeforeLatest: 18, latestNightScored: true, latestNightEnd: Self.now.addingTimeInterval(-72 * 3600),
            bandExpected: false, scoredNightsBeforeTonight: 19, bandExpectedAfterTonight: false
        )
        #expect(Self.make(nineteen).history?.second == .nightsToGo(10))
        // A gap over 60 days set the gate back: the count starts again from tonight.
        let reset = FirstPictureOutlook.Inputs(
            nightsFound: 21, scoredNightsBeforeLatest: 18, latestNightScored: true, latestNightEnd: Self.now.addingTimeInterval(-62 * 86_400),
            bandExpected: false, scoredNightsBeforeTonight: 0, bandExpectedAfterTonight: false
        )
        #expect(Self.make(reset).history?.second == .nightsToGo(29))
    }

    @Test("The reading: not started is at 0, the fill is clamped, read is done")
    func reading() {
        #expect(Self.make(Self.inputs(before: 30), reading: .notStarted).history?.reading == .inProgress(fill: 0))
        #expect(Self.make(Self.inputs(before: 30), reading: .inProgress(fill: 1.4)).history?.reading == .inProgress(fill: 1))
        #expect(Self.make(Self.inputs(before: 30), reading: .inProgress(fill: 0.45)).history?.reading == .inProgress(fill: 0.45))
        #expect(Self.make(Self.inputs(before: 30), reading: .done).history?.reading == .done)
    }

    @Test("From the backfill's progress and the probe's summary")
    func fromIngestion() {
        let window = Self.now.addingTimeInterval(-90 * 86_400)..<Self.now
        var progress = BackfillProgress(window: window, startedAt: Self.now)
        #expect(FirstPictureOutlook.ReadingInput(progress: nil) == .notStarted)
        #expect(FirstPictureOutlook.ReadingInput(progress: progress) == .inProgress(fill: 0))
        progress.phase = .health
        #expect(FirstPictureOutlook.ReadingInput(progress: progress) == .inProgress(fill: BackfillFill.nightHistoryEnd))
        progress.recoveries.records = 30
        progress.recoveries.scored = 19
        for phase in [BackfillProgress.Phase.replay, .completed, .notNeeded] {
            progress.phase = phase
            #expect(FirstPictureOutlook.ReadingInput(progress: progress) == .done)
        }
        let summary = NightHistorySummary(
            nightsFound: 30, scoredNightsBeforeLatest: 18, latestNightScored: true,
            latestNightEnd: Self.now.addingTimeInterval(-3600), bandExpectedOnLatestDay: false
        )
        let outlook = FirstPictureOutlook.make(summary: summary, progress: progress, now: Self.now)
        #expect(outlook == .history(.init(scoredNights: 19, reading: .done, second: .nightsToGo(10), lastNight: .scored)))
        #expect(FirstPictureOutlook.make(summary: nil, progress: progress, now: Self.now) == .checking)
        #expect(FirstPictureOutlook.make(summary: .empty, progress: nil, now: Self.now) == .noHistory)
    }

    @Test("Health allowed late: nights beside a finished read that had found none are not read yet, so the picture is on its way, not due today")
    func allowedLate() {
        var progress = BackfillProgress(window: Self.now.addingTimeInterval(-90 * 86_400)..<Self.now, startedAt: Self.now)
        progress.phase = .completed
        #expect(FirstPictureOutlook.ReadingInput(progress: progress) == .notStarted)
        let summary = NightHistorySummary(
            nightsFound: 30, scoredNightsBeforeLatest: 18, latestNightScored: true,
            latestNightEnd: Self.now.addingTimeInterval(-3600), bandExpectedOnLatestDay: false
        )
        let outlook = FirstPictureOutlook.make(summary: summary, progress: progress, now: Self.now)
        #expect(outlook.history?.reading == .inProgress(fill: 0))
        #expect(!outlook.isSettled)
        // Sleep allowed without the heart rate that scores a night: 30 nights, none of which counts.
        progress.recoveries.records = 30
        progress.recoveries.scored = 0
        #expect(FirstPictureOutlook.ReadingInput(progress: progress) == .notStarted)
        // A history that came with a backup was never read here, and is not missing anything.
        progress.phase = .notNeeded
        #expect(FirstPictureOutlook.ReadingInput(progress: progress) == .done)
    }

    @Test("Settled is what no longer changes by itself: not checking, not a reading on its way, and not a person without nights, who may be allowing Health just now")
    func settled() {
        #expect(!FirstPictureOutlook.checking.isSettled)
        #expect(!FirstPictureOutlook.noHistory.isSettled)
        #expect(Self.make(Self.inputs(before: 30)).isSettled)
        #expect(!Self.make(Self.inputs(before: 30), reading: .inProgress(fill: 0.5)).isSettled)
        #expect(Self.make(Self.inputs(before: 30, endedHoursAgo: 72), reading: .inProgress(fill: 0.5)).isSettled, "tomorrow, however far it is")
    }
}
