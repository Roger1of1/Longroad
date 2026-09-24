import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

/// 规格 4.4 / 12 的跨源静息心率一致性（阶段 4 Task 6）：`days` 按夜锚点日展开两源的日值，`evaluate` 算 28 日窗均值差 D_d，
/// 最近 14 个日历日的 D_d 全部存在且全部越出 [0, 10] 判「设备不一致」。
///
/// 序列用整数与 .5 构造，均值是精确的二进制数（例如 28 个值里 m 个 83、其余 55：和 = 1540 + 28m，÷ 28 = 55 + m），
/// D_d 逐位确定，断言用 `==`；非精确处写 `isApproximatelyEqual` 与容差。
@Suite("跨源静息心率一致性")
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

    /// 连续日历日的序列（evaluate 只看下标顺序；日期串只为可读）。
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

    // MARK: - 换设备（裁定 R4-C-2）

    @Test("R4-C-2：days 从最后一个换设备行起展开，之前的行两源都不取")
    func daysStartAtLastHardwareChange() {
        let rows = [
            row(id: "1", start: EngineFixtures.date(day: 0, hour: 23), whoop: 48),
            row(id: "2", start: EngineFixtures.date(day: 1, hour: 23), whoop: 49, hardwareChanged: true),
            row(id: "3", start: EngineFixtures.date(day: 2, hour: 23), whoop: 50),
            row(id: "4", start: EngineFixtures.date(day: 3, hour: 23), whoop: 51, hardwareChanged: true),
            row(id: "5", start: EngineFixtures.date(day: 4, hour: 23), whoop: 52),
        ]
        let dailies = Dictionary(uniqueKeysWithValues: (1...5).map { (CycleID("\($0)"), daily(id: "\($0)", rhr: 60 + Double($0))) })

        #expect(CrossSourceRHRCheck.days(rows: rows, appleDailies: dailies) == [
            CrossSourceRHRDay(date: "2026-09-04", apple: 64, whoop: 51),
            CrossSourceRHRDay(date: "2026-09-05", apple: 65, whoop: 52),
        ])
    }

    @Test("R4-C-2：旧设备读数偏低（D = 12，已判不一致），换了读数高 5 bpm 的新设备（D = 7）：换设备当天起不再判不一致——新旧段混窗时要再抑制约 11 天")
    func replacementWithOffsetClearsInconsistencyAtChange() {
        // Apple 恒 60；旧 WHOOP 48（D = 12，越界）；第 60 天换设备，新 WHOOP 53（+5 bpm，D = 7，带内）。
        let world = changedDevice(count: 120, changeDay: 60, apple: 60, whoopBefore: 48, whoopAfter: 53)
        let before = CrossSourceRHRCheck.evaluate(days: CrossSourceRHRCheck.days(
            rows: Array(world.rows.prefix(60)), appleDailies: world.dailies
        ))
        #expect(before.isInconsistent, "换设备前旧设备已判不一致（前提）")

        for last in 60..<120 {
            let status = CrossSourceRHRCheck.evaluate(days: CrossSourceRHRCheck.days(
                rows: Array(world.rows.prefix(last + 1)), appleDailies: world.dailies
            ))
            #expect(!status.isInconsistent, "第 \(last) 天")
        }
        // 新段攒够 14 个值（第 73 天）起 D = 7。
        let settled = CrossSourceRHRCheck.evaluate(days: CrossSourceRHRCheck.days(rows: world.rows, appleDailies: world.dailies))
        #expect(settled.recentDifferences == constant(7, count: 14))
    }

    @Test("R4-C-2：换设备之后真实的不一致照样判出：新段自己攒满 14 个值、再连续 14 天越界（换设备后第 26 天）")
    func genuineInconsistencyAfterChangeIsStillDetected() {
        // Apple 恒 60；旧 WHOOP 53（D = 7，带内）；第 60 天换设备，新 WHOOP 48（D = 12，越界）。
        let world = changedDevice(count: 100, changeDay: 60, apple: 60, whoopBefore: 53, whoopAfter: 48)
        func status(through last: Int) -> CrossSourceRHRStatus {
            CrossSourceRHRCheck.evaluate(days: CrossSourceRHRCheck.days(rows: Array(world.rows.prefix(last + 1)), appleDailies: world.dailies))
        }
        // 第 73 天新段第一个 D（14 个值）；第 86 天是第 14 个越界的 D。
        #expect(status(through: 72).recentDifferences.last == .some(nil))
        #expect(status(through: 73).recentDifferences.last == .some(12))
        #expect(!status(through: 85).isInconsistent)
        #expect(status(through: 86).isInconsistent)
        #expect(status(through: 99).recentDifferences == constant(12, count: 14))
    }

    // MARK: - D_d

    @Test("D_d 需要两源各 ≥ 14 个值")
    func differenceNeedsFourteenValuesPerSource() {
        // 28 天，Apple 每天 60；WHOOP 只有最后 13 天是 50 → 窗内 WHOOP 13 个值，D 缺失。
        var whoop: [Double?] = constant(nil, count: 15) + constant(50, count: 13)
        let short = CrossSourceRHRCheck.evaluate(days: series(apple: constant(60, count: 28), whoop: whoop))
        #expect(short.recentDifferences.last == .some(nil))

        // 再补一个 → 14 个，D = 60 − 50 = 10。
        whoop[14] = 50
        let enough = CrossSourceRHRCheck.evaluate(days: series(apple: constant(60, count: 28), whoop: whoop))
        #expect(enough.recentDifferences.last == .some(10))

        // Apple 一侧同一门槛：WHOOP 满、Apple 只有 13 个值。
        let appleShort = CrossSourceRHRCheck.evaluate(days: series(
            apple: constant(nil, count: 15) + constant(60, count: 13), whoop: constant(50, count: 28)
        ))
        #expect(appleShort.recentDifferences.last == .some(nil))
    }

    @Test("D_d 只看 [d − 27, d]：第 d − 28 天的值已经出窗")
    func differenceWindowIsTwentyEightCalendarDays() {
        // 第 0 天 Apple 是 90，之后 28 天都是 60；WHOOP 恒 50。第 28 天的窗 = [1, 28]，90 不在里面。
        let apple: [Double?] = [90] + constant(60, count: 28)
        let status = CrossSourceRHRCheck.evaluate(days: series(apple: apple, whoop: constant(50, count: 29)))
        #expect(status.recentDifferences.last == .some(10))
        // 第 27 天的窗 = [0, 27]：(90 + 27 × 60) / 28 − 50 = 1710 / 28 − 50 ≈ 11.071。
        let previous = status.recentDifferences[status.recentDifferences.count - 2]
        #expect(previous.map { isApproximatelyEqual($0, 1710.0 / 28 - 50, tolerance: 1e-12) } == true)
    }

    // MARK: - 判定

    @Test("14 天全部越界 → 不一致")
    func fourteenOutOfBandDaysAreInconsistent() {
        // Apple 70、WHOOP 50：第 13 天起两源各有 14 个值，D = 20。第 26 天是第 14 个 D。
        let days = series(apple: constant(70, count: 27), whoop: constant(50, count: 27))

        let status = CrossSourceRHRCheck.evaluate(days: days)
        #expect(status.isInconsistent)
        #expect(status.latestDate == "2026-09-27")
        #expect(status.recentDifferences == constant(20, count: 14))

        // 少一天：最近 14 天里最早那天（第 12 天）D 还缺 → 一致。
        let oneShort = CrossSourceRHRCheck.evaluate(days: Array(days.dropLast()))
        #expect(!oneShort.isInconsistent)
        #expect(oneShort.recentDifferences.first == .some(nil))
    }

    @Test("越界两个方向都算：Apple 日间比睡眠低（D < 0）同样判不一致")
    func negativeDifferenceIsAlsoOutOfBand() {
        let status = CrossSourceRHRCheck.evaluate(days: series(apple: constant(45, count: 27), whoop: constant(50, count: 27)))
        #expect(status.isInconsistent)
        #expect(status.recentDifferences == constant(-5, count: 14))
    }

    @Test("13 天越界 + 1 天带内 → 一致")
    func thirteenOutPlusOneInIsConsistent() {
        // WHOOP 恒 50.5；Apple 前 30 天 55，第 30 天起 83。第 d ≥ 30 天窗内 m = d − 29 个 83：D = 4.5 + m。
        // m = 5（第 34 天）D = 9.5 在带内；m = 6（第 35 天）起 10.5 越界。
        let apple: [Double?] = constant(55, count: 30) + constant(83, count: 19)
        let whoop = constant(50.5, count: 49)

        // 第 47 天：最近 14 天 = 第 34–47 天，第 34 天在带内、其余 13 天越界。
        let thirteen = CrossSourceRHRCheck.evaluate(days: Array(series(apple: apple, whoop: whoop).prefix(48)))
        #expect(thirteen.recentDifferences.first == .some(9.5))
        #expect(thirteen.recentDifferences.dropFirst().allSatisfy { ($0 ?? 0) > 10 })
        #expect(!thirteen.isInconsistent)

        // 第 48 天：第 35–48 天 14 天全部越界。
        let fourteen = CrossSourceRHRCheck.evaluate(days: series(apple: apple, whoop: whoop))
        #expect(fourteen.recentDifferences.first == .some(10.5))
        #expect(fourteen.isInconsistent)
    }

    @Test("中间一天 D 缺失打断连续 → 一致")
    func missingDifferenceInTheMiddleBreaksTheRun() {
        // Apple 每天 70。WHOOP（值 50）在第 0 天、第 2–14 天、第 29 天起有值：第 27 天窗 [0, 27] 恰 14 个；
        // 第 28 天第 0 天出窗、第 28 天没有值 → 13 个，D 缺；第 29 天起每天进一个、出的是空日或第 2–14 天之一，恒 14 个。
        var whoop: [Double?] = constant(nil, count: 35)
        whoop[0] = 50
        for day in 2...14 { whoop[day] = 50 }
        for day in 29..<35 { whoop[day] = 50 }
        let apple = constant(70, count: 35)

        // 第 34 天：最近 14 天 = 第 21–34 天，第 28 天 D 缺，其余 13 天 D = 20。
        let broken = CrossSourceRHRCheck.evaluate(days: series(apple: apple, whoop: whoop))
        #expect(broken.recentDifferences[7] == nil)
        #expect(broken.recentDifferences.compactMap { $0 } == Array(repeating: 20.0, count: 13))
        #expect(!broken.isInconsistent)

        // 对照：第 28 天补上 WHOOP 值 → 窗内 14 个，D = 20，14 天全越界 → 不一致。只差这一个值。
        whoop[28] = 50
        let unbroken = CrossSourceRHRCheck.evaluate(days: series(apple: apple, whoop: whoop))
        #expect(unbroken.recentDifferences == constant(20, count: 14))
        #expect(unbroken.isInconsistent)
    }

    @Test("回到带内一天立即解除")
    func singleInBandDayClearsImmediately() {
        // WHOOP 恒 50.5；Apple 前 30 天 83，第 30 天起 55。第 d ≥ 30 天窗内 m = d − 29 个 55：D = 32.5 − m。
        // 第 51 天 m = 22 → D = 10.5（越界）；第 52 天 m = 23 → D = 9.5（带内）。
        let apple: [Double?] = constant(83, count: 30) + constant(55, count: 23)
        let whoop = constant(50.5, count: 53)
        let days = series(apple: apple, whoop: whoop)

        let before = CrossSourceRHRCheck.evaluate(days: Array(days.prefix(52)))
        #expect(before.recentDifferences.last == .some(10.5))
        #expect(before.isInconsistent)

        let after = CrossSourceRHRCheck.evaluate(days: days)
        #expect(after.recentDifferences.last == .some(9.5))
        #expect(!after.isInconsistent)
    }

    @Test("0 与 10 本身算带内")
    func bandEndpointsAreInside() {
        let atUpper = CrossSourceRHRCheck.evaluate(days: series(apple: constant(60, count: 27), whoop: constant(50, count: 27)))
        #expect(atUpper.recentDifferences == constant(10, count: 14))
        #expect(!atUpper.isInconsistent)

        let atLower = CrossSourceRHRCheck.evaluate(days: series(apple: constant(50, count: 27), whoop: constant(50, count: 27)))
        #expect(atLower.recentDifferences == constant(0, count: 14))
        #expect(!atLower.isInconsistent)

        // 对照：刚出界半拍就判不一致。
        let justAbove = CrossSourceRHRCheck.evaluate(days: series(apple: constant(60.5, count: 27), whoop: constant(50, count: 27)))
        #expect(justAbove.isInconsistent)
        let justBelow = CrossSourceRHRCheck.evaluate(days: series(apple: constant(49.5, count: 27), whoop: constant(50, count: 27)))
        #expect(justBelow.isInconsistent)
    }

    @Test("没有日子时状态为空、一致；状态 Codable 往返后相等")
    func emptyAndCodable() throws {
        let empty = CrossSourceRHRCheck.evaluate(days: [])
        #expect(empty == CrossSourceRHRStatus(latestDate: nil, recentDifferences: [], isInconsistent: false))

        let status = CrossSourceRHRCheck.evaluate(days: series(apple: constant(70, count: 20), whoop: constant(50, count: 20)))
        #expect(status.recentDifferences.count == CrossSourceRHRCheck.runDays)
        let decoded = try JSONDecoder().decode(CrossSourceRHRStatus.self, from: try JSONEncoder().encode(status))
        #expect(decoded == status)
    }
}
