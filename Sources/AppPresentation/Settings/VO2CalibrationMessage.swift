import AppCore
import Foundation

/// 填 VO2 max 校准值之后的那一句提示（规格 6.3；`ProfileSettingsEditor` 的四种结果）。模型不出字：视图把它 `switch` 成
/// `settings.vo2.*` 的键；越界那句的可信范围（`AgeParameters.Metric.VO2Max.clampRange`）由视图填进占位符。
public enum VO2CalibrationMessage: Sendable, Equatable {
    /// 校准值与偏差都存了。
    case saved
    /// 校准值存了；手表近 60 天没有估计，偏差等有了估计再补算。
    case savedWithoutOffset
    /// 清除了校准。
    case cleared
    /// 超出可信范围，没有保存（输入框回填原值）。
    case outOfRange

    public init(_ outcome: VO2CalibrationOutcome) {
        switch outcome {
        case .saved: self = .saved
        case .savedWithoutOffset: self = .savedWithoutOffset
        case .cleared: self = .cleared
        case .outOfRange: self = .outOfRange
        }
    }
}
