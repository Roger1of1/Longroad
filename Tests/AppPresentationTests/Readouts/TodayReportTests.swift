import Foundation
import Insights
import Testing
@testable import AppPresentation

/// 「今天的报告」按醒来日挑，不按夜锚点日（调研地图 map-ports-coverage 发现 2）；昨天醒来的那份只在画面还是当前的时候给。
@Suite("Readouts：今天的报告 TodayReport")
struct TodayReportTests {

    private let today = ReadoutFixtures.today

    @Test("按醒来日挑：今早醒来的那份挂在昨天的夜锚点日；夜锚点日是今天的（今晚那一夜）不算今天")
    func picksByWakeDayNotNightAnchor() {
        let thisMorning = ReadoutFixtures.report(day: today.adding(days: -1), wakeDay: today)
        let tonight = ReadoutFixtures.report(day: today, wakeDay: today.adding(days: 1))
        #expect(TodayReport.pick([tonight, thisMorning], today: today, pictureIsCurrent: false) == thisMorning)
        #expect(TodayReport.lookup(today: today) == today.adding(days: -2)...today)
    }

    @Test("旧报告没有醒来日：按夜锚点日 + 1")
    func fallsBackToDayPlusOneWhenWakeDayMissing() {
        let legacy = ReadoutFixtures.report(day: today.adding(days: -1), wakeDay: nil)
        #expect(TodayReport.wakeDay(of: legacy) == today)
        #expect(TodayReport.pick([legacy], today: today, pictureIsCurrent: false) == legacy)
    }

    @Test("夜班：正午之后才睡，醒来日 = 夜锚点日，照样挑得到")
    func nightShiftWakesOnTheAnchorDay() {
        let dayShiftSleep = ReadoutFixtures.report(day: today, wakeDay: today)
        #expect(TodayReport.pick([dayShiftSleep], today: today, pictureIsCurrent: false) == dayShiftSleep)
    }

    @Test("「Last night」的锚点日：平常是昨天；今天醒来的那份锚点日是今天（夜班）时是今天；今晚那一夜、还没有报告时是昨天")
    func lastNightAnchorFollowsTodaysWake() {
        let yesterday = today.adding(days: -1)
        let thisMorning = ReadoutFixtures.report(day: yesterday, wakeDay: today)
        #expect(TodayReport.lastNightAnchor([thisMorning], today: today) == yesterday)
        let dayShiftSleep = ReadoutFixtures.report(day: today, wakeDay: today)
        #expect(TodayReport.lastNightAnchor([dayShiftSleep], today: today) == today)
        let tonight = ReadoutFixtures.report(day: today, wakeDay: today.adding(days: 1))
        #expect(TodayReport.lastNightAnchor([tonight], today: today) == yesterday)
        let yesterdaysWake = ReadoutFixtures.report(day: yesterday, wakeDay: yesterday)
        #expect(TodayReport.lastNightAnchor([yesterdaysWake], today: today) == yesterday, "昨天醒来的夜班那份锚点日是昨天")
        #expect(TodayReport.lastNightAnchor([], today: today) == yesterday)
    }

    @Test("同一醒来日几份：取生成最晚的")
    func latestGeneratedWins() {
        let early = ReadoutFixtures.report(generatedAt: ReadoutFixtures.now.addingTimeInterval(-3_600), tier: .care)
        let late = ReadoutFixtures.report(generatedAt: ReadoutFixtures.now, tier: .steady)
        #expect(TodayReport.pick([late, early], today: today, pictureIsCurrent: true) == late)
        #expect(TodayReport.pick([early, late], today: today, pictureIsCurrent: true) == late)
    }

    @Test("今天的还没有：画面还是当前的（过了午夜还没睡）给昨天醒来的那份；画面虚线（新的一夜待结算）不给；更早的不给")
    func yesterdaysWakeOnlyWhileThePictureIsCurrent() {
        let yesterday = ReadoutFixtures.report(day: today.adding(days: -2), wakeDay: today.adding(days: -1))
        #expect(TodayReport.pick([yesterday], today: today, pictureIsCurrent: true) == yesterday)
        #expect(TodayReport.pick([yesterday], today: today, pictureIsCurrent: false) == nil, "不拿昨晚之前的睡眠冒充昨晚的")
        let thisMorning = ReadoutFixtures.report(day: today.adding(days: -1), wakeDay: today)
        #expect(TodayReport.pick([yesterday, thisMorning], today: today, pictureIsCurrent: true) == thisMorning, "今天的在就不用昨天的")
        let older = ReadoutFixtures.report(day: today.adding(days: -3), wakeDay: today.adding(days: -2))
        #expect(TodayReport.pick([older], today: today, pictureIsCurrent: true) == nil)
        #expect(TodayReport.pick([], today: today, pictureIsCurrent: true) == nil)
    }

    /// Until 25 December 2026 a night without the watch gave the hours of the night before it as last night's, all through the next day.
    @Test("Last night's own report, until the moment the picture carries: past midnight still, on the next morning without a new night no more; a picture that does not know the moment takes nothing away")
    func theReportOfLastNight() {
        let now = ReadoutFixtures.now
        let report = ReadoutFixtures.report()
        #expect(TodayReport.ofLastNight(report, until: now.addingTimeInterval(ReadoutFixtures.hours(2)), at: now) == report)
        #expect(TodayReport.ofLastNight(report, until: now, at: now) == report)
        #expect(TodayReport.ofLastNight(report, until: now.addingTimeInterval(-ReadoutFixtures.hours(2)), at: now) == nil)
        #expect(TodayReport.ofLastNight(report, until: nil, at: now) == report)
        #expect(TodayReport.ofLastNight(nil, until: now.addingTimeInterval(60), at: now) == nil)
    }
}
