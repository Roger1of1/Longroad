import AppCore
import AppPresentation
import Foundation
import Ingestion
import Testing

/// 设置页「WHOOP Device Changes」（阶段 6 裁定 R-P6-15）：列表按当地日去重、降序；模型拒绝晚于今天的日期；每次增删恰好写一次。
@Suite("换设备列表与模型")
@MainActor
struct HardwareChangeListTests {

    private static let shanghai: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? TimeZone(secondsFromGMT: 8 * 3_600) ?? .gmt
        return calendar
    }()

    private static func local(_ year: Int, _ month: Int, _ day: Int, _ hour: Int) throws -> Date {
        try #require(shanghai.date(from: DateComponents(year: year, month: month, day: day, hour: hour)))
    }

    private static func model(_ settings: FakeSettingsPort, now: Date) -> ProfileSettingsModel {
        ProfileSettingsModel(settings: settings, health: FakeHealthAccessPort(), calendar: shanghai, now: { now })
    }

    private static let tokyoZone: TimeZone = TimeZone(identifier: "Asia/Tokyo") ?? TimeZone(secondsFromGMT: 9 * 3_600) ?? .gmt

    /// 东京当地公历的某一钟点。
    private static func tokyo(_ year: Int, _ month: Int, _ day: Int, _ hour: Int) throws -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = tokyoZone
        return try #require(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)))
    }

    @Test("换设备日：同一当地日只显示一条；显示降序")
    func listIsDedupedAndDescending() throws {
        let calendar = Self.shanghai
        var settings = ProfileSettings()
        settings.whoopHardwareChanges = [
            try Self.local(2026, 3, 2, 12), try Self.local(2026, 9, 14, 8), try Self.local(2025, 11, 30, 12), try Self.local(2026, 9, 14, 21),
        ]
        let days = HardwareChangeList.days(in: settings, calendar: calendar)
        #expect(days == [
            HardwareChangeDay(year: 2026, month: 9, day: 14), HardwareChangeDay(year: 2026, month: 3, day: 2),
            HardwareChangeDay(year: 2025, month: 11, day: 30),
        ])
        #expect(HardwareChangeList.days(in: ProfileSettings(), calendar: calendar).isEmpty)
    }

    @Test("换设备日：模型拒绝晚于今天的日期（今天可以）")
    func modelRejectsFutureDays() throws {
        let now = try Self.local(2026, 10, 7, 9)
        let settings = FakeSettingsPort()
        let model = Self.model(settings, now: now)

        #expect(!HardwareChangeList.accepts(HardwareChangeDay(year: 2026, month: 10, day: 8), today: HardwareChangeDay(year: 2026, month: 10, day: 7)))
        #expect(HardwareChangeList.accepts(HardwareChangeDay(year: 2026, month: 10, day: 7), today: HardwareChangeDay(year: 2026, month: 10, day: 7)))

        // 明天（哪怕只晚几个钟头，跨过当地零点）：拒绝、不写。
        #expect(!model.canAddHardwareChange(on: try Self.local(2026, 10, 8, 0)))
        #expect(!model.addHardwareChange(on: try Self.local(2026, 10, 8, 0)))
        #expect(settings.calls.isEmpty)
        #expect(settings.profileSettings.whoopHardwareChanges.isEmpty)

        // 今天晚些时候：接受，存当地 12:00。
        #expect(model.addHardwareChange(on: try Self.local(2026, 10, 7, 23)))
        #expect(settings.profileSettings.whoopHardwareChanges == [try Self.local(2026, 10, 7, 12)])
        #expect(model.latestSelectableDate == now)
    }

    @Test("换设备日：每次增删恰好调用一次 updateProfileSettings（同日重复、删没有的不写）")
    func everyEditWritesExactlyOnce() throws {
        let settings = FakeSettingsPort()
        settings.profileSettings = ProfileSettings(isRegularlyTrained: true, lifeTableRegion: "JP")
        let model = Self.model(settings, now: try Self.local(2026, 10, 7, 9))
        let march = HardwareChangeDay(year: 2026, month: 3, day: 2)
        let september = HardwareChangeDay(year: 2026, month: 9, day: 14)

        #expect(model.addHardwareChange(on: try Self.local(2026, 3, 2, 18)))
        #expect(settings.calls == ["updateProfileSettings"])
        #expect(model.addHardwareChange(on: try Self.local(2026, 9, 14, 7)))
        #expect(settings.calls.count == 2)
        #expect(model.hardwareChangeDays == [september, march])
        #expect(model.date(for: september) == (try Self.local(2026, 9, 14, 12)))

        // 同一当地日再加：不写。
        #expect(!model.canAddHardwareChange(on: try Self.local(2026, 9, 14, 22)))
        #expect(!model.addHardwareChange(on: try Self.local(2026, 9, 14, 22)))
        #expect(settings.calls.count == 2)

        // 删一天（列表左滑，下标 0 = 九月）：写一次，只删那一天，其余设置项原样。
        #expect(model.removeHardwareChanges(at: IndexSet([0])))
        #expect(settings.calls.count == 3)
        #expect(model.hardwareChangeDays == [march])
        #expect(settings.profileSettings.isRegularlyTrained && settings.profileSettings.lifeTableRegion == "JP")

        // 删没有的（下标越界）：不写。
        #expect(!model.removeHardwareChanges(at: IndexSet([1])))
        #expect(settings.calls.count == 3)

        // 列表左滑删（按显示下标）：一次删完、写一次。
        #expect(model.addHardwareChange(on: try Self.local(2026, 9, 14, 7)))
        #expect(settings.calls.count == 4)
        #expect(model.removeHardwareChanges(at: IndexSet([0, 1])))
        #expect(settings.calls.count == 5)
        #expect(model.hardwareChangeDays.isEmpty)
        #expect(!model.removeHardwareChanges(at: IndexSet([3])))
        #expect(settings.calls.count == 5)
    }

    @Test("换设备日：手机设成和历时按公历日登记（平成年间的日子不被当成令和而拒绝，也不挪到别的年份）")
    func japaneseDeviceCalendarKeepsGregorianDays() throws {
        var japanese = Calendar(identifier: .japanese)
        japanese.timeZone = Self.tokyoZone
        let now = try Self.tokyo(2026, 10, 16, 9)
        let settings = FakeSettingsPort()
        let model = ProfileSettingsModel(settings: settings, health: FakeHealthAccessPort(), calendar: japanese, now: { now })
        let april2019 = HardwareChangeDay(year: 2019, month: 4, day: 15)
        let august1996 = HardwareChangeDay(year: 1996, month: 8, day: 1)

        // 2019-04-15 在和历里是平成 31 年：改前当成 (31, 4, 15) 晚于今天 (8, 10, 16) 而拒绝。
        #expect(model.canAddHardwareChange(on: try Self.tokyo(2019, 4, 15, 18)))
        #expect(model.addHardwareChange(on: try Self.tokyo(2019, 4, 15, 18)))
        // 1996-08-01 是平成 8 年：改前存成令和 8 年即 2026-08-01 的 12:00。
        #expect(model.addHardwareChange(on: try Self.tokyo(1996, 8, 1, 7)))
        #expect(settings.calls.count == 2)
        let stored = [try Self.tokyo(1996, 8, 1, 12), try Self.tokyo(2019, 4, 15, 12)]
        #expect(settings.profileSettings.whoopHardwareChanges == stored)
        #expect(model.hardwareChangeDays == [april2019, august1996])
        #expect(model.date(for: april2019) == stored[1])
    }
}
