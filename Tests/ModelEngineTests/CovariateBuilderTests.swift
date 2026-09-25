import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

@Suite("协变量构建")
struct CovariateBuilderTests {

    // MARK: - 固定日期与行构造

    /// 2026-09-14T00:00:00Z，周一。所有行的「本地第 index 天」都从这里起算。
    private static let dayZero: TimeInterval = 1_789_344_000
    /// 主睡眠起床固定在本地 07:00；行 index 就是「早上 index 醒来的那个周期」。
    private static let wakeSecondsOfDay: TimeInterval = 7 * 3600
    private static let secondsPerDay: TimeInterval = 86_400

    private let femaleProfile = UserProfile(
        sex: .female, ageYears: 30, isRegularlyTrained: false, menstrualCycleLengthDays: 28
    )
    private let maleProfile = UserProfile(
        sex: .male, ageYears: 30, isRegularlyTrained: false, menstrualCycleLengthDays: nil
    )

    private func makeRow(
        id: String,
        cycleStart: Date,
        offset: TimeInterval,
        labels: Set<ContextLabel> = [],
        strain: Double? = nil,
        totalSleepTime: TimeInterval? = nil,
        sleepOnset: Date? = nil,
        sleepEnd: Date? = nil
    ) -> FeatureRow {
        FeatureRow(
            cycleID: CycleID(id),
            cycleStart: cycleStart,
            timezoneOffset: offset,
            labels: labels,
            lnRMSSD: nil, sleepRHR: nil, spo2: nil, skinTemp: nil,
            isCalibrating: false, isScored: true,
            totalSleepTime: totalSleepTime, remTime: nil, slowWaveTime: nil,
            respiratoryRate: nil, sleepOnset: sleepOnset, sleepEnd: sleepEnd,
            strain: strain,
            steps: nil, walkingSpeed: nil, vo2Max: nil, standHours: nil
        )
    }

    /// 早上 `index` 醒来的那个周期。`onsetSecondsOfDay` 是入睡的本地日内秒数（0…86399）：
    /// ≥ 12:00 的记在前一个本地日（那一夜从前一晚开始），< 12:00 的记在 `index` 当天凌晨。
    /// WHOOP 周期从主睡眠入睡起算，所以 `cycleStart` = 入睡时刻；没有入睡时刻时用前一晚 23:00 占位。
    /// 换算成 UTC 时减去 `offset`，同一个本地时刻在不同时区对应不同 epoch。
    private func row(
        _ index: Int,
        offset: TimeInterval = 0,
        strain: Double? = nil,
        totalSleepTime: TimeInterval? = nil,
        onsetSecondsOfDay: TimeInterval? = nil,
        labels: Set<ContextLabel> = []
    ) -> FeatureRow {
        let localMidnight = Self.dayZero + TimeInterval(index) * Self.secondsPerDay - offset
        let onset: Date? = onsetSecondsOfDay.map { seconds in
            let dayStart = seconds >= 43_200 ? localMidnight - Self.secondsPerDay : localMidnight
            return Date(timeIntervalSince1970: dayStart + seconds)
        }
        let cycleStart = onset ?? Date(timeIntervalSince1970: localMidnight - 3600)
        let sleepEnd = Date(timeIntervalSince1970: localMidnight + Self.wakeSecondsOfDay)
        return makeRow(
            id: "c\(index)", cycleStart: cycleStart, offset: offset, labels: labels,
            strain: strain, totalSleepTime: totalSleepTime, sleepOnset: onset, sleepEnd: sleepEnd
        )
    }

    /// Global Constraints：浮点断言用 `isApproximatelyEqual`（`abs(a − b) <= tol`），与 Task 4 测试同名同义。
    private func isApproximatelyEqual(_ a: Double, _ b: Double, tolerance: Double) -> Bool {
        abs(a - b) <= tolerance
    }

    /// regressors 接线测试用的 62 行，t = 61：
    /// - rows[0] 是**窗外离群行**：strain 100、TST 3600、入睡 12:00。60 日窗是 rows[1..<61]，恰好不含它；
    ///   若窗上界多取一行（rows[0..<61]），strain 均值与 TST 均值都会偏离，z 不再是 0。
    /// - strain：rows[1..<59] 交替 10/20，rows[59] = rows[60] = 15 → 窗 rows[1..<61] 均值恰为 15；
    ///   rows[61] = 100 是当行离群值，正确实现必须既不把它当协变量、也不把它算进历史。
    /// - TST：rows[1..<61] 交替 6h/8h → 均值恰为 7h = 25200；rows[61] = 25200；rows[60] = 28800。
    /// - 入睡：rows[1..<61] 全在 23:00，rows[61] 在 00:00 → bedtimeShift = +1.0。
    /// - 夜间锚点（R-1-13）：`nightAnchorDate` 把 rows[61] 的锚点定在 `cycleStart` 往回 12 小时所在的本地日，
    ///   即 2026-11-13（周五）→ indicator 1；rows[60] 的锚点是 2026-11-12（周四），同样是工作日 → 1——
    ///   这一对本身分辨不出 `regressors` 是否误取 `rows[t−1]`，那由 `regressorsAtDayZeroAndOne` 的
    ///   t = 0（锚点周日 → 0）与 t = 1（锚点周一 → 1）钉住。
    private func wiringRows(
        strainAtPrevious: Double? = 15,
        strainAtCurrent: Double? = 100,
        totalSleepTimeAtCurrent: TimeInterval? = 25_200
    ) -> [FeatureRow] {
        let outlier = row(0, strain: 100, totalSleepTime: 3_600, onsetSecondsOfDay: 43_200)
        return (0...61).map { i in
            let k = i - 1
            guard k >= 0 else { return outlier }
            let strain: Double?
            switch k {
            case 0..<58: strain = k % 2 == 0 ? 10 : 20
            case 58: strain = 15
            case 59: strain = strainAtPrevious
            default: strain = strainAtCurrent
            }
            let tst: TimeInterval? = k < 60 ? (k % 2 == 0 ? 21_600 : 28_800) : totalSleepTimeAtCurrent
            let onset: TimeInterval = k < 60 ? 82_800 : 0
            return row(i, strain: strain, totalSleepTime: tst, onsetSecondsOfDay: onset)
        }
    }

