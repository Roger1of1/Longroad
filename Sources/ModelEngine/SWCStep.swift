import Foundation

/// `SWCBand.step` 一天的输出。纯值,不持久化。
public struct SWCStep: Sendable, Equatable {
    /// 7 日均值相对带的位置。
    public let position: BandPosition
    /// 7 日窗有效 ln rMSSD 均值;有效夜不足时 nil。带未建立时仍可非 nil(只是没有带可比)。
    public let rolling7Mean: Double?
    /// Kiviniemi 2007 日级触发:单夜 < 10 日均值 − 1 SD,或连续 2 天下降。与带是否建立无关。
    public let kiviniemiDailyTrigger: Bool

    public init(position: BandPosition, rolling7Mean: Double?, kiviniemiDailyTrigger: Bool) {
        self.position = position
        self.rolling7Mean = rolling7Mean
        self.kiviniemiDailyTrigger = kiviniemiDailyTrigger
    }
}
