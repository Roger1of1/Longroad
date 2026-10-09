import Foundation
import ModelEngine
import VitalsCore

/// 阶段 7 Task 16 的 Z 表（坡度档稳定性：滞回网格、滞后代价、C5 联合解读变体；裁定 R-P7-26、R-P7-27、R-P7-H3…H5）。
/// 只在阶段 7 人群的结果里出现。计划第 6.1 节 Z 表的最后一项「显示档规则（R-P7-6）改变的天数占比」归 T19（车道 E）加。
extension ReplayReport {

    static func tierPolicies(_ results: ReplayResults) -> String {
        let variants = results.tierPolicyVariants
        guard !variants.isEmpty else { return "" }
        let preregistration = TierPolicyPreregistration(results: results)
        return tierPolicyGrid(results, preregistration: preregistration)
            + tierPolicyLag(results)
            + tierPolicyJoint(results)
    }

    // MARK: - Z.1 网格

    static func tierPolicyGrid(_ results: ReplayResults, preregistration: TierPolicyPreregistration) -> String {
        let production = SustainedBandSettings.production
        let rows = preregistration.rows.map { row -> [String] in
            let null = results.tierPolicyNull(.hysteresis(row.settings))
            let segments = null.segmentLengths.sorted().map(Double.init)
            let care = null.careSegmentLengths.sorted().map(Double.init)
            var marks: [String] = []
            if row.settings == .noHysteresis { marks.append("现行") }
            if row.settings == preregistration.selected { marks.append("**选中**") }
            if row.settings == production { marks.append("生产") }
            return [
                row.settings.description + (marks.isEmpty ? "" : "（" + marks.joined(separator: "、") + "）"),
                fixed(row.flipsPerYear, 2),
                "\(fixed(quantile(segments, 0.5), 0)) / \(fixed(quantile(segments, 0.9), 0))",
                "\(fixed(quantile(care, 0.5), 0)) / \(fixed(quantile(care, 0.9), 0)) / \(fixed(care.last, 0))",
                "\(null.careToGoSeen)", "\(null.careToGo)",
                percent1(null.share(.care)), percent1(null.share(.go)),
                row.rampCareDifference.map { fixed(100 * $0, 1) } ?? "—",
                delayText(row.entryDelayMedian),
                [row.meetsRampShare, row.meetsDelay, row.meetsCareToGo].map { $0 ? "✓" : "✗" }.joined(separator: " "),
            ]
        }
        let selected = preregistration.selected.map(\.description) ?? "—"
        let confirmation = preregistration.confirms(production) ? "是" : "**否**"
        return "### Z. 坡度档稳定性：滞回网格（预注册于计划 T16，未改动；生产口径空跑 + 缓慢 HRV 下降）\n\n"
            + table(
                [
                    "m, n", "翻档 / 激活人年", "段长：中位 / P90（天）", "Care 段：中位 / P90 / 最长（天）", "看到的 Care→Go（次）",
                    "相邻 Care→Go（次）", "空跑 Care", "空跑 Go", "−0.12 爬坡 Care − 空跑（百分点）", "−0.12 首次进入 Care 延迟中位（夜）",
                    "(i) (ii) (iii)",
                ],
                rows
            )
            + "\n- 本种子上的预注册选取：\(selected)；生产设定 \(production)（`EngineParameters.SustainedBand`）在本种子上对现行满足 (i)–(iii) "
            + "且翻档更少（(0, 1) 自身算满足）：\(confirmation)。\n"
            + "- 翻档 = SWC 带层激活的天里，档位与上一个有档日不同（跳过缺档日；四档都算，急性 Recover 的进出各变体相同）；段 = 相同档位的最长连续"
            + "（跳过缺档日，长度 = 有档日数；首尾截断的段照算）；看到的 Care→Go = 上一个有档日 Care、当天 Go；相邻 Care→Go = 前一个 SWC 激活日 Care、"
            + "当天 Go（P 表口径，缺档日隔开的不算）。激活人年 = SWC 激活天 ÷ 365.25（裁定 R-P7-H3）。\n"
            + "- (i) −0.12 × 8 周爬坡期（开始后第 0–55 夜）Care 占比 − 成对空跑同窗 Care 占比 ≥ 现行 − 1 个百分点；(ii) 爬坡期首次进入 Care 的延迟中位"
            + " ≤ 现行 + 3 夜（窗内没进 Care 按 +∞）；(iii) 看到的 Care→Go ≤ 现行。目标：翻档 / 激活人年最少；相差 < 0.05 视为并列，取离 (0, 1) 步数最少、"
            + "再 n 小、再 m 小的（裁定 R-P7-H4）。持续带按生产同一个纯函数（`SustainedBandState.advance`）在引擎轨迹上离线重算，生产那一点与引擎逐夜相同。"
            + "实验室没有「真值档位」可对（注入只给出一段真实变化），所以不报与真值的一致率；(i) 就是它的代用量。\n\n"
    }

