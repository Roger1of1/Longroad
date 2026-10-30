import AgeEngine
import Foundation
import ModelEngine
import VitalsCore

/// 每天一份的报告（计划 Task 19，裁定 R-P7-3…6）。组装顺序固定（确定性）：覆盖 → 基线深度 → haze → 置信 → 持续档 →「有点不对劲」
/// → 显示档 → 贡献因素（没给 `readiness` 时为空）→ 身体年龄 → 动作行 → 打卡 → 数据说明。纯函数：同一输入两次组装逐位相同。
///
/// **唯一来源的不变式**：显示档为 nil ⇔ haze 为全。持续档（`StatusItem.tier`，与 `AgeService` 的状态项同一个函数）为 nil 的三种情形
/// 都在 haze 里有一个「全」的原因，由 `hazeFacts(for:)` 从同一份输出推出：
/// - 未打分 → `awaitingScore`（临时结算）或 `unscorable`；
/// - TRAVEL（`AgeParameters.Status.unavailableLabels`）→ `travelNotAssessed`；
/// - 带位置 `.unavailable` → 7 日均值缺失（`weekWindowThin`），或有均值却没有带（`bandNotEstablished`）；带层未激活也是未建立。
/// 反过来 haze 为全（含睡眠记录缺失）时报告不给准备度与置信。于是场景只按报告取档、按 haze 取线稿，两边不会矛盾（R-P7-3）。
///
/// One exception to the third case (Insights 1.3.0, Roger's decision of 29 October 2026): when the band reason is the only full
/// reason and the acute layer is yellow or confirmed red, or "something's off" is likely, the slope is assessed after all
/// (`bandUnavailableTier`): the haze gives up the band reason, the readiness shows Recover and carries that reason in
/// `ReadinessSummary.bandUnavailable`, and the confidence is low. The invariant holds as stated (display tier nil ⇔ haze
/// full ⇔ confidence nil); only "sustained tier nil ⇒ haze full" gains this exception. Display only: `StatusItem` (the
/// settlement's age status item and its fallback tier) and the engines are unchanged, and nothing here pushes; what reads the
/// display tier (the settlement's `statusTier` column, the scene, the focus rhythm) follows it, as on every other night.
///
/// 置信按 `readinessHaze`（裁定 R-P7-E4）：只关小人的部分 haze 不压低准备度的置信。
///
/// 准备度的带位置、带、贡献因素、档位变化（T20，`ContributorRanker`）只在 `ReportInputs.readiness` 给了时有；没给时照 T19
///（`bandPosition` / `band` / `tierChange` 为 nil、`contributors` 为空，`driver` 取 `.noClearDriver`，裁定 R-P7-E1）。
public enum DailyReportBuilder {

    public static func build(_ inputs: ReportInputs) -> DailyReport {
        let row = inputs.row
        let output = inputs.output
        let coverage = NightCoverageAssessor.assess(
            row: row, mainSleep: inputs.mainSleep, recoveryScored: row.isScored, apple: inputs.apple, hrvSampleCount: inputs.hrvSampleCount
        )
        let facts = hazeFacts(for: inputs, coverage: coverage)
        let baseline = BaselineDepth(validHRVNights: inputs.validHRVNights, bandEstablished: facts.bandEstablished)
        let resolved = HazeResolver.haze(from: facts)
        let bandless = bandUnavailableOverride(inputs, haze: resolved)
        let haze = bandless.map { assessedHaze(resolved, without: $0.reason) } ?? resolved
        let confidence: ConfidenceLevel?
        if bandless != nil {
            // No band behind the reading: the thinnest level, which still leaves Recover where it is (R-P7-6).
            confidence = .low
        } else {
            confidence = ConfidenceAssessor.level(
                coverage: coverage, baseline: baseline,
                validNightsInWeek: weekNights(inputs, weekWindowEvaluable: facts.weekWindowEvaluable),
                settlementKind: inputs.settlementKind, haze: readinessHaze(haze)
            )
        }
        let readiness = readinessSummary(inputs, haze: haze, confidence: confidence, bandless: bandless)
        return DailyReport(
            cycleID: output.cycleID,
            day: day(of: row),
            generatedAt: inputs.generatedAt,
            versions: inputs.versions,
            settlementKind: inputs.settlementKind,
            coverage: coverage,
            baseline: baseline,
            confidence: haze.isFull ? nil : confidence,
            haze: haze,
            readiness: readiness,
            offSignal: inputs.offSignal,
            bodyAge: inputs.bodyAge,
            action: inputs.action,
            feel: inputs.feel,
            dataNotes: inputs.dataNotes,
            revision: nil,
            wakeDay: inputs.mainSleep.map { LocalDay(date: $0.end, calendar: Calendar.deterministic(offset: $0.timezoneOffset)) }
        )
    }

