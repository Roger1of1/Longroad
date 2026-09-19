import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

@Suite("行为层：周均值、睡眠中点 SD、贝叶斯斜率检验")
struct BehaviorTrendTestTests {

    // MARK: - 夹具

    /// 2026-01-05 00:00 UTC，星期一，ISO 2026 年第 2 周的第一天。
    private static let mondayEpoch: TimeInterval = 1_767_571_200
    /// 2025-12-29 00:00 UTC，星期一，ISO 2026 年第 1 周的第一天（日历年仍是 2025）。
    private static let crossYearMondayEpoch: TimeInterval = 1_766_966_400
    private static let secondsPerDay: TimeInterval = 86_400
    /// 主睡眠：前一日当地 23:00 入睡（= `cycleStart`，R-1-1），当日 07:00 起床（= `sleepEnd`）。
    private static let onsetSecondsBeforeMidnight: TimeInterval = 3_600
    private static let wakeSecondsOfDay: TimeInterval = 7 * 3_600
    /// 周内 7 天相对周均值的固定偏移，和为 0；样本 SD = 216.0246898、标准误 = 81.6496581。
    private static let withinWeekOffsets: [Double] = [200, -200, 100, -100, 300, -300, 0]
    /// 零和周间抖动：让回归离开零残差、走 t 分布分支。叠在 −300/周上 OLS 斜率为 −348。
    private static let weekJitter: [Double] = [120, -80, 60, -140, 90, -40, 30, -40]
    /// 零和周间抖动（睡眠中点 SD 用）：叠在 +360/周上 OLS 斜率为 +350。
    private static let midpointJitter: [Double] = [40, -20, 30, -50, 10, -30, 20, 0]
    /// 8 周从 1 月 5 日起：前 4 周的周一在 1 月，后 4 周在 2 月。
    private static let eightWeekMonths = [1, 1, 1, 1, 2, 2, 2, 2]
    /// 周内 7 天的标准误（见 withinWeekOffsets）。
    private static let weeklyStandardError = 81.6496580927726

    private let utc = Calendar.deterministic(offset: 0)

    private func makeRow(
        id: String,
        cycleStart: Date,
        offset: TimeInterval,
        isScored: Bool,
        lnRMSSD: Double?,
        totalSleepTime: TimeInterval?,
        sleepOnset: Date?,
        sleepEnd: Date?,
        steps: Double?
    ) -> FeatureRow {
        FeatureRow(
            cycleID: CycleID(id),
            cycleStart: cycleStart,
            timezoneOffset: offset,
            labels: [],
            lnRMSSD: lnRMSSD, sleepRHR: nil, spo2: nil, skinTemp: nil,
            isCalibrating: false, isScored: isScored,
            totalSleepTime: totalSleepTime, remTime: nil, slowWaveTime: nil,
            respiratoryRate: nil, sleepOnset: sleepOnset, sleepEnd: sleepEnd,
            strain: nil,
            steps: steps, walkingSpeed: nil, vo2Max: nil, standHours: nil
        )
    }

    /// 起床日为第 `day` 个当地日的行：主睡眠 = 前一日 23:00 → 当日 07:00，`cycleStart` = 入睡时刻（R-1-1）。
    /// `hasMainSleep == false` 模拟 `recovery.sleepID` 与主睡眠不一致被清空的行：睡眠字段 nil，`cycleStart` 不变。
    private func wakeRow(
        day: Int,
        start: TimeInterval = BehaviorTrendTestTests.mondayEpoch,
        offset: TimeInterval = 0,
        steps: Double? = nil,
        totalSleepTime: TimeInterval? = nil,
        hasMainSleep: Bool = true
    ) -> FeatureRow {
        let localMidnight = start + TimeInterval(day) * Self.secondsPerDay - offset
        let onset = Date(timeIntervalSince1970: localMidnight - Self.onsetSecondsBeforeMidnight)
        let end = Date(timeIntervalSince1970: localMidnight + Self.wakeSecondsOfDay)
        return makeRow(
            id: "w\(day)", cycleStart: onset, offset: offset, isScored: true,
            lnRMSSD: nil, totalSleepTime: totalSleepTime,
            sleepOnset: hasMainSleep ? onset : nil, sleepEnd: hasMainSleep ? end : nil,
            steps: steps
        )
    }

    /// 入睡日为第 `onsetDay` 个当地日的夜：睡眠中点在**当地** `midpointSecondsOfDay`，主睡眠固定 8 小时。
    /// 中点 < 12:00 属次日凌晨，否则属当日晚上（如 23:30）。`cycleStart` = 入睡时刻。
    private func nightRow(
        onsetDay: Int,
        start: TimeInterval = BehaviorTrendTestTests.mondayEpoch,
        offset: TimeInterval = 0,
        midpointSecondsOfDay: TimeInterval = 3 * 3_600,
        isScored: Bool = true,
        lnRMSSD: Double? = nil,
        hasSleepEnd: Bool = true
    ) -> FeatureRow {
        let localMidnight = start + TimeInterval(onsetDay) * Self.secondsPerDay - offset
        let midpointEpoch = midpointSecondsOfDay < 43_200
            ? localMidnight + Self.secondsPerDay + midpointSecondsOfDay
            : localMidnight + midpointSecondsOfDay
        let onset = Date(timeIntervalSince1970: midpointEpoch - 4 * 3_600)
        let end = Date(timeIntervalSince1970: midpointEpoch + 4 * 3_600)
        return makeRow(
            id: "n\(onsetDay)", cycleStart: onset, offset: offset, isScored: isScored,
            lnRMSSD: lnRMSSD, totalSleepTime: nil,
            sleepOnset: onset, sleepEnd: hasSleepEnd ? end : nil, steps: nil
        )
    }

