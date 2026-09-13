import Foundation
import Testing
@testable import VitalsCore

@Suite("PENDING 重试排程")
struct RetryScheduleTests {

    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return calendar
    }

    /// 1970-01-01 06:30 起床
    private let sleepEnd = Date(timeIntervalSince1970: 6.5 * 3600)

    private func at(_ hour: Double) -> Date { Date(timeIntervalSince1970: hour * 3600) }

    @Test("起床后 10 分钟：下一次在 5 分钟后")
    func earlyWindowUsesFiveMinutes() {
        let next = RetrySchedule.nextAttempt(sleepEnd: sleepEnd, now: at(6.5 + 10.0 / 60), calendar: utc)
        #expect(next == at(6.5 + 15.0 / 60))
    }

    @Test("起床即查：下一次在 5 分钟后")
    func immediatelyAfterWake() {
        let next = RetrySchedule.nextAttempt(sleepEnd: sleepEnd, now: sleepEnd, calendar: utc)
        #expect(next == sleepEnd.addingTimeInterval(300))
    }

    @Test("起床后 90 分钟：进入 15 分钟档")
    func midWindowUsesFifteenMinutes() {
        let now = sleepEnd.addingTimeInterval(90 * 60)
        let next = RetrySchedule.nextAttempt(sleepEnd: sleepEnd, now: now, calendar: utc)
        #expect(next == now.addingTimeInterval(15 * 60))
    }

    @Test("恰好 60 分钟边界进入 15 分钟档")
    func boundaryAtSixtyMinutes() {
        let now = sleepEnd.addingTimeInterval(60 * 60)
        let next = RetrySchedule.nextAttempt(sleepEnd: sleepEnd, now: now, calendar: utc)
        #expect(next == now.addingTimeInterval(15 * 60))
    }

    @Test("恰好 240 分钟边界进入 60 分钟档")
    func boundaryAtTwoHundredFortyMinutes() {
        let now = sleepEnd.addingTimeInterval(240 * 60)
        let next = RetrySchedule.nextAttempt(sleepEnd: sleepEnd, now: now, calendar: utc)
        #expect(next == now.addingTimeInterval(60 * 60))
    }

    @Test("起床后 5 小时：进入 60 分钟档")
    func lateWindowUsesHourly() {
        let now = sleepEnd.addingTimeInterval(5 * 3600)
        let next = RetrySchedule.nextAttempt(sleepEnd: sleepEnd, now: now, calendar: utc)
        #expect(next == now.addingTimeInterval(3600))
    }

    @Test("下一次落在 14:00 之后时返回 nil")
    func nilAfterCutoff() {
        // 13:30 查，下一次按 60 分钟档落在 14:30，超过截止
        let now = at(13.5)
        #expect(RetrySchedule.nextAttempt(sleepEnd: sleepEnd, now: now, calendar: utc) == nil)
    }

    @Test("13:10 查，下一次 14:10 也超截止")
    func nilWhenNextExceedsCutoff() {
        #expect(RetrySchedule.nextAttempt(sleepEnd: sleepEnd, now: at(13 + 10.0 / 60), calendar: utc) == nil)
    }

    @Test("已过 14:00 时 hasPassedCutoff 为真")
    func cutoffPredicate() {
        #expect(!RetrySchedule.hasPassedCutoff(sleepEnd: sleepEnd, now: at(13.9), calendar: utc))
        #expect(RetrySchedule.hasPassedCutoff(sleepEnd: sleepEnd, now: at(14.0), calendar: utc))
        #expect(RetrySchedule.hasPassedCutoff(sleepEnd: sleepEnd, now: at(15.0), calendar: utc))
    }

    @Test("截止时刻按睡眠结束那天的当地 14:00 算，不是起床后固定小时数")
    func cutoffIsLocalWallClock() {
        // 凌晨 03:00 起床的人，截止仍是当天 14:00（11 小时后）
        let earlyRiser = at(3)
        #expect(!RetrySchedule.hasPassedCutoff(sleepEnd: earlyRiser, now: at(13), calendar: utc))
        #expect(RetrySchedule.hasPassedCutoff(sleepEnd: earlyRiser, now: at(14), calendar: utc))

        // 11:00 起床的人，截止只剩 3 小时
        let lateRiser = at(11)
        #expect(RetrySchedule.hasPassedCutoff(sleepEnd: lateRiser, now: at(14.5), calendar: utc))
    }

    @Test("睡眠结束晚于当日 14:00 时立即视为过截止")
    func wakeAfterCutoffIsImmediatelyPast() {
        // 下午 15:00 才结束的睡眠（罕见，但会发生）
        let veryLate = at(15)
        #expect(RetrySchedule.hasPassedCutoff(sleepEnd: veryLate, now: at(15.1), calendar: utc))
        #expect(RetrySchedule.nextAttempt(sleepEnd: veryLate, now: at(15.1), calendar: utc) == nil)
    }
}
