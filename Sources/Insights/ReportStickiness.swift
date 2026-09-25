import Foundation
import VitalsCore

/// 已上屏的当日判定粘住（裁定 R-P7-3；用户需求 P0-1「已显示的当日判定固定；模型版本变化时重算历史并标注」）。纯函数。
///
/// - `previous`：同一周期之前的报告，按落事件的先后（`dailyReport` 事件按记录时刻升序）。
/// - `shownAt`：这个周期第一次**画出档位**的时刻（`ReportShown`，场景快照按报告画了坡度档、不是虚线占位；nil = 从没上过屏）。
///
/// 上过屏的那一份（锚点）= `previous` 里最后一份生成不晚于 `shownAt`、有准备度的报告——画面读的是当时最新的一份。规则：
/// 1. 没上过屏（没有锚点）→ 直接取新报告（临时结算的虚线占位、没画过的报告都在这里）。
/// 2. 上过屏、新算的显示档与上屏的相同、引擎版本没变 → 取新报告，不记修订。
/// 3. 否则**粘住**：显示档（与说明它的 `displayAdjustment`）保持上屏的，新算的档记进 `revision`（原档、新档、原因、时刻）；其余字段
///   （覆盖、基线、haze、置信、持续档、打卡……）取新的。新报告若已没有档（haze 变全），准备度、haze、置信三样都保持上屏的——
///   否则坡面会变成虚线，那也是改了已显示的判定。
/// 4. 引擎升版（新报告与上一份的 ModelEngine / AgeEngine / Insights 版本不同）：无论上没上过屏、档变没变，都带修订
///   `engineUpgraded`（「重算历史并标注」）；上过屏的显示档照样粘住。
///
/// 原因的推断（上一份 = `previous` 的最后一份）：版本变了 → `engineUpgraded`；新报告是修正结算（`SettlementKind.corrected`，WHOOP 事后
/// 重算）→ `whoopRescored`；「身体不适」标签的有无与上一份不同 → `userTagged`；其余（回填后重结算、迟到的数据）→ `inputsLate`。
public enum ReportStickiness {

    public static func resolve(new: DailyReport, previous: [DailyReport], shownAt: Date?) -> DailyReport {
        let last = previous.last
        let upgraded = last.map { versionsDiffer($0.versions, new.versions) } ?? false
        let anchor = shownAt.flatMap { shown in previous.last { $0.generatedAt <= shown && $0.readiness != nil } }
        guard let anchor, let shownReadiness = anchor.readiness else {
            guard upgraded else { return new }
            return new.revised(
                readiness: new.readiness, haze: new.haze, confidence: new.confidence,
                revision: ReportRevision(
                    shownTier: nil, recomputedTier: new.readiness?.displayTier, reason: .engineUpgraded, at: new.generatedAt
                )
            )
        }
        let recomputed = new.readiness?.displayTier
        if recomputed == shownReadiness.displayTier, !upgraded { return new }
        let revision = ReportRevision(
            shownTier: shownReadiness.displayTier, recomputedTier: recomputed,
            reason: reason(new: new, last: last, upgraded: upgraded), at: new.generatedAt
        )
        guard let fresh = new.readiness else {
            return new.revised(readiness: shownReadiness, haze: anchor.haze, confidence: anchor.confidence, revision: revision)
        }
        let sticky = ReadinessSummary(
            displayTier: shownReadiness.displayTier, sustainedTier: fresh.sustainedTier, rawTier: fresh.rawTier,
            displayAdjustment: shownReadiness.displayAdjustment, bandPosition: fresh.bandPosition, rolling7LnRMSSD: fresh.rolling7LnRMSSD,
            band: fresh.band, contributors: fresh.contributors, driver: fresh.driver, tierChange: fresh.tierChange
        )
        return new.revised(readiness: sticky, haze: new.haze, confidence: new.confidence, revision: revision)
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
