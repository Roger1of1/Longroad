import Foundation

/// 四要素之三「最可能的原因」（规格 7.4：协变量或常见外因）。
public enum CauseHint: Sendable, Equatable, Codable {
    /// 当夜的上下文标签（`ContextLabel.rawValue`，如 `"TRAINING"`）：急性通知按 CLOCK_SHIFT > TRAINING > LATE > WEEKEND 取第一个。
    case label(String)
    /// 同窗方向相符的行为发现（`FeatureKey.rawValue`，如 `"steps"`）：长期 / 行为发现的协变量。
    case covariate(String)
    /// 没有可指名的标签：列常见良性原因（饮酒、睡得少、旅行、大强度训练、疫苗、月经周期、卧室过热；规格 7.1「文案」）。
    case commonExternal
}
