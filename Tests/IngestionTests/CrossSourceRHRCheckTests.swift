import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

/// 规格 4.4 / 12 的跨源静息心率（阶段 4 Task 6；阶段 7 Task 5 改为个人偏移，裁定 R-P7-22）：`days` 按夜锚点日展开两源的日值，
/// `differences` 算 28 日窗均值差 D_d（窗不跨换设备的重起点），`status` / `timeline` 走学习 → consistent / shifted → relearning 的状态机。
///
/// 序列用整数构造，均值是精确的二进制数（例如 Apple 前段 60、第 100 天起 88，WHOOP 恒 50：阶跃后第 k 天
/// D = (60(27 − k) + 88(k + 1)) / 28 − 50 = 11 + k），D_d 与中位逐位确定，断言用 `==`；非精确处写 `isApproximatelyEqual` 与容差。
@Suite("跨源静息心率：个人偏移")
struct CrossSourceRHRCheckTests {

    // MARK: - 夹具

    /// 一行：`start` 入睡（周期开始），时区偏移 `offsetHours`；`scored == false` 时睡眠 RHR 为 nil（与 `FeatureRow.init(cycle:…)` 同）。
    private func row(
        id: String, start: Date, offsetHours: Double = 0, whoop: Double? = 52,
        scored: Bool = true, calibrating: Bool = false, hardwareChanged: Bool = false
    ) -> FeatureRow {
        FeatureRow(
            cycleID: CycleID(id), cycleStart: start, timezoneOffset: offsetHours * 3600, labels: [],
            lnRMSSD: nil, sleepRHR: scored ? whoop : nil, spo2: nil, skinTemp: nil,
            isCalibrating: calibrating, isScored: scored,
            totalSleepTime: nil, remTime: nil, slowWaveTime: nil, respiratoryRate: nil,
            sleepOnset: nil, sleepEnd: nil, strain: nil,
            steps: nil, walkingSpeed: nil, vo2Max: nil, standHours: nil,
            hardwareChanged: hardwareChanged
        )
    }

    /// 第 0…count−1 天各一行（23:00 UTC 入睡）与它的 Apple 日聚合：Apple 恒 `apple`；WHOOP 在第 `changeDay` 天之前是 `whoopBefore`，
    /// 起是 `whoopAfter`，第 `changeDay` 行标 `hardwareChanged`（`FeatureRowBuilder` 标「登记时刻之后的第一行」）。
    private func changedDevice(
        count: Int, changeDay: Int, apple: Double, whoopBefore: Double, whoopAfter: Double
    ) -> (rows: [FeatureRow], dailies: [CycleID: AppleDailyRecord]) {
        var rows: [FeatureRow] = []
        var dailies: [CycleID: AppleDailyRecord] = [:]
        for day in 0..<count {
            let id = "\(day + 1)"
            rows.append(row(
                id: id, start: EngineFixtures.date(day: day, hour: 23), whoop: day < changeDay ? whoopBefore : whoopAfter,
                hardwareChanged: day == changeDay
            ))
            dailies[CycleID(id)] = daily(id: id, rhr: apple)
        }
        return (rows, dailies)
    }

    private func daily(id: String, rhr: Double?) -> AppleDailyRecord {
        AppleDailyRecord(
            cycleID: CycleID(id), windowStart: EngineFixtures.date(day: 0, hour: 7), windowEnd: EngineFixtures.date(day: 0, hour: 23),
            steps: nil, walkingSpeed: nil, vo2Max: nil, standHours: nil, heartSampleCount: nil,
            fetchedAt: EngineFixtures.date(day: 1), restingHeartRate: rhr
        )
    }

    /// 连续日历日的序列（判定只看下标顺序；日期串只为可读，也是 `restarts` 与 `since` 的键）。
    private func series(apple: [Double?], whoop: [Double?]) -> [CrossSourceRHRDay] {
        precondition(apple.count == whoop.count)
        return apple.indices.map { index in
            let date = WhoopRequestBudget.dayKey(
                for: EngineFixtures.date(day: index), calendar: Calendar.deterministic(offset: 0)
            )
            return CrossSourceRHRDay(date: date, apple: apple[index], whoop: whoop[index])
        }
    }

