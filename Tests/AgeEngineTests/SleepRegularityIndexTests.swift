import Foundation
import Testing
import ModelEngine
import VitalsCore
@testable import AgeEngine

/// SRI 的 7 天窗（8 个睡眠日、7 对）与 4 周平滑（规格 6.3 SRI 行）。阶段 7 Task 6（AgeEngine 3.4.0，裁定 R-P7-7）：
/// 睡眠日 = 当地正午到次日正午，覆盖 = 该睡眠日有非小睡记录（夜锚点日），只比较两日都覆盖的相邻对，可比对 < 4 → nil。
@Suite("SleepRegularityIndex")
struct SleepRegularityIndexTests {

    /// 固定偏移 +8 h 的当地日历；day 0 = 2026-03-01 当地 00:00。
    private let calendar = Calendar.deterministic(offset: 8 * 3_600)
    private let day0 = Date(timeIntervalSince1970: 1_772_294_400)   // 2026-03-01T00:00:00+08:00

    private func at(day: Int, hour: Double) -> Date {
        day0.addingTimeInterval(Double(day) * 86_400 + hour * 3_600)
    }

    /// 一条从 day/hour 起、持续 hours 小时的记录（`offsetHours` 是记录自己的时区）。
    private func sleep(
        _ id: String, day: Int, hour: Double, hours: Double, isNap: Bool = false, offsetHours: Double = 8
    ) -> SleepRecord {
        let start = at(day: day, hour: hour)
        return SleepRecord(
            sleepID: SleepID(id), start: start, end: start.addingTimeInterval(hours * 3_600), timezoneOffset: offsetHours * 3_600,
            isNap: isNap, scoreState: .scored, totalSleepTime: hours * 3_600, remTime: nil, slowWaveTime: nil, awakeTime: nil,
            respiratoryRate: nil, sleepNeeded: nil, updatedAt: start
        )
    }

    /// weekEnding 取 day 7 的中午：窗口是锚点 day 0 … day 7 的 8 个睡眠日 = [day 0 12:00, day 8 12:00)。
    private var weekEnding: Date { at(day: 7, hour: 12) }

    /// 规律者：锚点 `nights` 的每一夜 23:00 → 次日 07:00。
    private func regular(nights: some Sequence<Int>) -> [SleepRecord] {
        nights.map { sleep("n\($0)", day: $0, hour: 23, hours: 8) }
    }

    private func weekly(_ sleeps: [SleepRecord]) -> Double? {
        SleepRegularityIndex.weekly(sleeps: sleeps, weekEnding: weekEnding, calendar: calendar)
    }

    // MARK: - 覆盖与漏戴

    @Test("完全规律、全覆盖 → 100（窗前一夜与窗后的记录不影响）")
    func regularFullCoverageIsHundred() throws {
        let sleeps = regular(nights: -1...7)
        #expect(try #require(weekly(sleeps)) == 100)
        let coverage = SleepRegularityIndex.coverage(sleeps: sleeps, weekEnding: weekEnding, calendar: calendar)
        #expect(coverage.coveredDays == 8 && coverage.comparablePairs == 7)
        // 窗前一周与窗后的乱七八糟记录不影响；逆序输入同值。
        let noise = [sleep("old", day: -10, hour: 3, hours: 10), sleep("future", day: 9, hour: 0, hours: 12)]
        #expect(try #require(weekly(sleeps + noise)) == 100)
        #expect(try #require(weekly((sleeps + noise).reversed())) == 100)
    }

    @Test("完全规律、漏 1 晚 → 100（3.3.0 的日历日口径 ≈ 81，审计复现）")
    func oneMissedNightStaysHundred() throws {
        let sleeps = regular(nights: (-1...7).filter { $0 != 4 })
        #expect(try #require(weekly(sleeps)) == 100)
        let coverage = SleepRegularityIndex.coverage(sleeps: sleeps, weekEnding: weekEnding, calendar: calendar)
        #expect(coverage.coveredDays == 7 && coverage.comparablePairs == 5)
        let legacy = try #require(SleepRegularityIndex.legacyCalendarDayWeekly(sleeps: sleeps, weekEnding: weekEnding, calendar: calendar))
        #expect(abs(legacy - 81) <= 1, "3.3.0 \(legacy)")
    }

