import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import AppCore

/// 跨时区之后的预报输入（规格 10.3「TRAVEL 期间相位按标签持续天数线性过渡到新时区的习惯起床时刻」，SceneEngine 3.6.0）：
/// 习惯起床 / 入睡按各夜**自己的**当地钟点取中位，相位过渡由同一份睡眠记录的偏移推出。
@Suite("预报输入：跨时区（各夜自己的钟点、TRAVEL 相位过渡）")
struct ForecastTravelInputsTests {

    /// 第 `endDay` 天、偏移 `offsetHours` 的当地 07:00 醒来、前一晚 23:00 入睡的一夜。`Fixture.at` 是 +08:00 的钟点：
    /// 偏移 o 的当地 07:00 = 同一日 +08:00 的 07:00 再晚 (8 − o) 小时。
    static func night(endDay: Int, offsetHours: Double) -> SleepRecord {
        let end = Fixture.at(day: endDay, hour: 7 + (8 - offsetHours))
        return SleepRecord(
            sleepID: SleepID("n\(endDay)"), start: end.addingTimeInterval(-8 * 3_600), end: end, timezoneOffset: offsetHours * 3_600,
            isNap: false, scoreState: .scored, totalSleepTime: nil, remTime: nil, slowWaveTime: nil, awakeTime: nil,
            respiratoryRate: nil, sleepNeeded: nil, updatedAt: end
        )
    }

    /// 第 −16…−3 天在伦敦（+00:00），第 −2…0 天在北京（+08:00）。
    static let sleeps: [SleepRecord] = (-16...0).map { day in
        let offsetHours: Double = day < -2 ? 0 : 8
        return ForecastTravelInputsTests.night(endDay: day, offsetHours: offsetHours)
    }

    @Test("习惯起床 / 入睡按各夜自己的钟点：伦敦的 07:00 不会被换算成北京的 15:00 混进中位")
    func habitualClockUsesEachNightsOwnOffset() {
        let now = Fixture.at(day: 0, hour: 9)
        // 两边都写成 TimeInterval：`#expect` 里可选的 Double 对整数字面量会走 AnyHashable，值相等也判不等。
        let wake: TimeInterval = 7 * 3_600
        let bedtime: TimeInterval = 23 * 3_600
        #expect(SceneInputsBuilder.habitualWakeSecondsOfDay(sleeps: Self.sleeps, now: now, calendar: Fixture.calendar) == wake)
        #expect(SceneInputsBuilder.habitualBedtimeSecondsOfDay(sleeps: Self.sleeps, now: now, calendar: Fixture.calendar) == bedtime)
        // 不跨时区（各夜偏移 = 日历偏移）时与按日历换算相同。
        let home = (-6...0).map { Self.night(endDay: $0, offsetHours: 8) }
        let byCalendar = home.map { SceneInputsBuilder.secondsOfDay($0.end, calendar: Fixture.calendar) }
        #expect(byCalendar.allSatisfy { $0 == wake })
        #expect(SceneInputsBuilder.habitualWakeSecondsOfDay(sleeps: home, now: now, calendar: Fixture.calendar) == wake)
    }

    @Test("预报输入带上相位过渡：东飞 +8 h 落地第 3 天，落后 +8 h、按 7 天收；不跨时区为 nil")
    func forecastInputsCarryTravel() throws {
        let main = try #require(Self.sleeps.last)
        let inputs = try #require(SceneInputsBuilder.forecastInputs(
            sleeps: Self.sleeps, mainSleep: main, firstHeartRateAt: nil, habitualWakeSecondsOfDay: 7 * 3_600,
            lastWorkoutEnd: nil, timezoneOffset: Fixture.offset
        ))
        let travel = try #require(inputs.travel)
        #expect(travel.start == Self.night(endDay: -2, offsetHours: 8).end)
        #expect(travel.initialLag == 8 * 3_600)
        #expect(travel.transitionDays == 7)
        // 期望值先算成显式类型的常量（写在 `#expect` 里，这一行类型检查超时，Mac 第六轮同类问题）。
        let shareLeft: Double = 1 - 2.0 / 7
        let expectedLag: TimeInterval = 28_800 * shareLeft
        #expect(abs(travel.remainingLag(at: inputs.wakeTime) - expectedLag) < 1e-6)

        let home = (-6...0).map { Self.night(endDay: $0, offsetHours: 8) }
        let settled = try #require(SceneInputsBuilder.forecastInputs(
            sleeps: home, mainSleep: home.last, firstHeartRateAt: nil, habitualWakeSecondsOfDay: 7 * 3_600,
            lastWorkoutEnd: nil, timezoneOffset: Fixture.offset
        ))
        #expect(settled.travel == nil)
    }
}
