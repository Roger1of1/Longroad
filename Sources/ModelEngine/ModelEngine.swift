import Foundation

/// 计算引擎的命名空间与版本。
///
/// 规格 11.1：engineState 带语义化 `engineVersion`。计划「命名与版本」表：任何改变状态布局或
/// 数值结果的改动都升 minor；Task 17 的 `EngineService` 发现版本变化即全量重放。
public enum ModelEngine {
    /// 2.1.0（阶段 3 Task 2）：校准夜不进检测器；女性黄体期分层基线、皮温 z 分母下限、LUTEAL 入 R0；
    /// 快照新增可选字段 `anchor`（老 JSON 解出 nil）。数值结果对含校准夜或女性档案的序列有变，故升 minor、全量重放一次。
    public static let version = "2.1.0"
}
