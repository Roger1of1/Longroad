import ActionEngine
import Foundation
import Testing
@testable import AppCore

/// 20:00 晚间条目按当地**钟面**取（阶段 4b Task 14 传给 Task 16 的缺陷）：原先是「当地零点 + 20 h」，夏令时切换日与动作引擎的当地 20:00
///（字幕晚窗的起点、早窗的终点）差一小时——春季那天条目落在 21:00，秋季那天落在 19:00。
@Suite("20:00 晚间条目跨夏令时（阶段 4b Task 16）")
struct EveningEntryDSTTests {

    private static let newYork: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York") ?? TimeZone(secondsFromGMT: -5 * 3_600) ?? .gmt
        return calendar
    }()

    private static func local(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) throws -> Date {
        try #require(newYork.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)))
    }

    @Test("夏令时切换日（纽约 2026-03-08 春季拨快、2026-11-01 秋季拨慢）：条目在当地 20:00，与动作的字幕晚窗起点同一刻")
    func eveningEntryIsWallClockTwentyOnDSTDays() throws {
        let calendar = Self.newYork
        #expect(calendar.timeZone.identifier == "America/New_York")
        for (month, day) in [(3, 8), (11, 1)] {
            let noon = try Self.local(2026, month, day, 12)
            let entry = SceneInputsBuilder.eveningEntry(on: noon, calendar: calendar)
            #expect(entry == (try Self.local(2026, month, day, 20)))
            #expect(calendar.component(.hour, from: entry) == 20 && calendar.component(.minute, from: entry) == 0)
            #expect(entry != calendar.startOfDay(for: noon).addingTimeInterval(20 * 3_600), "零点 + 20 h 在这天差一小时")

            // 同一天 07:30 做的 B 决定：早窗在 20:00 结束、晚窗从 20:00 起——与条目同一刻。
            let decision = bedtimeDecision(decidedAt: try Self.local(2026, month, day, 7, 30), calendar: calendar)
            #expect(decision.morning?.until == entry)
            #expect(decision.evening?.from == entry)
        }
        // 平常日两种算法一致。
        let ordinary = try Self.local(2026, 6, 15, 9)
        #expect(SceneInputsBuilder.eveningEntry(on: ordinary, calendar: calendar) == calendar.startOfDay(for: ordinary).addingTimeInterval(20 * 3_600))
    }

    /// 一条 B（X = 23:00）的决定：经 `ActionSelector` 的真实时窗算法（只要今天的 B 成立：60 夜 23:00 入睡、昨夜 00:30）。
    private func bedtimeDecision(decidedAt: Date, calendar: Calendar) -> DailyActionDecision {
        let offset = TimeInterval(calendar.timeZone.secondsFromGMT(for: decidedAt))
        let todayStart = calendar.startOfDay(for: decidedAt)
        func night(daysBefore: Int, onsetMinute: Int) -> SleepNight {
            let onset = todayStart.addingTimeInterval(-Double(daysBefore) * 86_400 + Double(onsetMinute) * 60)
            return SleepNight(
                onset: onset, end: onset.addingTimeInterval(8 * 3_600), timezoneOffset: offset, totalSleepTime: 7 * 3_600,
                sleepNeeded: 7 * 3_600
            )
        }
        func day(_ index: Int, _ night: SleepNight) -> ActionDay {
            ActionDay(
                cycleID: "c\(index)", dayIndex: index, labels: [], isProvisional: false, engine: nil, yesterdaySteps: 8_000,
                lastNight: night, precedingDayStrain: nil, microlives: nil, microlivesEvaluable: false
            )
        }
        let history = (0..<60).map { day($0, night(daysBefore: 60 - $0, onsetMinute: -60)) }
        let today = day(60, night(daysBefore: 0, onsetMinute: 30))
        return ActionSelector.decideDay(DayDecisionInputs(
            today: today, history: history, issued: [], yesterdayDecision: nil, yesterdayAdoption: nil,
            context: TriggerContext(
                ageYears: 40, daysSinceFirstScored: 200, scoredNights: 200, hrvNights: 200, thresholds: .spec, revisedTransientDays: []
            ),
            deviceInconsistent: false, decidedAt: decidedAt, calendar: calendar
        ))
    }
}
