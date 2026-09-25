import AgeEngine
import Foundation
import Ingestion
import VitalsCore

/// SRI 通道（阶段 7 Task 1 的 U 表；Task 6 加覆盖感知的变体）：漏戴让现行 V₀ 的 `SleepRegularityIndex` 周值把没戴的夜在相邻两日里算成清醒，
/// 规律者每周漏 1 晚 SRI 约 100 → 81（审计复现）。这里逐周算真值与观测、按漏戴分箱，并换成身体年龄 SRI 项的年数；每个 `SRIVariant` 一份。
///
/// 可相加：每个用户一组周行（整群自助法按用户重抽），作息不规律注入的周值响应按幅度拼接。
public struct SRITally: Sendable, Equatable {
    /// 每个变体、每个用户（生产口径空跑）的全部周更行。
    public var usersByVariant: [SRIVariant: [[SRIWeekRow]]] = [:]
    /// 作息不规律注入（`SlowChange.Kind.sleepIrregularity`）保持段内：注入跑 − 成对空跑的周值差（真值），按变体、幅度。
    public var irregularityTruthDeltasByVariant: [SRIVariant: [ReplayScenario.SlowMagnitude: [Double]]] = [:]
    /// 同上，观测侧（两边都有周值时）。
    public var irregularityObservedDeltasByVariant: [SRIVariant: [ReplayScenario.SlowMagnitude: [Double]]] = [:]

    public init() {}

    /// 只有现行（V₀）变体的一组用户（测试与旧调用点）。
    public init(users: [[SRIWeekRow]]) {
        usersByVariant[.production] = users
    }

    /// 现行（V₀）变体的全部用户行：第 16 节 U 表（`sriChannel`）读它，逐位不变。
    public var users: [[SRIWeekRow]] { usersByVariant[.production] ?? [] }
    public var irregularityTruthDeltas: [ReplayScenario.SlowMagnitude: [Double]] { irregularityTruthDeltasByVariant[.production] ?? [:] }
    public var irregularityObservedDeltas: [ReplayScenario.SlowMagnitude: [Double]] { irregularityObservedDeltasByVariant[.production] ?? [:] }

    public func users(_ variant: SRIVariant) -> [[SRIWeekRow]] { usersByVariant[variant] ?? [] }

    public static func + (lhs: SRITally, rhs: SRITally) -> SRITally {
        var sum = lhs
        sum.usersByVariant.merge(rhs.usersByVariant, uniquingKeysWith: +)
        for (variant, deltas) in rhs.irregularityTruthDeltasByVariant {
            sum.irregularityTruthDeltasByVariant[variant, default: [:]].merge(deltas, uniquingKeysWith: +)
        }
        for (variant, deltas) in rhs.irregularityObservedDeltasByVariant {
            sum.irregularityObservedDeltasByVariant[variant, default: [:]].merge(deltas, uniquingKeysWith: +)
        }
        return sum
    }

    // MARK: - 逐周

    /// 一个用户的全部周更行。`truth` 按夜序、`observed` 是给引擎的睡眠记录（含小睡）；`calendar` 是用户家庭时区的固定偏移日历。
    /// 周更在每个周一清晨（当地），要求 5 窗与其前一夜都在回放之内。真值与观测都用 `variant` 算（真值是全覆盖）。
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
            let value = variant.weekly(sleeps: truthRecords, weekEnding: noon(end), calendar: calendar)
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
                variant: variant,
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
