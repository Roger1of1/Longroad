import Foundation
import Testing
import VitalsCore
@testable import HealthKitSource

/// `HealthKitSource.appleDaily(for:window:fetchedAt:)` 的第六个量：日间静息心率终值（阶段 4 Task 6，规格 4.2 / 4.4）。
///
/// 取窗起点（主睡眠 end）所在当地日 D 的 Apple Watch `restingHeartRate` 终值，走 `RestingHeartRateReader.finalValue`：
/// `fetchedAt` 早于 D+1 04:00 为 nil，之后取 D 当日最晚一条。断言都对着假查询层**实际收到的参数**（量、区间、来源）。
@Suite("Apple 日聚合：日间静息心率终值")
struct AppleDailyRestingHeartRateTests {

    private let watch = SourceDescriptor(
        bundleIdentifier: "com.apple.health.A1B2C3D4-0000-1111-2222-333344445555",
        name: "Roger 的 Apple Watch"
    )
    private let phone = SourceDescriptor(bundleIdentifier: "com.apple.Health", name: "iPhone")
    private let whoop = SourceDescriptor(bundleIdentifier: "com.whoop.iphone", name: "WHOOP")

    /// 1970-01-01 06:30 起床到 23:00 入睡的白天窗口（UTC）；D = 1970-01-01，定稿时刻 = 1970-01-02 04:00 = 第 28 小时。
    private let window = Date(timeIntervalSince1970: 6.5 * 3600)..<Date(timeIntervalSince1970: 23 * 3600)

    private func calendar(offsetHours: Double) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: Int(offsetHours * 3600)) ?? .gmt
        return calendar
    }

    private func hour(_ value: Double) -> Date {
        Date(timeIntervalSince1970: value * 3600)
    }

    @Test("终值：次日 04:00 前为 nil，之后取当日最晚样本")
    func finalValueWaitsUntilFourAMThenTakesLatestOfDay() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone])
        // 假查询层不按区间过滤：D 当日两条（10:00 的 58、20:00 的 54）加一条次日 06:00 的 44，
        // 次日那条必须被终值的「当日」过滤挡在外面，不能因为它最晚就被取走。
        await fake.setSamples([(hour(10), 58), (hour(20), 54), (hour(30), 44)])
        let source = HealthKitSource(querying: fake, calendar: calendar(offsetHours: 0))
        try await source.refreshSourceCache()

        let tooEarly = try await source.appleDaily(for: CycleID("1"), window: window, fetchedAt: hour(27.99))
        #expect(tooEarly.restingHeartRate == nil)

        let atFinalize = try await source.appleDaily(for: CycleID("1"), window: window, fetchedAt: hour(28))
        #expect(atFinalize.restingHeartRate == 54)

        // 查的是窗起点所在当地日 [D 00:00, D+1 00:00)，不是窗口本身。
        #expect(await fake.lastSamplesQuantity == .restingHeartRate)
        #expect(await fake.lastSamplesRange == hour(0)..<hour(24))
    }

    @Test("当地日按注入的日历取：+09:00 下窗起点 06:30Z 是当地 15:30，D 从当地零点（−9 h）起")
    func dayBoundaryFollowsInjectedCalendar() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch])
        // 当地 D 的 08:00（= −1:00Z）一条 57、当地 D 的 23:00（= 14:00Z）一条 51、当地 D+1 的 01:00（= 16:00Z）一条 45。
        // 按 UTC 取日：D = [0 h, 24 h)，最晚的是 45，且定稿时刻是 28 h（19 h 时还是 nil）——两处都会红。
        await fake.setSamples([(hour(-1), 57), (hour(14), 51), (hour(16), 45)])
        let source = HealthKitSource(querying: fake, calendar: calendar(offsetHours: 9))
        try await source.refreshSourceCache()

        // 当地 D+1 04:00 = 19:00Z：此刻恰好定稿。
        let record = try await source.appleDaily(for: CycleID("1"), window: window, fetchedAt: hour(19))

        #expect(record.restingHeartRate == 51)
        #expect(await fake.lastSamplesRange == hour(-9)..<hour(15))
    }

    @Test("只取 Apple Watch 来源，com.whoop.iphone 写入的 RHR 被排除")
    func onlyAppleWatchSourceIsQueried() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone, whoop])
        await fake.setSamples([(hour(12), 60)])
        let source = HealthKitSource(querying: fake, calendar: calendar(offsetHours: 0))
        try await source.refreshSourceCache()

        let record = try await source.appleDaily(for: CycleID("1"), window: window, fetchedAt: hour(31))

        #expect(record.restingHeartRate == 60)
        // WHOOP 每天往 Health 写一条**睡眠期** RHR（规格 4.5），与 Apple 的清醒期 RHR 不是同一个量；混进来就是拿 WHOOP 比 WHOOP。
        #expect(await fake.lastSamplesSources == [watch])
        #expect(await fake.allowedSourcesByQuantity[.restingHeartRate] == nil)   // 走 samples，不走统计查询
    }

    @Test("没有 Apple Watch 来源时日间 RHR 为 nil，且不发起样本查询")
    func missingWatchSourceYieldsNilWithoutQuery() async throws {
        // 只有 WHOOP 写的 RHR：白名单过滤后没有来源。假查询层照样有样本，按「压成有值」的实现会拿到 60。
        let fake = FakeHealthQuerying(availableSources: [phone, whoop])
        await fake.setSamples([(hour(12), 60)])
        let source = HealthKitSource(querying: fake, calendar: calendar(offsetHours: 0))
        try await source.refreshSourceCache()

        let record = try await source.appleDaily(for: CycleID("1"), window: window, fetchedAt: hour(31))

        #expect(record.restingHeartRate == nil)
        #expect(await fake.lastSamplesQuantity == nil)
    }
}