    static func delayText(_ value: Double?) -> String {
        guard let value else { return "—" }
        return value == .infinity ? "> 55（过半没进）" : fixed(value, 1)
    }

    // MARK: - Z.2 滞后代价

    static func tierPolicyLag(_ results: ReplayResults) -> String {
        let production = TierPolicyVariant.production
        let current = TierPolicyVariant.current
        var rows: [[String]] = []
        for kind in TierRampOutcome.kinds {
            let now = results.tierPolicyRamps(current, kind: kind)
            let adopted = results.tierPolicyRamps(production, kind: kind)
            guard !now.isEmpty, now.count == adopted.count else { continue }
            let share = { (ramps: [TierRampOutcome], null: Bool) in
                ramps.map { null ? $0.nullRamp : $0.ramp }.reduce(TierRampOutcome.Share(), +).fraction
            }
            let paired = zip(now, adopted).compactMap { pair -> Double? in
                guard let a = pair.0.entryDelay, let b = pair.1.entryDelay else { return nil }
                return Double(b - a)
            }.sorted()
            let never = { (ramps: [TierRampOutcome]) in ramps.filter { $0.entryDelay == nil }.count }
            let target = TierRampOutcome.target(of: kind) == .go ? "Go" : "Care"
            rows.append([
                kind.title, target,
                "\(percent1(share(now, false))) → \(percent1(share(adopted, false)))（空跑 \(percent1(share(now, true))) → \(percent1(share(adopted, true)))）",
                "\(delayText(TierPolicyPreregistration.censoredMedian(now.map(\.entryDelay)))) → "
                    + delayText(TierPolicyPreregistration.censoredMedian(adopted.map(\.entryDelay))),
                "\(fixed(quantile(paired, 0.5), 1)) / \(fixed(DeterministicStats.mean(paired), 2)) / \(fixed(quantile(paired, 0.9), 1))（\(paired.count) 次）",
                "\(never(now)) → \(never(adopted))（共 \(now.count)）",
            ])
        }
        guard !rows.isEmpty else { return "" }
        return "### Z.2 滞后代价：现行 (0, 1) → 生产 \(SustainedBandSettings.production)（爬坡 8 周，开始后第 0–55 夜）\n\n"
            + table(
                [
                    "注入", "目标档", "爬坡期目标档占比：现行 → 生产（成对空跑）", "首次进入目标档的延迟中位（夜）：现行 → 生产",
                    "逐个注入的延迟差（生产 − 现行）：中位 / 均值 / P90（夜）", "窗内没进目标档：现行 → 生产",
                ],
                rows
            )
            + "\n延迟差只数两边都进了目标档的注入。急性黄 / 确认红的 Recover 不经滞回：两边逐夜相同，滞后为 0。\n\n"
    }

    // MARK: - Z.3 C5 联合解读

