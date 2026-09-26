import Foundation

/// `SWCBand.step` 一天的输出。纯值,不持久化。
public struct SWCStep: Sendable, Equatable {
    /// 7 日均值相对带的位置(逐日,没有滞回)。
    public let position: BandPosition
    /// 持续带位置(阶段 7 Task 16,裁定 R-P7-26):`position` 可评估的日子是 `SWCState.sustained` 推进后的位置,
    /// 否则 `.unavailable`(不可评估日状态不动)。
    public let sustainedPosition: BandPosition
    /// 7 日窗有效 ln rMSSD 均值;有效夜不足时 nil。带未建立时仍可非 nil(只是没有带可比)。
    public let rolling7Mean: Double?
    /// Kiviniemi 2007 日级触发:单夜 < 10 日均值 − 1 SD,或连续 2 天下降。与带是否建立无关。
    public let kiviniemiDailyTrigger: Bool

    public init(position: BandPosition, sustainedPosition: BandPosition? = nil, rolling7Mean: Double?, kiviniemiDailyTrigger: Bool) {
        self.position = position
        self.sustainedPosition = sustainedPosition ?? position
        self.rolling7Mean = rolling7Mean
        self.kiviniemiDailyTrigger = kiviniemiDailyTrigger
    }
}
