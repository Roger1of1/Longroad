import Foundation
import Testing
import VitalsCore
@testable import HealthKitSource

/// `HealthKitSource.menstrualPeriodStarts(from:to:)`：流量非 none 的记录日 → 相隔 ≤ 7 天的并成一次经期 → 取首日（阶段 3 Task 2）。
@Suite("月经锚点：经期首日合并")
struct MenstrualPeriodStartsTests {

    private func day(_ offset: Int) -> Date {
        Date(timeIntervalSince1970: TimeInterval(offset) * 86_400)
    }

    @Test("连续记录日合并为一次经期、取首日；相隔 ≤ 7 天（漏记）仍是同一次；> 7 天是下一次；乱序与重复输入不影响")
    func consecutiveDaysMergeIntoOnePeriod() {
        // 第一次经期：0、1、2、4（漏记第 3 天）；第二次：29、30、31；第三次：58
        let days = [day(30), day(0), day(4), day(1), day(29), day(2), day(31), day(58), day(58)]
        #expect(HealthKitSource.periodStarts(flowDays: days) == [day(0), day(29), day(58)])
        // 恰好相隔 7 天仍合并；8 天切开
        #expect(HealthKitSource.periodStarts(flowDays: [day(0), day(7)]) == [day(0)])
        #expect(HealthKitSource.periodStarts(flowDays: [day(0), day(8)]) == [day(0), day(8)])
        #expect(HealthKitSource.periodStarts(flowDays: []) == [])
        #expect(HealthKitSource.periodMergeGap == 7 * 86_400)
    }

    @Test("menstrualPeriodStarts 把区间原样传给查询层、不需要来源缓存，返回合并后的首日")
    func sourceForwardsRangeAndMerges() async throws {
        let fake = FakeHealthQuerying(availableSources: [])
        await fake.setFlowDays([day(10), day(11), day(12), day(40), day(41)])
        let source = HealthKitSource(querying: fake)   // 不调 refreshSourceCache()

        let starts = try await source.menstrualPeriodStarts(from: day(0), to: day(60))
        #expect(starts == [day(10), day(40)])
        #expect(await fake.lastFlowDaysRange == day(0)..<day(60))
    }
}

#if canImport(HealthKit)
import HealthKit

@Suite("HealthKitQuerying.flowDays：样本区间展开为当地日")
struct HealthKitQueryingFlowDaysTests {

    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }

    private func date(_ dayOffset: Double) -> Date {
        Date(timeIntervalSince1970: dayOffset * 86_400)
    }

    @Test("流量 none 的样本不计；跨多天的样本逐日展开；同一天多条去重；upTo 之后的日子不计；结果升序")
    func spansExpandToDays() {
        let none = HKCategoryValueVaginalBleeding.none.rawValue
        let light = HKCategoryValueVaginalBleeding.light.rawValue
        let unspecified = HKCategoryValueVaginalBleeding.unspecified.rawValue
        let spans: [(start: Date, end: Date, value: Int)] = [
            (date(5.3), date(5.3), light),          // 第 5 天一条
            (date(5.6), date(5.6), unspecified),    // 第 5 天第二条（unspecified 也算有流量）
            (date(2.0), date(4.5), light),          // 跨第 2…4 天
            (date(9.0), date(9.0), none),           // none 不计
            (date(20.0), date(23.0), light),        // 只有第 20 天在 upTo 之前
        ]
        let days = HealthKitQuerying.flowDays(spans: spans, calendar: utc, upTo: date(21))
        #expect(days == [date(2), date(3), date(4), date(5), date(20)])
    }
}
#endif