    /// 持续档（引擎的持续带 + 急性，`StatusItem.tier(output:isScored:)`：阶段 7 Task 16 起读 `sustainedBand`（坡度档滞回），旧输出退回
    /// 逐日带；与结算里 `AgeService` 的状态项同一个函数）。TRAVEL、未打分、带位置不可用 → nil（带位置不可用的夜另见 `bandUnavailableTier`）。
    public static func sustainedTier(output: DailyEngineOutput, row: FeatureRow) -> StatusTier? {
        StatusItem.tier(output: output, isScored: row.isScored)
    }

    /// The tier that takes the sustained tier's place on a night whose band position alone is unavailable (Insights 1.3.0,
    /// Roger's decision of 29 October 2026). `StatusItem.tier` returns nil on such a night before it reaches its acute rule, so
    /// the picture used to show dashed Steady on exactly the nights the acute layer said yellow or red (for example a user who
    /// tags feeling unwell for five nights, so the 7-night window has fewer than 3 valid nights, or an R2 yellow in weeks 5–8
    /// before the band is set up). Spec 6.5: the acute layer fixes the lowest tier; spec 10.1: likely → Recover.
    /// - Scored, no TRAVEL-type label (`AgeParameters.Status.unavailableLabels`), band position unavailable (the one
    ///   `StatusItem.tier` reads), and the acute layer yellow or confirmed red → Recover: `StatusItem`'s acute rule, which does
    ///   not read the band.
    /// - The same night with "something's off" likely instead → Steady, a stand-in for "no sustained tier" (the tier the
    ///   picture uses when it has none, spec 10.6); the display rule then sets Recover (`ReadinessPolicy`, `possibleOffSignal`).
    /// - Otherwise nil: no tier, as before (and always nil when `sustainedTier(output:row:)` has one).
    /// The report uses it only when the band reason is the haze's only full reason (`build`).
    public static func bandUnavailableTier(output: DailyEngineOutput, row: FeatureRow, offSignal: OffSignalGrade) -> StatusTier? {
        guard row.isScored, output.labels.isDisjoint(with: AgeParameters.Status.unavailableLabels),
              (output.sustainedBand ?? output.band) == .unavailable else { return nil }
        if output.acuteIsYellow || output.cusumIsRed { return .recover }
        return offSignal == .likely ? .steady : nil
    }

    /// 逐日档（没有滞回，`StatusItem.rawTier`；审计用）。与持续档同时为 nil 或同时有值（持续带与逐日带同一天可评估）。
    public static func rawTier(output: DailyEngineOutput, row: FeatureRow) -> StatusTier? {
        StatusItem.rawTier(output: output, isScored: row.isScored)
    }

    /// haze 的中立事实（见类型注释）。`isStale` 恒为 false：过期是画面在读报告时才知道的事（`SettlementFreshness.stale`），
    /// 报告生成时它就是今天的。
    public static func hazeFacts(for inputs: ReportInputs, coverage: NightCoverage) -> HazeFacts {
        let output = inputs.output
        let weekWindowEvaluable = output.swcRolling7Mean != nil
        let bandEstablished = output.activeLayers.swcBand && !(output.band == .unavailable && weekWindowEvaluable)
        return HazeFacts(
            isProvisional: inputs.settlementKind == .provisional,
            isScored: inputs.row.isScored,
            hasSleepRecord: inputs.mainSleep != nil,
            isTravel: !output.labels.isDisjoint(with: AgeParameters.Status.unavailableLabels),
            bandEstablished: bandEstablished,
            weekWindowEvaluable: weekWindowEvaluable,
            watchWornYesterday: coverage.watchWearAdequate,
            appleDataAvailable: inputs.apple != nil,
            isAgeCalibrating: inputs.isAgeCalibrating,
            isStale: false
        )
    }

