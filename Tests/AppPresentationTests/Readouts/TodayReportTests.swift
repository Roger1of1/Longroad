import Foundation
import Insights
import Testing
@testable import AppPresentation

/// 「今天的报告」按醒来日挑，不按夜锚点日（调研地图 map-ports-coverage 发现 2）。
@Suite("Readouts：今天的报告 TodayReport")
struct TodayReportTests {

    private let today = ReadoutFixtures.today

    @Test("按醒来日挑：今早醒来的那份挂在昨天的夜锚点日；夜锚点日是今天的（今晚那一夜）不算今天")
    func picksByWakeDayNotNightAnchor() {
        let thisMorning = ReadoutFixtures.report(day: today.adding(days: -1), wakeDay: today)
        let tonight = ReadoutFixtures.report(day: today, wakeDay: today.adding(days: 1))
        #expect(TodayReport.pick([tonight, thisMorning], today: today) == thisMorning)
        #expect(TodayReport.lookup(today: today) == today.adding(days: -2)...today)
    }

    @Test("旧报告没有醒来日：按夜锚点日 + 1")
    func fallsBackToDayPlusOneWhenWakeDayMissing() {
        let legacy = ReadoutFixtures.report(day: today.adding(days: -1), wakeDay: nil)
        #expect(TodayReport.wakeDay(of: legacy) == today)
        #expect(TodayReport.pick([legacy], today: today) == legacy)
    }

    @Test("夜班：正午之后才睡，醒来日 = 夜锚点日，照样挑得到")
    func nightShiftWakesOnTheAnchorDay() {
        let dayShiftSleep = ReadoutFixtures.report(day: today, wakeDay: today)
        #expect(TodayReport.pick([dayShiftSleep], today: today) == dayShiftSleep)
    }

    @Test("同一醒来日几份：取生成最晚的")
    func latestGeneratedWins() {
        let early = ReadoutFixtures.report(generatedAt: ReadoutFixtures.now.addingTimeInterval(-3_600), tier: .care)
        let late = ReadoutFixtures.report(generatedAt: ReadoutFixtures.now, tier: .steady)
        #expect(TodayReport.pick([late, early], today: today) == late)
        #expect(TodayReport.pick([early, late], today: today) == late)
    }

    @Test("今天的还没有：过了午夜还没睡时给昨天醒来的那份（画面也还画它）；昨天的也没有为 nil")
    func fallsBackToYesterdaysWakeUntilTheNextOne() {
        let yesterday = ReadoutFixtures.report(day: today.adding(days: -2), wakeDay: today.adding(days: -1))
        #expect(TodayReport.pick([yesterday], today: today) == yesterday)
        let thisMorning = ReadoutFixtures.report(day: today.adding(days: -1), wakeDay: today)
        #expect(TodayReport.pick([yesterday, thisMorning], today: today) == thisMorning, "今天的在就不用昨天的")
        let older = ReadoutFixtures.report(day: today.adding(days: -3), wakeDay: today.adding(days: -2))
        #expect(TodayReport.pick([older], today: today) == nil)
        #expect(TodayReport.pick([], today: today) == nil)
    }
}