    // MARK: - zScore

    @Test("z 化：x 高于均值一个样本 SD 时得 1")
    func zScoreOneSDAboveMeanIsOne() throws {
        // 1…14：均值 7.5，样本方差 227.5 / 13 = 17.5
        let history = (1...14).map(Double.init)
        let x = 7.5 + 17.5.squareRoot()
        let z = try #require(CovariateBuilder.zScore(x, history: history[...], minCount: 14))
        // 容差 1e-9：sqrt 与除法各带一次舍入，实测偏差 ≤ 2e-16
        #expect(isApproximatelyEqual(z, 1.0, tolerance: 1e-9))
    }

    @Test("z 化：x 等于均值时得 0，低于均值时为负")
    func zScoreAtMeanIsZeroAndBelowIsNegative() throws {
        let history = (1...14).map(Double.init)
        let atMean = try #require(CovariateBuilder.zScore(7.5, history: history[...], minCount: 14))
        let below = try #require(CovariateBuilder.zScore(3.0, history: history[...], minCount: 14))
        #expect(atMean == 0)
        #expect(below < 0)
    }

    @Test("z 化：有效值少于 minCount 返回 nil，恰好等于 minCount 可用")
    func zScoreRequiresMinCount() {
        let thirteen = (1...13).map(Double.init)
        let fourteen = (1...14).map(Double.init)
        #expect(CovariateBuilder.zScore(7.5, history: thirteen[...], minCount: 14) == nil)
        #expect(CovariateBuilder.zScore(7.5, history: fourteen[...], minCount: 14) != nil)
    }

    @Test("z 化：恒定序列 SD 为 0 时返回 nil 而不是除零")
    func zScoreConstantSeriesIsNil() {
        let constant = Array(repeating: 5.0, count: 14)
        // 没有这个保护会得到 0/0 = NaN，NaN != nil，断言会失败
        #expect(CovariateBuilder.zScore(5.0, history: constant[...], minCount: 14) == nil)
        #expect(CovariateBuilder.zScore(6.0, history: constant[...], minCount: 14) == nil)
    }

    @Test("z 化：x 非有限返回 nil")
    func zScoreNonFiniteInputIsNil() {
        let history = (1...14).map(Double.init)
        #expect(CovariateBuilder.zScore(.nan, history: history[...], minCount: 14) == nil)
        #expect(CovariateBuilder.zScore(.infinity, history: history[...], minCount: 14) == nil)
    }

    // MARK: - medianSleepOnsetSecondsOfDay

    @Test("中位入睡时刻：23:30 与 00:30 的中位数是 00:00 而不是 12:00")
    func medianAcrossMidnight() throws {
        let rows = [row(0, onsetSecondsOfDay: 84_600), row(1, onsetSecondsOfDay: 1_800)]
        let median = try #require(CovariateBuilder.medianSleepOnsetSecondsOfDay(rows: rows[...]))
        // 线性中位数 (84600 + 1800) / 2 = 43200 = 12:00，环形中位数是 0 = 00:00
        #expect(median == 0)
    }

    @Test("中位入睡时刻：五夜跨午夜分布取环形中位数 23:00，线性中位数会错成 22:30")
    func medianFiveNightsAcrossMidnight() throws {
        // 22:00, 22:30, 23:00, 23:30, 00:30
        let onsets: [TimeInterval] = [79_200, 81_000, 82_800, 84_600, 1_800]
        let rows = onsets.enumerated().map { row($0.offset, onsetSecondsOfDay: $0.element) }
        let median = try #require(CovariateBuilder.medianSleepOnsetSecondsOfDay(rows: rows[...]))
        // 线性排序后中位数是 81000 = 22:30；环上 00:30 应算作最晚的一夜，中位数是 82800 = 23:00
        #expect(median == 82_800)
    }

