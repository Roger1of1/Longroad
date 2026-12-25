import Foundation
import Insights
import SceneEngine
import Testing
import VitalsCore
@testable import AppPresentation

/// Today's age in Notes and its page (the figure's daily age, phase 2): the level is the drawn snapshot's, the reason the morning
/// record's; the parts in words; the last seven days from records only; the summary line leads with the age; body age off: none.
@Suite("Readouts: today's age (FigureAgeReadout, FigureAgePage)")
@MainActor
struct FigureAgeReadoutTests {

    static let now = ReadoutFixtures.now

    static func snapshot(_ level: FigureAgeLevel?) -> SceneSnapshot {
        let base = SceneParameters(
            slopeTier: .steady, position: 0.4, projectedPosition: nil, weather: .clear, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady, posture: .walking, keyframePhase: 0, sketch: [], figureOpacity: 1,
            subtitle: "", ageLine: "", sceneVersion: SceneEngine.version, figureAge: level
        )
        return SceneSnapshot(
            base: base, generatedAt: now.addingTimeInterval(-600), weatherTimeline: [], postureTimeline: [], eveningEntryAt: nil,
            ageLineUntil: nil, eveningSubtitle: nil
        )
    }

    static func record(
        daysAgo: Int, level: FigureAgeLevel, reason: DailyFigureAge.Reason = .usual, night: Double? = 0, length: Double? = 0,
        bedtime: Double? = 0, movement: Double? = 0, backfilled: Bool = false
    ) -> FigureAgeShadow {
        let day = ReadoutFixtures.today.adding(days: -1 - daysAgo)
        return FigureAgeShadow(
            engineVersion: "test", cycleID: CycleID("c\(daysAgo)"), day: day, dayIndex: 100 - daysAgo,
            recordedAt: now.addingTimeInterval(-Double(daysAgo) * 86_400 - 3 * 3_600), settlementKind: .final, level: level,
            basis: .history, reason: reason, score: 0, night: night, sleepLength: length, bedtime: bedtime, movement: movement,
            cycleShift: nil, percentile: 0.5, historyDays: 40, backfilled: backfilled
        )
    }

