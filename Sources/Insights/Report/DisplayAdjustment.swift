import Foundation

/// 显示档为什么不等于持续档（R-P7-6：两道只朝 Steady 收的规则）。
public enum DisplayAdjustment: String, Sendable, Codable, CaseIterable {
    /// 置信 low → 向 Steady 收一档。
    case lowConfidence
    /// 「有点不对劲」= possible → 上限 Steady。
    case possibleOffSignal
}
