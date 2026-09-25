import ActionEngine
import Foundation
import VitalsCore

extension NotificationFacts {

    /// 这条记录带的周动作 W 的措辞序号（阶段 5 copy-en，裁定 R-P5-A5；取代 R-A21）：新记录直接记 `actionVariant`；旧记录只记了
    /// 当时的文字（`action`，那时只有中文）→ 按文字对回 W 的模板（中英文都试）；不带 W、或旧文字对不上（模板改过）为 nil。
    var weeklyActionVariant: Int? {
        guard actionID == ActionID.weeklyAerobic.rawValue else { return nil }
        if let actionVariant { return actionVariant }
        guard let action else { return nil }
        return ActionLibrary.entry(.weeklyAerobic).templates.firstIndex { copy in
            CopyLanguage.allCases.contains { copy.text($0) == action }
        }
    }

    /// 周报「一件事」在 `language` 下的文字：认得措辞序号 → 按语言渲染；认不得 → 旧记录存的文字（不翻译）；没有 → nil。
    func weeklyActionText(_ language: CopyLanguage) -> String? {
        if let variant = weeklyActionVariant {
            return ActionCopy.render(.weeklyAerobic, parameters: .none, variant: variant, language: language)
        }
        return action
    }
}
