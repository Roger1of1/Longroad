import Foundation

/// 一个结局上的分析（规格 9.3；阶段 4 计划 Task 9）。
///
/// - `n`：进入回归的行数（自评 / 心率为单元，远端为日）。
/// - `main`：两个主效应；该因子处理列被丢弃（零方差或与前列线性相关）或拟合非 `fitted` 时缺键。
/// - `interaction`：交互（只报告，不出态；远端结局不估交互，恒 nil）。
/// - `states`：只对 `rating`，每个因子都有键；`directions`：只对 `heartRate` / `distalHRV`，每个因子都有键。
/// - `recent` / `decaying`：「近 4 周」重拟（首末跨度 ≥ 56 天且近 28 天 ≥ 15 行才做）；不做时两者都空（「不判」）。
/// - `droppedColumns`：按固定列序丢掉的列名（`DesignColumn.name`）。
/// - `status`：拟合的显式状态（新增字段，简报接口之外；见 `FitStatus`）。
public struct OutcomeAnalysis: Sendable, Equatable, Codable {
    public let outcome: OutcomeKind
    public let n: Int
    public let main: [ExperimentFactor: FactorEstimate]
    public let interaction: FactorEstimate?
    public let states: [ExperimentFactor: FactorState]
    public let directions: [ExperimentFactor: EffectDirection]
    public let recent: [ExperimentFactor: FactorEstimate]
    public let decaying: [ExperimentFactor: Bool]
    public let droppedColumns: [String]
    public let status: FitStatus

    public init(
        outcome: OutcomeKind,
        n: Int,
        main: [ExperimentFactor: FactorEstimate],
        interaction: FactorEstimate?,
        states: [ExperimentFactor: FactorState],
        directions: [ExperimentFactor: EffectDirection],
        recent: [ExperimentFactor: FactorEstimate],
        decaying: [ExperimentFactor: Bool],
        droppedColumns: [String],
        status: FitStatus
    ) {
        self.outcome = outcome
        self.n = n
        self.main = main
        self.interaction = interaction
        self.states = states
        self.directions = directions
        self.recent = recent
        self.decaying = decaying
        self.droppedColumns = droppedColumns
        self.status = status
    }
}
