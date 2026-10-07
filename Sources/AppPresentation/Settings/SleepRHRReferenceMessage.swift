import Foundation

/// 存睡眠 RHR 参照点之后的那一句提示（规格 16 第 4 条；校验沿用 `ProfileSettingsEditor.applyingSleepRHRReference`）。
/// 视图把它 `switch` 成 `settings.rhr.*` 的键；越界那句的范围（`AppCoreConstants.Settings.sleepRHRReferenceRange`）由视图填进占位符。
public enum SleepRHRReferenceMessage: Sendable, Equatable {
    /// 存了用户填的参照点。
    case saved
    /// 清空了：回到按性别的默认参照。
    case resetToDefault
    /// 超出范围，没有保存（输入框回填原值）。
    case outOfRange
}
