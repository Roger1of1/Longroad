import AgeEngine
import Foundation
import Ingestion

/// 设置页改 `ProfileSettings` 的两处需要算的字段（阶段 3 计划 Task 15；Task 11 传下的要求）。纯函数。
///
/// - **VO2 max 校准值**：规格 6.3「绝对值定位需用户输入一次实验室或跑步测试值做偏置校准」。偏置 = 校准值 − **填入当时**的
///   手表读数 (the one body age counts then: the mean of the last 60 days, or, without one, the latest of the last 90; since AgeEngine
///   3.8.0)，由 `AgeInputsBuilder.vo2MaxCalibrationOffset(calibration:samples:now:)` 一次算好存进
///   `ProfileSettings.vo2MaxCalibrationOffset`，之后不再重算——每周按当前均值重算会把 VO2 max 永远钉在实验室值上，
///   跟踪不到之后的变化（`ProfileSettings.vo2MaxCalibrationOffset` 的注释）。
/// - **睡眠 RHR 参照点**：规格 16 第 4 条「设置页可调」；nil = 按性别的规格参照（60 / 64 bpm）。
public enum ProfileSettingsEditor {

    /// - `value`：nil 或非有限 = 清空校准。超出 `AgeParameters.Metric.VO2Max.clampRange` → `.outOfRange`、原样返回。
    /// - `samples`：手表的 VO2 max 估计（全部历史即可，窗口由 `AgeInputsBuilder` 裁）。
    public static func applyingVO2Calibration(
        _ value: Double?, to settings: ProfileSettings, samples: [(date: Date, value: Double)], now: Date
    ) -> (settings: ProfileSettings, outcome: VO2CalibrationOutcome) {
        var updated = settings
        guard let value, value.isFinite else {
            updated.vo2MaxCalibration = nil
            updated.vo2MaxCalibrationOffset = nil
            return (updated, .cleared)
        }
        guard AgeParameters.Metric.VO2Max.clampRange.contains(value) else {
            return (settings, .outOfRange)
        }
        updated.vo2MaxCalibration = value
        let offset = AgeInputsBuilder.vo2MaxCalibrationOffset(calibration: value, samples: samples, now: now)
        updated.vo2MaxCalibrationOffset = offset
        if let offset {
            return (updated, .saved(offset: offset))
        }
        return (updated, .savedWithoutOffset)
    }

    /// 填校准值时手表还没有合格估计（`.savedWithoutOffset`）：之后第一次有了估计，就用那一刻算进身体年龄的读数把偏置补存一次，
    /// 此后同样不再重算。已有偏置、没有校准值、仍算不出 → nil（不用写）。组合根在 HealthKit 就绪后调。
    public static func resolvingPendingVO2Offset(
        _ settings: ProfileSettings, samples: [(date: Date, value: Double)], now: Date
    ) -> ProfileSettings? {
        guard settings.vo2MaxCalibrationOffset == nil, let calibration = settings.vo2MaxCalibration,
              let offset = AgeInputsBuilder.vo2MaxCalibrationOffset(calibration: calibration, samples: samples, now: now) else {
            return nil
        }
        var updated = settings
        updated.vo2MaxCalibrationOffset = offset
        return updated
    }

    /// nil 或非有限 = 回到规格参照；范围外 → nil 结果表示拒绝（调用方不写）。
    public static func applyingSleepRHRReference(_ value: Double?, to settings: ProfileSettings) -> ProfileSettings? {
        var updated = settings
        guard let value, value.isFinite else {
            updated.sleepRHRReferenceOverride = nil
            return updated
        }
        guard AppCoreConstants.Settings.sleepRHRReferenceRange.contains(value) else { return nil }
        updated.sleepRHRReferenceOverride = value
        return updated
    }
}
