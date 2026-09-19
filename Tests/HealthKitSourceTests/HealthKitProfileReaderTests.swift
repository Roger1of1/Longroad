#if canImport(HealthKit)
import Foundation
import HealthKit
import ModelEngine
import Testing
@testable import HealthKitSource

@Suite("HealthKit 档案读取：性别映射与经期中位间隔")
struct HealthKitProfileReaderTests {

    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }

    private func day(_ offset: Int) -> Date {
        Date(timeIntervalSince1970: TimeInterval(offset) * 86_400)
    }

    @Test("HealthProfileReader 把 notSet 性别映射为 nil")
    func notSetSexIsNil() {
        #expect(HealthKitProfileReader.sex(from: .notSet) == nil)
        #expect(HealthKitProfileReader.sex(from: .other) == nil)
        #expect(HealthKitProfileReader.sex(from: .female) == .female)
        #expect(HealthKitProfileReader.sex(from: .male) == .male)
    }

    @Test("≥2 次经期起点取相邻间隔的中位数；不足 2 次为 nil")
    func medianOfConsecutiveIntervals() {
        #expect(HealthKitProfileReader.medianCycleLengthDays(cycleStarts: [], calendar: utc) == nil)
        #expect(HealthKitProfileReader.medianCycleLengthDays(cycleStarts: [day(0)], calendar: utc) == nil)
        // 间隔 28、30 → 中位 29；三个起点、两个间隔，中位取平均。
        #expect(
            HealthKitProfileReader.medianCycleLengthDays(
                cycleStarts: [day(0), day(28), day(58)], calendar: utc
            ) == 29
        )
        // 间隔 27、31、28 → 排序 27、28、31 → 中位 28。乱序传入也一样。
        #expect(
            HealthKitProfileReader.medianCycleLengthDays(
                cycleStarts: [day(58), day(0), day(27), day(86)], calendar: utc
            ) == 28
        )
    }

    @Test("同一天多条起点样本只算一次")
    func sameDayStartsAreDeduplicated() {
        // 第 0 天两条（两个来源各写一条），第 28 天一条 → 只有一个间隔 28，而不是 0 与 28 的中位 14。
        let starts = [day(0), day(0).addingTimeInterval(3600), day(28)]
        #expect(HealthKitProfileReader.medianCycleLengthDays(cycleStarts: starts, calendar: utc) == 28)
    }
}
#endif
