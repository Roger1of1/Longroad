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

    @Test("A characteristic or date-of-birth read on a locked device throws protectedDataUnavailable, never nil; no date of birth is nil, other errors as they are (research HK-1)")
    func lockedProfileReadsAreNormalized() throws {
        let locked = HKError(.errorDatabaseInaccessible)
        let denied = HKError(.errorAuthorizationDenied)
        #expect(throws: HealthSourceError.protectedDataUnavailable) {
            try HealthKitProfileReader.normalizingLock { () throws -> HKBiologicalSex in throw locked }
        }
        #expect(throws: denied) {
            try HealthKitProfileReader.normalizingLock { () throws -> HKBiologicalSex in throw denied }
        }
        #expect(try HealthKitProfileReader.normalizingLock { HKWheelchairUse.yes } == .yes)

        #expect(throws: HealthSourceError.protectedDataUnavailable) {
            try HealthKitProfileReader.dateOfBirthOutcome { throw locked }
        }
        #expect(throws: denied) { try HealthKitProfileReader.dateOfBirthOutcome { throw denied } }
        #expect(try HealthKitProfileReader.dateOfBirthOutcome { throw HKError(.errorNoData) } == nil)
        let born = DateComponents(year: 1990, month: 1, day: 1)
        #expect(try HealthKitProfileReader.dateOfBirthOutcome { born } == born)
    }
}
#endif
