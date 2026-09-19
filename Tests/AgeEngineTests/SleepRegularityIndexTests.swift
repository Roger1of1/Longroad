import Foundation
import Testing
import ModelEngine
import VitalsCore
@testable import AgeEngine

/// SRI 的 7 天窗定义（8 个当地日、7 对）与 4 周平滑（规格 6.3 SRI 行）。
@Suite("SleepRegularityIndex")
struct SleepRegularityIndexTests {

    /// 固定偏移 +8 h 的当地日历；day 0 = 2026-03-01 当地 00:00。
    private let calendar = Calendar.deterministic(offset: 8 * 3_600)
    private let day0 = Date(timeIntervalSince1970: 1_772_294_400)   // 2026-03-01T00:00:00+08:00

    private func at(day: Int, hour: Double) -> Date {
        day0.addingTimeInterval(Double(day) * 86_400 + hour * 3_600)
    }

    /// 一条从 day/hour 起、持续 hours 小时的记录。
    private func sleep(_ id: String, day: Int, hour: Double, hours: Double, isNap: Bool = false) -> SleepRecord {
        let start = at(day: day, hour: hour)
        return SleepRecord(
            sleepID: SleepID(id), start: start, end: start.addingTimeInterval(hours * 3_600), timezoneOffset: 8 * 3_600,
            isNap: isNap, scoreState: .scored, totalSleepTime: hours * 3_600, remTime: nil, slowWaveTime: nil, awakeTime: nil,
            respiratoryRate: nil, sleepNeeded: nil, updatedAt: start
        )
    }

    /// weekEnding 取 day 7 的中午，验证按当地日边界取整。
    private var weekEnding: Date { at(day: 7, hour: 12) }

    @Test("SRI 完全规律为 100、完全随机接近 0——合成 8 天")
    func perfectlyRegularAndRandom() throws {
        // 每晚 23:00 → 次日 07:00，从 day −1 到 day 7 共 9 条，8 天状态逐分钟相同
        let regular = (-1...7).map { sleep("n\($0)", day: $0, hour: 23, hours: 8) }
        #expect(try #require(SleepRegularityIndex.weekly(sleeps: regular, weekEnding: weekEnding, calendar: calendar)) == 100)

        // 偶数日睡 00:00–12:00、奇数日睡 06:00–18:00：相邻日同态 12 h / 24 h → p = 0.5 → SRI = 0
        let half = (0...7).map { day in
            day.isMultiple(of: 2) ? sleep("e\(day)", day: day, hour: 0, hours: 12) : sleep("o\(day)", day: day, hour: 6, hours: 12)
        }
        #expect(isApproximatelyEqual(try #require(SleepRegularityIndex.weekly(sleeps: half, weekEnding: weekEnding, calendar: calendar)), 0, tolerance: 1e-9))

        // 偶数日睡 00:00–12:00、奇数日睡 12:00–24:00：完全互补 → −100
        let complementary = (0...7).map { day in
            day.isMultiple(of: 2) ? sleep("e\(day)", day: day, hour: 0, hours: 12) : sleep("o\(day)", day: day, hour: 12, hours: 12)
        }
        #expect(try #require(SleepRegularityIndex.weekly(sleeps: complementary, weekEnding: weekEnding, calendar: calendar)) == -100)
    }