    /// `weeks` 周步数：第 w 周均值 = start + perWeek·w + weekJitter[w]，周内加固定偏移 × offsetScale。
    private func stepRows(
        weeks: Int, start: Double, perWeek: Double, offsetScale: Double = 1, weekJitter: [Double] = []
    ) -> [FeatureRow] {
        (0..<(weeks * 7)).map { day in
            let week = day / 7
            let jitter = week < weekJitter.count ? weekJitter[week] : 0
            let value = start + perWeek * Double(week) + jitter + Self.withinWeekOffsets[day % 7] * offsetScale
            return wakeRow(day: day, steps: value)
        }
    }

    /// 直接构造周统计量（跳过聚合），weekIndex 从 202602 起连续，全部周同一个标准误。
    private func weeks(values: [Double], months: [Int], standardError: Double) -> [WeeklyMean] {
        weeks(values: values, months: months, standardErrors: Array(repeating: standardError, count: values.count))
    }

    /// 直接构造周统计量，每周各自的标准误（审查发现 4：验证 MDC 用「窗内各周标准误的均值」而不是逐位相同的常量）。
    private func weeks(values: [Double], months: [Int], standardErrors: [Double]) -> [WeeklyMean] {
        values.enumerated().map { index, value in
            WeeklyMean(
                weekIndex: 202_602 + index, value: value, sampleCount: 7,
                month: months[index], standardError: standardErrors[index]
            )
        }
    }

    private func isApproximatelyEqual(_ a: Double, _ b: Double, tolerance: Double) -> Bool {
        abs(a - b) <= tolerance
    }

    // MARK: - weeklyMeans：周边界、月份、锚点

    @Test("从周一起 56 个起床日恰好 8 个 ISO 周：weekIndex 202602…202609、每周 7 天、月份前 4 周 1 月后 4 周 2 月、均值与标准误等于设计值")
    func eightISOWeeksFromMonday() throws {
        let weekly = BehaviorTrendTest.weeklyMeans(rows: stepRows(weeks: 8, start: 8000, perWeek: -300), key: .steps, calendar: utc)
        #expect(weekly.map(\.weekIndex) == [202_602, 202_603, 202_604, 202_605, 202_606, 202_607, 202_608, 202_609])
        // 错用 cycleStart（前一日 23:00）归周时：第一行落到 202601、最后一周只有 6 天
        #expect(weekly.map(\.sampleCount) == Array(repeating: 7, count: 8))
        #expect(weekly.map(\.month) == Self.eightWeekMonths)
        for (index, week) in weekly.enumerated() {
            // 偏移和为 0，均值精确；容差 1e-9 只挡浮点求和误差
            #expect(isApproximatelyEqual(week.value, 8000 - 300 * Double(index), tolerance: 1e-9), "第 \(index) 周均值 \(week.value)")
            // 标准误 = 216.0246898/√7（Python statistics.stdev / sqrt(7)）
            #expect(isApproximatelyEqual(week.standardError, Self.weeklyStandardError, tolerance: 1e-9), "第 \(index) 周标准误 \(week.standardError)")
        }
    }

    @Test("跨年周：起床日 2025-12-29（周一）起 7 天属 ISO 2026 年第 1 周，weekIndex = 202601 而不是 202553，月份取周一的 12 月")
    func crossYearWeekUsesISOYear() throws {
        let rows = (0..<7).map { wakeRow(day: $0, start: Self.crossYearMondayEpoch, steps: 7000) }
        let weekly = BehaviorTrendTest.weeklyMeans(rows: rows, key: .steps, calendar: utc)
        let week = try #require(weekly.first)
        #expect(weekly.count == 1)
        #expect(week.weekIndex == 202_601)
        #expect(week.sampleCount == 7)
        #expect(week.month == 12)
    }

    @Test("month 取该周周一所在月：2026-03-30 那周只有 4 月 1–4 日四天有值，month = 3 不是 4")
    func monthIsTakenFromMonday() throws {
        // 第 84 天 = 2026-03-30 周一（ISO 第 14 周）；第 86…89 天 = 4 月 1 日（周三）…4 月 4 日（周六）
        let rows = (86...89).map { wakeRow(day: $0, steps: 6000) }
        let weekly = BehaviorTrendTest.weeklyMeans(rows: rows, key: .steps, calendar: utc)
        let week = try #require(weekly.first)
        #expect(weekly.count == 1)
        #expect(week.weekIndex == 202_614)
        #expect(week.sampleCount == 4)
        #expect(week.month == 3)
    }

