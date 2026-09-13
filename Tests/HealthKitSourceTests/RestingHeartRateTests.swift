import Foundation
import Testing
@testable import HealthKitSource

@Suite("日间静息心率终值")
struct RestingHeartRateTests {

    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return calendar
    }

    private func sample(_ value: Double, hour: Double, uuid: UUID = UUID()) -> RestingHeartRateSample {
        RestingHeartRateSample(
            value: value, startDate: Date(timeIntervalSince1970: hour * 3600), uuid: uuid
        )
    }

    @Test("次日 04:00 之后才返回前一天的终值")
    func waitsUntilNextDayFourAM() {
        let day = Date(timeIntervalSince1970: 0)  // 1970-01-01
        let samples = [sample(58, hour: 10), sample(54, hour: 20)]

        // 当天 22:00 查：还早，Apple 可能继续替换
        let tooEarly = RestingHeartRateReader.finalValue(
            for: day, samples: samples, deleted: [],
            now: Date(timeIntervalSince1970: 22 * 3600), calendar: utc
        )
        #expect(tooEarly == nil)

        // 次日 03:00 查：仍然太早
        let stillEarly = RestingHeartRateReader.finalValue(
            for: day, samples: samples, deleted: [],
            now: Date(timeIntervalSince1970: 27 * 3600), calendar: utc
        )
        #expect(stillEarly == nil)

        // 次日 05:00 查：可以定稿
        let ready = RestingHeartRateReader.finalValue(
            for: day, samples: samples, deleted: [],
            now: Date(timeIntervalSince1970: 29 * 3600), calendar: utc
        )
        #expect(ready == 54)
    }

    @Test("恰好次日 04:00:00 整就能定稿——边界是闭的，从 04:00 起算")
    func exactlyFourAMIsReady() {
        let day = Date(timeIntervalSince1970: 0)
        let samples = [sample(58, hour: 10), sample(54, hour: 20)]

        // 次日 04:00:00 整（hour: 28）：裁定 >= 是对的，此刻必须已能定稿，
        // 不能等到 04:00:01。这条测试专门钉住这个边界，防止有人把
        // 实现里的 >= 悄悄改成 >。
        let value = RestingHeartRateReader.finalValue(
            for: day, samples: samples, deleted: [],
            now: Date(timeIntervalSince1970: 28 * 3600), calendar: utc
        )
        #expect(value == 54)
    }

    @Test("取当日最后一条样本，不是最小值也不是平均值")
    func takesLastSampleOfDay() {
        let day = Date(timeIntervalSince1970: 0)
        let samples = [sample(60, hour: 8), sample(52, hour: 12), sample(56, hour: 21)]
        let value = RestingHeartRateReader.finalValue(
            for: day, samples: samples, deleted: [],
            now: Date(timeIntervalSince1970: 29 * 3600), calendar: utc
        )
        // Apple 的 RHR 是全天滚动估计，越晚越准
        #expect(value == 56)
    }

    @Test("被删除的样本不参与，哪怕它最晚")
    func skipsDeletedSamples() {
        let day = Date(timeIntervalSince1970: 0)
        let staleID = UUID()
        let samples = [
            sample(58, hour: 10),
            sample(99, hour: 22, uuid: staleID),
        ]
        let value = RestingHeartRateReader.finalValue(
            for: day, samples: samples, deleted: [staleID],
            now: Date(timeIntervalSince1970: 29 * 3600), calendar: utc
        )
        #expect(value == 58)
    }

    @Test("当日没有样本返回 nil，不插值")
    func noSamplesYieldsNil() {
        let day = Date(timeIntervalSince1970: 0)
        let value = RestingHeartRateReader.finalValue(
            for: day, samples: [], deleted: [],
            now: Date(timeIntervalSince1970: 29 * 3600), calendar: utc
        )
        #expect(value == nil)
    }

    @Test("其他日期的样本不混入")
    func ignoresOtherDays() {
        let day = Date(timeIntervalSince1970: 0)
        let samples = [
            sample(58, hour: 10),
            sample(44, hour: 30),  // 次日
        ]
        let value = RestingHeartRateReader.finalValue(
            for: day, samples: samples, deleted: [],
            now: Date(timeIntervalSince1970: 53 * 3600), calendar: utc
        )
        #expect(value == 58)
    }

    @Test("全部样本都被删除时返回 nil")
    func allDeletedYieldsNil() {
        let day = Date(timeIntervalSince1970: 0)
        let a = UUID()
        let b = UUID()
        let samples = [sample(58, hour: 10, uuid: a), sample(54, hour: 20, uuid: b)]
        let value = RestingHeartRateReader.finalValue(
            for: day, samples: samples, deleted: [a, b],
            now: Date(timeIntervalSince1970: 29 * 3600), calendar: utc
        )
        #expect(value == nil)
    }
}
