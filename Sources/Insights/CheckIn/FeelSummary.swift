import Foundation

/// 当天最近一次打卡与一致性（B4；T22）。
public struct FeelSummary: Sendable, Equatable, Codable {
    public let latest: FeelCheckIn
    public let agreement: FeelAgreement

    public init(latest: FeelCheckIn, agreement: FeelAgreement) {
        self.latest = latest
        self.agreement = agreement
    }
}