    @Test("缺失日与 NaN 不计入 sampleCount；有效天 3 的周被丢弃，有效天 4 的周保留且均值只算这 4 天")
    func missingDaysAndSparseWeeks() throws {
        var rows: [FeatureRow] = []
        for day in 0..<21 {
            let value: Double?
            switch day {
            case 0..<7: value = 8000                       // 第 1 周：7 天齐全
            case 7, 8, 9: value = 5000                     // 第 2 周：只有 3 天 → 丢弃
            case 14: value = 6000                          // 第 3 周：4 天，均值 6250
            case 15: value = 6100
            case 16: value = 6400
            case 17: value = 6500
            case 18: value = .nan                          // 非有限值不算有效天
            default: value = nil
            }
            rows.append(wakeRow(day: day, steps: value))
        }
        let weekly = BehaviorTrendTest.weeklyMeans(rows: rows, key: .steps, calendar: utc)
        #expect(weekly.count == 2)
        let first = try #require(weekly.first)
        let last = try #require(weekly.last)
        #expect(first.weekIndex == 202_602)
        #expect(first.sampleCount == 7)
        #expect(last.weekIndex == 202_604)
        #expect(last.sampleCount == 4)
        #expect(isApproximatelyEqual(last.value, 6250, tolerance: 1e-9))
    }

    @Test("锚点按特征分：同一批周一…周日起床的行，steps 按起床日全在第 2 周（7 天）；totalSleepTime 按入睡时刻，周日 23:00 那夜落到第 1 周被丢弃（6 天，分钟为单位）")
    func daytimeKeysAnchorOnWakeDayNightKeysOnCycleStart() throws {
        let rows = (0..<7).map { wakeRow(day: $0, steps: 5000, totalSleepTime: 7 * 3_600) }
        let stepsWeekly = BehaviorTrendTest.weeklyMeans(rows: rows, key: .steps, calendar: utc)
        let sleepWeekly = BehaviorTrendTest.weeklyMeans(rows: rows, key: .totalSleepTime, calendar: utc)
        let stepsWeek = try #require(stepsWeekly.first)
        let sleepWeek = try #require(sleepWeekly.first)
        #expect(stepsWeekly.count == 1)
        #expect(stepsWeek.weekIndex == 202_602)
        #expect(stepsWeek.sampleCount == 7)
        #expect(sleepWeekly.count == 1)
        #expect(sleepWeek.weekIndex == 202_602)
        #expect(sleepWeek.sampleCount == 6)
        // 经 FeatureFilter.observationValue：秒 → 分钟（直接读 row.totalSleepTime 会得到 25200）
        #expect(sleepWeek.value == 420)
    }

    @Test("无主睡眠的行（sleepEnd 为 nil）steps 退回 cycleStart 归周：周日 23:00 的那行落到第 1 周，其余 6 行仍计入第 2 周，不是整行丢弃")
    func rowsWithoutMainSleepFallBackToCycleStart() throws {
        let rows = (0..<7).map { wakeRow(day: $0, steps: 5000, hasMainSleep: false) }
        let weekly = BehaviorTrendTest.weeklyMeans(rows: rows, key: .steps, calendar: utc)
        let week = try #require(weekly.first)
        #expect(weekly.count == 1)
        #expect(week.weekIndex == 202_602)
        #expect(week.sampleCount == 6)
    }

    @Test("每日值经 FeatureFilter.observationValue 取：未打分夜的 lnRMSSD 不计入，4 个打分夜保留、3 个打分夜丢弃")
    func usesObservationValueMasking() throws {
        let fourScored = (0..<7).map { nightRow(onsetDay: $0, isScored: $0 < 4, lnRMSSD: 4.0) }
        let weekly = BehaviorTrendTest.weeklyMeans(rows: fourScored, key: .lnRMSSD, calendar: utc)
        let week = try #require(weekly.first)
        #expect(weekly.count == 1)
        #expect(week.sampleCount == 4)   // 直接读 row.lnRMSSD 会得到 7

        let threeScored = (0..<7).map { nightRow(onsetDay: $0, isScored: $0 < 3, lnRMSSD: 4.0) }
        #expect(BehaviorTrendTest.weeklyMeans(rows: threeScored, key: .lnRMSSD, calendar: utc).isEmpty)
    }

