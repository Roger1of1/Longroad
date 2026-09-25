import Foundation

/// 合成人群的版本（阶段 7 Task 1）。
///
/// - `phase6`：`docs/replay-results.md` 第 8–15 节用的人群，逐位复现（`ReplayConfiguration.rf3`）：周期长 = 均值 + 周期间 SD、
///   黄体期固定为经期前 14 天、没有避孕、有经期记录的女性一开始就知道全部经期起点（全知锚点）。
/// - `phase7`：阶段 7 的人群（计划 Task 1、Task 2）：Bull 2019 水平的周期变异（黄体长短由排卵夜起算、5% 无排卵）、激素避孕与宫内节育器、
///   晚登记与漏登（逐日锚点、HealthKit 180 天回看），以及 Task 2 加的白天零步心率、夏令时、晚间咖啡因、晚锻炼等生活成分。
///
/// 阶段 7 的新抽样全部来自新加的随机流（`ReplaySeed.Stream` 第 6 条起），旧流的取数顺序与次数一处不动：同一 (种子, 序号) 的男性
/// 在两个人群里逐夜噪声相同，差别只来自新加的生活成分；`phase6` 的输出与加这些之前逐位相同（第 16 节「核对」里的 `--preset rf3 --null-only` 对拍）。
public enum ReplayPopulation: String, Sendable, CaseIterable {
    case phase6
    case phase7

    /// 报告里的名字。
    public var title: String {
        switch self {
        case .phase6: "阶段 6 人群（第 8–15 节）"
        case .phase7: "阶段 7 人群（Bull 周期、避孕、晚登记；白天心率、夏令时、行为真值）"
        }
    }
}
