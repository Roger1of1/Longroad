import Foundation

/// 一份感觉打卡的一致率报告（裁定 R-P7-40「≥ 60 条后每 4 周出一致率，只记录与报告，不自动改阈值」）：AppCore 的 `FeelAgreementJob`
/// 每 `InsightsConstants.CheckIn.agreementReportingWeeks` 周落一份（事件种类 `eventKind`，detail = 这一份的 `CanonicalJSON`），详情层
///（`InsightsPort.feelAgreement`）与 lr-inspect（第 12 节）读。放在 Insights：lr-inspect 不依赖 AppCore。
public struct FeelAgreementReport: Sendable, Equatable, Codable {
    /// 事件种类。
    public static let eventKind = "feelAgreement"

    /// 算它的那一周（`WeekIndex`）。
    public let weekIndex: Int
    /// 当时库里累计的打卡条数（全部时段）。
    public let totalCheckIns: Int
    /// 滚动一致率（可比的早上打卡、最近 60 条）。
    public let stats: FeelAgreementStats

    public init(weekIndex: Int, totalCheckIns: Int, stats: FeelAgreementStats) {
        self.weekIndex = weekIndex
        self.totalCheckIns = totalCheckIns
        self.stats = stats
    }

    /// 校准清单第 57 条的门（只提示交 owner 裁是否按人收窄 / 放宽 SWC 带、先在实验室模拟，**不改任何阈值**）：累计 ≥ 60 条，且某一方向的
    /// 分歧（感觉比显示好 / 差）> 40%、它的 Wilson 95% 下界 > 30%。给出过门的那个方向（两个都过取比例大的）；没过为 nil。
    public var directionalDisagreement: FeelAgreement? {
        typealias C = InsightsConstants.CheckIn
        guard totalCheckIns >= C.agreementReportingMinimum, stats.count > 0 else { return nil }
        let directions: [(direction: FeelAgreement, rate: Double)] = [
            (.feelsBetterThanData, stats.betterRate), (.feelsWorseThanData, stats.worseRate),
        ]
        return directions
            .filter { $0.rate > C.directionalDisagreementRate && directionInterval95($0.rate).lowerBound > C.directionalDisagreementLowerBound }
            .max { $0.rate < $1.rate }?
            .direction
    }

    /// 某一方向分歧比例的 Wilson 95% 区间（比例是 k / n，按 n 还原 k）。
    public func directionInterval95(_ rate: Double) -> ClosedRange<Double> {
        let successes = Int((rate * Double(stats.count)).rounded())
        return FeelAgreementStats.wilson(successes: successes, trials: stats.count)
    }
}
