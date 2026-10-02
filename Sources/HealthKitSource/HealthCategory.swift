import Foundation

/// 我们关心的 HealthKit 类别类型（与 `HealthQuantity` 的数量类型分开：类别样本没有单位与统计查询）。
public enum HealthCategory: String, Sendable, CaseIterable {
    /// 睡眠分析。阶段 3 Task 11 只用它判「WHOOP 刚写过睡眠」（规格 11.4 触发 1 的两道过滤）。
    case sleepAnalysis
    /// 生殖健康三类（阶段 7 Task 34，裁定 R-P7-I4）：健康 app「周期跟踪 → 因素」里记的避孕、妊娠、哺乳。只对女性档案申请
    ///（`HealthReadItem` 的同名读项），只在本机读、不落库（`HealthKitSource.reproductiveStatus(from:to:)`）。
    case contraceptive
    case pregnancy
    case lactation
}