    @Test("完全规律、漏 2 晚（不相邻）→ 100；两晚都在窗内部时只剩 3 对 → nil（可比对 ≥ 4 的门）")
    func twoMissedNightsStayHundred() throws {
        // 漏锚点 0 与 3：去掉 (0,1)、(2,3)、(3,4) 三对，剩 4 对。3.3.0 ≈ 62（审计复现的方向）。
        let sleeps = regular(nights: (-1...7).filter { $0 != 0 && $0 != 3 })
        #expect(SleepRegularityIndex.coverage(sleeps: sleeps, weekEnding: weekEnding, calendar: calendar) == (6, 4))
        #expect(try #require(weekly(sleeps)) == 100)
        let legacy = try #require(SleepRegularityIndex.legacyCalendarDayWeekly(sleeps: sleeps, weekEnding: weekEnding, calendar: calendar))
        #expect(legacy < 81)
        // 漏锚点 2 与 5：四对都碰到漏的夜，剩 (0,1)、(6,7) 与 (3,4) 三对 → nil。
        let interior = regular(nights: (-1...7).filter { $0 != 2 && $0 != 5 })
        #expect(SleepRegularityIndex.coverage(sleeps: interior, weekEnding: weekEnding, calendar: calendar) == (6, 3))
        #expect(weekly(interior) == nil)
    }

    @Test("可比对 3 对 → nil；4 对 → 有值；隔天戴（4 个覆盖日、0 对）→ nil")
    func comparablePairsThreshold() throws {
        #expect(weekly(regular(nights: 0...3)) == nil)                       // 4 个覆盖日、3 对
        #expect(try #require(weekly(regular(nights: 0...4))) == 100)         // 5 个覆盖日、4 对
        let alternate = regular(nights: [0, 2, 4, 6])
        #expect(SleepRegularityIndex.coverage(sleeps: alternate, weekEnding: weekEnding, calendar: calendar) == (4, 0))
        #expect(weekly(alternate) == nil)
        // 覆盖日分成两段（0–2 与 4–7 → 2 + 3 = 5 对 ≥ 4）→ 有值。
        #expect(try #require(weekly(regular(nights: [0, 1, 2, 4, 5, 6, 7]))) == 100)
    }

    // MARK: - 小睡、轮班、跨时区

    @Test("小睡：规律的午睡计入 asleep、不改变覆盖；只有小睡的睡眠日不算覆盖")
    func napsCountAsleepButNotCoverage() throws {
        let nights = regular(nights: -1...7)
        // 每天 13:00–13:30 的午睡（落在当天锚点的睡眠日里）：同一时刻 → 仍 100。
        let dailyNaps = (0...7).map { sleep("nap\($0)", day: $0, hour: 13, hours: 0.5, isNap: true) }
        #expect(try #require(weekly(nights + dailyNaps)) == 100)
        // 只有睡眠日 2 有 14:00–15:00 的午睡：对 (1,2)、(2,3) 各 60 分钟不一致 → 200 × (10080 − 120) / 10080 − 100。
        let oneNap = nights + [sleep("nap2", day: 2, hour: 14, hours: 1, isNap: true)]
        #expect(isApproximatelyEqual(try #require(weekly(oneNap)), 200 * Double(10_080 - 120) / 10_080 - 100, tolerance: 1e-9))
        // 睡眠日 4 没有主睡眠、只有一段午睡：不算覆盖（与没戴同一处理）。
        let napOnly = regular(nights: (-1...7).filter { $0 != 4 }) + [sleep("nap4", day: 4, hour: 14, hours: 1, isNap: true)]
        #expect(SleepRegularityIndex.coverage(sleeps: napOnly, weekEnding: weekEnding, calendar: calendar).coveredDays == 7)
        #expect(try #require(weekly(napOnly)) == 100)
    }

