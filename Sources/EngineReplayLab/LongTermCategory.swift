import Foundation
import ModelEngine

/// 长期层发现的分类：哪个慢指标、哪个方向。
public struct LongTermCategory: Sendable, Hashable, Comparable {
    public let key: FeatureKey
    public let isImprovement: Bool

    public init(key: FeatureKey, isImprovement: Bool) {
        self.key = key
        self.isImprovement = isImprovement
    }

    /// 报告里的固定顺序：按 `EngineParameters.Runner.longTermKeys`，先恶化后好转。
    public static let reportOrder: [LongTermCategory] = EngineParameters.Runner.longTermKeys.flatMap { key in
        [LongTermCategory(key: key, isImprovement: false), LongTermCategory(key: key, isImprovement: true)]
    }

    public static func < (lhs: LongTermCategory, rhs: LongTermCategory) -> Bool {
        (reportOrder.firstIndex(of: lhs) ?? 0) < (reportOrder.firstIndex(of: rhs) ?? 0)
    }
}