    @Test("中位入睡时刻：21:00、23:00、01:00 的环形中位数是 23:00，剪开位置错一位会得到 01:00")
    func medianCutsAtLargestGap() throws {
        let onsets: [TimeInterval] = [75_600, 82_800, 3_600]
        let rows = onsets.enumerated().map { row($0.offset, onsetSecondsOfDay: $0.element) }
        let median = try #require(CovariateBuilder.medianSleepOnsetSecondsOfDay(rows: rows[...]))
        #expect(median == 82_800)
    }

    @Test("中位入睡时刻：最大空档并列时取排序后最靠前的空档")
    func medianTiedGapsTakeFirst() throws {
        // 00:00 与 12:00：两个空档都是 43200。取 index 0 的空档 → 展开 [43200, 86400] → 64800 = 18:00；
        // 若取最靠后的（`>=`）→ 展开 [0, 43200] → 21600 = 06:00。
        let rows = [row(0, onsetSecondsOfDay: 0), row(1, onsetSecondsOfDay: 43_200)]
        let median = try #require(CovariateBuilder.medianSleepOnsetSecondsOfDay(rows: rows[...]))
        #expect(median == 64_800)
    }

    @Test("中位入睡时刻：按行自身时区取本地时刻")
    func medianUsesRowTimezone() throws {
        // 本地 23:30 / 00:30，在 +8 时区是 UTC 15:30 / 16:30 → 环形中位数 00:00
        let rows = [
            row(0, offset: 8 * 3600, onsetSecondsOfDay: 84_600),
            row(1, offset: 8 * 3600, onsetSecondsOfDay: 1_800),
        ]
        let median = try #require(CovariateBuilder.medianSleepOnsetSecondsOfDay(rows: rows[...]))
        // 若忽略时区按 UTC 算，得到 (55800 + 59400) / 2 = 57600 = 16:00
        #expect(median == 0)
    }

    @Test("中位入睡时刻：窗内各行按各自时区取本地时刻（旅行周）")
    func medianMixesRowTimezones() throws {
        // 两行本地都是 23:00：UTC 行是 2026-09-13T23:00Z，+8 行是 2026-09-14T15:00Z。
        // 各用各的时区 → 82800。若整窗套用第一行的 offset 0，第二行变成 UTC 15:00 = 54000，
        // 环形中位数 (54000 + 82800) / 2 = 68400；若整窗套用最后一行的 +8，第一行变成 07:00，得 10800。
        let rows = [
            row(0, offset: 0, onsetSecondsOfDay: 82_800),
            row(1, offset: 8 * 3600, onsetSecondsOfDay: 82_800),
        ]
        let median = try #require(CovariateBuilder.medianSleepOnsetSecondsOfDay(rows: rows[...]))
        #expect(median == 82_800)
    }

    @Test("中位入睡时刻：单夜就是它自己；窗内没有入睡时刻返回 nil")
    func medianSingleNightAndEmpty() throws {
        let single = [row(0, onsetSecondsOfDay: 80_000)]
        #expect(try #require(CovariateBuilder.medianSleepOnsetSecondsOfDay(rows: single[...])) == 80_000)
        let none = [row(0), row(1), row(2)]
        #expect(CovariateBuilder.medianSleepOnsetSecondsOfDay(rows: none[...]) == nil)
    }

    // MARK: - bedtimeShiftHours

    @Test("bedtimeShift：晚于中位 2 小时为 +2.0，早 1.5 小时为 −1.5")
    func bedtimeShiftSignAndScale() throws {
        // 28 夜历史全在 23:00
        var late = (0..<28).map { row($0, onsetSecondsOfDay: 82_800) }
        late.append(row(28, onsetSecondsOfDay: 3_600))          // 01:00
        let plusTwo = try #require(CovariateBuilder.bedtimeShiftHours(rows: late, at: 28))
        #expect(plusTwo == 2.0)

        var early = (0..<28).map { row($0, onsetSecondsOfDay: 82_800) }
        early.append(row(28, onsetSecondsOfDay: 77_400))        // 21:30
        let minusOneHalf = try #require(CovariateBuilder.bedtimeShiftHours(rows: early, at: 28))
        #expect(minusOneHalf == -1.5)
    }

    @Test("bedtimeShift：中位 23:30 当夜 00:30 是 +1.0 而不是 −23.0；中位 00:30 当夜 23:00 是 −1.5")
    func bedtimeShiftFoldsAcrossMidnight() throws {
        var forward = (0..<28).map { row($0, onsetSecondsOfDay: 84_600) }   // 23:30
        forward.append(row(28, onsetSecondsOfDay: 1_800))                   // 00:30
        let plusOne = try #require(CovariateBuilder.bedtimeShiftHours(rows: forward, at: 28))
        #expect(plusOne == 1.0)

        var backward = (0..<28).map { row($0, onsetSecondsOfDay: 1_800) }   // 00:30
        backward.append(row(28, onsetSecondsOfDay: 82_800))                 // 23:00
        let minusOneHalf = try #require(CovariateBuilder.bedtimeShiftHours(rows: backward, at: 28))
        #expect(minusOneHalf == -1.5)
    }