    @Test("SRI 有效日 <5 为 nil、缺一对只缩分母")
    func validDaysAndMissingPairs() throws {
        // 日内记录 01:00–07:00 只让当日有效：4 天 → nil，5 天 → 有值
        let four = (0..<4).map { sleep("d\($0)", day: $0, hour: 1, hours: 6) }
        #expect(SleepRegularityIndex.weekly(sleeps: four, weekEnding: weekEnding, calendar: calendar) == nil)
        let five = (0..<5).map { sleep("d\($0)", day: $0, hour: 1, hours: 6) }
        #expect(try #require(SleepRegularityIndex.weekly(sleeps: five, weekEnding: weekEnding, calendar: calendar)) == 100)

        // day 3 无记录：对 (2,3)、(3,4) 剔除，其余 5 对完全一致 → 仍 100（若把 day 3 当全醒计入会 < 100）
        let gap = (0...7).filter { $0 != 3 }.map { sleep("d\($0)", day: $0, hour: 1, hours: 6) }
        #expect(try #require(SleepRegularityIndex.weekly(sleeps: gap, weekEnding: weekEnding, calendar: calendar)) == 100)

        // 小睡不让日子有效：day 3 只有小睡 → 仍按缺日处理（小睡只影响状态、不影响有效性）
        let napOnly = gap + [sleep("nap3", day: 3, hour: 14, hours: 1, isNap: true)]
        #expect(try #require(SleepRegularityIndex.weekly(sleeps: napOnly, weekEnding: weekEnding, calendar: calendar)) == 100)
        // day 2 有效且午睡 14:00–15:00，day 1 / day 3 无午睡 → 两对各 60 分钟不一致：SRI = 200 × (10080 − 120)/10080 − 100
        let regular = (0...7).map { sleep("d\($0)", day: $0, hour: 1, hours: 6) }
        let withNap = regular + [sleep("nap2", day: 2, hour: 14, hours: 1, isNap: true)]
        #expect(isApproximatelyEqual(
            try #require(SleepRegularityIndex.weekly(sleeps: withNap, weekEnding: weekEnding, calendar: calendar)),
            97.61904761904762, tolerance: 1e-9
        ))
    }

    @Test("窗外记录不计；输入顺序无关；跨午夜记录按当地日切分")
    func windowAndOrderAndMidnight() throws {
        let regular = (-1...7).map { sleep("n\($0)", day: $0, hour: 23, hours: 8) }
        // 窗前一周与窗后一天的乱七八糟记录不影响
        let noise = [sleep("old", day: -10, hour: 3, hours: 10), sleep("future", day: 8, hour: 0, hours: 12)]
        #expect(try #require(SleepRegularityIndex.weekly(sleeps: regular + noise, weekEnding: weekEnding, calendar: calendar)) == 100)
        // 逆序输入同值
        #expect(try #require(SleepRegularityIndex.weekly(sleeps: (regular + noise).reversed(), weekEnding: weekEnding, calendar: calendar)) == 100)
        // day 7 的夜（23:00 起）晚一小时入睡 → 对 (6,7) 有 60 分钟不一致
        var shifted = regular
        shifted[8] = sleep("n7", day: 7, hour: 24, hours: 7)
        #expect(isApproximatelyEqual(
            try #require(SleepRegularityIndex.weekly(sleeps: shifted, weekEnding: weekEnding, calendar: calendar)),
            200 * Double(7 * 1_440 - 60) / Double(7 * 1_440) - 100, tolerance: 1e-9
        ))
    }

    @Test("SRI 4 周平滑与截断 [60, 95]")
    func smoothing() {
        #expect(SleepRegularityIndex.smoothed(weekly: []) == nil)
        #expect(SleepRegularityIndex.smoothed(weekly: [80, 80, 80]) == nil)
        #expect(SleepRegularityIndex.smoothed(weekly: [70, 80, 90, 100]) == 85)
        #expect(SleepRegularityIndex.smoothed(weekly: [100, 100, 100, 100]) == 95)
        #expect(SleepRegularityIndex.smoothed(weekly: [50, 55, 60, 65]) == 60)
        #expect(SleepRegularityIndex.smoothed(weekly: [-100, 0, 0, 0, 0]) == 60)
        // 只取最近 4 个
        #expect(SleepRegularityIndex.smoothed(weekly: [0, 80, 80, 80, 80]) == 80)
        #expect(SleepRegularityIndex.smoothed(weekly: [0, 0, 0, 84, 88, 92, 76]) == 85)
    }
}
