import Foundation
import VitalsCore

/// 已上屏的当日判定粘住（裁定 R-P7-3；用户需求 P0-1「已显示的当日判定固定；模型版本变化时重算历史并标注」）。纯函数。
///
/// - `previous`：同一周期之前的报告，按「最后一条为准」的顺序（`DailyReportLog.reports(in:)`：生成时刻，同一时刻补齐的在核心之后）。
/// - `shown`：这个周期第一次画出档位时记下的那份（`ReportShown`：画的是哪一份——`reportGeneratedAt`——与哪一档；nil = 从没上过屏）。
///
/// 上过屏的那一份（锚点）= `previous` 里生成时刻与记号的 `reportGeneratedAt` 相同（容差 1 ms）、有准备度的最后一份——按记号认，
/// 不按时刻先后猜（风险名单审查第 5 条）。万一对不上（那份报告不在了），锚点取生成不晚于它、有准备度的最后一份；再没有就按记号的档。规则：
/// 1. 没上过屏 → 取新报告（临时结算的虚线占位、没画过的报告都在这里）；引擎升版（新报告与最后一份的版本不同）时带 `engineUpgraded` 修订。
/// 2. 上过屏、新算的显示档与上屏的相同、引擎版本与上屏那份相同 → 取新报告，不记修订。
/// 3. 否则**粘住**：显示档（与说明它的 `displayAdjustment`）保持上屏的，新算的档记进 `revision`（原档、新档、原因、时刻）；其余字段
///   （覆盖、基线、haze、置信、持续档、打卡……）取新的。新报告若已没有档（haze 变全），准备度、haze、置信三样都保持上屏的——
///   否则坡面会变成虚线，那也是改了已显示的判定。
/// 4. 引擎升版 = 新报告与**上屏那份**（没上过屏时与最后一份）的 ModelEngine / AgeEngine / Insights 版本不同：升版之后同一周期再结算，
///    对照的仍是上屏那份，修订原因保持 `engineUpgraded`（风险名单审查第 6 条）。
///
/// 其余原因（上一份 = `previous` 的最后一份）：新报告是修正结算（`SettlementKind.corrected`，WHOOP 事后重算）→ `whoopRescored`；
/// 「身体不适」标签的有无与上一份不同 → `userTagged`；其余（回填后重结算、迟到的数据）→ `inputsLate`。
public enum ReportStickiness {

    /// 生成时刻相同的容差（秒）：生成时刻经 `CanonicalJSON` 的「1970 起的秒」往返会差最后一位（风险名单审查第 1 条）。
    public static let generatedAtTolerance: TimeInterval = 0.001

    public static func resolve(new: DailyReport, previous: [DailyReport], shown: ReportShown?) -> DailyReport {
        let last = previous.last
        let anchor = shown.flatMap { Self.anchor(for: $0, in: previous) }
        let reference = anchor ?? last
        let upgraded = reference.map { versionsDiffer($0.versions, new.versions) } ?? false
        guard let shown else {
            guard upgraded else { return new }
            return new.revised(
                readiness: new.readiness, haze: new.haze, confidence: new.confidence,
                revision: ReportRevision(
                    shownTier: nil, recomputedTier: new.readiness?.displayTier, reason: .engineUpgraded, at: new.generatedAt
                )
            )
        }
        let shownTier = anchor?.readiness?.displayTier ?? shown.displayTier
        let recomputed = new.readiness?.displayTier
        if recomputed == shownTier, !upgraded { return new }
        let revision = ReportRevision(
            shownTier: shownTier, recomputedTier: recomputed, reason: reason(new: new, last: last, upgraded: upgraded), at: new.generatedAt
        )
        guard let fresh = new.readiness else {
            if let anchor, let readiness = anchor.readiness {
                return new.revised(readiness: readiness, haze: anchor.haze, confidence: anchor.confidence, revision: revision)
            }
            // 上屏那份不在了、新算的也没有档：按记号的档出一份最小的准备度，haze 取清（画面照记号画档，不画虚线），置信 low
            //（「置信 nil ⇔ haze 全」照旧成立；此刻的数据确实撑不起这一档）。
            let minimal = ReadinessSummary(
                displayTier: shownTier, sustainedTier: shownTier, rawTier: shownTier, displayAdjustment: nil, bandPosition: nil,
                rolling7LnRMSSD: nil, band: nil, contributors: [], driver: .noClearDriver, tierChange: nil
            )
            return new.revised(readiness: minimal, haze: .clear, confidence: .low, revision: revision)
        }
        let sticky = ReadinessSummary(
            displayTier: shownTier, sustainedTier: fresh.sustainedTier, rawTier: fresh.rawTier,
            displayAdjustment: anchor?.readiness?.displayAdjustment, bandPosition: fresh.bandPosition,
            rolling7LnRMSSD: fresh.rolling7LnRMSSD, band: fresh.band, contributors: fresh.contributors, driver: fresh.driver,
            tierChange: fresh.tierChange, bandUnavailable: fresh.bandUnavailable
        )
        return new.revised(readiness: sticky, haze: new.haze, confidence: new.confidence, revision: revision)
    }

    /// 上屏的那一份（类型注释）。
    public static func anchor(for shown: ReportShown, in previous: [DailyReport]) -> DailyReport? {
        let target = shown.reportGeneratedAt.timeIntervalSince1970
        if let exact = previous.last(where: {
            $0.readiness != nil && abs($0.generatedAt.timeIntervalSince1970 - target) <= generatedAtTolerance
        }) {
            return exact
        }
        return previous.last { $0.readiness != nil && $0.generatedAt.timeIntervalSince1970 <= target + generatedAtTolerance }
    }

    /// 决定报告数值的三个版本（动作、场景的版本不进报告的核心）。
    public static func versionsDiffer(_ lhs: EngineVersions, _ rhs: EngineVersions) -> Bool {
        lhs.model != rhs.model || lhs.age != rhs.age || lhs.insights != rhs.insights
    }

    private static func reason(new: DailyReport, last: DailyReport?, upgraded: Bool) -> RevisionReason {
        if upgraded { return .engineUpgraded }
        if new.settlementKind == .corrected { return .whoopRescored }
        if let last, last.offSignal.userMarkedUnwell != new.offSignal.userMarkedUnwell { return .userTagged }
        return .inputsLate
    }
}
