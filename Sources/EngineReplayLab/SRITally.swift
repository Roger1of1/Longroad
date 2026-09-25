import AgeEngine
import Foundation
import Ingestion
import VitalsCore

/// SRI 通道（阶段 7 Task 1 的 U 表）：漏戴让现行 `SleepRegularityIndex.weekly` 把没戴的夜在相邻两日里算成清醒，
/// 规律者每周漏 1 晚 SRI 约 100 → 81（审计复现）。这里逐周算真值与观测、按漏戴分箱，并换成身体年龄 SRI 项的年数。
///
/// 可相加：每个用户一组周行（整群自助法按用户重抽），作息不规律注入的周值响应按幅度拼接。
public struct SRITally: Sendable, Equatable {
    /// 每个用户（生产口径空跑）的全部周更行。
    public var users: [[SRIWeekRow]] = []
    /// 作息不规律注入（`SlowChange.Kind.sleepIrregularity`）保持段内：注入跑 − 成对空跑的周值差（真值），按幅度。
    public var irregularityTruthDeltas: [ReplayScenario.SlowMagnitude: [Double]] = [:]
    /// 同上，观测侧（两边都有周值时）。
    public var irregularityObservedDeltas: [ReplayScenario.SlowMagnitude: [Double]] = [:]

    public init() {}

    public init(users: [[SRIWeekRow]]) {
        self.users = users
    }

    public static func + (lhs: SRITally, rhs: SRITally) -> SRITally {
        var sum = lhs
        sum.users += rhs.users
        sum.irregularityTruthDeltas.merge(rhs.irregularityTruthDeltas, uniquingKeysWith: +)
        sum.irregularityObservedDeltas.merge(rhs.irregularityObservedDeltas, uniquingKeysWith: +)
        return sum
    }

    // MARK: - 逐周

    /// 一个用户的全部周更行。`truth` 按夜序、`observed` 是给引擎的睡眠记录（含小睡）；`calendar` 是用户家庭时区的固定偏移日历。
    /// 周更在每个周一清晨（当地），要求 5 窗与其前一夜都在回放之内。
    public static func rows(truth: [SleepTruth], observed: [SleepRecord], calendar: Calendar, variant: SRIVariant) -> [SRIWeekRow] {
        guard let first = truth.first?.dayNumber, let last = truth.last?.dayNumber else { return [] }
        let truthRecords = truth.flatMap(\.records)
        var unworn: Set<Int> = []
        for night in truth where !night.worn {
            unworn.insert(night.dayNumber)
        }
        let offset = TimeInterval(calendar.timeZone.secondsFromGMT())
        func noon(_ dayNumber: Int) -> Date {
            Date(timeIntervalSince1970: TimeInterval(dayNumber) * 86_400 - offset + 12 * 3600)
        }
        var truthCache: [Int: Double?] = [:]
        var observedCache: [Int: Double?] = [:]
        func truthWeekly(_ end: Int) -> Double? {
            if let cached = truthCache[end] { return cached }
            let value = SleepRegularityIndex.weekly(sleeps: truthRecords, weekEnding: noon(end), calendar: calendar)
            truthCache[end] = value
            return value
        }
        func observedWeekly(_ end: Int) -> Double? {
            if let cached = observedCache[end] { return cached }
            let value = variant.weekly(sleeps: observed, weekEnding: noon(end), calendar: calendar)
            observedCache[end] = value
            return value
        }
        func unwornCount(_ range: ClosedRange<Int>) -> Int {
            range.filter(unworn.contains).count
        }

        let windowDays = AgeParameters.Microlife.SRI.windowDays
        let weeks = AgeInputsBuilder.sriWeekCount
        // 最近一窗末日 E：最老一窗首日 = E − 7·(周数 − 1) − 窗长，其前一夜也要在回放里。
        let span = 7 * (weeks - 1) + windowDays + 1
        var rows: [SRIWeekRow] = []
        var end = first + span
        while end <= last {
            // 周一清晨的周更：昨天（周日）为末日。CivilDate 的星期 0 = 周一。
            guard ((end + 1 + 3) % 7 + 7) % 7 == 0 else {
                end += 1
                continue
            }
            let ends = stride(from: weeks - 1, through: 0, by: -1).map { end - 7 * $0 }
            let truthValues = ends.compactMap(truthWeekly)
            let observedValues = ends.compactMap(observedWeekly)
            rows.append(SRIWeekRow(
                weekEndingDayNumber: end,
                truthWeekly: truthWeekly(end),
                observedWeekly: observedWeekly(end),
                unwornNightsInWeek: unwornCount((end - windowDays - 1)...end),
                truthSmoothed: SleepRegularityIndex.smoothed(weekly: truthValues),
                observedSmoothed: SleepRegularityIndex.smoothed(weekly: observedValues),
                unwornNightsInSmoothingWindow: unwornCount((end - span)...end)
            ))
            end += 7
        }
        return rows
    }

    /// 身体年龄 SRI 项（收缩之前）的年数：r_mid · w · ln(HR) / b / 单位 × (截断后的平滑 SRI − 参照 80)。
    /// SRI 偏低 → 年数为正（偏老）。与 `BaselineAgeCalculator.contributions` 同一公式、同一组常量。
    public static func itemYears(smoothed: Double) -> Double {
        let spec = AgeParameters.Metric.SleepRegularity.spec
        let deviation = BaselineAgeCalculator.clampedValue(for: .sleepRegularity, smoothed) - AgeParameters.Metric.SleepRegularity.reference
        return spec.retention.mid * spec.baseWeight
            * BaselineAgeCalculator.yearsPerUnit(for: .sleepRegularity, b: AgeParameters.Gompertz.b) * deviation
    }

    // MARK: - 分箱

    /// 周值的箱：最近一窗相交的 9 夜里没戴的夜数 0、1、2、≥ 3。
    public static func weekBin(_ row: SRIWeekRow) -> Int {
        min(row.unwornNightsInWeek, 3)
    }

    /// 平滑值的箱（计划 Task 1 的「0、0–5%、5–10%、> 10%」，按 37 夜平滑窗的漏戴率）：0、1、2、3。
    public static func smoothingBin(_ row: SRIWeekRow) -> Int {
        let rate = row.smoothingWindowUnwornRate
        if row.unwornNightsInSmoothingWindow == 0 { return 0 }
        if rate <= 0.05 { return 1 }
        if rate <= 0.10 { return 2 }
        return 3
    }

    public static let weekBinTitles = ["0 夜", "1 夜", "2 夜", "≥ 3 夜"]
    public static let smoothingBinTitles = ["0", "0–5%", "5–10%", "> 10%"]
}
