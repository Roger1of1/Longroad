import Foundation
import VitalsCore

/// 文案渲染（规格 8.5、10.6；阶段 5 copy-en，裁定 R-P5-A4）：语言中立的一行（`ActionLine`）+ 语言 → 文字。纯函数，
/// 不读区域设置（钟点经 `ClockText` 按语言手写）。variant 按模数取（越界、负数都落回 [0, 措辞数)）。
///
/// 「有没有一行」与语言无关：只看模板在不在、选中动作的参数在不在（两种语言的每个模板都非空，目录测试钉住），
/// 所以时窗（`ActionSubtitle.windows`）按 `line` 判，与原先「有没有文案」是同一条件。
public enum ActionCopy {

    private typealias Copy = ActionConstants.Copy

    /// 一条决定在字幕行上的那一行；E 空行、或选中动作缺它的参数（A 无 N、B 无 X、C 无 M）为 nil。
    /// `consolidatedAfter` 非 nil 时是 E 巩固句（被巩固的动作没有句子时为 nil）。
    public static func line(
        action: ActionID, parameters: ActionParameters, variant: Int, consolidatedAfter: ActionID?
    ) -> ActionLine? {
        if let target = consolidatedAfter {
            return consolidationCount(after: target) > 0 ? .consolidation(after: target, variant: variant) : nil
        }
        guard variantCount(action) > 0 else { return nil }
        switch action {
        case .walk where parameters.walkMinutes == nil,
             .bedtime where parameters.bedtimeMinuteOfDay == nil,
             .extraSleep where parameters.extraSleepMinutes == nil,
             .hold:
            return nil
        case .walk, .bedtime, .extraSleep, .easyDay, .weeklyAerobic:
            return .action(action, variant: variant, parameters: parameters)
        }
    }

    /// 一行在 `language` 下的文字。`library`：这一行所属决定的库标签（缺省当前的；`actions-v1` 的 C 用旧措辞）。
    public static func text(_ line: ActionLine, language: CopyLanguage, library: String = ActionEngine.libraryTag) -> String {
        switch line {
        case .action(let action, let variant, let parameters):
            guard let template = pick(ActionLibrary.entry(action, library: library).templates, variant) else { return "" }
            return template.text(language, values(action, parameters, language))
        case .consolidation(let target, let variant):
            return pick(ActionLibrary.consolidation[target] ?? [], variant)?.text(language) ?? ""
        }
    }

    /// 一条动作的文案；E（空行）、或选中动作缺它的参数为 nil。= `line` + `text`。
    public static func render(_ action: ActionID, parameters: ActionParameters, variant: Int, language: CopyLanguage) -> String? {
        line(action: action, parameters: parameters, variant: variant, consolidatedAfter: nil).map { text($0, language: language) }
    }

    /// E 巩固句：被巩固的动作那组句子里的第 variant 句（R-A17）。没有巩固句的动作（E、W）为空串。
    public static func consolidation(after action: ActionID, variant: Int, language: CopyLanguage) -> String {
        line(action: .hold, parameters: .none, variant: variant, consolidatedAfter: action).map { text($0, language: language) } ?? ""
    }

    /// 动作库的全部文案（目录测试逐条核对两种语言齐全、占位符配对、禁用词）：`action.<码>.<序号>`、`consolidation.<码>.<序号>`。
    public static var catalog: [CopyEntry] {
        let templates = ActionID.allCases.flatMap { action in
            ActionLibrary.entry(action).templates.enumerated().map { index, copy in
                CopyEntry("action.\(action.rawValue).\(index)", copy)
            }
        }
        let consolidations = ActionID.allCases.flatMap { action in
            (ActionLibrary.consolidation[action] ?? []).enumerated().map { index, copy in
                CopyEntry("consolidation.\(action.rawValue).\(index)", copy)
            }
        }
        // 旧库还要重新渲染的措辞（`actions-v1` 的 C）。
        let legacy = ActionConstants.Copy.extraSleepV1.enumerated().map { index, copy in
            CopyEntry("action.\(ActionID.extraSleep.rawValue).v1.\(index)", copy)
        }
        return templates + consolidations + legacy
    }

    // MARK: - 内部

    /// 动作 `action` 的措辞数（轮换的模数）。
    static func variantCount(_ action: ActionID) -> Int {
        ActionLibrary.entry(action).templates.count
    }

    /// 巩固 `action` 的句子数。
    static func consolidationCount(after action: ActionID) -> Int {
        ActionLibrary.consolidation[action]?.count ?? 0
    }

    /// 占位符的代入值（只代入选中动作自己的参数）。
    private static func values(_ action: ActionID, _ parameters: ActionParameters, _ language: CopyLanguage) -> [String: String] {
        switch action {
        case .walk:
            parameters.walkMinutes.map { [Copy.walkPlaceholder: String($0)] } ?? [:]
        case .bedtime:
            parameters.bedtimeMinuteOfDay.map { [Copy.bedtimePlaceholder: ClockText.text(minuteOfDay: $0, language: language)] } ?? [:]
        case .extraSleep:
            parameters.extraSleepMinutes.map { [Copy.extraSleepPlaceholder: String($0)] } ?? [:]
        case .easyDay, .hold, .weeklyAerobic:
            [:]
        }
    }

    /// 第 variant 个（按模数）；空数组为 nil。
    private static func pick(_ options: [LocalizedCopy], _ variant: Int) -> LocalizedCopy? {
        guard !options.isEmpty else { return nil }
        let count = options.count
        return options[((variant % count) + count) % count]
    }
}