    @Test("轮班：凌晨 06:00 入睡的主睡眠归到它开始所在的睡眠日（前一天正午起的那个）")
    func shiftWorkerSleepBelongsToStartingSleepDay() throws {
        // 每天 06:00–14:00：第 d + 1 天 06:00 开始的一觉落在睡眠日 d = [d 12:00, d+1 12:00)（它 12:00 之后的两小时溢进睡眠日 d + 1）。
        let sleeps = (0...8).map { sleep("s\($0)", day: $0, hour: 6, hours: 8) }
        #expect(SleepRegularityIndex.coverage(sleeps: sleeps, weekEnding: weekEnding, calendar: calendar) == (8, 7))
        #expect(try #require(weekly(sleeps)) == 100)
        // 第 0 天 06:00 开始的一觉属于窗前的睡眠日 −1：去掉它，窗内覆盖不变。
        let withoutFirst = sleeps.filter { $0.sleepID != SleepID("s0") }
        #expect(SleepRegularityIndex.coverage(sleeps: withoutFirst, weekEnding: weekEnding, calendar: calendar).coveredDays == 8)
        // 去掉第 4 天 06:00 那一觉 → 没覆盖的是睡眠日 3，不是 4。
        let missing = sleeps.filter { $0.sleepID != SleepID("s4") }
        #expect(SleepRegularityIndex.coverage(sleeps: missing, weekEnding: weekEnding, calendar: calendar) == (7, 5))
    }

    // MARK: - A sleep that runs past noon (AgeEngine 3.7.0, open decision 11)

    private func legacy(_ sleeps: [SleepRecord]) -> Double? {
        SleepRegularityIndex.legacySleepDayWeekly(sleeps: sleeps, weekEnding: weekEnding, calendar: calendar)
    }

    @Test("轮班漏 1 晚：没记的那一夜之后的一对，两日都不比 12:00–14:00（下一觉溢过正午的分钟）→ 100；3.6.0 的口径是 96.7")
    func shiftWorkerMissedNightStaysHundred() throws {
        // 睡眠日 d 的一觉在第 d + 1 天 06:00–14:00；去掉 s4 = 睡眠日 3 没记。对 (4, 5)：睡眠日 4 的 12:00–14:00 本该是睡眠日 3 那一觉溢过来的，
        // 没观测到；睡眠日 5 的 12:00–14:00 是睡眠日 4 那一觉溢过来的。3.7.0 两日都不比这 120 分钟：5 对全一致 → 100。
        // 3.6.0 都比、睡眠日 4 记作醒：200 × (1 − 120 / (5 × 1,440)) − 100 = 96.67。
        let missing = (0...8).filter { $0 != 4 }.map { sleep("s\($0)", day: $0, hour: 6, hours: 8) }
        #expect(try #require(weekly(missing)) == 100)
        #expect(isApproximatelyEqual(try #require(legacy(missing)), 200 * (1 - 120 / 7_200.0) - 100, tolerance: 1e-9))
        // The night before the window (s0, sleep day −1) is a night too: without it, pair (0, 1) leaves out the same minutes.
        let firstMissing = (1...8).map { sleep("s\($0)", day: $0, hour: 6, hours: 8) }
        #expect(try #require(weekly(firstMissing)) == 100)
        #expect(isApproximatelyEqual(try #require(legacy(firstMissing)), 200 * (1 - 120 / 10_080.0) - 100, tolerance: 1e-9))
    }

