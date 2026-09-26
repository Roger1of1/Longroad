import AgeEngine
import Foundation
import ModelEngine
import VitalsCore

/// 每天一份的报告（计划 Task 19，裁定 R-P7-3…6）。组装顺序固定（确定性）：覆盖 → 基线深度 → haze → 置信 → 持续档 →「有点不对劲」
/// （T21 之前恒 none）→ 显示档 → 贡献因素（T20 之前为空）→ 身体年龄 → 动作行 → 打卡 → 数据说明。纯函数：同一输入两次组装逐位相同。
///
/// **唯一来源的不变式**：显示档为 nil ⇔ haze 为全。持续档（`StatusItem.tier`，与 `AgeService` 的状态项同一个函数）为 nil 的三种情形
/// 都在 haze 里有一个「全」的原因，由 `hazeFacts(for:)` 从同一份输出推出：
/// - 未打分 → `awaitingScore`（临时结算）或 `unscorable`；
/// - TRAVEL（`AgeParameters.Status.unavailableLabels`）→ `travelNotAssessed`；
/// - 带位置 `.unavailable` → 7 日均值缺失（`weekWindowThin`），或有均值却没有带（`bandNotEstablished`）；带层未激活也是未建立。
/// 反过来 haze 为全（含睡眠记录缺失）时报告不给准备度与置信。于是场景只按报告取档、按 haze 取线稿，两边不会矛盾（R-P7-3）。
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
            row: row, mainSleep: inputs.mainSleep, recoveryScored: row.isScored, apple: inputs.apple
        )
        let facts = hazeFacts(for: inputs, coverage: coverage)
        let baseline = BaselineDepth(validHRVNights: inputs.validHRVNights, bandEstablished: facts.bandEstablished)
        let haze = HazeResolver.haze(from: facts)
        let confidence = ConfidenceAssessor.level(
            coverage: coverage, baseline: baseline, validNightsInWeek: weekNights(inputs, weekWindowEvaluable: facts.weekWindowEvaluable),
            settlementKind: inputs.settlementKind, haze: readinessHaze(haze)
        )
        let readiness = readinessSummary(inputs, haze: haze, confidence: confidence)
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
    /// 逐日带；与结算里 `AgeService` 的状态项同一个函数）。TRAVEL、未打分、带位置不可用 → nil。
    public static func sustainedTier(output: DailyEngineOutput, row: FeatureRow) -> StatusTier? {
        StatusItem.tier(output: output, isScored: row.isScored)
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

    private static func readinessSummary(_ inputs: ReportInputs, haze: Haze, confidence: ConfidenceLevel?) -> ReadinessSummary? {
        guard !haze.isFull, let sustained = sustainedTier(output: inputs.output, row: inputs.row) else { return nil }
        let display = ReadinessPolicy.displayTier(sustained: sustained, confidence: confidence, offSignal: inputs.offSignal.grade)
        // T20：有解释输入时给带位置、带、贡献因素与档位变化；没有时照 T19。
        let explanation = inputs.readiness.map { readiness in
            (ranked: ContributorRanker.rank(displayTier: display.tier, inputs: readiness), readiness: readiness)
        }
        return ReadinessSummary(
            displayTier: display.tier,
            sustainedTier: sustained,
            rawTier: rawTier(output: inputs.output, row: inputs.row) ?? sustained,
            displayAdjustment: display.adjustment,
            bandPosition: explanation.flatMap {
                ContributorRanker.bandPosition(rolling7: inputs.output.swcRolling7Mean, band: $0.readiness.hrvBand)
            },
            rolling7LnRMSSD: inputs.output.swcRolling7Mean,
            band: explanation?.readiness.hrvBand,
            contributors: explanation?.ranked.contributors ?? [],
            driver: explanation?.ranked.driver ?? .noClearDriver,
            tierChange: explanation.flatMap { ContributorRanker.tierChange(today: display.tier, previous: $0.readiness.previousDisplayTiers) }
        )
    }
}
