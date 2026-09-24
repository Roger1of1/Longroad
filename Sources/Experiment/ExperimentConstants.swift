import Foundation
import FocusSession
import VitalsCore

/// 节奏实验的全部规格常量（规格 9.2、10.5、15；核对日期 2026-09-24，规格版本 2026-09-12 / 2026-09-18 改写的 9.2）。
///
/// 规则（阶段 4 计划 Global Constraints「常量集中」）：每条带规格章节号；规格没给数值的加 `// 裁定值，规格未给：<理由>`。
/// 与专注会话共用的量直接取 `FocusConstants`，不另写一份。
public enum ExperimentConstants {

    // MARK: - 规格 9.2 随机化

    /// P(high)：p = 0.5，固定，前 12 个月不做任何结局自适应（规格 9.2；第二版的 Thompson sampling 见 9.4，不在本版）。
    public static let probability: Double = 0.5

    // MARK: - 规格 9.2 杠杆（2 × 2）；高水平 = 「多动」（阶段 4 计划 Task 7 编码裁定）

    /// 走动段的长短：5 或 10 分钟；高 = 10。
    public static let walkMinutes: (low: Int, high: Int) = (5, 10)
    /// 间隔即读段长度：25 或 50 分钟；高 = 25（间隔短 = 起身更勤）。
    public static let readingMinutes: (low: Int, high: Int) = (50, 25)

    /// 每场会话一次预抽的对数（读段 + 走动段为一对）= ⌈3 h 兜底 / 最短一对 (25 + 5) min⌉ = 6：四臂任一组合都铺得满兜底。
    /// 段表超出预抽对数时 `plannedSegments` 复用最后一对的节奏，那些读段不是独立抽样、不在实验里（`ExperimentPlanner`）。
    public static let pairsPerSession: Int = 6

    // MARK: - 规格 9.2 合格单位

    /// 合格读段 ≥ 10 分钟（「未在开始 10 分钟内被用户结束」）；与 `FocusSessionMachine.isEligibleReadingSegment` 同一个值。
    public static let minimumEligibleReadingMinutes: Int = FocusConstants.minimumEligibleReadingMinutes
    /// 当日带这些标签的读段不合格（规格 9.2「当日不带 EXOGENOUS / TRAVEL / TRANSIENT_IMMUNE 标签」）。
    /// TRAINING 不在内：它是调节变量（规格 9.2），不是排除条件。
    public static let excludedLabels: Set<ContextLabel> = [.exogenous, .travel, .transientImmune]

    // MARK: - 规格 9.2 / 10.5 段级结局

    /// 段心率结局的样本覆盖门槛：心率桶覆盖 < 60% 的读段不进心率分析，也是迟到补填的「定稿」条件（规格 10.5 同一门槛；Task 8、9 用）。
    public static let minimumHRCoverage: Double = FocusConstants.Cost.minimumHRCoverage
    /// 走动段的采纳信号：段内步数 ≥ 80 × 段长（分钟）（规格 8.2 / 10.5；Task 8 写 `walkAdopted`）。
    public static let walkAdoptionStepsPerMinute: Double = FocusConstants.walkAdoptionStepsPerMinute
}
