import Foundation

/// 计算引擎的命名空间与版本。
///
/// 规格 11.1：engineState 带语义化 `engineVersion`。计划「命名与版本」表：任何改变状态布局或
/// 数值结果的改动都升 minor；Task 17 的 `EngineService` 发现版本变化即全量重放。
public enum ModelEngine {
    /// 2.1.0（阶段 3 Task 2）：校准夜不进检测器；女性黄体期分层基线、皮温 z 分母下限、LUTEAL 入 R0；
    /// 快照新增可选字段 `anchor`（老 JSON 解出 nil）。数值结果对含校准夜或女性档案的序列有变，故升 minor、全量重放一次。
    ///
    /// 2.2.0（2026-09-24，控制者按 `docs/replay-results.md` 的回放结论裁定采纳推荐组合）：
    /// - 确认层次要通道门：连续两夜越阈时，还要当夜或前 2 夜呼吸率或皮温的基线 z ≥ 2 才报红；门不开不报、不清零，
    ///   输出新增 `cusumGateWithheld`、两个通道都无 z 时记 `cusum.secondaryGateUnassessable`。快照新增可选字段
    ///   `lastSecondaryElevatedDay` / `lastSecondaryAssessedDay`（老 JSON 解出 nil）。
    /// - 行为层回归去掉月份哑变量，只留截距与周序斜率（`WeeklyMean.month` 与 R-13-1 的自由度门槛一并删除）。
    /// 红色变少改变 `lastRedDay`（行为层屏蔽）与「统计量 > 0 冻结 DLM 水平」的时长，行为层发现的斜率与判定也变，数值结果有变，
    /// 故升 minor、全量重放一次。门只在「确认成立」的夜起作用、行为层只在评估周起作用：没有被门挡下的确认、也没有行为层发现的序列
    /// 逐位不变（`EngineVersionFingerprintTests` 三个常量未动）。
    public static let version = "2.2.0"
}