    @Test("bedtimeShift：窗口恰好是前 28 个周期，多一行或少一行都会改变中位数")
    func bedtimeShiftUsesOnlyLast28Cycles() throws {
        // rows[0..<30] 在 20:00，rows[30..<44] 在 22:00（14 夜），rows[44..<58] 在 00:00（14 夜），当夜 rows[58] 在 02:00。
        // 窗 28 = rows[30..<58]：14 夜 22:00 + 14 夜 00:00 → 环形中位 23:00 → +3.0。
        // 窗 29（多进一夜 20:00）→ 中位 22:00 → +4.0；窗 27（少一夜 22:00）→ 中位 00:00 → +2.0；
        // 不截断（58 夜）→ 中位 20:00 → +6.0。
        var rows = (0..<30).map { row($0, onsetSecondsOfDay: 72_000) }
        rows += (30..<44).map { row($0, onsetSecondsOfDay: 79_200) }
        rows += (44..<58).map { row($0, onsetSecondsOfDay: 0) }
        rows.append(row(58, onsetSecondsOfDay: 7_200))
        let shift = try #require(CovariateBuilder.bedtimeShiftHours(rows: rows, at: 58))
        #expect(shift == 3.0)
    }

    @Test("bedtimeShift：中位数窗不含当夜")
    func bedtimeShiftExcludesCurrentNightFromMedian() throws {
        // 14 夜历史：7 夜 22:00、7 夜 00:00 → 环形中位数 23:00；当夜 02:00 → +3.0。
        // 若把当夜也算进窗，15 个样本的中位数变成 00:00，得 +2.0。
        var rows = (0..<14).map { row($0, onsetSecondsOfDay: $0 < 7 ? 79_200 : 0) }
        rows.append(row(14, onsetSecondsOfDay: 7_200))
        let shift = try #require(CovariateBuilder.bedtimeShiftHours(rows: rows, at: 14))
        #expect(shift == 3.0)
    }

    @Test("bedtimeShift：窗内有效入睡时刻少于 14 夜返回 nil，14 夜可用")
    func bedtimeShiftRequires14ValidNights() {
        var thirteen = (0..<28).map { row($0, onsetSecondsOfDay: $0 < 13 ? 82_800 : nil) }
        thirteen.append(row(28, onsetSecondsOfDay: 3_600))
        #expect(CovariateBuilder.bedtimeShiftHours(rows: thirteen, at: 28) == nil)

        var fourteen = (0..<28).map { row($0, onsetSecondsOfDay: $0 < 14 ? 82_800 : nil) }
        fourteen.append(row(28, onsetSecondsOfDay: 3_600))
        #expect(CovariateBuilder.bedtimeShiftHours(rows: fourteen, at: 28) == 2.0)
    }

    @Test("bedtimeShift：当夜没有入睡时刻返回 nil；t 越界返回 nil")
    func bedtimeShiftNilWithoutCurrentOnsetOrOutOfRange() {
        var rows = (0..<28).map { row($0, onsetSecondsOfDay: 82_800) }
        rows.append(row(28, onsetSecondsOfDay: nil))
        #expect(CovariateBuilder.bedtimeShiftHours(rows: rows, at: 28) == nil)
        #expect(CovariateBuilder.bedtimeShiftHours(rows: rows, at: 29) == nil)
        #expect(CovariateBuilder.bedtimeShiftHours(rows: rows, at: -1) == nil)
    }

    // MARK: - workdayIndicator

