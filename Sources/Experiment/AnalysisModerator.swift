import Foundation

/// 调节（异质性）分析的候选变量（规格 9.2「上下文标签 WEEKEND、TRAINING、LATE 与今晨坡度档」「journal 的 Alcohol = yes」；
/// 阶段 4 计划 Task 9：每次加一个）。`rawValue` 即 `ModeratorEstimate.moderator` 与列名里的写法；声明顺序即输出顺序。
enum AnalysisModerator: String, Sendable, CaseIterable {
    case weekend = "WEEKEND"
    case training = "TRAINING"
    case late = "LATE"
    /// 今晨坡度档为 Care 或 Recover。
    case lowTier
    /// 该周期在 WHOOP journal 里 Alcohol = yes（只在导入过 journal 时参与）。
    case alcohol
}