    private func constant(_ value: Double?, count: Int) -> [Double?] {
        Array(repeating: value, count: count)
    }

    // MARK: - days

    @Test("days：校准夜与未打分夜的 WHOOP 值为 nil；占位行两边 nil；日历日连续")
    func daysExpandRowsOntoContinuousCalendar() {
        // 第 0–2 天真实周期（23:00 UTC 入睡），第 3、4 天是占位行，第 5 天真实周期。
        let placeholder3 = FeatureRowBuilder.missingCycleID(at: EngineFixtures.date(day: 3, hour: 23), timezoneOffset: 0)
        let placeholder4 = FeatureRowBuilder.missingCycleID(at: EngineFixtures.date(day: 4, hour: 23), timezoneOffset: 0)
        let rows = [
            row(id: "1", start: EngineFixtures.date(day: 0, hour: 23), whoop: 52),
            row(id: "2", start: EngineFixtures.date(day: 1, hour: 23), whoop: 49, calibrating: true),
            row(id: "3", start: EngineFixtures.date(day: 2, hour: 23), whoop: 50, scored: false),
            FeatureRow.missing(cycleID: placeholder3, cycleStart: EngineFixtures.date(day: 3, hour: 23), timezoneOffset: 0),
            FeatureRow.missing(cycleID: placeholder4, cycleStart: EngineFixtures.date(day: 4, hour: 23), timezoneOffset: 0),
            row(id: "6", start: EngineFixtures.date(day: 5, hour: 23), whoop: 53),
        ]
        // 占位行的日聚合正常不会有（它没有主睡眠、窗口起点无从锚定）；这里故意挂一条，占位行也不许拿它。
        let dailies = [
            CycleID("1"): daily(id: "1", rhr: 61), CycleID("2"): daily(id: "2", rhr: 62),
            CycleID("3"): daily(id: "3", rhr: 63), placeholder3: daily(id: placeholder3.rawValue, rhr: 99),
            CycleID("6"): daily(id: "6", rhr: nil),
        ]

        let days = CrossSourceRHRCheck.days(rows: rows, appleDailies: dailies)

        #expect(days == [
            CrossSourceRHRDay(date: "2026-09-01", apple: 61, whoop: 52),
            // 规格 5.7：校准夜不进任何检测器（`isDetectorEligible`），Apple 那一侧照收。
            CrossSourceRHRDay(date: "2026-09-02", apple: 62, whoop: nil),
            CrossSourceRHRDay(date: "2026-09-03", apple: 63, whoop: nil),
            CrossSourceRHRDay(date: "2026-09-04", apple: nil, whoop: nil),
            CrossSourceRHRDay(date: "2026-09-05", apple: nil, whoop: nil),
            CrossSourceRHRDay(date: "2026-09-06", apple: nil, whoop: 53),
        ])
    }

    @Test("跨时区周期按夜锚点日落位")
    func crossTimezoneCycleLandsOnItsOwnNightAnchorDay() {
        // 第一行 UTC：2026-09-01 23:00Z 入睡，夜锚点 2026-09-01。
        // 第二行飞到 +09:00：2026-09-03 11:00Z 入睡 = 当地 20:00，夜锚点 = 当地 08:00 那天 = 2026-09-03；
        // 按 UTC 取会落到 2026-09-02（23:00Z 那天）。两行之间的 2026-09-02 没有行，两边都 nil。
        let rows = [
            row(id: "1", start: EngineFixtures.date(day: 0, hour: 23), whoop: 52),
            row(id: "2", start: EngineFixtures.date(day: 2, hour: 11), offsetHours: 9, whoop: 55),
        ]
        let dailies = [CycleID("1"): daily(id: "1", rhr: 61), CycleID("2"): daily(id: "2", rhr: 64)]

        let days = CrossSourceRHRCheck.days(rows: rows, appleDailies: dailies)

        #expect(days == [
            CrossSourceRHRDay(date: "2026-09-01", apple: 61, whoop: 52),
            CrossSourceRHRDay(date: "2026-09-02", apple: nil, whoop: nil),
            CrossSourceRHRDay(date: "2026-09-03", apple: 64, whoop: 55),
        ])
    }

    @Test("同一夜锚点日有两行：每源取较晚一行的非空值")
    func sameAnchorDayKeepsLaterNonNilValuePerSource() {
        // 13:00 与次日 00:30 入睡都归到同一个夜锚点日（`nightAnchorDate`：往回移 12 h 取当地日）。
        let rows = [
            row(id: "1", start: EngineFixtures.date(day: 0, hour: 13), whoop: 50),
            row(id: "2", start: EngineFixtures.date(day: 0, hour: 24.5), whoop: nil, scored: false),
        ]
        let dailies = [CycleID("1"): daily(id: "1", rhr: 60), CycleID("2"): daily(id: "2", rhr: 62)]

        let days = CrossSourceRHRCheck.days(rows: rows, appleDailies: dailies)

        #expect(days == [CrossSourceRHRDay(date: "2026-09-01", apple: 62, whoop: 50)])
    }

    // MARK: - 换设备的重起点（裁定 R4-C-2、R-P7-22）

    @Test("days 展开全部行（阶段 7 起不在换设备处截断）；restartDays 给换设备行（含占位行）的夜锚点日")
    func daysKeepAllRowsAndRestartDaysListHardwareChanges() {
        let placeholder = FeatureRowBuilder.missingCycleID(at: EngineFixtures.date(day: 3, hour: 23), timezoneOffset: 0)
        let rows = [
            row(id: "1", start: EngineFixtures.date(day: 0, hour: 23), whoop: 48),
            row(id: "2", start: EngineFixtures.date(day: 1, hour: 23), whoop: 49, hardwareChanged: true),
            row(id: "3", start: EngineFixtures.date(day: 2, hour: 23), whoop: 50),
            FeatureRow.missing(cycleID: placeholder, cycleStart: EngineFixtures.date(day: 3, hour: 23), timezoneOffset: 0)
                .withHardwareChanged(true),
            row(id: "5", start: EngineFixtures.date(day: 4, hour: 23), whoop: 52),
        ]
        let dailies = Dictionary(uniqueKeysWithValues: [1, 2, 3, 5].map { (CycleID("\($0)"), daily(id: "\($0)", rhr: 60 + Double($0))) })

        #expect(CrossSourceRHRCheck.days(rows: rows, appleDailies: dailies) == [
            CrossSourceRHRDay(date: "2026-09-01", apple: 61, whoop: 48),
            CrossSourceRHRDay(date: "2026-09-02", apple: 62, whoop: 49),
            CrossSourceRHRDay(date: "2026-09-03", apple: 63, whoop: 50),
            CrossSourceRHRDay(date: "2026-09-04", apple: nil, whoop: nil),
            CrossSourceRHRDay(date: "2026-09-05", apple: 65, whoop: 52),
        ])
        #expect(CrossSourceRHRCheck.restartDays(rows: rows) == ["2026-09-02", "2026-09-04"])
    }

    @Test("D_d 的窗不跨重起点（R4-C-2）：换设备当天起两源重新各攒 14 个值")
    func differenceWindowDoesNotCrossRestart() {
        // Apple 恒 60；WHOOP 第 0–59 天 48（D = 12），第 60 天起 56（新设备读数高 8）。
        let days = series(apple: constant(60, count: 90), whoop: constant(48, count: 60) + constant(56, count: 30))
        let clipped = CrossSourceRHRCheck.differences(days: days, restarts: [dateKey(60)])
        #expect(clipped[59] == 12)
        #expect(clipped[60...72].allSatisfy { $0 == nil }, "新段第 14 个值（第 73 天）之前没有 D")
        #expect(clipped[73...].allSatisfy { $0 == 4 })
        // 对照：不给重起点时新旧读数混窗，第 73 天 D = 60 − (14 × 48 + 14 × 56) / 28 = 8。
        let mixed = CrossSourceRHRCheck.differences(days: days, restarts: [])
        #expect(mixed[73] == 8)
    }

    @Test("换设备登记日 → 从该日重学：旧设备学到的偏移作废、学习期不抑制、新段学完得新偏移")
    func hardwareChangeRestartsLearning() {
        // 同上：旧设备 D = 12（第 55 天学完），第 60 天换设备，新设备 D = 4。
        let days = series(apple: constant(60, count: 200), whoop: constant(48, count: 60) + constant(56, count: 140))
        let restarted = CrossSourceRHRCheck.timeline(days: days, restarts: [dateKey(60)])
        #expect(restarted[59].state == .consistent(offset: 12, band: 7...17))
        #expect(restarted[60].state == .learning(daysWithDifference: 0))
        #expect(restarted[114].state == .learning(daysWithDifference: 42))
        #expect(restarted[115].state == .consistent(offset: 4, band: -1...9), "重起点起满 56 天（第 60 + 55 天）学完")
        #expect(restarted.allSatisfy { !$0.suppressesRHRAlerts })

        // 对照：不登记换设备，D 从 12 落到 4（带 [7, 17] 之外）→ 连续 14 天带外判 shifted、抑制。
        let unregistered = CrossSourceRHRCheck.timeline(days: days, restarts: [])
        #expect(unregistered.contains { $0.suppressesRHRAlerts })

        // 生产取数：rows 上的换设备标记经 restartDays 进 status，与直接给日期串相同。
        let world = changedDevice(count: 200, changeDay: 60, apple: 60, whoopBefore: 48, whoopAfter: 56)
        let fromRows = CrossSourceRHRCheck.status(
            days: CrossSourceRHRCheck.days(rows: world.rows, appleDailies: world.dailies),
            restarts: CrossSourceRHRCheck.restartDays(rows: world.rows)
        )
        #expect(fromRows == restarted.last)
    }

    // MARK: - D_d

    @Test("D_d 需要两源各 ≥ 14 个值")
    func differenceNeedsFourteenValuesPerSource() {
        // 28 天，Apple 每天 60；WHOOP 只有最后 13 天是 50 → 窗内 WHOOP 13 个值，D 缺失。
        var whoop: [Double?] = constant(nil, count: 15) + constant(50, count: 13)
        #expect(lastDifference(apple: constant(60, count: 28), whoop: whoop) == .some(nil))

        // 再补一个 → 14 个，D = 60 − 50 = 10。
        whoop[14] = 50
        #expect(lastDifference(apple: constant(60, count: 28), whoop: whoop) == .some(10))

        // Apple 一侧同一门槛：WHOOP 满、Apple 只有 13 个值。
        #expect(lastDifference(apple: constant(nil, count: 15) + constant(60, count: 13), whoop: constant(50, count: 28)) == .some(nil))
    }

    @Test("D_d 只看 [d − 27, d]：第 d − 28 天的值已经出窗")
    func differenceWindowIsTwentyEightCalendarDays() {
        // 第 0 天 Apple 是 90，之后 28 天都是 60；WHOOP 恒 50。第 28 天的窗 = [1, 28]，90 不在里面。
        let apple: [Double?] = [90] + constant(60, count: 28)
        let differences = CrossSourceRHRCheck.differences(days: series(apple: apple, whoop: constant(50, count: 29)), restarts: [])
        #expect(differences[28] == 10)
        // 第 27 天的窗 = [0, 27]：(90 + 27 × 60) / 28 − 50 = 1710 / 28 − 50 ≈ 11.071。
        #expect(differences[27].map { isApproximatelyEqual($0, 1710.0 / 28 - 50, tolerance: 1e-12) } == true)
    }

    // MARK: - 学习

    @Test("学习期：学习窗里的 D_d 不足 28 个 → learning，不抑制；满 56 天且够 28 个才学完")
    func learningNeedsTwentyEightDifferences() {
        // Apple 恒 70；WHOOP（50）只在第 30–119 天有：第 43 天起才有 D = 20（窗内 14 个 WHOOP 值）。D = 20 在旧固定带 [0, 10] 之外：
        // 第 56–69 天已是 14 个连续的带外 D，学习期照样不抑制（旧判据在这里会抑制）。
        let whoop = constant(nil, count: 30) + constant(50, count: 90)
        let timeline = CrossSourceRHRCheck.timeline(days: series(apple: constant(70, count: 120), whoop: whoop), restarts: [])
        #expect(timeline[42].state == .learning(daysWithDifference: 0))
        // 第 55 天已满 56 天，但窗里只有第 43–55 天 13 个 D；窗随日子前滑，第 70 天第 43–70 天 28 个 → 学完。
        #expect(timeline[55].state == .learning(daysWithDifference: 13))
        #expect(timeline[69].state == .learning(daysWithDifference: 27))
        #expect(timeline[69].recentDifferences == constant(20, count: 14))
        #expect(timeline[70].state == .consistent(offset: 20, band: 15...25))
        #expect(timeline[..<70].allSatisfy { !$0.suppressesRHRAlerts && $0.offset == nil && $0.band == nil && !$0.unusualOffset })
    }

    @Test("学完：偏移 = 学习窗 D_d 的中位；带 = 偏移 ± max(5, 3 × 1.4826 × MAD)")
    func learnedOffsetAndBand() throws {
        // 1. D 恒 10：MAD = 0 → 半宽取下限 5。从头学：满 56 天（第 55 天）时第 13–55 天 43 个 D。
        let flat = CrossSourceRHRCheck.timeline(days: series(apple: constant(60, count: 60), whoop: constant(50, count: 60)), restarts: [])
        #expect(flat[54].state == .learning(daysWithDifference: 42))
        #expect(flat[55].state == .consistent(offset: 10, band: 5...15))

        // 2. D 在学习窗里大幅变动：Apple 60 与 90 各 20 天交替 → 半宽由 3 × 1.4826 × MAD 定（> 5）。
        let apple: [Double?] = (0..<60).map { ($0 / 20).isMultiple(of: 2) ? 60 : 90 }
        let days = series(apple: apple, whoop: constant(50, count: 60))
        let differences = CrossSourceRHRCheck.differences(days: days, restarts: [])
        let window = differences[0...55].compactMap { $0 }
        #expect(window.count == 43)
        let median = try #require(DeterministicStats.median(window))
        let mad = try #require(DeterministicStats.mad(window, center: median))
        let half = 3 * 1.4826 * mad
        #expect(half > 5, "前提：稳健刻度那一项比下限宽")
        let status = CrossSourceRHRCheck.timeline(days: days, restarts: [])[55]
        #expect(status.state == .consistent(offset: median, band: (median - half)...(median + half)))
        #expect(status.offset == median && status.band == (median - half)...(median + half))
    }

    @Test("人群中心 +10.7 的用户（D_d ≈ 11 ± 2）不被判 shifted；旧的固定带 [0, 10] 会判")
    func populationCentreIsNotShifted() {
        // 两源各自的日噪声 ±2 bpm（确定性的伪随机），Apple 61 附近、WHOOP 50 附近：D_d 在 11 上下。
        var generator = LinearCongruential(seed: 20_260_925)
        let apple: [Double?] = (0..<365).map { _ in 61 + generator.uniform(-2, 2) }
        let whoop: [Double?] = (0..<365).map { _ in 50 + generator.uniform(-2, 2) }
        let days = series(apple: apple, whoop: whoop)
        let timeline = CrossSourceRHRCheck.timeline(days: days, restarts: [])
        #expect(timeline.allSatisfy { !$0.suppressesRHRAlerts })
        let offset = timeline.last?.offset ?? 0
        #expect(offset > 10 && offset < 12)
        #expect(!(timeline.last?.unusualOffset ?? true))

        // 旧判据（阶段 4：最近 14 天 D_d 全在且全在 [0, 10] 之外）在同一序列上判出「不一致」。
        let differences = CrossSourceRHRCheck.differences(days: days, restarts: [])
        let legacyFlags = differences.indices.map { index in
            index >= 13 && differences[(index - 13)...index].allSatisfy { value in value.map { !(0...10).contains($0) } ?? false }
        }
        #expect(legacyFlags.contains(true))
    }

    // MARK: - 偏移变化

    @Test("学完后最近 14 天全在带外 → shifted、抑制；since = 成立那天，recentMedian = 这 14 个 D 的中位")
    func fourteenOutOfBandDaysShift() {
        // 偏移 10（第 55 天学完，带 [5, 15]）；第 100 天起 Apple 60 → 88：第 100 + k 天 D = 11 + k，k ≥ 5 起 > 15。
        let timeline = CrossSourceRHRCheck.timeline(days: jumpSeries(count: 150), restarts: [])
        #expect(timeline[117].state == .consistent(offset: 10, band: 5...15))
        #expect(!timeline[117].suppressesRHRAlerts)
        // 第 105–118 天 D = 16…29，14 天全在带外。
        let shifted = timeline[118]
        #expect(shifted.recentDifferences == (16...29).map { Double($0) })
        #expect(shifted.state == .shifted(since: dateKey(118), offset: 10, band: 5...15, recentMedian: 22.5))
        #expect(shifted.suppressesRHRAlerts && shifted.isInconsistent)
        // 第 117–130 天 D = 28…38（第 127 天起恒 38）：中位 (34 + 35) / 2。
        #expect(timeline[130].state == .shifted(since: dateKey(118), offset: 10, band: 5...15, recentMedian: 34.5))
    }

    @Test("14 天里 D_d 缺 1 天 → 不判（对抑制保守）；缺的那天出窗后再攒满 14 天才判")
    func missingDifferenceBreaksTheRun() {
        // 偏移 10（带 [5, 15]）。第 120 天起 Apple 90：第 120 + k 天 D = 10 + 30(k + 1)/28，第 124 天起 > 15。WHOOP 第 101、115–128 天
        // 不戴 → 只有第 128 天的窗里 WHOOP 值不足 14 个（第 102–114 天 13 个），D 缺这一天。
        let apple = constant(60, count: 120) + constant(90, count: 40)
        var whoop = constant(50, count: 160)
        whoop[101] = nil
        for day in 115...128 { whoop[day] = nil }
        let days = series(apple: apple, whoop: whoop)
        let differences = CrossSourceRHRCheck.differences(days: days, restarts: [])
        #expect(differences[128] == nil)
        #expect((differences[123] ?? 99) <= 15)
        #expect((124..<160).allSatisfy { $0 == 128 || (differences[$0] ?? 0) > 15 })

        let timeline = CrossSourceRHRCheck.timeline(days: days, restarts: [])
        #expect(timeline[137].recentDifferences.contains(nil))
        #expect(timeline[124...141].allSatisfy { !$0.suppressesRHRAlerts })
        #expect(timeline[142].state.kind == .shifted, "第 129–142 天 14 个 D 全在带外")

        // 对照：WHOOP 全戴 → 第 124–137 天就是 14 个带外的 D。
        let full = CrossSourceRHRCheck.timeline(days: series(apple: apple, whoop: constant(50, count: 160)), restarts: [])
        #expect(full[137].state.kind == .shifted && !full[136].suppressesRHRAlerts)
    }

    @Test("回到带内一天即回 consistent（同一偏移）")
    func singleInBandDayClearsShift() {
        // 偏移 10；第 100–109 天 Apple 88，其后回 60：D 先升后降，回到 ≤ 15 那天即解除（不必等 14 天）。
        let apple = constant(60, count: 100) + constant(88, count: 20) + constant(60, count: 40)
        let days = series(apple: apple, whoop: constant(50, count: 160))
        let differences = CrossSourceRHRCheck.differences(days: days, restarts: [])
        let backIn = (121..<160).first { (differences[$0] ?? 99) <= 15 } ?? 0
        let timeline = CrossSourceRHRCheck.timeline(days: days, restarts: [])
        #expect(timeline[backIn - 1].state.kind == .shifted)
        #expect(timeline[backIn].state == .consistent(offset: 10, band: 5...15))
    }

    @Test("shifted 满 28 天 → relearning，不再抑制；学完回 consistent（新偏移）")
    func shiftedForTwentyEightDaysRelearns() {
        let timeline = CrossSourceRHRCheck.timeline(days: jumpSeries(count: 230), restarts: [])
        // 第 118–145 天 shifted（28 天），第 146 天起重学。
        #expect(timeline[118...145].allSatisfy { $0.state.kind == .shifted && $0.suppressesRHRAlerts })
        #expect(timeline[146].state == .relearning(since: dateKey(146)))
        #expect(timeline[146...200].allSatisfy { $0.state == .relearning(since: dateKey(146)) && !$0.suppressesRHRAlerts })
        // 第 127 天起 Apple 窗全是 88：D = 38。重学窗第 146–201 天 56 个 D 全是 38 → 新偏移 38、带 [33, 43]。
        #expect(timeline[201].state == .consistent(offset: 38, band: 33...43))
        #expect(timeline[201...].allSatisfy { !$0.suppressesRHRAlerts })
        // 38 在 [−5, 25] 之外：只提示、不抑制。
        #expect(timeline[201].unusualOffset)
    }

    @Test("偏移 −8 或 +27 → unusualOffset，不抑制；−5 与 +25 算正常")
    func unusualOffsetIsFlaggedNotSuppressed() {
        for (apple, expected) in [(42.0, true), (77.0, true), (45.0, false), (75.0, false)] {
            let status = CrossSourceRHRCheck.status(
                days: series(apple: constant(apple, count: 120), whoop: constant(50, count: 120)), restarts: []
            )
            #expect(status.state == .consistent(offset: apple - 50, band: (apple - 55)...(apple - 45)), "Apple \(apple)")
            #expect(status.unusualOffset == expected, "Apple \(apple)")
            #expect(!status.suppressesRHRAlerts)
        }
        // 学习期间不给异常偏移（还没有偏移）。
        let learning = CrossSourceRHRCheck.status(days: series(apple: constant(42, count: 40), whoop: constant(50, count: 40)), restarts: [])
        #expect(learning.state.kind == .learning && !learning.unusualOffset)
    }

    // MARK: - 纯函数与编码

    @Test("纯函数：同一历史两次逐位相同；逐日推进 = 全量（任一天只给到那天的日子，与全量的逐日结果相同）")
    func incrementalEqualsFull() {
        // 400 天：噪声、第 150 天一次阶跃、第 180–200 天 WHOOP 不戴、第 260 天换设备。
        var generator = LinearCongruential(seed: 7)
        let apple: [Double?] = (0..<400).map { day in day % 23 == 5 ? nil : 62 + generator.uniform(-3, 3) }
        let whoop: [Double?] = (0..<400).map { day in
            (180...200).contains(day) ? nil : 50 + (day >= 150 ? -7 : 0) + generator.uniform(-3, 3)
        }
        let days = series(apple: apple, whoop: whoop)
        let restarts = [dateKey(260)]
        let full = CrossSourceRHRCheck.timeline(days: days, restarts: restarts)
        #expect(full == CrossSourceRHRCheck.timeline(days: days, restarts: restarts))
        #expect(full.count == days.count)
        for index in days.indices {
            #expect(CrossSourceRHRCheck.status(days: Array(days[...index]), restarts: restarts) == full[index], "第 \(index) 天")
        }
        #expect(Set(full.map(\.state.kind)).isSuperset(of: [.learning, .consistent, .shifted]), "前提：这段历史走过三种状态")
    }

    @Test("没有日子时 learning(0)、不抑制；四种状态 Codable 往返相等（sortedKeys 逐字节确定）")
    func emptyAndCodable() throws {
        let empty = CrossSourceRHRCheck.status(days: [], restarts: [])
        #expect(empty == CrossSourceRHRStatus(
            latestDate: nil, recentDifferences: [], state: .learning(daysWithDifference: 0), unusualOffset: false
        ))
        #expect(CrossSourceRHRCheck.timeline(days: [], restarts: []).isEmpty)

        let states: [CrossSourceRHRState] = [
            .learning(daysWithDifference: 12),
            .consistent(offset: 9.25, band: 4.25...14.25),
            .shifted(since: "2026-10-03", offset: 9.25, band: 4.25...14.25, recentMedian: 2.5),
            .relearning(since: "2026-10-31"),
        ]
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        for (index, state) in states.enumerated() {
            let status = CrossSourceRHRStatus(
                latestDate: "2026-11-01", recentDifferences: [nil, 3.5], state: state, unusualOffset: index == 1
            )
            let data = try encoder.encode(status)
            let decoded = try JSONDecoder().decode(CrossSourceRHRStatus.self, from: data)
            #expect(decoded == status)
            #expect(try encoder.encode(decoded) == data)
        }
        let consistent = String(decoding: try encoder.encode(CrossSourceRHRStatus(
            latestDate: "2026-11-01", recentDifferences: [], state: states[1], unusualOffset: false
        )), as: UTF8.self)
        #expect(consistent.contains(#""state":{"consistent":{"band":[4.25,14.25],"offset":9.25}}"#))
    }

    @Test("旧事件 JSON（阶段 7 之前，无 state）解码为 learning(0)、不抑制（裁定 R-P7-G11）")
    func legacyEventDecodes() throws {
        let legacy = #"{"isInconsistent":true,"latestDate":"2026-03-06","recentDifferences":[12.5,null,11]}"#
        let status = try JSONDecoder().decode(CrossSourceRHRStatus.self, from: Data(legacy.utf8))
        #expect(status.latestDate == "2026-03-06")
        #expect(status.recentDifferences == [12.5, nil, 11])
        #expect(status.state == .learning(daysWithDifference: 0))
        #expect(!status.unusualOffset && !status.suppressesRHRAlerts && !status.isInconsistent)
        // 没有任何日子时旧版也不写 latestDate。
        let bare = try JSONDecoder().decode(CrossSourceRHRStatus.self, from: Data(#"{"isInconsistent":false,"recentDifferences":[]}"#.utf8))
        #expect(bare.latestDate == nil && bare.state == .learning(daysWithDifference: 0))
    }

    // MARK: - 夹具（判定）

    /// 第 `day` 天的日期串（`series` 的第 0 天 = 2026-09-01）。
    private func dateKey(_ day: Int) -> String {
        WhoopRequestBudget.dayKey(for: EngineFixtures.date(day: day), calendar: Calendar.deterministic(offset: 0))
    }

    private func lastDifference(apple: [Double?], whoop: [Double?]) -> Double?? {
        CrossSourceRHRCheck.differences(days: series(apple: apple, whoop: whoop), restarts: []).last
    }

    /// WHOOP 恒 50；Apple 第 0–99 天 60、第 100 天起 88：偏移 10（第 55 天学完，带 [5, 15]），第 100 + k 天 D = 11 + k（k ≤ 27），
    /// 第 127 天起 D = 38。
    private func jumpSeries(count: Int) -> [CrossSourceRHRDay] {
        series(apple: constant(60, count: 100) + constant(88, count: count - 100), whoop: constant(50, count: count))
    }
}

/// 测试里的确定性伪随机（Knuth MMIX 线性同余）：不用系统随机数。
private struct LinearCongruential {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func uniform(_ low: Double, _ high: Double) -> Double {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return low + (high - low) * Double(state >> 11) / Double(UInt64(1) << 53)
    }
}
