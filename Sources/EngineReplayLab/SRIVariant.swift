import AgeEngine
import Foundation
import VitalsCore

/// SRI 的算法变体（阶段 7 Task 1 的 U 表；Task 6 加覆盖感知的 `.coverageAware`）。真值与观测用同一变体算（真值 = 全部计划睡眠、全覆盖），
/// 偏差只剩漏戴造成的那一部分，不混进栅格的差别；身体年龄 SRI 项的年数也用该变体所在版本的剂量。
public enum SRIVariant: String, Sendable, CaseIterable {
    /// AgeEngine 3.3.0's rule (named `production` until 8 November 2026, engines review E13: production has moved on to 3.7.0;
    /// the raw value and the printed titles keep the preregistration's names). 「现行」= V₀（AgeEngine 3.3.0，计划第 6.2 节第 3 条）：日历日栅格，有效日 = 有非小睡记录与该日相交，没戴的夜在相邻两日里被算成清醒；
    /// 剂量是每 +10 分 HR 0.87、参照 80 的线性（`SleepRegularityIndex.legacyCalendarDayWeekly`、`SleepRegularityDose.legacyLinearYears`）。
    case v330 = "production"
    /// AgeEngine 3.4.0 的生产口径（Task 6，裁定 R-P7-7、R-P7-8）：睡眠日栅格、只比较两日都覆盖的分钟，
    /// Windred 2024 五分位的分段剂量、参照 81（`SleepRegularityDose.years`）。The weekly value is the preregistered 3.4.0–3.6.0 rule,
    /// frozen as `SleepRegularityIndex.legacySleepDayWeekly`: since AgeEngine 3.7.0 production also leaves out, after an unrecorded
    /// night, the minutes a sleep running past noon fills (`SleepRegularityIndex.weekly`), and this variant does not follow it, so the
    /// preregistered numbers (replay results, section 16) still reproduce.
    case coverageAware

    /// 以 `weekEnding` 所在当地日为最后一日的 8 日窗周值；nil = 有效日 / 可比对不足。
    public func weekly(sleeps: [SleepRecord], weekEnding: Date, calendar: Calendar) -> Double? {
        switch self {
        case .v330: SleepRegularityIndex.legacyCalendarDayWeekly(sleeps: sleeps, weekEnding: weekEnding, calendar: calendar)
        case .coverageAware: SleepRegularityIndex.legacySleepDayWeekly(sleeps: sleeps, weekEnding: weekEnding, calendar: calendar)
        }
    }

    /// 身体年龄 SRI 项（收缩之前）的年数：r_mid · w · 剂量(平滑 SRI) / b。SRI 偏低 → 正（偏老）。与该版本 `BaselineAgeCalculator` 同一式子、同一组常量。
    ///
    /// Both variants are versions with w = 0.5, so both keep it (`Legacy.weight`), and the recorded tables still reproduce. In AgeEngine
    /// 3.8.0 the factor is 0.8: the years of `.coverageAware`, times 1.6, are its years.
    public func itemYears(smoothed: Double) -> Double {
        typealias R = AgeParameters.Metric.SleepRegularity
        let b = AgeParameters.Gompertz.b
        let weight = R.Legacy.weight
        switch self {
        case .v330:
            return SleepRegularityDose.legacyLinearYears(sri: smoothed, retention: R.retention.mid, weight: weight, b: b)
        case .coverageAware:
            let clamped = BaselineAgeCalculator.clampedValue(for: .sleepRegularity, smoothed)
            return SleepRegularityDose.years(sri: clamped, retention: R.retention.mid, weight: weight, b: b)
        }
    }

    public var title: String {
        switch self {
        case .v330: "现行 V₀（AgeEngine 3.3.0：日历日、有效日 = 有非小睡记录；线性剂量、参照 80）"
        case .coverageAware: "覆盖感知（AgeEngine 3.4.0：睡眠日、只比两日都覆盖的分钟；Windred 五分位剂量、参照 81）"
        }
    }

    /// 表里的短名。
    public var shortTitle: String {
        switch self {
        case .v330: "现行 V₀（3.3.0）"
        case .coverageAware: "覆盖感知（3.4.0）"
        }
    }
}