    @Test("周归属看传入日历的时区：同一批 05:00 UTC 的无睡眠行，UTC 日历下第 2 周有 6 天，UTC−10 日历下只有 5 天")
    func calendarTimezoneDecidesWeek() throws {
        // 2026-01-04（周日）05:00 UTC 起连续 7 天，无主睡眠 → 锚点 cycleStart。
        // UTC：周日 1 天（第 1 周，丢弃）+ 周一…周六 6 天（第 2 周）。
        // UTC−10：当地是周六 19:00、周日 19:00（第 1 周，丢弃）+ 周一…周五 19:00 共 5 天（第 2 周）。
        let sundayFive = Self.mondayEpoch - Self.secondsPerDay + 5 * 3_600
        let rows = (0..<7).map { day in
            makeRow(
                id: "c\(day)", cycleStart: Date(timeIntervalSince1970: sundayFive + TimeInterval(day) * Self.secondsPerDay),
                offset: 0, isScored: true, lnRMSSD: nil, totalSleepTime: nil, sleepOnset: nil, sleepEnd: nil, steps: 5000
            )
        }
        let inUTC = BehaviorTrendTest.weeklyMeans(rows: rows, key: .steps, calendar: utc)
        let inWest = BehaviorTrendTest.weeklyMeans(rows: rows, key: .steps, calendar: Calendar.deterministic(offset: -10 * 3_600))
        let utcWeek = try #require(inUTC.first)
        let westWeek = try #require(inWest.first)
        #expect(inUTC.count == 1)
        #expect(inWest.count == 1)
        #expect(utcWeek.weekIndex == 202_602)
        #expect(westWeek.weekIndex == 202_602)
        #expect(utcWeek.sampleCount == 6)
        #expect(westWeek.sampleCount == 5)
    }

    // MARK: - sleepMidpointSDByWeek

    @Test("7 夜中点在 3:00 ± 已知分钟偏移：value = 样本 SD 1944.22 秒，标准误 = s/√12 = 561.25")
    func regularMidpointsKnownSD() throws {
        let offsetsMinutes: [Double] = [30, -30, 15, -15, 45, -45, 0]
        let rows = offsetsMinutes.enumerated().map { day, minutes in
            nightRow(onsetDay: day, midpointSecondsOfDay: 3 * 3_600 + minutes * 60)
        }
        let weekly = BehaviorTrendTest.sleepMidpointSDByWeek(rows: rows, calendar: utc)
        let week = try #require(weekly.first)
        #expect(weekly.count == 1)
        #expect(week.weekIndex == 202_602)
        #expect(week.month == 1)
        #expect(week.sampleCount == 7)
        // 秒偏移是步数偏移的 9 倍：SD = 9 × 216.0246898 = 1944.2222095
        #expect(isApproximatelyEqual(week.value, 1944.222209522358, tolerance: 1e-6))
        // s / √(2·6)
        #expect(isApproximatelyEqual(week.standardError, 561.2486080160912, tolerance: 1e-6))
    }

    @Test("跨午夜环形折返：4 夜中点 23:30、3 夜 03:30，SD 是 7697 秒（相差 4 小时），不是不折返的 38486 秒（相差 20 小时）")
    func circularFoldAcrossMidnight() throws {
        let midpoints: [TimeInterval] = [
            23 * 3_600 + 1_800, 23 * 3_600 + 1_800, 23 * 3_600 + 1_800, 23 * 3_600 + 1_800,
            3 * 3_600 + 1_800, 3 * 3_600 + 1_800, 3 * 3_600 + 1_800,
        ]
        let rows = midpoints.enumerated().map { day, midpoint in nightRow(onsetDay: day, midpointSecondsOfDay: midpoint) }
        let week = try #require(BehaviorTrendTest.sleepMidpointSDByWeek(rows: rows, calendar: utc).first)
        #expect(week.sampleCount == 7)
        // 折返后的值：−12600 ×4、+1800 ×3 → 样本 SD 7697.1237671
        #expect(isApproximatelyEqual(week.value, 7697.123767077822, tolerance: 1e-6))
    }

    @Test("折返后的中点：23:30 → −12600、03:30 → +1800、03:00 → 0、07:00 → +14400；缺 sleepEnd 或 end ≤ onset 为 nil")
    func foldedMidpointHelper() {
        #expect(BehaviorTrendTest.foldedSleepMidpoint(row: nightRow(onsetDay: 0, midpointSecondsOfDay: 23 * 3_600 + 1_800)) == -12_600)
        #expect(BehaviorTrendTest.foldedSleepMidpoint(row: nightRow(onsetDay: 0, midpointSecondsOfDay: 3 * 3_600 + 1_800)) == 1_800)
        #expect(BehaviorTrendTest.foldedSleepMidpoint(row: nightRow(onsetDay: 0, midpointSecondsOfDay: 3 * 3_600)) == 0)
        #expect(BehaviorTrendTest.foldedSleepMidpoint(row: nightRow(onsetDay: 0, midpointSecondsOfDay: 7 * 3_600)) == 14_400)

        #expect(BehaviorTrendTest.foldedSleepMidpoint(row: nightRow(onsetDay: 0, hasSleepEnd: false)) == nil)

        let onset = Date(timeIntervalSince1970: Self.mondayEpoch - 3_600)
        let endBeforeOnset = makeRow(
            id: "y", cycleStart: onset, offset: 0, isScored: true, lnRMSSD: nil, totalSleepTime: nil,
            sleepOnset: onset, sleepEnd: onset.addingTimeInterval(-600), steps: nil
        )
        #expect(BehaviorTrendTest.foldedSleepMidpoint(row: endBeforeOnset) == nil)
    }

