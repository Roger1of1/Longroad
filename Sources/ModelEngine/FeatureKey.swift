import Foundation

/// 引擎建模的特征键。
///
/// `rawValue` 就是 Storage 层 `EngineStateRecord.featureKey` 里存的字符串（"lnRMSSD"、"sleepRHR"、"steps"…），
/// 改名等于让已落盘的状态失配 —— 改动必须同时升 `ModelEngine.version` 的 minor 并全量重放。
///
/// `"_snapshot"` 保留给整份 `EngineSnapshot` 的存储行（计划「命名与版本」表），
/// 所以任何 case 的 rawValue 都不得以下划线开头。
///
/// `[FeatureKey: T]` 字典的遍历一律按 `allCases` 的顺序（Global Constraints：遍历前必须按键排序），
/// 因此 case 的声明顺序也是契约的一部分。哪些特征带哪些状态块由 Task 4 的 `FeatureModelSpecs` 决定；
/// 每个特征的观测值从 `FeatureRow` 取哪个字段、换成什么单位由 Task 6 的 `FeatureFilter.observationValue` 决定，
/// 这里的单位注释是那两处的约定（起草期裁定 R-4-7、R-16-2）。
public enum FeatureKey: String, Sendable, Codable, CaseIterable {
    // 生理特征（规格 5.1：局部水平 + 回归项，不含周内季节项）

    /// 夜间 ln(rMSSD)，ln ms。
    case lnRMSSD
    /// 睡眠期静息心率，bpm。
    case sleepRHR
    /// 夜间呼吸率，rpm。
    case respiratoryRate
    /// 皮温绝对值，°C。
    case skinTemp
    /// 血氧，百分点。
    case spo2
    /// VO2 max，mL/kg/min。稀疏观测，仅当日有新估计时非 nil。
    case vo2Max
    /// 步速，m/s，当日均值。
    case walkingSpeed

    // 睡眠与行为特征（规格 5.1：局部水平 + 工作日/非工作日二值项）

    /// 步数，步/日。
    case steps
    /// 站立小时，小时（R-16-2：`appleStandTime` 分钟 ÷ 60 的连续值）。
    case standHours
    /// 入睡时刻偏移，**小时、正午为零点**（R-4-7：23:00 → 11.0，00:30 → 12.5）。
    case sleepOnsetShift
    /// 总睡眠时长，**分钟**（R-4-7；`FeatureRow.totalSleepTime` 字段本身是秒，换算在 Task 6）。
    case totalSleepTime

    // 心肺适能长期通道（阶段 7 Task 18，ModelEngine 2.18.0；追加在末尾，前面各键的顺序与输出不变）

    /// Apple 步行平均心率，bpm，当日白天窗（高温日剔除）。只进长期层，低为好。
    case walkingHeartRate
    /// 一分钟心率恢复，bpm，稀疏（只在有锻炼的日子）。只进长期层，高为好。
    case heartRateRecovery
}

/// 让 `[FeatureKey: T]`（`EngineSnapshot.filters`、`DailyEngineOutput.features`，Task 14）编码为 JSON 对象
/// （键 = `rawValue` 字符串，与 `EngineStateRecord.featureKey` 同一套字符串），而不是交替键值数组。
/// `RawValue == String` 的枚举有默认实现，这里只需声明遵从（与 `AcuteChannel` 同一做法，Task 7 审查发现 7）。
extension FeatureKey: CodingKeyRepresentable {}
