import Foundation
import VitalsCore

/// 字幕行上一条动作的**语言中立**表示（阶段 5 copy-en，裁定 R-P5-A4）：选择器的输出只到这一步，变成文字要另给语言
///（`ActionCopy.text(_:language:)`）。由决定已有的字段（动作、参数、措辞序号、巩固对象）算出，不另存。
public enum ActionLine: Sendable, Equatable {
    /// A–D 与 W：动作、措辞序号、参数（A 的 N、B 的 X、C 的 M；D、W 为 `.none`）。
    case action(ActionID, variant: Int, parameters: ActionParameters)
    /// E 巩固句：被巩固的动作（A–D）与它那组句子里的序号（R-A17）。
    case consolidation(after: ActionID, variant: Int)

    /// What the line asks for, without its wording (`DayAdvice`): for a surface that has to say it in other words. The two wordings
    /// of one action give the same advice, and every consolidation says "carry on". nil where the action's parameter is missing (such
    /// a line has no words either) and for E, which has no line of its own.
    public var advice: DayAdvice? {
        switch self {
        case .consolidation:
            return .carryOn
        case .action(let action, _, let parameters):
            switch action {
            case .walk: return parameters.walkMinutes.map { DayAdvice.walk(minutes: $0) }
            case .bedtime: return parameters.bedtimeMinuteOfDay.map { DayAdvice.bedtime(minuteOfDay: $0) }
            case .extraSleep: return parameters.extraSleepMinutes.map { DayAdvice.earlierNight(minutes: $0) }
            case .easyDay: return .easyDay
            case .weeklyAerobic: return .outdoorCardio
            case .hold: return nil
            }
        }
    }
}
