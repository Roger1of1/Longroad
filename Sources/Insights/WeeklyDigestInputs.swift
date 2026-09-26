import Foundation

/// `WeeklyDigestBuilder` 的中立输入（阶段 7 Task 24）：AppCore 读库后给齐，这里只放已有的记录、发现与状态，不另测、不填补。
///
/// - `days`：这一周（周一…周日，`WeekIndex` 的周界，与周日推送同一个周序号）。
/// - `series`：图表序列的输入，至少覆盖 `days.upperBound` 往前 `InsightsConstants.Digest.windowDays` 天（第一句的本周对前四周、
///   「连续几周」与第三句的周 SRI 都从它来——与 12 个月图同一口径，周报与图不会说两样的话）。
/// - `pushed`：周日推送选中的那条发现（`WeeklyDigestPolicy.select` 的结果；只推了周动作、或这周没推时 nil）。第二句的不变式按它。
/// - `otherFindings`：同一候选窗、同一去重与收紧（`WeeklyDigestPolicy` 的排序）里其余的发现，排好序；第二句另可加的一条从这里取第一条。
///   T17 的同比发现从这里进来。
/// - `weeklyAction`：推送带的周动作 W（`.weeklyAction(actionKey:variant:)`；别的 case 不认）；没有为 nil。
/// - `experiments`：这周要报的实验因子（还在随机化的、与本周刚定案的），按因子顺序；实验关闭或没开始时空。
/// - `associations`：这一周那一次行为关联（`BehaviorAssociationRun`，T25）报出的关联。
public struct WeeklyDigestInputs: Sendable, Equatable {
    public let weekIndex: Int
    public let days: ClosedRange<LocalDay>
    public let series: SeriesInputs
    public let pushed: DigestFinding?
    public let otherFindings: [DigestFinding]
    public let weeklyAction: SuggestionFact?
    public let experiments: [ExperimentStatusFact]
    public let associations: [BehaviorAssociation]

    public init(
        weekIndex: Int, days: ClosedRange<LocalDay>, series: SeriesInputs, pushed: DigestFinding? = nil,
        otherFindings: [DigestFinding] = [], weeklyAction: SuggestionFact? = nil, experiments: [ExperimentStatusFact] = [],
        associations: [BehaviorAssociation] = []
    ) {
        self.weekIndex = weekIndex
        self.days = days
        self.series = series
        self.pushed = pushed
        self.otherFindings = otherFindings
        self.weeklyAction = weeklyAction
        self.experiments = experiments
        self.associations = associations
    }
}
