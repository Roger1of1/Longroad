import AgeEngine
import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import InspectCore

/// 第 8 节「SRI 与漏戴」（阶段 7 Task 6）：漏戴夜占比、新旧周 SRI 之差的分布、身体年龄 SRI 项的年数变化——只写比例与差。
@Suite("lr-inspect 第 8 节：SRI 与漏戴")
struct SleepRegularitySectionTests {

    /// 合成历史里去掉 `missing` 这几夜的睡眠（周期与 recovery 照在，模拟「没戴」只少了睡眠记录）。
    private static func analysis(days: Int, missing: Set<Int>) -> InspectAnalysis {
        let history = SyntheticWhoop.documented(days: days)
        let sleeps = history.sleeps.filter { sleep in !missing.contains(Int(sleep.sleepID.rawValue.dropFirst()) ?? -1) }
        let dataset = InspectDataset(
            cycles: history.cycles, sleeps: sleeps,
            recoveries: Dictionary(uniqueKeysWithValues: history.recoveries.map { ($0.cycleID, $0) }),
            appleDailies: history.appleDailies, settlements: [], degradedEvents: [], undecodableDegradedEvents: 0,
            eventCount: 0, rawCounts: [:], storedSnapshot: nil, source: .inMemory
        )
        return InspectAnalysis(
            dataset: dataset,
            options: InspectOptions(sex: .male, ageYears: 35, seed: 1, calibrationSimulations: 100, includesForecastSweep: false)
        )
    }

    @Test("InspectCore 第 8 节：漏戴夜占比、新旧 SRI 周值之差的分布（只写比例与分）")
    func unwornShareAndDifferences() throws {
        // 70 夜里每 7 夜漏 1 夜（第 3、10、17…）：漏戴 10 / 70；旧口径把漏的那夜算清醒 → 新 − 旧 > 0。
        let missing = Set(stride(from: 3, to: 70, by: 7))
        let analysis = Self.analysis(days: 70, missing: missing)
        let summary = SleepRegularitySection.summary(analysis)
        let share = try #require(summary.unwornShare)
        #expect(Self.isApproximately(share, Double(missing.count) / 70))
        #expect(summary.spanDays == 70 - (missing.contains(69) ? 1 : 0))
        let difference = try #require(summary.weeklyDifference)
        #expect(difference.median > 5, "新口径不再把漏戴当清醒：中位差 \(difference.median)")
        let years = try #require(summary.itemYearsChange)
        #expect(years.median < 0, "漏戴不再让身体年龄偏老：\(years.median)")

        // 只写比例与差：不出现任何一周的 SRI 值本身。
        let text = SleepRegularitySection.render(analysis)
        #expect(text.hasPrefix("## 8. SRI 与漏戴"))
        #expect(text.contains("漏戴夜占比：14%"))
        for week in SleepRegularitySection.weeks(analysis) {
            for value in [week.newWeekly, week.legacyWeekly].compactMap({ $0 }) where abs(value) >= 10 {
                #expect(!text.contains(InspectFormat.number(value, 1)), "不列周值 \(value)")
            }
        }
    }

    @Test("全戴着：漏戴 0%，新旧只差栅格（中位差小）；没有主睡眠：写明算不出")
    func fullCoverageAndEmpty() throws {
        let full = SleepRegularitySection.summary(Self.analysis(days: 70, missing: []))
        #expect(full.unwornShare == 0)
        let difference = try #require(full.weeklyDifference)
        #expect(abs(difference.median) < 3)
        let empty = Self.analysis(days: 10, missing: Set(0..<10))
        #expect(SleepRegularitySection.render(empty).contains("没有主睡眠记录"))
    }

    private static func isApproximately(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 1e-12 }
}
