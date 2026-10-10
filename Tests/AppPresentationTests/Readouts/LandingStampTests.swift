import Foundation
import Insights
import Testing
import VitalsCore
@testable import AppPresentation

/// 通知落点卡片的日子（Field Notebook 第 3 步；D-UI-10 第 15 条：只写日期能从 id 推出的部分）：周报是那一周的星期日，Apple 夜的急性提醒是
/// 那一夜的锚点日，WHOOP 的周期号与认不出的 id 没有。前缀与 AppCore 的常量一致由调用方保证（这里照抄字面，探测包不链接 AppCore）。
@Suite("Readouts：落点卡片的日子 LandingStamp")
struct LandingStampTests {

    private static let weekly = "weekly."
    private static let acute = "acute."

    private static func stamp(_ id: String) -> LandingStamp? {
        LandingStamp.make(notificationID: id, weeklyPrefix: weekly, acutePrefix: acute)
    }

    @Test("周报：周序号所在那一周的星期日（纪元第 0 周的星期日是 2020-01-12）")
    func weeklyIsThatSunday() {
        #expect(Self.stamp("weekly.0") == .weekly(sunday: LocalDay(year: 2020, month: 1, day: 12)))
        #expect(Self.stamp("weekly.351") == .weekly(sunday: LocalDay(year: 2026, month: 10, day: 4)))
        #expect(Self.stamp("weekly.352")?.day == LocalDay(year: 2026, month: 10, day: 11))
    }

    @Test("急性：Apple 夜写那一夜的锚点日；WHOOP 的周期号推不出日子")
    func acuteOnlyForAppleNights() {
        let apple = AppleNightRecord.cycleIDPrefix + "2026-10-08"
        #expect(Self.stamp("acute." + apple) == .night(anchorDay: LocalDay(year: 2026, month: 10, day: 8)))
        #expect(Self.stamp("acute.4f1c2b9e-1d2a-4b5c-9e8f-0123456789ab") == nil)
        #expect(Self.stamp("acute.") == nil)
    }

    @Test("坏的 id：负号、加号、太长的周序号、非法日期、格式不对、走动提醒与别的前缀，都没有日子")
    func malformedIDsHaveNoStamp() {
        let rejected = [
            "weekly.", "weekly.-1", "weekly.+5", "weekly.12a", "weekly.123456", "weekly.99999999999999999999",
            "acute.aw-2026-02-30", "acute.aw-2026-1-08", "acute.aw-26-10-08", "acute.aw-2026-10-08x", "acute.aw-2026/10/08",
            "acute.aw-２０２６-10-08", "focus.walk.1", "", "weekly",
        ]
        for id in rejected {
            #expect(Self.stamp(id) == nil, "\(id)")
        }
        #expect(LandingStamp.make(notificationID: "weekly.3", weeklyPrefix: "", acutePrefix: "") == nil, "空前缀不认")
    }

    @Test("当地零点：公历、按给的时区")
    func startOfDayInTimeZone() throws {
        let zone = try #require(TimeZone(secondsFromGMT: -4 * 3_600))
        let date = try #require(LandingStamp.weekly(sunday: LocalDay(year: 2026, month: 10, day: 4)).startOfDay(in: zone))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .weekday], from: date)
        #expect(parts.year == 2026 && parts.month == 10 && parts.day == 4 && parts.hour == 0 && parts.minute == 0)
        #expect(parts.weekday == 1, "星期日")
    }
}
