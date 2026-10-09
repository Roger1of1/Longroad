import Foundation

/// 基线有多深（R-P7-4：「基线暂定」= 累计有效 HRV 夜 < 21，与临时结算分开命名）。
public struct BaselineDepth: Sendable, Equatable, Codable {
    /// 累计有效 HRV 夜（封顶 999）。
    public let validHRVNights: Int
    /// < 21（`InsightsConstants.Readiness.tentativeBelowValidNights`）。
    public let isTentative: Bool
    public let bandEstablished: Bool

    /// 由累计夜数派生暂定与封顶。
    public init(validHRVNights: Int, bandEstablished: Bool) {
        typealias R = InsightsConstants.Readiness
        self.validHRVNights = min(max(validHRVNights, 0), R.validNightsCap)
        self.isTentative = validHRVNights < R.tentativeBelowValidNights
        self.bandEstablished = bandEstablished
    }
}
