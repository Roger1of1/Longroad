import Foundation
import VitalsCore

/// 一键感觉打卡的规则（裁定 R-P7-40，计划 Task 22；R-P7-E9）。纯函数，时刻与时区都来自打卡自己。
///
/// - **时段**：打卡自己时区（`timezoneOffset`，`Calendar.deterministic`）的当地钟点 < 12:00 早、< 18:00 午、其余晚。
/// - **当地日**：打卡自己时区的日期（「白天的日 = 起床所在日」）。一份报告（`DailyReport.day` = 夜锚点日）对应的打卡是
///   当地日 = 报告日 + 1 的那些——夜锚点是入睡前的正午，醒来是第二天；按日期对，不按「打卡时库里最新的周期」对
///  （结算前醒来就打卡时，库里最新的还是昨天的周期）。
/// - **覆盖**：同一当地日同一时段，后写覆盖前写（报告取最后一条）；事件全留（覆盖只在读的时候做）。
/// - **一致性只用早上的**：坡度是今晨的判定。当天的感觉摘要 = 最新一条（哪个时段都行）+ 当天最后一条早上打卡对显示档的一致性；
///   当天还没有早上打卡 → noData。
/// - **预报标签**：精力；没有精力用感觉（1–5，参考时刻 = 打卡时刻）。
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

    /// 一份报告的感觉摘要：`checkIns` 是当地日 = 报告日 + 1 的打卡（调用方筛好，`checkIns(for:in:)`）。没有打卡为 nil。
    public static func summary(checkIns: [FeelCheckIn], displayTier: StatusTier?) -> FeelSummary? {
        let kept = effective(checkIns)
        guard let latest = kept.last else { return nil }
        let morning = kept.last { $0.slot == .morning }
        let agreement = morning.map { FeelAgreementClassifier.classify(feel: $0.feel, displayTier: displayTier) } ?? .noData
        return FeelSummary(latest: latest, agreement: agreement)
    }

    /// `checkIns` 里属于报告日 `day`（夜锚点日）的那些：打卡的当地日 = `day` + 1。
    public static func checkIns(for day: LocalDay, in checkIns: [FeelCheckIn]) -> [FeelCheckIn] {
        let wakeDay = day.adding(days: 1)
        return checkIns.filter { localDay(of: $0) == wakeDay }
    }

    /// 预报标签的值：精力，没有精力用感觉。
    public static func forecastLabelValue(_ checkIn: FeelCheckIn) -> Int {
        checkIn.energy ?? checkIn.feel
    }

    private static func isEarlier(_ lhs: FeelCheckIn, _ rhs: FeelCheckIn) -> Bool {
        (lhs.recordedAt, lhs.id) < (rhs.recordedAt, rhs.id)
    }
}