    @Test("The readout: the drawn level with the latest record's reason; no level, waiting; a record of another level gives no reason")
    func readout() {
        let records = [Self.record(daysAgo: 1, level: .child, reason: .nightHeart), Self.record(daysAgo: 0, level: .old, reason: .sleepLength)]
        #expect(FigureAgeReadout.make(drawn: Self.snapshot(.old), records: records)
            == .reading(FigureAgeReadout(level: .old, reason: .sleepLength)))
        #expect(FigureAgeReadout.make(drawn: Self.snapshot(nil), records: records) == .waiting)
        #expect(FigureAgeReadout.make(drawn: nil, records: records) == .waiting)
        // Body age off draws a grown-up: the old-timer's record is not the drawn level, so the line is the level's own.
        #expect(FigureAgeReadout.make(drawn: Self.snapshot(.middle), records: records)
            == .reading(FigureAgeReadout(level: .middle, reason: .usual)))
        // The shown reason is one the level can have.
        #expect(FigureAgeReadout(level: .child, reason: .lateBedtime).shownReason == .usual)
        #expect(FigureAgeReadout(level: .middle, reason: .travel).shownReason == .travel)
        #expect(FigureAgeReadout(level: .old, reason: .strain).shownReason == .strain)
    }

    @Test("The parts in words: better, about or below the person's usual by the record's weighted parts; none read, none shown; travel not compared")
    func parts() {
        let record = Self.record(daysAgo: 0, level: .old, reason: .sleepLength, night: 0.3, length: -0.25, bedtime: -0.05, movement: 0.04)
        #expect(FigureAgePage.parts(record) == [
            FigureAgePage.Part(kind: .heart, comparison: .better), FigureAgePage.Part(kind: .sleep, comparison: .below),
            FigureAgePage.Part(kind: .movement, comparison: .about),
        ])
        let partial = Self.record(daysAgo: 0, level: .middle, night: nil, length: nil, bedtime: nil, movement: -0.4)
        #expect(FigureAgePage.parts(partial) == [FigureAgePage.Part(kind: .movement, comparison: .below)])
        #expect(FigureAgePage.parts(Self.record(daysAgo: 0, level: .middle, reason: .travel)).isEmpty)
        #expect(FigureAgePage.parts(nil).isEmpty)
        #expect(FigureAgePage.comparison(FigureAgePage.aboutBand) == .about && FigureAgePage.comparison(-FigureAgePage.aboutBand) == .about)
    }

    @Test("The week: seven days ending on today's record's day, oldest first, each its recorded level, today marked; a gap is none")
    func week() {
        let records = [0, 1, 2, 4, 5, 9].map { Self.record(daysAgo: $0, level: $0.isMultiple(of: 2) ? .old : .child) }
        let page = FigureAgePage.make(drawn: Self.snapshot(.old), records: records, today: ReadoutFixtures.today)
        #expect(page.week.count == 7)
        #expect(page.week.last?.day == ReadoutFixtures.today.adding(days: -1) && page.week.last?.isToday == true)
        #expect(page.week.filter(\.isToday).count == 1)
        #expect(page.week.map(\.level) == [nil, .child, .old, nil, .old, .child, .old])
        #expect(page.today == FigureAgeReadout(level: .old, reason: .usual))
        // Backfilled records count like any other on the strip.
        let filled = records + [Self.record(daysAgo: 3, level: .middle, backfilled: true)]
        #expect(FigureAgePage.make(drawn: Self.snapshot(.old), records: filled, today: ReadoutFixtures.today).week[3].level == .middle)
        // No level today: the strip still ends on the latest record's day, and no head is ringed as today's.
        let waiting = FigureAgePage.make(drawn: Self.snapshot(nil), records: records, today: ReadoutFixtures.today)
        #expect(waiting.today == nil && waiting.parts.isEmpty && waiting.week.last?.day == ReadoutFixtures.today.adding(days: -1))
        #expect(!waiting.week.contains(where: \.isToday))
    }

    @Test("Each day of the strip is named by the morning after its night, and keeps the reason recorded for it")
    func weekReasons() {
        let records = [
            Self.record(daysAgo: 0, level: .old, reason: .lateBedtime), Self.record(daysAgo: 2, level: .child, reason: .movement),
        ]
        let week = FigureAgePage.make(drawn: Self.snapshot(.old), records: records, today: ReadoutFixtures.today).week
        #expect(week.last?.wakeDay == ReadoutFixtures.today)
        #expect(week.last?.recorded == FigureAgeReadout(level: .old, reason: .lateBedtime))
        #expect(week[4].wakeDay == ReadoutFixtures.today.adding(days: -2))
        #expect(week[4].recorded == FigureAgeReadout(level: .child, reason: .movement))
        #expect(week[5].recorded == nil)
    }

    @Test("The summary line leads with today's age while Notes lists it; not while body age is off")
    func summaryLeadsWithTheAge() {
        let reading = FigureAgeReadout.State.reading(FigureAgeReadout(level: .child, reason: .nightHeart))
        let slope = SlopeReadout.State.waiting(.firstData)
        let entries = HomeLayout.layout(access: .open, stage: .idle, bodyAgeOptOut: false, hidesAgeLine: false).entries
        let summary = HomeSummary.make(
            access: .open, isLoaded: true, slope: slope, weather: .waiting, road: .waiting, entries: entries, figureAge: reading
        )
        #expect(summary.parts.first == .person(.child))
        let optedOut = HomeLayout.layout(access: .open, stage: .idle, bodyAgeOptOut: true, hidesAgeLine: false).entries
        #expect(HomeSummary.make(
            access: .open, isLoaded: true, slope: slope, weather: .waiting, road: .waiting, entries: optedOut, figureAge: reading
        ).isEmpty)
        #expect(HomeSummary.make(access: .open, isLoaded: true, slope: slope, weather: .waiting, road: .waiting, entries: entries).isEmpty)
    }

    @Test("The model: Home reads the records without the backfill, the page with it; body age off reads and gives nothing")
    func model() async throws {
        let h = try HomeReadoutsModelTests.Harness()
        h.insights.figureAgeRecords = [Self.record(daysAgo: 0, level: .old, reason: .sleepLength)]
        h.insights.backfillRecords = [Self.record(daysAgo: 2, level: .child, backfilled: true)]
        await h.model.load()
        #expect(h.insights.calls.contains("figureAgeRecords") && !h.insights.calls.contains("figureAgeRecords(backfilling)"))
        #expect(h.model.figureAge(drawn: Self.snapshot(.old)) == .reading(FigureAgeReadout(level: .old, reason: .sleepLength)))
        #expect(h.model.figureAgePage(drawn: Self.snapshot(.old))?.week.contains { $0.level == .child } == false)
        await h.model.loadDetail(.figureAge)
        #expect(h.insights.calls.last == "figureAgeRecords(backfilling)")
        #expect(h.model.figureAgePage(drawn: Self.snapshot(.old))?.week.contains { $0.level == .child } == true)

        let off = try HomeReadoutsModelTests.Harness()
        off.settings.preferences.bodyAgeOptOut = true
        off.insights.figureAgeRecords = [Self.record(daysAgo: 0, level: .old)]
        await off.model.load()
        await off.model.loadDetail(.figureAge)
        #expect(!off.insights.calls.contains { $0.hasPrefix("figureAgeRecords") })
        #expect(off.model.figureAge(drawn: Self.snapshot(.middle)) == nil && off.model.figureAgePage(drawn: Self.snapshot(.middle)) == nil)
    }
}