    /// 报告的当地日 = 行的夜锚点日（`FeatureRow.nightAnchorDate`，行自己时区的 `Calendar.deterministic`）。
    public static func day(of row: FeatureRow) -> LocalDay {
        let calendar = Calendar.deterministic(offset: row.timezoneOffset)
        return LocalDay(date: row.nightAnchorDate(calendar: calendar), calendar: calendar)
    }

    /// 置信看的 haze（裁定 R-P7-E4）：全的原样；部分的只留 `InsightsConstants.Confidence.readinessPartialReasons` 里的（目前没有 → 清）。
    /// `Haze.partial` 的语义是「小人线稿 / 体型锁，坡度照常」，R-P7-5 的「haze 为部分 → low」若照字面接进显示档（R-P7-6），坡度就不照常了；
    /// 两条冻结的约定在这里对齐：部分 haze 照样进报告、照样画线稿，只是不说「今天的判断数据偏少」。
    public static func readinessHaze(_ haze: Haze) -> Haze {
        guard case .partial(let reasons) = haze else { return haze }
        let relevant = reasons.filter(InsightsConstants.Confidence.readinessPartialReasons.contains)
        return relevant.isEmpty ? .clear : .partial(relevant)
    }

    // MARK: - 私有

    /// 置信用的 7 日窗夜数：引擎说 7 日均值可评估（`swcRolling7Mean != nil`，窗内有效夜 ≥ 3，前 8 周 ≥ 5）时至少取 3——
    /// 「够不够评估」以引擎为准，计数只再分出 3–4 与 ≥ 5 两档；两边口径相同时这一步是恒等（`ReportNightCounter` 的类型注释）。
    private static func weekNights(_ inputs: ReportInputs, weekWindowEvaluable: Bool) -> Int {
        weekWindowEvaluable ? max(inputs.validNightsInWeek, InsightsConstants.Confidence.minimumWeekNights) : inputs.validNightsInWeek
    }

    /// The haze reasons that only say the band position is unavailable.
    private static let bandReasons: Set<HazeReason> = [.weekWindowThin, .bandNotEstablished]

    /// The night's tier without a band (`bandUnavailableTier`) and the band reason the haze gives up; nil when the haze is not
    /// full, when a reason other than the band one leaves the slope unassessed, or when nothing acute set Recover.
    private static func bandUnavailableOverride(_ inputs: ReportInputs, haze: Haze) -> (tier: StatusTier, reason: HazeReason)? {
        guard haze.isFull,
              let tier = bandUnavailableTier(output: inputs.output, row: inputs.row, offSignal: inputs.offSignal.grade) else { return nil }
        let full = haze.reasons.filter(\.isFull)
        guard full.count == 1, let reason = full.first, bandReasons.contains(reason) else { return nil }
        return (tier, reason)
    }

    /// `haze` without `reason`, its only full reason: the partial reasons that remain (the figure's line art), or clear.
    private static func assessedHaze(_ haze: Haze, without reason: HazeReason) -> Haze {
        let rest = haze.reasons.filter { $0 != reason }
        return rest.isEmpty ? .clear : .partial(rest)
    }

    private static func readinessSummary(
        _ inputs: ReportInputs, haze: Haze, confidence: ConfidenceLevel?, bandless: (tier: StatusTier, reason: HazeReason)?
    ) -> ReadinessSummary? {
        guard !haze.isFull, let sustained = sustainedTier(output: inputs.output, row: inputs.row) ?? bandless?.tier else { return nil }
        let display = ReadinessPolicy.displayTier(sustained: sustained, confidence: confidence, offSignal: inputs.offSignal.grade)
        // T20：有解释输入时给带位置、带、贡献因素与档位变化；没有时照 T19。
        return ReadinessSummary(
            displayTier: display.tier,
            sustainedTier: sustained,
            rawTier: rawTier(output: inputs.output, row: inputs.row) ?? sustained,
            displayAdjustment: display.adjustment,
            bandPosition: nil,
            rolling7LnRMSSD: inputs.output.swcRolling7Mean,
            band: nil,
            contributors: [],
            driver: .noClearDriver,
            tierChange: nil,
            bandUnavailable: bandless?.reason
        ).explained(by: inputs.readiness)
    }
}