    static func tierPolicyJoint(_ results: ReplayResults) -> String {
        let base = results.tierPolicy(.production)
        guard base.null.swcDays > 0 else { return "" }
        let baseRamp = rhrRampDifference(results, .production)
        var rows: [[String]] = []
        var j2Line = ""
        for variant in [TierPolicyVariant.jointTraining, .jointRestingHeartRate] {
            let outcome = results.tierPolicy(variant)
            guard outcome.null.swcDays > 0 else { continue }
            let null = outcome.null
            let years = Double(null.swcDays) / 365.25
            let careIncrease: Double? = null.share(.care).flatMap { value in base.null.share(.care).map { value - $0 } }
            let ramp = rhrRampDifference(results, variant)
            rows.append([
                variant.description,
                "\(percent1(null.share(.go))) / \(percent1(null.share(.steady))) / \(percent1(null.share(.care)))",
                percent1(share(outcome.changedFromProductionDays, of: null.swcDays)),
                fixed(Double(null.flips) / years, 2),
                ramp.map { "\(percent1($0.injected)) / \(percent1($0.null)) / \(fixed(100 * ($0.injected - $0.null), 1))" } ?? "—",
                careIncrease.map { fixed(100 * $0, 1) } ?? "—",
            ])
            if variant == .jointRestingHeartRate {
                let rampOK = ramp.map { $0.injected - $0.null >= 0.05 } ?? false
                let nullOK = careIncrease.map { $0 <= 0.02 } ?? false
                j2Line = "- J2 的「可提请采纳」条件（计划 T16）：缓慢 RHR 上升爬坡期 Care 占比比成对空跑多 ≥ 5 个百分点——"
                    + (rampOK ? "满足" : "不满足") + "；空跑 Care 占比比底座增加 ≤ 2 个百分点——" + (nullOK ? "满足" : "不满足")
                    + "。无论满足与否都不在本任务合入（改一眼画面的语义，收口闸提请 Roger 裁）；满足还要留出种子确认。\n"
            }
        }
        guard !rows.isEmpty else { return "" }
        let baseLine = baseRamp.map {
            "底座（生产持续档）的缓慢 RHR 上升爬坡期 Care 占比 \(percent1($0.injected))、成对空跑 \(percent1($0.null))。"
        } ?? ""
        return "### Z.3 C5 联合解读变体（只报告，默认不改档；裁定 R-P7-27）\n\n"
            + table(
                [
                    "变体（底座 = 生产持续档）", "空跑 Go / Steady / Care", "改动的天占 SWC 激活日", "翻档 / 激活人年",
                    "缓慢 RHR 上升爬坡：Care / 成对空跑 / 差（百分点）", "空跑 Care 比底座增加（百分点）",
                ],
                rows
            )
            + "\n" + j2Line
            + "- \(baseLine)睡眠 RHR 的范围 = 最近 28 行（不含当夜）合格夜的中位 ± max(0.5 × SD, 1 bpm)，≥ 14 个值（`RollingPersonalRange`，裁定 R-P7-H5）；"
            + "J1 = 近 7 天 ≥ 3 个 TRAINING 夜、持续带在带上、当夜睡眠 RHR 低于范围 → Go 改 Steady；J2 = 持续带在带内、当夜与前两行睡眠 RHR 都高于各自的范围"
            + " → Steady 改 Care。J1 只报告：实验室没有「过度训练」的真值。\n\n"
    }

    static func rhrRampDifference(_ results: ReplayResults, _ variant: TierPolicyVariant) -> (injected: Double, null: Double)? {
        let ramps = results.tierPolicyRamps(variant, kind: .restingHeartRateRise)
        guard let injected = ramps.map(\.ramp).reduce(TierRampOutcome.Share(), +).fraction,
              let null = ramps.map(\.nullRamp).reduce(TierRampOutcome.Share(), +).fraction else { return nil }
        return (injected, null)
    }
}
