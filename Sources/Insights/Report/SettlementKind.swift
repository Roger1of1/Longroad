import Foundation

/// 结算种类（R-P7-4：与「基线暂定」分开命名）。provisional = 14:00 超时的临时结算（WHOOP 还没打分）；corrected = 修正后的重算。
public enum SettlementKind: String, Sendable, Codable, CaseIterable {
    case final
    case provisional
    case corrected
}