    @Test("只有 onset 没有 end 的夜不计入；4 个完整夜的周保留、3 个完整夜的周丢弃")
    func incompleteNightsSkippedAndSparseWeeksDropped() throws {
        let rows = (0..<14).map { day in
            let complete = day < 4 || (7..<10).contains(day)
            return nightRow(onsetDay: day, hasSleepEnd: complete)
        }
        let weekly = BehaviorTrendTest.sleepMidpointSDByWeek(rows: rows, calendar: utc)
        let week = try #require(weekly.first)
        #expect(weekly.count == 1)
        #expect(week.weekIndex == 202_602)
        #expect(week.sampleCount == 4)
        #expect(week.value == 0)   // 4 个中点完全相同
    }

    @Test("中点的日内秒数按该行自己的时区偏移算：后 3 夜时区 +8 小时但当地中点仍是 3:00，SD 为 0")
    func perRowTimezoneForMidpoint() throws {
        let rows = (0..<7).map { day in
            nightRow(onsetDay: day, offset: day < 4 ? 0 : 8 * 3_600, midpointSecondsOfDay: 3 * 3_600)
        }
        let week = try #require(BehaviorTrendTest.sleepMidpointSDByWeek(rows: rows, calendar: utc).first)
        #expect(week.sampleCount == 7)
        // 若用传入的 UTC 日历算日内秒数，后 3 夜会落在 19:00 UTC，折返后 −28800，SD 远大于 0
        #expect(week.value == 0)
    }

    // MARK: - evaluate：步数（下降为坏）

