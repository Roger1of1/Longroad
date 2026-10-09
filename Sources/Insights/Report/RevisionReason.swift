import Foundation

/// 为什么改了已显示的当日判定（R-P7-3：同一周期正式结算后首次显示的档位粘住，之后只追加修订）。
public enum RevisionReason: String, Sendable, Codable, CaseIterable {
    case whoopRescored
    case engineUpgraded
    case inputsLate
    case userTagged
}
