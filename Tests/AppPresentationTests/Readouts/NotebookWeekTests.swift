import AppCore
import Foundation
import Insights
import SceneEngine
import Testing
import VitalsCore
@testable import AppPresentation

/// The Notebook hub's ledger (`NotebookWeek`): seven days with today last, the columns' day alignment of each row, values
/// normalised for drawing, the usual from the series' own summary, and rows left out when they have no data.
@Suite("Notebook week ledger")
struct NotebookWeekTests {

    private let today = ReadoutFixtures.today

    private func series(
        _ metric: MetricID, values: [LocalDay: Double], previousFourWeekMean: Double?
    ) -> MetricSeries {
        let days: ClosedRange<LocalDay> = today.adding(days: -40)...today
        let points: [SeriesPoint] = (0...40).map { offset in
            let day: LocalDay = days.lowerBound.adding(days: offset)
            return SeriesPoint(
                day: day, value: values[day], rolling7: nil, lnValue: nil, band: nil, uncertainty: nil, outlier: nil,
                excludedFromBaseline: false, source: nil, deviceEpoch: 0, annotationIDs: []
            )
        }
        return MetricSeries(
            metric: metric, style: MetricStyleCatalog.style(for: metric), days: days, points: points, annotations: [],
            summary: SeriesSummary(
                latestWeekMean: nil, previousFourWeekMean: previousFourWeekMean, change: nil, verdict: .notEnoughChangeToCall,
                validDays: values.count, coverage: 1
            )
        )
    }

    @Test("Seven days, oldest first, today last and marked")
    func sevenDays() {
        let days: [NotebookWeek.Day] = NotebookWeek.days(endingOn: today)
        #expect(days.count == 7)
        #expect(days.last?.day == today)
        #expect(days.last?.isToday == true)
        #expect(days.first?.day == today.adding(days: -6))
        #expect(days.filter(\.isToday).count == 1)
    }

    @Test("Nothing read: no rows, and the ledger is empty")
    func empty() {
        let week = NotebookWeek.make(today: today, tiers: [:], sleep: nil, steps: nil)
        #expect(week.isEmpty)
        #expect(week.recovery.isEmpty && week.sleep == nil && week.steps == nil)
        #expect(week.days.count == 7)
    }

    @Test("Recovery: one entry per day, nil where a day has no assessed slope")
    func recovery() {
        let tiers: [LocalDay: SlopeTier] = [today: .steady, today.adding(days: -1): .go, today.adding(days: -3): .recover]
        let week = NotebookWeek.make(today: today, tiers: tiers, sleep: nil, steps: nil)
        #expect(week.recovery.count == 7)
        #expect(week.recovery[6] == .steady)
        #expect(week.recovery[5] == .go)
        #expect(week.recovery[4] == nil)
        #expect(week.recovery[3] == .recover)
        #expect(!week.isEmpty)
    }

    @Test("Sleep: a column shows the night before it; the usual is the series' four-week mean")
    func sleepAlignment() throws {
        // The night series is keyed by the night's anchor day: the night that ended on Friday is keyed Thursday.
        var values: [LocalDay: Double] = [:]
        values[today.adding(days: -1)] = 7.5
        values[today.adding(days: -2)] = 6
        values[today.adding(days: -7)] = 9
        let week = NotebookWeek.make(today: today, tiers: [:], sleep: series(.sleepDuration, values: values, previousFourWeekMean: 7), steps: nil)
        let sleep = try #require(week.sleep)
        #expect(sleep.values[6] == 7.5)
        #expect(sleep.values[5] == 6)
        #expect(sleep.values[0] == 9, "the first column is six days back; its night is keyed seven days back")
        #expect(sleep.values[4] == nil)
        #expect(sleep.usual == 7)
    }

    @Test("Steps: a column shows its own day")
    func stepsAlignment() throws {
        let values: [LocalDay: Double] = [today: 6_240, today.adding(days: -6): 9_000]
        let week = NotebookWeek.make(today: today, tiers: [:], sleep: nil, steps: series(.steps, values: values, previousFourWeekMean: 8_000))
        let steps = try #require(week.steps)
        #expect(steps.values[6] == 6_240)
        #expect(steps.values[0] == 9_000)
        #expect(steps.values[3] == nil)
    }

    @Test("Normalised for drawing: the larger of the biggest value and the usual is the top; no value stays nil")
    func normalised() throws {
        let bars = NotebookWeek.Bars(values: [4, nil, 8, 6], usual: 10)
        #expect(bars.normalised[0] == 0.4)
        #expect(bars.normalised[1] == nil)
        #expect(bars.normalised[2] == 0.8)
        #expect(bars.usualNormalised == 1)

        let eight: [Double?] = [4, 8]
        let noUsual = NotebookWeek.Bars(values: eight, usual: nil as Double?)
        #expect(noUsual.normalised == [0.5, 1])
        #expect(noUsual.usualNormalised == nil)

        let none: [Double?] = [0, 0]
        let zeros = NotebookWeek.Bars(values: none, usual: nil as Double?)
        #expect(zeros.normalised == [0, 0], "no division by zero")
    }

    @Test("A row with no value in the seven days is left out; a usual the engine has not computed is not invented")
    func rowsLeftOut() throws {
        let outside: [LocalDay: Double] = [today.adding(days: -20): 7]
        let none = NotebookWeek.make(today: today, tiers: [:], sleep: series(.sleepDuration, values: outside, previousFourWeekMean: 7), steps: nil)
        #expect(none.sleep == nil)

        let noMean = NotebookWeek.make(today: today, tiers: [:], sleep: nil, steps: series(.steps, values: [today: 5_000], previousFourWeekMean: nil))
        let steps = try #require(noMean.steps)
        #expect(steps.usual == nil && steps.usualNormalised == nil)
    }

