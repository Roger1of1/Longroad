import Experiment
import Foundation

/// 方法页上一个实验因子的显示（规格 9.3，阶段 6 裁定 R-P6-13；`ExperimentDisplayBuilder` 给出）。
///
/// 模式优先于分析态：已定案（`fixedHigh` / `fixedLow`）→ `settled`，一年期满回表（`tableDefault`）→ `backToTable`，都带生命周期记下的
/// 时刻（`ExperimentLifecycleState.concludedAt`）；还在随机化的取最新周分析里自评结局的因子态（`FactorState`）。
///
/// 阶段 7 Task 9 之后自评结局是四态（裁定 R-P7-11）：比阶段 6 计划写的三态多一个 `probablyNoDifference`（「大概没差别」），
/// 「还在观察」多带一个原因（n 已够 60 却还不下结论时说明为什么；n 不足时为 nil）。编码名沿用 `FactorState`：`noDifferenceOrHarm`
/// 读作「可能反效果」（规格 9.3 四态）。
public struct ExperimentFactorDisplay: Sendable, Equatable {
    public enum Status: Sendable, Equatable {
        /// 「还在观察 (n/60)」：n = 该因子处理列非 0 的合格单元数，needed = 显示门槛（`ExperimentConstants.Analysis.displayThreshold`）。
        case observing(n: Int, needed: Int, reason: ObservingReason? = nil)
        /// 「看起来有帮助」（多动的一档读完那一段的自评更高）。
        case helps
        /// 「可能反效果」（置信序列上界 < 0）。
        case noDifferenceOrHarm
        /// 「大概没差别」（置信序列整个落在 ±0.5 分内）。
        case probablyNoDifference
        /// 已定案，固定为赢家（只会是 `fixedHigh` 多动、`fixedLow` 少动）；`since` = 定案时刻。
        case settled(FactorMode, since: Date?)
        /// 首个随机化单元起满一年仍未定案，回到节奏表；`since` = 回表时刻。
        case backToTable(since: Date?)
    }

    public let factor: ExperimentFactor
    public let status: Status
    /// 近 4 周在减弱（自评结局的 `decaying[factor] == true`，规格 9.3 非平稳）。
    public let recentlyWeakening: Bool

    public init(factor: ExperimentFactor, status: Status, recentlyWeakening: Bool) {
        self.factor = factor
        self.status = status
        self.recentlyWeakening = recentlyWeakening
    }
}
