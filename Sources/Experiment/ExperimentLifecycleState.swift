import Foundation

/// 实验生命周期的持久状态（阶段 4 计划 Task 10）：每个因子是还在随机化、已定案（固定为赢家）还是一年期满回表，
/// 以及定案前的连续同号计数。AppCore 存进 App Group defaults（`"experiment.lifecycle"`），模式变化时另落一条
/// `experimentLifecycle` 事件；编码只经 `ExperimentCodec`（`.sortedKeys` + 日期 `.secondsSince1970`）。
///
/// - `startedAt`：首个随机化单元的 `plannedStart`（一年期限的起点）；nil = 还没有随机化过。
/// - `modes`：缺键 = `randomized`（只在定案或回表时写键，所以「从没定案」与初值 `==`）。
/// - `streak`：带号的连续计数，+n = 连续 n 周「看起来有帮助」，−n = 连续 n 周「可能反效果」或「大概没差别」（阶段 7 Task 9）；缺键 = 0。
/// - `concludedAt`：定案或回表的时刻（生命周期推进时传入的 `now`，周任务里是那一周的周一 00:00）。
/// - `lastAnalyzedWeek`：最近一次计入的周分析的周序号（`WeekIndex`）；同一周（或更早的周）再推进是空操作。
/// - `votedThrough`：每个还在随机化的因子，上一次计票（含 0 票）时那份分析在该因子上看到的最晚单元起点
///  （`OutcomeAnalysis.latestUnitStart`）；缺键 = 还没计过票。本周分析的最晚单元不晚于它 = 没有新合格单元，这一周不投票（裁定 R4-10-1）。
/// - `analysisTag`：最近一次计入的周分析的口径（`ExperimentAnalysis.analysisTag`，阶段 7 Task 8）；nil = 阶段 7 之前存的状态。
///   口径变了，连号与计票截止清零（`ExperimentLifecycle.advance`）。
///
/// 解码对缺键宽容（每个键 `decodeIfPresent`，缺了取初值）：以后加字段，旧版本存的状态照样解得开。
public struct ExperimentLifecycleState: Sendable, Equatable, Codable {
    public var startedAt: Date?
    public var modes: [ExperimentFactor: FactorMode]
    public var streak: [ExperimentFactor: Int]
    public var concludedAt: [ExperimentFactor: Date]
    public var lastAnalyzedWeek: Int?
    public var votedThrough: [ExperimentFactor: Date]
    public var analysisTag: String?

    public init(
        startedAt: Date? = nil,
        modes: [ExperimentFactor: FactorMode] = [:],
        streak: [ExperimentFactor: Int] = [:],
        concludedAt: [ExperimentFactor: Date] = [:],
        lastAnalyzedWeek: Int? = nil,
        votedThrough: [ExperimentFactor: Date] = [:],
        analysisTag: String? = nil
    ) {
        self.startedAt = startedAt
        self.modes = modes
        self.streak = streak
        self.concludedAt = concludedAt
        self.lastAnalyzedWeek = lastAnalyzedWeek
        self.votedThrough = votedThrough
        self.analysisTag = analysisTag
    }

    /// 还没开始：两个因子都随机、没有计数、没有起点。
    public static let initial = ExperimentLifecycleState()

    /// 该因子当前的处理方式；缺键为 `randomized`。
    public func mode(for factor: ExperimentFactor) -> FactorMode {
        modes[factor] ?? .randomized
    }

    // MARK: - Codable（缺键取初值）

    private enum CodingKeys: String, CodingKey {
        case startedAt, modes, streak, concludedAt, lastAnalyzedWeek, votedThrough, analysisTag
    }

    public init(from decoder: any Decoder) throws {
        let initial = ExperimentLifecycleState.initial
        let container = try decoder.container(keyedBy: CodingKeys.self)
        startedAt = try container.decodeIfPresent(Date.self, forKey: .startedAt) ?? initial.startedAt
        modes = try container.decodeIfPresent([ExperimentFactor: FactorMode].self, forKey: .modes) ?? initial.modes
        streak = try container.decodeIfPresent([ExperimentFactor: Int].self, forKey: .streak) ?? initial.streak
        concludedAt = try container.decodeIfPresent([ExperimentFactor: Date].self, forKey: .concludedAt) ?? initial.concludedAt
        lastAnalyzedWeek = try container.decodeIfPresent(Int.self, forKey: .lastAnalyzedWeek) ?? initial.lastAnalyzedWeek
        votedThrough = try container.decodeIfPresent([ExperimentFactor: Date].self, forKey: .votedThrough) ?? initial.votedThrough
        analysisTag = try container.decodeIfPresent(String.self, forKey: .analysisTag) ?? initial.analysisTag
    }
}
