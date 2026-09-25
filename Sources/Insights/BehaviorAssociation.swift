import Foundation

/// 一条行为关联（B6；T25）：OLS + Newey–West、BH q、实际意义门；恒标「关联，未证实」（R-P7-31）。
public struct BehaviorAssociation: Sendable, Equatable, Codable {
    public let behavior: BehaviorKey
    public let outcome: AssociationOutcome
    public let daysWith: Int
    public let daysWithout: Int
    public let effect: Double
    public let interval95: ClosedRange<Double>
    public let unit: MetricUnit
    public let qValue: Double
    public let strength: AssociationStrength
    /// φ > 0.5 的行为（「常一起出现」）。
    public let coOccursWith: [BehaviorKey]
    public let label: AssociationLabel
    public let proposal: SelfExperimentProposal?

    public init(
        behavior: BehaviorKey, outcome: AssociationOutcome, daysWith: Int, daysWithout: Int, effect: Double,
        interval95: ClosedRange<Double>, unit: MetricUnit, qValue: Double, strength: AssociationStrength, coOccursWith: [BehaviorKey],
        label: AssociationLabel = .associationNotProven, proposal: SelfExperimentProposal?
    ) {
        self.behavior = behavior
        self.outcome = outcome
        self.daysWith = daysWith
        self.daysWithout = daysWithout
        self.effect = effect
        self.interval95 = interval95
        self.unit = unit
        self.qValue = qValue
        self.strength = strength
        self.coOccursWith = coOccursWith
        self.label = label
        self.proposal = proposal
    }
}
