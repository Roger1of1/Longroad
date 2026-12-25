import Foundation

/// 个人随机化实验包的命名空间、版本与协议标签（规格第 9 节；阶段 4 计划 Task 7–10）。
///
/// 设计（规格 9.2 的具体化，阶段 4 计划 Task 7「设计裁定」）：
/// - **单元 = 读书专注里的一个读段 k**。两个处理：W_k = 紧挨在它前面的走动段是否 10 分钟（k ≥ 1；k = 0 无），
///   I_k = 它自己是否 25 分钟（「间隔即读段长度」）。结局取在读段 k 的末尾（自评）与读段 k 之内（心率）。
/// - **编码**：高水平 = 「多动」——走动 10 分钟、读段 25 分钟；三态里的「看起来有帮助」读作「多动有帮助」。
/// - **随机化**：各因子各对独立、p = 0.5 固定、不看结局，所以「每个读段开始时抽」与「会话开始时一次抽完 6 对」等价；
///   抽样只经 `ArmRandomizer`（计数器式 SplitMix64），同一 (种子, 会话, 对, 因子) 跨进程、跨版本恒同一结果，可重放。
/// - **The first stretch keeps the day's own length** (I_0 is not drawn, `rhythm-2x2-v2`, 25 December 2026): the focus button names it
///   ("Focus 40 min") before the session starts, and what it says is what happens. The reading-length comparison learns from the second
///   stretch on; a session with one stretch teaches it nothing.
/// - **合格判定在分析时做**（`UnitEligibility`）：EXOGENOUS 要到次夜才改标。
///
/// 依赖边界：只 import Foundation、VitalsCore、FocusSession。包内禁止 `Date()`、`Calendar.current`、`TimeZone.current`、
/// 系统随机数、`Hasher`、`Task`（阶段 4 计划 Global Constraints「确定性」）。
public enum Experiment {
    /// 包版本（阶段 4 计划「命名与版本」表；阶段 7 计划第 2 节：1.1.0 = Task 8 走动段开始的提示与主分析集，1.2.0 = Task 9 等价判定与四态）。
    /// 1.3.0 (25 December 2026): a session's first stretch has the day's own length and is no longer drawn (`rhythm-2x2-v2`).
    public static let version = "1.3.0"
    /// 协议标签：有任一因子随机化的会话把它写进 `FocusSessionState.experimentArm`（Task 8）。换设计（因子、水平、p、单元定义）必须换标签。
    /// `rhythm-2x2-v1` drew every stretch; `rhythm-2x2-v2` every one but the first. Units of both fit one analysis: each carries its own p.
    public static let protocolTag = "rhythm-2x2-v2"
    /// 分析口径标签（阶段 7 计划第 2 节）：写进 `experimentAnalysis` 事件（`ExperimentAnalysis.analysisTag`）。`analysis-v2` = 主结局只用
    /// 被提示且窗内应答的单元（Task 8）。口径变了，生命周期的连号清零（不同口径的票不累加），已定案的因子保持定案。随机化协议不变。
    public static let analysisTag = "analysis-v2"
}
