import Foundation

/// 一个单元的合格判定（规格 9.2 的 I_k）：`eligible` ⇔ `reasons` 为空；原因词表与顺序见 `UnitEligibility.Reason`。
public struct EligibilityVerdict: Sendable, Equatable, Codable {
    public let eligible: Bool
    public let reasons: [String]

    public init(eligible: Bool, reasons: [String]) {
        self.eligible = eligible
        self.reasons = reasons
    }
}