    @Test("只留出没观测到的分钟：前一夜记着的对照常全比，真实的不规律照样计入")
    func carriedOverMinutesAreLeftOutOnlyAfterAMissedNight() throws {
        // 睡眠日 4 那一觉长一小时（第 5 天 06:00–15:00，溢进睡眠日 5 的 12:00–15:00），睡眠日 3 没记。可比的对：(0,1) (1,2) (4,5) (5,6) (6,7)。
        // 对 (4, 5) 跟在没记的夜之后：睡眠日 5 的 12:00–15:00（180 分钟）两日都不比，余下 1,260 分钟全一致。
        // 对 (5, 6) 前一夜记着：全比，12:00–15:00 对 12:00–14:00 有 60 分钟不一致。
        // 3.7.0：200 × (4,320 + 1,260 + 1,380) / (4,320 + 1,260 + 1,440) − 100 = 98.29；3.6.0：200 × (7,200 − 180 − 60) / 7,200 − 100 = 93.33。
        var sleeps = (0...8).filter { $0 != 4 }.map { sleep("s\($0)", day: $0, hour: 6, hours: 8) }
        sleeps = sleeps.map { $0.sleepID == SleepID("s5") ? sleep("s5", day: 5, hour: 6, hours: 9) : $0 }
        #expect(isApproximatelyEqual(try #require(weekly(sleeps)), 200 * 6_960 / 7_020.0 - 100, tolerance: 1e-9))
        #expect(isApproximatelyEqual(try #require(legacy(sleeps)), 200 * 6_960 / 7_200.0 - 100, tolerance: 1e-9))
        // All nights recorded: nothing is left out, and both rules give the same bits (the longer sleep: 2 pairs × 60 minutes).
        let worn = (0...8).map { $0 == 5 ? sleep("s5", day: 5, hour: 6, hours: 9) : sleep("s\($0)", day: $0, hour: 6, hours: 8) }
        let value = try #require(weekly(worn))
        #expect(value.bitPattern == (try #require(legacy(worn))).bitPattern)
        #expect(isApproximatelyEqual(value, 200 * Double(10_080 - 120) / 10_080 - 100, tolerance: 1e-9))
    }

    @Test("没有跑过正午的睡眠时，3.7.0 与 3.4.0–3.6.0 的周值逐位相同（漏戴、小睡、跨时区、晚睡、随机与互补都一样）")
    func unchangedWithoutSleepPastNoon() throws {
        let nights = regular(nights: -1...7)
        var late = nights
        late[8] = sleep("n7", day: 7, hour: 24, hours: 7)
        let fixtures: [[SleepRecord]] = [
            nights,
            regular(nights: (-1...7).filter { $0 != 4 }),
            regular(nights: (-1...7).filter { $0 != 0 && $0 != 6 }),
            regular(nights: 0...7),
            nights + [sleep("nap2", day: 2, hour: 14, hours: 1, isNap: true)],
            regular(nights: (-1...7).filter { $0 != 4 }) + [sleep("nap4", day: 4, hour: 14, hours: 1, isNap: true)],
            regular(nights: 0...3) + (4...7).map { sleep("ny\($0)", day: $0 + 1, hour: 12, hours: 8, offsetHours: -5) },
            late,
            (0...7).map { d in
                d.isMultiple(of: 2) ? sleep("e\(d)", day: d + 1, hour: 0, hours: 12) : sleep("o\(d)", day: d, hour: 18, hours: 12)
            },
        ]
        for (index, sleeps) in fixtures.enumerated() {
            let new = try #require(weekly(sleeps), "fixture \(index)")
            let old = try #require(legacy(sleeps), "fixture \(index)")
            #expect(new.bitPattern == old.bitPattern, "fixture \(index): \(new) vs \(old)")
        }
    }

