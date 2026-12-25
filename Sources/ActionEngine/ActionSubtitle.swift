import Foundation
import VitalsCore

/// 字幕行上的动作（规格 8.3「可接受性门控」、10.6；裁定 R-A11）：决定时算时窗，显示时按时刻取行。
///
/// | 决定 | 早窗 | 晚窗 |
/// |---|---|---|
/// | A、D、E 巩固句 | 决定 < 12:00 → [决定, 20:00) | 无（20:00 起清空） |
/// | B、C | 决定 < 12:00 → [决定, 20:00) | [max(20:00, 决定), 次日 04:00)，不受 12:00 门限 |
/// | E 空行 | 无 | 无 |
///
/// 哪条动作有哪个窗由动作库的载体决定（`.morningLine` / `.eveningLine`，规格 8.2 载体表）。钟点按 `calendar` 里决定所在的
/// 当地日，跨夏令时按当地钟点。A 的投放完成（当日走动段累计 ≥ N，规格 8.2 载体表）只影响显示，不改决定。
///
/// 时窗只管「什么时候显示」，显示的文字按显示时的语言由决定渲染（`DailyActionDecision.text(_:)`，阶段 5 copy-en）。
public enum ActionSubtitle {

    private typealias S = ActionConstants.Subtitle

    /// 此刻的动作行与 20:00 起的行，文字按 `language` 渲染。
    /// - `now`：`at` 落在早窗或晚窗内的那一行；A 在 `walkedMinutes ≥ N` 后为 nil（投放完成）。
    /// - `fromEvening`：晚窗的文本；决定存在但没有晚窗为 ""（20:00 清空）；没有决定为 nil（沿用基准）。
    public static func lines(
        decision: DailyActionDecision?, at: Date, walkedMinutes: Double, language: CopyLanguage
    ) -> ActionLines {
        guard let decision else { return ActionLines(now: nil, fromEvening: nil) }
        let text = decision.text(language)
        let now: String?
        if let morning = decision.morning, morning.contains(at) {
            now = walkDelivered(decision, walkedMinutes: walkedMinutes) ? nil : text
        } else if let evening = decision.evening, evening.contains(at) {
            now = text
        } else {
            now = nil
        }
        return ActionLines(
            now: now, fromEvening: decision.evening == nil ? "" : (text ?? ""), nowAdvice: decision.advice, eveningAdvice: decision.advice
        )
    }

    /// 一条决定的早窗与晚窗；没有一行（E 空行、缺参数）两窗都没有。
    static func windows(
        action: ActionID, line: ActionLine?, decidedAt: Date, calendar: Calendar
    ) -> (morning: SubtitleWindow?, evening: SubtitleWindow?) {
        guard line != nil else { return (nil, nil) }
        let carriers = ActionLibrary.entry(action).carriers
        let cutoff = localTime(hour: S.morningCutoffHour, daysAfter: 0, of: decidedAt, calendar: calendar)
        let evening = localTime(hour: S.eveningHour, daysAfter: 0, of: decidedAt, calendar: calendar)
        let clear = localTime(hour: S.overnightClearHour, daysAfter: 1, of: decidedAt, calendar: calendar)
        let morningWindow = carriers.contains(.morningLine) && decidedAt < cutoff
            ? SubtitleWindow(from: decidedAt, until: evening)
            : nil
        let eveningWindow = carriers.contains(.eveningLine) && decidedAt < clear
            ? SubtitleWindow(from: max(evening, decidedAt), until: clear)
            : nil
        return (morningWindow, eveningWindow)
    }

    // MARK: - 内部

    /// A 的投放完成：当日走动段累计 ≥ N。
    private static func walkDelivered(_ decision: DailyActionDecision, walkedMinutes: Double) -> Bool {
        guard decision.action == .walk, let minutes = decision.parameters.walkMinutes else { return false }
        return walkedMinutes.isFinite && walkedMinutes >= Double(minutes)
    }

    /// `date` 所在当地日往后 `daysAfter` 天的当地 `hour`:00（按当地钟点；日历算不出时退回「零点 + 天数 + 小时」的秒级算术）。
    /// 采纳窗口（`AdoptionJudge.window`）也用它，两处的「当地 20:00」是同一种算法。
    static func localTime(hour: Int, daysAfter: Int, of date: Date, calendar: Calendar) -> Date {
        let start = calendar.startOfDay(for: date)
        let day = calendar.date(byAdding: .day, value: daysAfter, to: start)
            ?? start.addingTimeInterval(TimeInterval(daysAfter) * 86_400)
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day)
            ?? day.addingTimeInterval(TimeInterval(hour) * 3_600)
    }
}
