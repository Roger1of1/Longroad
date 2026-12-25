import Foundation

/// 设置页填 VO2 max 校准值的结果（`ProfileSettingsEditor.applyingVO2Calibration`），设置页据此给一句说明。
public enum VO2CalibrationOutcome: Sendable, Equatable {
    /// 校准值与偏置都存了；`offset` = 校准值 − 手表那时算进身体年龄的读数（mL/kg/min，`AgeInputsBuilder.vo2MaxCalibrationOffset`）。
    case saved(offset: Double)
    /// 校准值存了，但手表近 90 日没有合格估计、偏置算不出：先不存偏置；手表第一次有了估计时组合根用那一刻的读数补存
    ///（`ProfileSettingsEditor.resolvingPendingVO2Offset`），此前年龄引擎按当时的读数临时算（`AgeInputsBuilder`）。
    case savedWithoutOffset
    /// 清空了校准值与偏置（回到「未校准」，年龄区间带 ±2.6 岁偏置项）。
    case cleared
    /// 超出可信范围，什么都没改。
    case outOfRange
}
