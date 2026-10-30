import Foundation

/// 置信三档（裁定 R-P7-5，逐字实现）：
/// - 没有档（nil）：haze 为全；或带未建立；或 7 日窗有效 HRV 夜 < 3（这两种 haze 也是全，这里再挡一次）。
/// - low：基线暂定（累计有效 HRV 夜 < 21），或 haze 为部分。
/// - medium：7 日窗 3–4 夜，或昨夜 HRV 质量不是「好」（慢波 < 30 分、校准夜；昨夜没有 HRV 也不够「好」），或结算为临时。
/// - high：其余——7 日窗 ≥ 5 夜、昨夜 HRV 好、累计 ≥ 21、结算不是临时。
/// 依据：Plews 2014「一周至少 3 天、理想 5 天」；规格 5.5 的 ≥ 3 夜门。纯函数。
/// A night that shows Recover without a band (Insights 1.3.0) does not come here: `DailyReportBuilder` gives it low.
public enum ConfidenceAssessor {

    public static func level(
        coverage: NightCoverage, baseline: BaselineDepth, validNightsInWeek: Int, settlementKind: SettlementKind, haze: Haze
    ) -> ConfidenceLevel? {
        typealias C = InsightsConstants.Confidence
        guard !haze.isFull, baseline.bandEstablished, validNightsInWeek >= C.minimumWeekNights else { return nil }
        if baseline.isTentative || haze.isPartial { return .low }
        if validNightsInWeek < C.highWeekNights || coverage.hrvQuality != .good || settlementKind == .provisional {
            return .medium
        }
        return .high
    }
}
