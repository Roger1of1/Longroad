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
/// - `latestUnitStart`：每个因子，回归里该处理列非 0 的行中最晚的单元起点（远端：该日最晚的单元）；该因子没有这样的行时缺键。
///   这份分析「看到哪一刻为止的数据」：生命周期据此判断本周相对上一次计票有没有新的合格单元（裁定 R4-10-1，
///   `ExperimentLifecycle.advance`）。新增字段（阶段 4 线末核验），解码缺键取空。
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
    public let latestUnitStart: [ExperimentFactor: Date]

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
        status: FitStatus,
        latestUnitStart: [ExperimentFactor: Date] = [:]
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
        self.latestUnitStart = latestUnitStart
    }

    // MARK: - Codable（`latestUnitStart` 缺键取空：早于它的 `experimentAnalysis` 事件照样解得开）

    private enum CodingKeys: String, CodingKey {
        case outcome, n, main, interaction, states, directions, recent, decaying, droppedColumns, status, latestUnitStart
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        outcome = try container.decode(OutcomeKind.self, forKey: .outcome)
        n = try container.decode(Int.self, forKey: .n)
        main = try container.decode([ExperimentFactor: FactorEstimate].self, forKey: .main)
        interaction = try container.decodeIfPresent(FactorEstimate.self, forKey: .interaction)
        states = try container.decode([ExperimentFactor: FactorState].self, forKey: .states)
        directions = try container.decode([ExperimentFactor: EffectDirection].self, forKey: .directions)
        recent = try container.decode([ExperimentFactor: FactorEstimate].self, forKey: .recent)
        decaying = try container.decode([ExperimentFactor: Bool].self, forKey: .decaying)
        droppedColumns = try container.decode([String].self, forKey: .droppedColumns)
        status = try container.decode(FitStatus.self, forKey: .status)
        latestUnitStart = try container.decodeIfPresent([ExperimentFactor: Date].self, forKey: .latestUnitStart) ?? [:]
    }
}
