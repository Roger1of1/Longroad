import Foundation

/// 一周一次的行为关联（计划 Task 25：落 `behaviorAssociations` 事件，detail = `CanonicalJSON` 编码的本类型）。同一周可有多条（补跑、数据补齐），
/// 同一周最后一条为准；与这一周此刻的最后一条逐字节相同就不再落（幂等）。周报第五句的「试一试」读同一周这一份。
public struct BehaviorAssociationRun: Sendable, Equatable, Codable {
    public static let eventKind = "behaviorAssociations"

    /// 周序号（`WeekIndex`，与周报同一周）。
    public let weekIndex: Int
    /// 窗的最后一个行为日（这一周的周日）。
    public let asOf: LocalDay
    /// 这一次可评估的（行为，结局）对数（BH 的 m；`lr-inspect` 第 12 节列它，校准清单第 72 条）。
    public let evaluatedPairs: Int
    /// 报出的关联（q ≤ 0.10 且过实际意义门）。
    public let associations: [BehaviorAssociation]

    public init(weekIndex: Int, asOf: LocalDay, evaluatedPairs: Int, associations: [BehaviorAssociation]) {
        self.weekIndex = weekIndex
        self.asOf = asOf
        self.evaluatedPairs = evaluatedPairs
        self.associations = associations
    }
}
