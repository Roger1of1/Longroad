import Foundation

/// 文案渲染（规格 8.5、10.6）：把 `ActionConstants.Copy` 的占位模板代入参数。纯函数、无本地化格式器（钟点手写两位补零，
/// 不随系统区域设置变化）。variant 按模数取（越界、负数都落回 [0, 措辞数)）。
public enum ActionCopy {

    private typealias Copy = ActionConstants.Copy

    /// 一条动作的文案；E（空行）、或选中动作缺它的参数（A 无 N、B 无 X、C 无 M）为 nil。
    public static func render(_ action: ActionID, parameters: ActionParameters, variant: Int) -> String? {
        guard let template = pick(ActionLibrary.entry(action).templates, variant), !template.isEmpty else { return nil }
        switch action {
        case .walk:
            return parameters.walkMinutes.map { template.replacingOccurrences(of: Copy.walkPlaceholder, with: String($0)) }
        case .bedtime:
            return parameters.bedtimeMinuteOfDay.map { template.replacingOccurrences(of: Copy.bedtimePlaceholder, with: clock($0)) }
        case .extraSleep:
            return parameters.extraSleepMinutes.map { template.replacingOccurrences(of: Copy.extraSleepPlaceholder, with: String($0)) }
        case .easyDay, .weeklyAerobic:
            return template
        case .hold:
            return nil
        }
    }

    /// E 巩固句：被巩固的动作那组句子里的第 variant 句（R-A17）。没有巩固句的动作（E、W）为空串。
    public static func consolidation(after action: ActionID, variant: Int) -> String {
        pick(ActionLibrary.consolidation[action] ?? [], variant) ?? ""
    }

    /// 当地钟点分钟 → "HH:mm"（模一天；"23:00"、"00:30"）。
    public static func clock(_ minuteOfDay: Int) -> String {
        let minute = CircularMinutes.normalized(minuteOfDay)
        return twoDigits(minute / 60) + ":" + twoDigits(minute % 60)
    }

    /// 规格 8.5 与 7.4（及 10.6「微生命」、统计术语）的禁用词。
    public static let forbiddenWords: [String] = Copy.forbiddenWords

    // MARK: - 内部

    /// 动作 `action` 的措辞数（轮换的模数）。
    static func variantCount(_ action: ActionID) -> Int {
        ActionLibrary.entry(action).templates.count
    }

    /// 巩固 `action` 的句子数。
    static func consolidationCount(after action: ActionID) -> Int {
        ActionLibrary.consolidation[action]?.count ?? 0
    }

    /// 第 variant 个（按模数）；空数组为 nil。
    private static func pick(_ options: [String], _ variant: Int) -> String? {
        guard !options.isEmpty else { return nil }
        let count = options.count
        return options[((variant % count) + count) % count]
    }

    private static func twoDigits(_ value: Int) -> String {
        value < 10 ? "0" + String(value) : String(value)
    }
}