    @Test("工作日：夜间锚点周一到周五为 1，周六周日为 0")
    func workdayIndicatorMondayToFriday() {
        // dayZero 是周一。row(index) 无入睡时刻时 cycleStart 占位为前一晚 23:00，
        // nightAnchorDate（cycleStart 往回 12 小时的当地日）恒落在 dayZero + (index − 1) 天：
        // index 0 → 09-13 周日、index 1 → 09-14 周一、…、index 6 → 09-19 周六。
        let expected: [Double] = [0, 1, 1, 1, 1, 1, 0]
        for (index, value) in expected.enumerated() {
            #expect(CovariateBuilder.workdayIndicator(row: row(index)) == value,
                    "index \(index) 应为 \(value)")
        }
    }

    @Test("工作日：锚点是 nightAnchorDate（cycleStart 往回 12 小时），不是 cycleStart 原始的星期")
    func workdayIndicatorUsesNightAnchorNotRawCycleStartWeekday() {
        // index 7 的本地日是周一；00:30 入睡的 cycleStart 原始星期是周一，
        // 但 nightAnchorDate 把它往回移 12 小时落在周日 12:30 → 应为 0，
        // 若实现直接取 cycleStart 的星期会误得 1。
        let mondayAfterMidnight = row(7, onsetSecondsOfDay: 1_800)
        #expect(CovariateBuilder.workdayIndicator(row: mondayAfterMidnight) == 0)
        // index 5 的本地日是周六；00:30 入睡的 cycleStart 原始星期是周六（0），
        // nightAnchorDate 落在周五 12:30 → 应为 1，若直接取 cycleStart 会误得 0。
        let saturdayAfterMidnight = row(5, onsetSecondsOfDay: 1_800)
        #expect(CovariateBuilder.workdayIndicator(row: saturdayAfterMidnight) == 1)
        // 对照：晚间（≥ 12:00）入睡时两个锚点重合。index 2 的本地日是周三，23:00 入睡记在前一晚（周二），
        // nightAnchorDate 往回 12 小时仍在周二 → 与 cycleStart 原始星期一致，都是 1。
        let tuesdayNight = row(2, onsetSecondsOfDay: 82_800)
        #expect(CovariateBuilder.workdayIndicator(row: tuesdayNight) == 1)
    }

    @Test("工作日：按周期自身时区判定星期")
    func workdayIndicatorUsesRowTimezone() {
        // 同一个 cycleStart 绝对时刻（2026-09-21T11:45:00Z）往回 12 小时是 2026-09-20T23:45:00Z：
        // 在 UTC 下本地仍是 09-20（周日）→ 0；在 +1 时区下本地已跨入 09-21（周一）→ 1。
        let cycleStart = Date(timeIntervalSince1970: 1_789_991_100)
        let inUTC = makeRow(id: "utc", cycleStart: cycleStart, offset: 0, sleepOnset: cycleStart)
        let inPlusOne = makeRow(id: "p1", cycleStart: cycleStart, offset: 3_600, sleepOnset: cycleStart)
        #expect(CovariateBuilder.workdayIndicator(row: inUTC) == 0)
        #expect(CovariateBuilder.workdayIndicator(row: inPlusOne) == 1)
    }

    @Test("FeatureRow.isWorkday == nil 时二值项与 2.3.0 相同：两年每一天、四个入睡时刻、两个时区，都等于「锚点日为周一至周五」")
    func workdayIndicatorNilIsLegacyRule() {
        // 2.3.0 的规则原样写在这里当对照：nightAnchorDate 的星期 ∈ 周一…周五 → 1。
        for offset in [8 * 3600.0, -7 * 3600.0] {
            let calendar = Calendar.deterministic(offset: offset)
            for day in 0..<730 {
                for onsetHour in [21.0, 23.5, 24.5, 27.0] {
                    let start = Date(timeIntervalSince1970: Self.dayZero + Double(day) * Self.secondsPerDay + onsetHour * 3600 - offset)
                    let row = makeRow(id: "d\(day)", cycleStart: start, offset: offset, sleepOnset: start)
                    #expect(row.isWorkday == nil)
                    let weekday = calendar.component(.weekday, from: row.nightAnchorDate(calendar: calendar))
                    let legacy: Double = (2...6).contains(weekday) ? 1 : 0
                    if CovariateBuilder.workdayIndicator(row: row) != legacy {
                        Issue.record("offset \(offset) day \(day) onset \(onsetHour)：\(CovariateBuilder.workdayIndicator(row: row)) ≠ \(legacy)")
                    }
                }
            }
        }
    }

    @Test("阶段 4 Task 3：isWorkday 非 nil 时二值项只看它——周三假日（false）为 0、调休周六（true）为 1；withWorkday 只换这一个字段")
    func workdayIndicatorFollowsIsWorkday() {
        // index 3：锚点日周三；index 6：锚点日周六（见上面 workdayIndicatorMondayToFriday 的换算）。
        let wednesday = row(3)
        let saturday = row(6)
        #expect(CovariateBuilder.workdayIndicator(row: wednesday) == 1)
        #expect(CovariateBuilder.workdayIndicator(row: saturday) == 0)
        #expect(CovariateBuilder.workdayIndicator(row: wednesday.withWorkday(false)) == 0)
        #expect(CovariateBuilder.workdayIndicator(row: saturday.withWorkday(true)) == 1)
        #expect(saturday.withWorkday(true).withWorkday(nil) == saturday)
        // regressors 的 indicator 走同一个来源。
        let rows = (0...6).map { row($0) }.map { $0.cycleID == saturday.cycleID ? $0.withWorkday(true) : $0 }
        #expect(CovariateBuilder.regressors(rows: rows, at: 6, profile: maleProfile).indicator == 1)
    }

    // MARK: - 锚点相位（阶段 3 Task 2）

    @Test("锚点存在时协变量相位来自锚点：以夜的日历锚点（cycleStart − 12 h 的当地日）对最近一次经期起点算相位，与 dayIndex 占位不同；男性档案仍 nil")
    func anchoredPhaseComesFromAnchorNotDayIndex() throws {
        // 第 10 行：早上第 10 天醒来、前一晚 23:00 入睡 → 夜的锚点日 = 第 9 天零点。经期起点 = 第 2 天零点 → 相隔 7 天 → π/2。
        // dayIndex 占位给 2π·10/28 = 5π/7，与锚点值不同。
        let rows = (0...10).map { row($0, onsetSecondsOfDay: 23 * 3600) }
        let periodStart = Date(timeIntervalSince1970: Self.dayZero + 2 * Self.secondsPerDay)
        let anchor = MenstrualAnchor(periodStarts: [periodStart], cycleLengthDays: 28)

        let anchored = CovariateBuilder.regressors(rows: rows, at: 10, profile: femaleProfile, anchor: anchor)
        let placeholder = CovariateBuilder.regressors(rows: rows, at: 10, profile: femaleProfile, anchor: nil)
        let anchoredPhase = try #require(anchored.phase)
        let placeholderPhase = try #require(placeholder.phase)
        #expect(isApproximatelyEqual(anchoredPhase, .pi / 2, tolerance: 1e-12))
        #expect(isApproximatelyEqual(placeholderPhase, 2 * .pi * 10 / 28, tolerance: 1e-12))
        #expect(!isApproximatelyEqual(anchoredPhase, placeholderPhase, tolerance: 1e-6))
        // 不带 anchor 参数的旧入口 = anchor nil
        #expect(CovariateBuilder.regressors(rows: rows, at: 10, profile: femaleProfile) == placeholder)
        // 其它协变量不受锚点影响
        #expect(anchored.values == placeholder.values)
        #expect(anchored.indicator == placeholder.indicator)

        // 锚点没覆盖到的夜（早于第一次经期起点）：nil，不退回占位
        let before = CovariateBuilder.regressors(rows: rows, at: 1, profile: femaleProfile, anchor: anchor)
        #expect(before.phase == nil)
        // 男性档案：即使有锚点也 nil（R-5-3）
        #expect(CovariateBuilder.regressors(rows: rows, at: 10, profile: maleProfile, anchor: anchor).phase == nil)
    }

    // MARK: - menstrualPhase

    @Test("月经相位：周期长 28 时第 7 天为 π/2，第 28 天回到 0，第 35 天再到 π/2")
    func menstrualPhaseCycle28() throws {
        let day0 = try #require(CovariateBuilder.menstrualPhase(dayIndex: 0, profile: femaleProfile))
        let day7 = try #require(CovariateBuilder.menstrualPhase(dayIndex: 7, profile: femaleProfile))
        let day28 = try #require(CovariateBuilder.menstrualPhase(dayIndex: 28, profile: femaleProfile))
        let day35 = try #require(CovariateBuilder.menstrualPhase(dayIndex: 35, profile: femaleProfile))
        // 容差 1e-12：2π·(7/28) 与 π/2 在浮点上可能差一个 ulp
        #expect(day0 == 0)
        #expect(isApproximatelyEqual(day7, .pi / 2, tolerance: 1e-12))
        #expect(day28 == 0)
        #expect(isApproximatelyEqual(day35, .pi / 2, tolerance: 1e-12))
    }

    @Test("月经相位：周期长 31 时第 31 天回到 0，第 30 天落在 [0, 2π) 内靠近 2π")
    func menstrualPhaseCycle31StaysInRange() throws {
        let profile = UserProfile(
            sex: .female, ageYears: 30, isRegularlyTrained: false, menstrualCycleLengthDays: 31
        )
        let day31 = try #require(CovariateBuilder.menstrualPhase(dayIndex: 31, profile: profile))
        let day30 = try #require(CovariateBuilder.menstrualPhase(dayIndex: 30, profile: profile))
        #expect(day31 == 0)
        #expect(day30 < 2 * .pi)
        #expect(isApproximatelyEqual(day30, 2 * .pi * 30 / 31, tolerance: 1e-12))
    }

    @Test("月经相位：无周期长度、周期长度非正或非有限、dayIndex 为负、或非女性用户都返回 nil")
    func menstrualPhaseNilWithoutLengthOrForMale() {
        #expect(CovariateBuilder.menstrualPhase(dayIndex: 7, profile: maleProfile) == nil)
        let zeroLength = UserProfile(
            sex: .female, ageYears: 30, isRegularlyTrained: false, menstrualCycleLengthDays: 0
        )
        #expect(CovariateBuilder.menstrualPhase(dayIndex: 7, profile: zeroLength) == nil)
        // R-5-3：男性即便带周期长度也不给相位
        let maleWithLength = UserProfile(
            sex: .male, ageYears: 30, isRegularlyTrained: false, menstrualCycleLengthDays: 28
        )
        #expect(CovariateBuilder.menstrualPhase(dayIndex: 7, profile: maleWithLength) == nil)
        // dayIndex < 0：没有这个守卫会得到负相位 −2π·1/28
        #expect(CovariateBuilder.menstrualPhase(dayIndex: -1, profile: femaleProfile) == nil)
        // L = ∞：没有这个守卫 truncatingRemainder 得 7，7 / ∞ = 0，返回 0 而不是 nil
        let infinite = UserProfile(
            sex: .female, ageYears: 30, isRegularlyTrained: false, menstrualCycleLengthDays: .infinity
        )
        #expect(CovariateBuilder.menstrualPhase(dayIndex: 7, profile: infinite) == nil)
    }

    // MARK: - regressors

    @Test("regressors：strain 用 t−1 的值且历史窗恰是 rows[t−60..<t]，TST 用 t 的值，工作日与相位取自 rows[t] 与 t")
    func regressorsWiring() throws {
        let rows = wiringRows()
        let regressors = CovariateBuilder.regressors(rows: rows, at: 61, profile: femaleProfile)
        let values = try #require(regressors.completeValues)
        #expect(values.count == 3)
        // 阶段 7 Task 14：齐全时经验矩照给（z 化两列 0 / 1；窗 rows[33..<61] 的入睡全是 23:00 → 偏移全 0，均值 0、方差 0）。
        #expect(regressors.isEstablished && !regressors.isMarginalized)
        #expect(regressors.columnMeans == [0, 0, 0])
        #expect(regressors.columnVariances == [1, 1, 0])
        // strain：rows[60] = 15 = 窗 rows[1..<61] 均值 → 0。若误用 rows[61] = 100 得 17.1；
        // 若把 rows[61] 算进历史得 −0.117；若窗多取一行（rows[0..<61]，含离群 100）均值变 16.4，z ≈ −0.12。
        #expect(values[0] == 0)
        // TST：rows[61] = 25200 = 窗均值 → 0。若误用 rows[60] = 28800 得 0.99；若窗含 rows[0] = 3600 均值变 24847，z ≠ 0。
        #expect(values[1] == 0)
        // 入睡：中位 23:00，当夜 00:00 → +1.0
        #expect(values[2] == 1.0)
        // index 61 的夜间锚点是 2026-11-13（周五）→ 工作日
        #expect(regressors.indicator == 1)
        // 61 mod 28 = 5 → 2π·5/28
        let phase = try #require(regressors.phase)
        #expect(isApproximatelyEqual(phase, 2 * .pi * 5 / 28, tolerance: 1e-12))
    }

    @Test("regressors：t−1 的 strain 缺失（统计量已建立）→ 只有第一列为 nil、其余两列照给，要边缘化；工作日项与相位照常返回")
    func regressorsFirstColumnNilWhenPreviousStrainMissing() throws {
        let rows = wiringRows(strainAtPrevious: nil)
        // 历史仍有 59 个有效 strain；若实现误取 rows[61].strain = 100 会得到非 nil
        let regressors = CovariateBuilder.regressors(rows: rows, at: 61, profile: femaleProfile)
        #expect(regressors.isEstablished)
        #expect(regressors.values == [nil, 0, 1.0])
        #expect(regressors.completeValues == nil)   // 2.11.0 的「values 为 nil」
        #expect(regressors.missingColumns == [0])
        #expect(regressors.isMarginalized)
        #expect(regressors.indicator == 1)
        #expect(regressors.phase != nil)
    }

    @Test("regressors：当夜 TST 缺失（统计量已建立）→ 只有第二列为 nil")
    func regressorsSecondColumnNilWhenCurrentTSTMissing() {
        let rows = wiringRows(totalSleepTimeAtCurrent: nil)
        let regressors = CovariateBuilder.regressors(rows: rows, at: 61, profile: femaleProfile)
        #expect(regressors.values == [0, nil, 1.0])
        #expect(regressors.completeValues == nil)
        #expect(regressors.missingColumns == [1])
    }

    @Test("regressors：入睡时刻不足 14 夜 → 未建立（三个数组为空）；历史齐全只缺当夜入睡 → 只有第三列为 nil")
    func regressorsBedtimeShiftMissing() {
        // 例一：t = 28，strain 历史 28 个有效、rows[27].strain = 20 有效、TST 当夜与历史全有效；
        // 入睡只有 13 夜（< 14）→ 第三列的统计量未建立：整体未建立，与 2.11.0 同样整条不入滤波。
        var tooFewOnsets = (0..<28).map {
            row($0, strain: $0 % 2 == 0 ? 10 : 20, totalSleepTime: $0 % 2 == 0 ? 21_600 : 28_800,
                onsetSecondsOfDay: $0 < 13 ? 82_800 : nil)
        }
        tooFewOnsets.append(row(28, strain: 15, totalSleepTime: 25_200, onsetSecondsOfDay: 3_600))
        let unestablished = CovariateBuilder.regressors(rows: tooFewOnsets, at: 28, profile: maleProfile)
        #expect(!unestablished.isEstablished)
        #expect(unestablished.values.isEmpty && unestablished.columnMeans.isEmpty && unestablished.columnVariances.isEmpty)
        #expect(unestablished.completeValues == nil)
        #expect(unestablished.missingColumns.isEmpty)   // 未建立不是边缘化

        // 例二：历史 28 夜入睡齐全，只有当夜没有入睡时刻。若实现把缺失的 shift 填 0，这里会得到 0 而不是 nil。
        var noCurrentOnset = (0..<28).map {
            row($0, strain: $0 % 2 == 0 ? 10 : 20, totalSleepTime: $0 % 2 == 0 ? 21_600 : 28_800,
                onsetSecondsOfDay: 82_800)
        }
        noCurrentOnset.append(row(28, strain: 15, totalSleepTime: 25_200, onsetSecondsOfDay: nil))
        let regressors = CovariateBuilder.regressors(rows: noCurrentOnset, at: 28, profile: maleProfile)
        #expect(regressors.isEstablished)
        #expect(regressors.values.count == 3 && regressors.values[2] == nil)
        #expect(regressors.values[0] != nil && regressors.values[1] != nil)
        #expect(regressors.missingColumns == [2])
    }

    @Test("regressors：t = 0 没有前一周期、t = 1 历史不足，values 都为 nil；工作日项与相位仍按各自的行与 t 算出")
    func regressorsAtDayZeroAndOne() throws {
        let rows = wiringRows()
        let dayZero = CovariateBuilder.regressors(rows: rows, at: 0, profile: femaleProfile)
        #expect(!dayZero.isEstablished && dayZero.values.isEmpty)
        // rows[0] 是离群占位行（入睡 12:00），夜间锚点是 2026-09-13（周日）→ 非工作日。
        // 若实现对 indicator 取常量 1，这里会变红。
        #expect(dayZero.indicator == 0)
        #expect(dayZero.phase == 0)

        // t = 1：rows[0].strain = 100 有效，但历史 rows[0..<1] 只有 1 个值 < 14 → nil
        let dayOne = CovariateBuilder.regressors(rows: rows, at: 1, profile: femaleProfile)
        #expect(!dayOne.isEstablished && dayOne.values.isEmpty)
        // rows[1] 的夜间锚点是 2026-09-14（周一）→ 工作日；与 t = 0 的 0 相对，
        // 若实现误取 rows[t−1] 而不是 rows[t] 会在这里得到 0 而不是 1。
        #expect(dayOne.indicator == 1)
        // 相位 2π·1/28——若相位取常量 0 或不按 t 走，这里变红
        #expect(isApproximatelyEqual(try #require(dayOne.phase), 2 * .pi / 28, tolerance: 1e-12))
    }

    @Test("regressors：非女性用户相位为 nil，但回归项与工作日项照常返回")
    func regressorsForMaleHaveNilPhase() throws {
        let rows = wiringRows()
        let regressors = CovariateBuilder.regressors(rows: rows, at: 61, profile: maleProfile)
        #expect(regressors.phase == nil)
        #expect(try #require(regressors.completeValues) == [0, 0, 1.0])
        #expect(regressors.indicator == 1)
    }

    @Test("regressors：strain 历史有效值不足 14 时统计量未建立，恰好 14 可用")
    func regressorsRequire14StrainHistory() {
        // t = 20：TST 与入睡在 rows[0..<20] 全部有效；strain 只在 rows[first..<20] 有效，rows[20] 另给一个值
        func rows(strainFrom first: Int) -> [FeatureRow] {
            (0...20).map { i in
                let strain: Double?
                if (first..<20).contains(i) {
                    strain = i % 2 == 0 ? 10 : 20
                } else if i == 20 {
                    strain = 12
                } else {
                    strain = nil
                }
                let tst: TimeInterval = i % 2 == 0 ? 21_600 : 28_800
                return row(i, strain: strain, totalSleepTime: tst, onsetSecondsOfDay: 82_800)
            }
        }
        // rows[7..<20] → 13 个有效 strain
        #expect(!CovariateBuilder.regressors(rows: rows(strainFrom: 7), at: 20, profile: maleProfile).isEstablished)
        // rows[6..<20] → 14 个有效 strain
        #expect(CovariateBuilder.regressors(rows: rows(strainFrom: 6), at: 20, profile: maleProfile).completeValues != nil)
    }

    @Test("regressors：TST 历史有效值不足 14 时统计量未建立，恰好 14 可用")
    func regressorsRequire14TotalSleepHistory() {
        // t = 20：strain 与入睡在 rows[0..<20] 全部有效；TST 只在 rows[first..<20] 有效，rows[20] 另给一个值
        func rows(tstFrom first: Int) -> [FeatureRow] {
            (0...20).map { i in
                let tst: TimeInterval?
                if (first..<20).contains(i) {
                    tst = i % 2 == 0 ? 21_600 : 28_800
                } else if i == 20 {
                    tst = 25_200
                } else {
                    tst = nil
                }
                let strain: Double = i % 2 == 0 ? 10 : 20
                return row(i, strain: strain, totalSleepTime: tst, onsetSecondsOfDay: 82_800)
            }
        }
        #expect(!CovariateBuilder.regressors(rows: rows(tstFrom: 7), at: 20, profile: maleProfile).isEstablished)
        #expect(CovariateBuilder.regressors(rows: rows(tstFrom: 6), at: 20, profile: maleProfile).completeValues != nil)
    }

    @Test("regressors：历史窗不剔除带标签的夜——恰好 14 个全带 TRAVEL/EXOGENOUS 的历史仍能算出 values")
    func regressorsHistoryKeepsLabeledNights() throws {
        // rows[0..<14] 全部带标签；若实现按标签剔除，三个历史窗都只剩 0 个有效值 → 未建立
        var rows = (0..<14).map { i in
            row(i, strain: i % 2 == 0 ? 10 : 20, totalSleepTime: i % 2 == 0 ? 21_600 : 28_800,
                onsetSecondsOfDay: 82_800, labels: i % 2 == 0 ? [.travel] : [.exogenous, .training])
        }
        rows.append(row(14, strain: nil, totalSleepTime: 25_200, onsetSecondsOfDay: 0))
        let values = try #require(CovariateBuilder.regressors(rows: rows, at: 14, profile: maleProfile).completeValues)
        // strain：rows[13] = 20，历史均值 15、样本 SD = sqrt(14/13·25) ≈ 5.19 → z ≈ 0.963
        #expect(isApproximatelyEqual(values[0], 5 / (25 * 14 / 13).squareRoot(), tolerance: 1e-12))
        #expect(values[1] == 0)
        #expect(values[2] == 1.0)
    }
}
