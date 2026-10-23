import Foundation
import VitalsCore

/// 一键感觉打卡的规则（裁定 R-P7-40，计划 Task 22；R-P7-E9）。纯函数，时刻与时区都来自打卡自己。
///
/// - **时段**：打卡自己时区（`timezoneOffset`，`Calendar.deterministic`）的当地钟点 < 12:00 早、< 18:00 午、其余晚。
/// - **当地日**：打卡自己时区的日期（「白天的日 = 起床所在日」）。一份报告对应的打卡是当地日 = 这份报告醒来那天（`DailyReport.wakeDay`：
///   主睡眠结束的当地日；旧报告没有时退回夜锚点日 + 1）的那些——按日期对，不按「打卡时库里最新的周期」对（结算前醒来就打卡时，库里最新的
///   还是昨天的周期）。「夜锚点 + 1」对正午之后才睡的人（夜班）不对，所以按真的醒来日（风险名单审查第 8 条）。
/// - **覆盖**：同一当地日同一时段，后写覆盖前写（报告取最后一条）；事件全留（覆盖只在读的时候做）。
/// - **一致性只用早上的**：坡度是今晨的判定。当天的感觉摘要 = 最新一条（哪个时段都行）+ 当天最后一条早上打卡对显示档的一致性；
///   当天还没有早上打卡 → noData。
/// - **Forecast labels** (research handoff LP2): the energy answer and the feel answer are separate labels with explicit outcomes
///   (`ForecastLabel.checkInLabels` in SceneEngine, written by AppCore's `ForecastLabelRecorder`). There is no `energy ?? feel`
///   fallback: a check-in without energy is not an energy label.
public enum FeelCheckInRules {

    /// 感觉与精力都在 1…5（精力可以没有）。
    public static func isValid(feel: Int, energy: Int?) -> Bool {
        InsightsConstants.CheckIn.scale.contains(feel) && (energy.map(InsightsConstants.CheckIn.scale.contains) ?? true)
    }

    /// 时段（类型注释）。
    public static func slot(recordedAt: Date, timezoneOffset: TimeInterval) -> CheckInSlot {
        let hour = Calendar.deterministic(offset: timezoneOffset).component(.hour, from: recordedAt)
        if hour < InsightsConstants.CheckIn.morningEndsHour { return .morning }
        if hour < InsightsConstants.CheckIn.afternoonEndsHour { return .afternoon }
        return .evening
    }

    /// 打卡的当地日（打卡自己的时区）。
    public static func localDay(of checkIn: FeelCheckIn) -> LocalDay {
        LocalDay(date: checkIn.recordedAt, calendar: Calendar.deterministic(offset: checkIn.timezoneOffset))
    }

    /// 同一当地日同一时段只留最后一条（按时刻，再按 id），结果按时刻升序。与输入顺序无关。
    public static func effective(_ checkIns: [FeelCheckIn]) -> [FeelCheckIn] {
        var latest: [String: FeelCheckIn] = [:]
        for checkIn in checkIns.sorted(by: isEarlier) {
            let day = localDay(of: checkIn)
            latest["\(day.dayNumber).\(checkIn.slot.rawValue)"] = checkIn
        }
        return latest.values.sorted(by: isEarlier)
    }

    /// 一份报告的感觉摘要：`checkIns` 是这份报告醒来那天的打卡（调用方筛好，`checkIns(for:in:)`）。没有打卡为 nil。
    public static func summary(checkIns: [FeelCheckIn], displayTier: StatusTier?) -> FeelSummary? {
        let kept = effective(checkIns)
        guard let latest = kept.last else { return nil }
        let morning = kept.last { $0.slot == .morning }
        let agreement = morning.map { FeelAgreementClassifier.classify(feel: $0.feel, displayTier: displayTier) } ?? .noData
        return FeelSummary(latest: latest, agreement: agreement)
    }

    /// `checkIns` 里属于 `report` 的那些：打卡的当地日 = 它醒来那天（`DailyReport.effectiveWakeDay`）。
    public static func checkIns(for report: DailyReport, in checkIns: [FeelCheckIn]) -> [FeelCheckIn] {
        let wakeDay = report.effectiveWakeDay
        return checkIns.filter { localDay(of: $0) == wakeDay }
    }

    private static func isEarlier(_ lhs: FeelCheckIn, _ rhs: FeelCheckIn) -> Bool {
        (lhs.recordedAt, lhs.id) < (rhs.recordedAt, rhs.id)
    }
}