    @Test("跨时区：覆盖按各自记录的 timezoneOffset 判夜锚点日，分钟比较按周期时区的窗口（沿用）")
    func crossTimezoneUsesRecordOffsetForCoverage() throws {
        // 睡眠日 0–3 在家（+8）23:00 入睡；之后飞到 −5，在当地 23:00 入睡——+8 的日历上是第 d + 1 天 12:00，
        // 窗口日历的栅格会把它放进睡眠日 d + 1，按记录自己的偏移它是锚点 d 的那一夜。
        let home = regular(nights: 0...3)
        let away = (4...7).map { sleep("ny\($0)", day: $0 + 1, hour: 12, hours: 8, offsetHours: -5) }
        let sleeps = home + away
        let coverage = SleepRegularityIndex.coverage(sleeps: sleeps, weekEnding: weekEnding, calendar: calendar)
        #expect(coverage.coveredDays == 8 && coverage.comparablePairs == 7)
        // 分钟在 +8 的栅格上比：对 (3, 4)、(4, 5) 各 480 分钟不一致（时差是真的不规律），其余一致。
        #expect(isApproximatelyEqual(try #require(weekly(sleeps)), 200 * Double(10_080 - 960) / 10_080 - 100, tolerance: 1e-9))
    }

    // MARK: - 定义本身

    @Test("完全随机 0、完全互补 −100（睡眠日栅格上）")
    func randomAndComplementary() throws {
        // 偶数睡眠日睡 [+12 h, +24 h)（次日 00:00–12:00），奇数睡眠日睡 [+6 h, +18 h)（当日 18:00–次日 06:00）：
        // 同态 12 h / 24 h → p = 0.5 → 0。
        let half = (0...7).map { d in
            d.isMultiple(of: 2) ? sleep("e\(d)", day: d + 1, hour: 0, hours: 12) : sleep("o\(d)", day: d, hour: 18, hours: 12)
        }
        #expect(isApproximatelyEqual(try #require(weekly(half)), 0, tolerance: 1e-9))
        // 偶数睡 [+12 h, +24 h)、奇数睡 [0, +12 h)（当日 12:00–24:00）：完全互补 → −100。
        let complementary = (0...7).map { d in
            d.isMultiple(of: 2) ? sleep("e\(d)", day: d + 1, hour: 0, hours: 12) : sleep("o\(d)", day: d, hour: 12, hours: 12)
        }
        #expect(try #require(weekly(complementary)) == -100)
    }

    @Test("晚一小时入睡：对 (6, 7) 有 60 分钟不一致")
    func oneHourLateOnset() throws {
        var sleeps = regular(nights: -1...7)
        sleeps[8] = sleep("n7", day: 7, hour: 24, hours: 7)
        #expect(isApproximatelyEqual(try #require(weekly(sleeps)), 200 * Double(7 * 1_440 - 60) / Double(7 * 1_440) - 100, tolerance: 1e-9))
    }

    // MARK: - 4 周平滑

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

    // MARK: - 3.3.0 的日历日口径（只供对照）

    @Test("3.3.0 口径逐位保留：有效日 < 5 为 nil、缺日只缩分母、没戴的夜在相邻两日里算清醒")
    func legacyCalendarDayWeeklyUnchanged() throws {
        func legacy(_ sleeps: [SleepRecord]) -> Double? {
            SleepRegularityIndex.legacyCalendarDayWeekly(sleeps: sleeps, weekEnding: weekEnding, calendar: calendar)
        }
        let four = (0..<4).map { sleep("d\($0)", day: $0, hour: 1, hours: 6) }
        #expect(legacy(four) == nil)
        let five = (0..<5).map { sleep("d\($0)", day: $0, hour: 1, hours: 6) }
        #expect(try #require(legacy(five)) == 100)
        let gap = (0...7).filter { $0 != 3 }.map { sleep("d\($0)", day: $0, hour: 1, hours: 6) }
        #expect(try #require(legacy(gap)) == 100)
        let regularDays = (0...7).map { sleep("d\($0)", day: $0, hour: 1, hours: 6) }
        let withNap = regularDays + [sleep("nap2", day: 2, hour: 14, hours: 1, isNap: true)]
        #expect(isApproximatelyEqual(try #require(legacy(withNap)), 97.61904761904762, tolerance: 1e-9))
    }
}