    @Test("8 周步数每周 −300：P(slope<0) > 0.95，累计 −2100 超过实际阈 1000，返回发现")
    func eightWeeksDecliningThreeHundred() throws {
        let weekly = BehaviorTrendTest.weeklyMeans(rows: stepRows(weeks: 8, start: 8000, perWeek: -300), key: .steps, calendar: utc)
        let finding = try #require(BehaviorTrendTest.evaluate(
            key: .steps, weekly: weekly, practicalThreshold: EngineParameters.Behavior.stepsPracticalThreshold
        ))
        #expect(finding.key == .steps)
        #expect(finding.weeks == 8)
        // 精确线性数据：OLS 斜率恰为 −300，容差只挡 Cholesky 舍入
        #expect(isApproximatelyEqual(finding.slopePerWeek, -300, tolerance: 1e-6), "斜率 \(finding.slopePerWeek)")
        #expect(isApproximatelyEqual(finding.cumulativeChange, -2100, tolerance: 1e-6), "累计 \(finding.cumulativeChange)")
        #expect(finding.probabilityDeclining > 0.999)
    }

    @Test("8 周步数每周 −100：P>0.95 但累计 −700 未超实际阈 1000，返回 nil")
    func eightWeeksDecliningOneHundredReturnsNil() {
        let weekly = BehaviorTrendTest.weeklyMeans(rows: stepRows(weeks: 8, start: 8000, perWeek: -100), key: .steps, calendar: utc)
        #expect(BehaviorTrendTest.evaluate(key: .steps, weekly: weekly, practicalThreshold: 1000) == nil)
    }

    @Test("只有 3 周：即使每周 −600（累计已超实际阈）也返回 nil")
    func threeWeeksReturnsNil() {
        let weekly = BehaviorTrendTest.weeklyMeans(rows: stepRows(weeks: 3, start: 8000, perWeek: -600), key: .steps, calendar: utc)
        #expect(weekly.count == 3)
        // 累计 = −600 × 2 = −1200，|−1200| > max(MDC ≈ 226, 1000)；若「≥4 周」的门被删或降到 3，这里会翻红
        #expect(BehaviorTrendTest.evaluate(key: .steps, weekly: weekly, practicalThreshold: 1000) == nil)
    }

    @Test("周内噪声让 MDC = 2261.7 > 实际阈 1000：每周 −300、累计 2100 < MDC，返回 nil")
    func withinWeekNoiseRaisesMDCAboveCumulative() throws {
        let weekly = BehaviorTrendTest.weeklyMeans(
            rows: stepRows(weeks: 8, start: 8000, perWeek: -300, offsetScale: 10), key: .steps, calendar: utc
        )
        let first = try #require(weekly.first)
        // 10 × 81.6496581 = 816.4966；MDC = 2.77 × 816.4966 = 2261.716
        #expect(isApproximatelyEqual(first.standardError, 816.496580927726, tolerance: 1e-6))
        #expect(BehaviorTrendTest.evaluate(key: .steps, weekly: weekly, practicalThreshold: 1000) == nil)
    }

    @Test("MDC 的 SEM 是窗内各周标准误的均值，不是逐位相同或取最大：SE = [100×7, 2000] 均值 337.5 → MDC 934.9 < 累计 2100，返回发现；若取 max（2000）MDC 5540 会 nil")
    func mdcUsesMeanOfWeeklyStandardErrors() throws {
        let values = (0..<8).map { 8000 - 300 * Double($0) }
        let standardErrors = Array(repeating: 100.0, count: 7) + [2_000.0]
        let weekly = weeks(values: values, months: Self.eightWeekMonths, standardErrors: standardErrors)
        let finding = try #require(BehaviorTrendTest.evaluate(key: .steps, weekly: weekly, practicalThreshold: 1000))
        #expect(isApproximatelyEqual(finding.slopePerWeek, -300, tolerance: 1e-6))
        #expect(isApproximatelyEqual(finding.cumulativeChange, -2100, tolerance: 1e-6))
    }

    @Test("步数每周 +300（上升）：P(slope<0) 接近 0，返回 nil")
    func risingStepsReturnsNil() {
        let weekly = BehaviorTrendTest.weeklyMeans(rows: stepRows(weeks: 8, start: 8000, perWeek: 300), key: .steps, calendar: utc)
        #expect(BehaviorTrendTest.evaluate(key: .steps, weekly: weekly, practicalThreshold: 1000) == nil)
    }

    @Test("零和周间抖动叠在 −300/周上：走 t 分布分支，斜率 −348、累计 −2436、P = 0.99998127（df = 5）")
    func jitteredDeclineExercisesPosteriorT() throws {
        let weekly = BehaviorTrendTest.weeklyMeans(
            rows: stepRows(weeks: 8, start: 8000, perWeek: -300, weekJitter: Self.weekJitter), key: .steps, calendar: utc
        )
        let finding = try #require(BehaviorTrendTest.evaluate(key: .steps, weekly: weekly, practicalThreshold: 1000))
        // 1 月组 Sxy = −320、2 月组 −160，合并 −480/10 = −48 → −348
        #expect(isApproximatelyEqual(finding.slopePerWeek, -348, tolerance: 1e-6), "斜率 \(finding.slopePerWeek)")
        #expect(isApproximatelyEqual(finding.cumulativeChange, -2436, tolerance: 1e-6), "累计 \(finding.cumulativeChange)")
        // RSS = 32360、s² = 6472、Var(b) = 6472/10、t = −13.68、P = T₅(13.68)
        #expect(isApproximatelyEqual(finding.probabilityDeclining, 0.9999812749569695, tolerance: 1e-8), "P \(finding.probabilityDeclining)")
        #expect(finding.probabilityDeclining < 1)
    }

    // MARK: - evaluate：睡眠中点 SD（上升为坏）

    @Test("睡眠中点 SD 每周 +6 分钟叠零和抖动共 8 周：probabilityDeclining 是 P(slope>0)，斜率 +350、累计 +2450 秒 > 1800，返回发现")
    func midpointSDRisingIsAdverse() throws {
        let values = (0..<8).map { 1200 + 360 * Double($0) + Self.midpointJitter[$0] }
        let weekly = weeks(values: values, months: Self.eightWeekMonths, standardError: 60)
        let finding = try #require(BehaviorTrendTest.evaluate(
            key: .sleepOnsetShift, weekly: weekly,
            practicalThreshold: EngineParameters.Behavior.sleepMidpointSDPracticalThreshold
        ))
        #expect(finding.key == .sleepOnsetShift)
        #expect(finding.weeks == 8)
        #expect(isApproximatelyEqual(finding.slopePerWeek, 350, tolerance: 1e-6), "斜率 \(finding.slopePerWeek)")
        #expect(isApproximatelyEqual(finding.cumulativeChange, 2450, tolerance: 1e-6), "累计 \(finding.cumulativeChange)")
        // 若算成 P(slope<0) 会是 2.6e-7
        #expect(isApproximatelyEqual(finding.probabilityDeclining, 0.9999997407716874, tolerance: 1e-8), "P \(finding.probabilityDeclining)")
    }

    @Test("睡眠中点 SD 每周 −6 分钟（变规律）：对该键下降是好转，返回 nil")
    func midpointSDFallingIsImprovement() {
        let values = (0..<8).map { 4000 - 360 * Double($0) + Self.midpointJitter[$0] }
        let weekly = weeks(values: values, months: Self.eightWeekMonths, standardError: 60)
        #expect(BehaviorTrendTest.evaluate(key: .sleepOnsetShift, weekly: weekly, practicalThreshold: 1800) == nil)
    }

    // MARK: - evaluate：月份哑变量、窗口、顺序、非法输入

    @Test("月份阶跃不被当成斜率：1 月 4 周 8000 上下、2 月 4 周 6000 上下，加哑变量后斜率 −20、P = 0.755 → nil；同一组值全在 1 月则斜率 −385.71、P = 0.99810、累计 −2700 → 发现")
    func monthStepIsAbsorbedByDummy() throws {
        let values: [Double] = [8000, 8100, 7900, 8000, 6000, 6100, 5900, 6000]
        let twoMonths = weeks(values: values, months: Self.eightWeekMonths, standardError: Self.weeklyStandardError)
        #expect(BehaviorTrendTest.evaluate(key: .steps, weekly: twoMonths, practicalThreshold: 1000) == nil)

        let oneMonth = weeks(values: values, months: Array(repeating: 1, count: 8), standardError: Self.weeklyStandardError)
        let finding = try #require(BehaviorTrendTest.evaluate(key: .steps, weekly: oneMonth, practicalThreshold: 1000))
        // Sxy = −16200、Sxx = 42
        #expect(isApproximatelyEqual(finding.slopePerWeek, -385.7142857142857, tolerance: 1e-6))
        #expect(isApproximatelyEqual(finding.cumulativeChange, -2700, tolerance: 1e-6))
        #expect(isApproximatelyEqual(finding.probabilityDeclining, 0.9981042553578501, tolerance: 1e-8), "P \(finding.probabilityDeclining)")
    }

    @Test("4 周跨月时不加月份项（残差自由度要 ≥2）：[9000, 8200, 6500, 5200] 斜率 −1310、df = 2、P = 0.99577、累计 −3930 → 发现")
    func fourWeeksDropMonthDummy() throws {
        let weekly = weeks(values: [9000, 8200, 6500, 5200], months: [1, 1, 2, 2], standardError: Self.weeklyStandardError)
        // 手算：Sxy = −6550、Sxx = 5 → −1310；RSS = 147000、s² = 73500、SE = 121.24、t = −10.80。
        // 若按「≤ 周数−2」加哑变量（df = 1）：斜率 −1050、P = 0.9256 → nil。
        let finding = try #require(BehaviorTrendTest.evaluate(key: .steps, weekly: weekly, practicalThreshold: 1000))
        #expect(finding.weeks == 4)
        #expect(isApproximatelyEqual(finding.slopePerWeek, -1310, tolerance: 1e-6))
        #expect(isApproximatelyEqual(finding.cumulativeChange, -3930, tolerance: 1e-6))
        #expect(isApproximatelyEqual(finding.probabilityDeclining, 0.99577129017015, tolerance: 1e-8), "P \(finding.probabilityDeclining)")
    }

    @Test("4 周单月边界 (a)：[8000, 7000, 6400, 6500] 斜率 −510、df = 2、P = 0.949728 < 0.95，即使累计 −1530 超阈也返回 nil")
    func fourWeeksSingleMonthBelowProbabilityThreshold() throws {
        let weekly = weeks(values: [8_000, 7_000, 6_400, 6_500], months: Array(repeating: 1, count: 4), standardError: Self.weeklyStandardError)
        // Sxy = −2550、Sxx = 5 → −510；RSS = 307000、s² = 153500、SE = 175.214、t = −2.9107
        #expect(BehaviorTrendTest.evaluate(key: .steps, weekly: weekly, practicalThreshold: 1000) == nil)
    }

    @Test("4 周单月边界 (b)：[8000, 7100, 7200, 6700] 斜率 −380、df = 2、P = 0.950343 ≥ 0.95，返回发现，累计 −1140")
    func fourWeeksSingleMonthAboveProbabilityThreshold() throws {
        let weekly = weeks(values: [8_000, 7_100, 7_200, 6_700], months: Array(repeating: 1, count: 4), standardError: Self.weeklyStandardError)
        // Sxy = −1900、Sxx = 5 → −380；RSS = 168000、s² = 84000、SE = 129.615、t = −2.9319
        let finding = try #require(BehaviorTrendTest.evaluate(key: .steps, weekly: weekly, practicalThreshold: 1000))
        #expect(isApproximatelyEqual(finding.slopePerWeek, -380, tolerance: 1e-6), "斜率 \(finding.slopePerWeek)")
        #expect(isApproximatelyEqual(finding.cumulativeChange, -1140, tolerance: 1e-6), "累计 \(finding.cumulativeChange)")
        #expect(isApproximatelyEqual(finding.probabilityDeclining, 0.9503431899829784, tolerance: 1e-8), "P \(finding.probabilityDeclining)")
    }

    @Test("月份哑变量规则：k 个月给 k−1 个（最早周的月份为参照），只在残差自由度 n−2−(k−1) ≥ 2 时加")
    func monthDummyRule() {
        let se = Self.weeklyStandardError
        #expect(BehaviorTrendTest.monthDummies(for: weeks(values: [1, 2, 3, 4], months: [1, 1, 2, 2], standardError: se)) == [])
        #expect(BehaviorTrendTest.monthDummies(for: weeks(values: [1, 2, 3, 4, 5], months: [1, 1, 2, 2, 2], standardError: se)) == [2])
        #expect(BehaviorTrendTest.monthDummies(for: weeks(values: [1, 2, 3, 4, 5], months: [1, 1, 2, 2, 3], standardError: se)) == [])
        #expect(BehaviorTrendTest.monthDummies(for: weeks(values: [1, 2, 3, 4, 5, 6], months: [1, 1, 2, 2, 3, 3], standardError: se)) == [2, 3])
        #expect(BehaviorTrendTest.monthDummies(for: weeks(values: Array(repeating: 1, count: 8), months: Self.eightWeekMonths, standardError: se)) == [2])
        #expect(BehaviorTrendTest.monthDummies(for: weeks(values: Array(repeating: 1, count: 8), months: Array(repeating: 12, count: 8), standardError: se)) == [])
    }

    @Test("输入顺序无关：乱序传入与升序传入的结果逐位相同")
    func orderIndependent() throws {
        let sorted = weeks(values: (0..<8).map { 8000 - 300 * Double($0) + Self.weekJitter[$0] }, months: Self.eightWeekMonths, standardError: 81.65)
        let shuffled = [sorted[5], sorted[0], sorted[7], sorted[2], sorted[6], sorted[1], sorted[3], sorted[4]]
        let fromSorted = try #require(BehaviorTrendTest.evaluate(key: .steps, weekly: sorted, practicalThreshold: 1000))
        let fromShuffled = try #require(BehaviorTrendTest.evaluate(key: .steps, weekly: shuffled, practicalThreshold: 1000))
        #expect(fromSorted == fromShuffled)
        // 不排序时序号 t 会被打乱，斜率不再是 −348
        #expect(isApproximatelyEqual(fromShuffled.slopePerWeek, -348, tolerance: 1e-6))
    }

    @Test("超过 8 周只用最近 8 周：前 4 周上升 + 后 8 周下降，结果与只传后 8 周逐位相同；12 周一起回归会得到 P = 0.064 的 nil")
    func windowKeepsLastEightWeeks() throws {
        let rising = (0..<4).map { 6000 + 300 * Double($0) }
        let falling = (0..<8).map { 8000 - 300 * Double($0) + Self.weekJitter[$0] }
        let twelve = weeks(
            values: rising + falling,
            months: [1, 1, 1, 1] + Self.eightWeekMonths,
            standardError: 81.65
        )
        let lastEight = Array(twelve.suffix(8))
        let fromTwelve = try #require(BehaviorTrendTest.evaluate(key: .steps, weekly: twelve, practicalThreshold: 1000))
        let fromEight = try #require(BehaviorTrendTest.evaluate(key: .steps, weekly: lastEight, practicalThreshold: 1000))
        #expect(fromTwelve == fromEight)
        #expect(fromTwelve.weeks == 8)
    }

    @Test("重复的 weekIndex 是非法输入：返回 nil")
    func duplicateWeekIndexReturnsNil() {
        var weekly = weeks(values: (0..<8).map { 8000 - 300 * Double($0) }, months: Self.eightWeekMonths, standardError: 81.65)
        weekly.append(WeeklyMean(weekIndex: 202_605, value: 7000, sampleCount: 7, month: 1, standardError: 81.65))
        #expect(BehaviorTrendTest.evaluate(key: .steps, weekly: weekly, practicalThreshold: 1000) == nil)
    }

    @Test("非有限的周统计量不传播：任一 value 或 standardError 为 NaN / 无穷时返回 nil")
    func nonFiniteInputReturnsNil() {
        var weekly = weeks(values: (0..<8).map { 8000 - 300 * Double($0) }, months: Self.eightWeekMonths, standardError: 81.65)
        weekly[3] = WeeklyMean(weekIndex: weekly[3].weekIndex, value: .nan, sampleCount: 7, month: 1, standardError: 81.65)
        #expect(BehaviorTrendTest.evaluate(key: .steps, weekly: weekly, practicalThreshold: 1000) == nil)

        var badError = weeks(values: (0..<8).map { 8000 - 300 * Double($0) }, months: Self.eightWeekMonths, standardError: 81.65)
        badError[0] = WeeklyMean(weekIndex: badError[0].weekIndex, value: 8000, sampleCount: 7, month: 1, standardError: .infinity)
        #expect(BehaviorTrendTest.evaluate(key: .steps, weekly: badError, practicalThreshold: 1000) == nil)
    }

    @Test("方向表：下降为坏的 7 个键、上升为坏的 4 个键，与规格 7.3 一致")
    func directionTable() {
        for key in [FeatureKey.steps, .standHours, .walkingSpeed, .vo2Max, .lnRMSSD, .totalSleepTime, .spo2] {
            #expect(BehaviorTrendTest.isDeclineAdverse(for: key), "\(key)")
        }
        for key in [FeatureKey.sleepRHR, .respiratoryRate, .skinTemp, .sleepOnsetShift] {
            #expect(!BehaviorTrendTest.isDeclineAdverse(for: key), "\(key)")
        }
    }

    @Test("WeeklyMean 与 BehaviorFinding 的 Codable 往返相等")
    func codableRoundTrip() throws {
        let week = WeeklyMean(weekIndex: 202_609, value: 7321.5, sampleCount: 6, month: 2, standardError: 81.65)
        let finding = BehaviorFinding(key: .sleepOnsetShift, slopePerWeek: 360, probabilityDeclining: 0.98, cumulativeChange: 2520, weeks: 8)
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        let decodedWeek = try decoder.decode(WeeklyMean.self, from: encoder.encode(week))
        let decodedFinding = try decoder.decode(BehaviorFinding.self, from: encoder.encode(finding))
        #expect(decodedWeek == week)
        #expect(decodedFinding == finding)
    }
}