    @Test("loadWeek (model): reads the week's reports and the sleep and steps series; locked, nothing")
    @MainActor
    func loadWeekReadsTheLedger() async throws {
        let h = try HomeReadoutsModelTests.Harness()
        h.insights.reports = [ReadoutFixtures.report(tier: .steady)]
        await h.model.loadWeek()
        let week = try #require(h.model.notebookWeek)
        #expect(week.days.last?.day == ReadoutFixtures.today)
        let todayTier: SlopeTier? = week.recovery.last ?? nil
        #expect(todayTier == SlopeTier.steady, "the report of the night before today is today's column")
        #expect(week.sleep == nil && week.steps == nil, "no series: the rows are left out")
        let requested: [MetricID] = h.insights.seriesRequests.map(\.metric)
        #expect(requested == [MetricID.sleepDuration, MetricID.steps])
        #expect(h.insights.seriesRequests.first?.days == NotebookWeek.sleepRange(today: ReadoutFixtures.today))
        #expect(h.insights.seriesRequests.last?.days == NotebookWeek.stepsRange(today: ReadoutFixtures.today))

        #expect(!h.insights.calls.contains("figureAgeRecords(backfilling)"), "the figure's week is the hub's Today, read apart")

        let locked = try HomeReadoutsModelTests.Harness(entitlement: .trialExpired(endedAt: ReadoutFixtures.now.addingTimeInterval(-60)))
        await locked.model.loadWeek()
        #expect(locked.model.notebookWeek == nil)
        #expect(locked.insights.calls.isEmpty)
    }

    @Test("The ledger is gated as every readout is: a lock after it was read hides it at once (outside review A-12)")
    @MainActor
    func ledgerGated() async throws {
        let h = try HomeReadoutsModelTests.Harness()
        h.insights.reports = [ReadoutFixtures.report(tier: .steady)]
        await h.model.loadWeek()
        #expect(h.model.notebookWeek != nil)
        h.entitlement.entitlement = .trialExpired(endedAt: ReadoutFixtures.now.addingTimeInterval(-60))
        #expect(h.model.notebookWeek == nil, "locked: no ledger, though nothing has cleared it yet")
    }

    @Test("A lock that comes while the week is being read: nothing is written back (outside review A-12)")
    @MainActor
    func lockDuringLoad() async throws {
        let h = try HomeReadoutsModelTests.Harness()
        h.insights.reports = [ReadoutFixtures.report(tier: .steady)]
        h.insights.onSeries = { metric in
            if metric == .sleepDuration { h.entitlement.entitlement = .trialExpired(endedAt: ReadoutFixtures.now.addingTimeInterval(-60)) }
        }
        await h.model.loadWeek()
        #expect(h.insights.seriesRequests.map(\.metric) == [MetricID.sleepDuration], "the load stops after the read the lock came in")
        h.insights.onSeries = nil
        h.entitlement.entitlement = .unlocked
        #expect(h.model.notebookWeek == nil, "unlocked again, there is still no ledger from the locked read")
    }

    @Test("The hub's figure week records the missing days first; locked or with body age off, nothing is asked")
    @MainActor
    func figureWeek() async throws {
        let h = try HomeReadoutsModelTests.Harness()
        await h.model.loadFigureWeek()
        #expect(h.insights.calls == ["figureAgeRecords(backfilling)"])

        let locked = try HomeReadoutsModelTests.Harness(entitlement: .trialExpired(endedAt: ReadoutFixtures.now.addingTimeInterval(-60)))
        await locked.model.loadFigureWeek()
        #expect(locked.insights.calls.isEmpty)
    }

    @Test("A column's head is the one recorded for the night before it: today's column shows last night's, none is a column early")
    func headsByTheirMorning() {
        let week = NotebookWeek.make(today: today, tiers: [:], sleep: nil, steps: nil)
        // The figure-age page's week: keyed by the night's anchor day, the last one last night.
        let levels: [FigureAgeLevel?] = [.child, .middle, nil, .old, .child, .middle, .old]
        let heads: [FigureAgePage.Day] = levels.indices.map { index in
            FigureAgePage.Day(
                day: today.adding(days: index - 7), recorded: levels[index].map { FigureAgeReadout(level: $0, reason: .usual) }, isToday: index == 6
            )
        }
        #expect(week.people(heads) == heads, "the day itself, so that a tap on its head can say why (D-UI-25)")
        #expect(week.people(heads).last?.level == .old, "today's column: last night's head")
        // A head recorded tonight (anchored today) belongs to tomorrow's column, which the ledger does not have yet.
        let tonight = [FigureAgePage.Day(day: today, recorded: FigureAgeReadout(level: .child, reason: .usual), isToday: true)]
        for none in [week.people([]), week.people(tonight)] {
            #expect(none.map(\.wakeDay) == week.days.map(\.day), "a day without a record is still that day")
            #expect(none.allSatisfy { $0.level == nil })
            #expect(none.map(\.isToday) == week.days.map(\.isToday))
        }
    }

    @Test("The series ranges: sleep ends yesterday, steps end today, both reach back five weeks")
    func ranges() {
        #expect(NotebookWeek.sleepRange(today: today).upperBound == today.adding(days: -1))
        #expect(NotebookWeek.stepsRange(today: today).upperBound == today)
        #expect(LocalDay.days(from: NotebookWeek.stepsRange(today: today).lowerBound, to: today) == NotebookWeek.usualLookbackDays)
    }
}
