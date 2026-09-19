import Foundation
import Testing
@testable import SceneEngine

@Suite("场景日历（与 ModelEngine 的 deterministic 同定义）")
struct SceneCalendarTests {

    /// 2026-03-15 00:30:00 UTC，星期日。
    private let sundayJustAfterMidnightUTC = Date(timeIntervalSince1970: 1_773_534_600)

    @Test("公历、en_US_POSIX、固定偏移、ISO 周规则")
    func identityLocaleZoneAndWeekRules() {
        let calendar = Calendar.sceneCalendar(offset: 28_800)
        #expect(calendar.identifier == .gregorian)
        #expect(calendar.locale?.identifier == "en_US_POSIX")
        #expect(calendar.timeZone.secondsFromGMT() == 28_800)
        #expect(calendar.firstWeekday == 2)
        #expect(calendar.minimumDaysInFirstWeek == 4)
    }

    @Test("同一瞬间在东八区是周日 08:30，在西五区是周六 19:30")
    func offsetMovesTheCalendarDay() {
        let east = Calendar.sceneCalendar(offset: 8 * 3_600)
        let west = Calendar.sceneCalendar(offset: -5 * 3_600)
        let eastParts = east.dateComponents([.day, .hour, .minute, .weekday], from: sundayJustAfterMidnightUTC)
        let westParts = west.dateComponents([.day, .hour, .minute, .weekday], from: sundayJustAfterMidnightUTC)
        #expect(eastParts.day == 15 && eastParts.hour == 8 && eastParts.minute == 30 && eastParts.weekday == 1)
        #expect(westParts.day == 14 && westParts.hour == 19 && westParts.minute == 30 && westParts.weekday == 7)
    }

    @Test("非有限或超过 ±18 h 的偏移回退 GMT，不崩溃")
    func invalidOffsetsFallBackToGMT() {
        #expect(Calendar.sceneCalendar(offset: .nan).timeZone.secondsFromGMT() == 0)
        #expect(Calendar.sceneCalendar(offset: .infinity).timeZone.secondsFromGMT() == 0)
        #expect(Calendar.sceneCalendar(offset: 19 * 3_600).timeZone.secondsFromGMT() == 0)
        #expect(Calendar.sceneCalendar(offset: 1e300).timeZone.secondsFromGMT() == 0)
        #expect(Calendar.sceneCalendar(offset: -14 * 3_600).timeZone.secondsFromGMT() == -14 * 3_600)
    }

    @Test("startOfDay 用固定偏移，φ₂₄ 锚在起床当日 00:00 + 习惯钟点 − 2 h")
    func phaseAnchorsOnLocalDay() {
        let inputs = GoldenDay.inputs()
        let phase = TwoProcessModel.circadianPhase(inputs: inputs)
        #expect(phase == GoldenDay.at(day: 0, hour: 5))
        // 起床落在当地 00:30（夜班）也锚在当日。
        let nightShift = ForecastInputs(
            episodes: [], wakeTime: GoldenDay.at(day: 0, hour: 0.5), habitualWakeSecondsOfDay: 0.5 * 3_600,
            lastWorkoutEnd: nil, timezoneOffset: GoldenDay.offset, usesSteadyStateStart: true
        )
        #expect(TwoProcessModel.circadianPhase(inputs: nightShift) == GoldenDay.at(day: 0, hour: -1.5))
    }
}
