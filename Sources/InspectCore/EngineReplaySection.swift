import AgeEngine
import Foundation
import Ingestion
import ModelEngine
import SceneEngine
import Storage
import VitalsCore

/// 第 3 节「引擎全量重放」：库里全部行跑一遍 `EngineRunner.replay`（生产校准预算），逐日列坡度档、急性判定、CUSUM 统计量、
/// SWC 位置与降级计数，汇总红 / 黄次数并与规格 7.1「ARL0 = 120 天 ≈ 每年约三次无意义红色」对照。
///
/// 坡度档与结算同一条链：`StatusItem.tier(output:isScored:)`（`AgeEngine` 3.6.0 起读引擎的持续带，坡度档滞回）→ `SlopeTier(tier:)`
///（`SceneEngine`）；四档缺失（TRAVEL、未打分、带未建立）时坡度取 Steady 的平地，表里标「缺档」。「库存档」是库里这个周期结算行的 `statusTier`——
/// 缺档日结算沿用上次的值，对不上不一定是错。阶段 7 Task 16：逐日表加「持续带」列，摘要加翻档次数（持续档与逐日档各一个）与最长 Care 段
///（实机第 30 项：翻档次数 / 月、最长 Care 段、体感对照）。
enum EngineReplaySection {

    /// 一天的重放摘要。
    struct Day: Sendable, Equatable {
        let index: Int
        let row: FeatureRow
        let output: DailyEngineOutput
        /// 持续档（结算写的那一个）。
        let tier: StatusTier?
        var slope: SlopeTier { SlopeTier(tier: tier) }
        /// 逐日档（没有滞回，AgeEngine 3.5.0 的档位；只作对照）。
        var rawTier: StatusTier? { StatusItem.rawTier(output: output, isScored: row.isScored) }
        var isPlaceholder: Bool { row.cycleID.rawValue.hasPrefix(FeatureRowBuilder.missingCycleIDPrefix) }
    }

    /// 红 / 黄的汇总。
    struct Summary: Sendable, Equatable {
        let days: Int
        let scoredNights: Int
        let redNights: Int
        /// 红色事件：相邻红色夜间隔 > `EngineParameters.AcuteRules.redEscalationWindowDays` 才算新事件。
        let redEvents: Int
        let yellowNights: Int
        /// 确认成立（连续两夜越阈）但次要通道门没开、没有报红的夜（ModelEngine 2.2.0；2.3.0 起 R4 热夜的皮温不算门证据；`cusumGateWithheld`）。
        let gateWithheldNights: Int
        /// 其中两个次要通道在门的回看窗里都没有 z 的夜（`cusum.secondaryGateUnassessable` 降级）：不是「证据不足」而是「无从判定」。
        let gateUnassessableNights: Int
        /// 确认层（CUSUM）激活的天数——年化的分母。
        let cusumActiveDays: Int
        /// 急性规则激活的天数。
        let acuteActiveDays: Int
        /// ln rMSSD / 睡眠 RHR 的观测进了主滤波器更新的夜，与其中协变量缺列、经高斯边缘化才进的夜（阶段 7 Task 14，
        /// 降级 `regressors.marginalized`；ModelEngine 2.11.0 在这些夜整条不入滤波）。
        let hrvUpdates: Int
        let hrvMarginalizedUpdates: Int
        let rhrUpdates: Int
        let rhrMarginalizedUpdates: Int
    }

    static func days(_ analysis: InspectAnalysis) -> [Day] {
        guard let outputs = analysis.outputs else { return [] }
        return zip(analysis.rows, outputs).enumerated().map { index, pair in
            let (row, output) = pair
            return Day(index: index, row: row, output: output, tier: StatusItem.tier(output: output, isScored: row.isScored))
        }
    }

    static func summary(_ days: [Day]) -> Summary {
        var redEvents = 0
        var lastRed: Int?
        for day in days where day.output.cusumIsRed {
            if let lastRed, day.index - lastRed <= EngineParameters.AcuteRules.redEscalationWindowDays {
                // 同一事件的升级，不算新事件
            } else {
                redEvents += 1
            }
            lastRed = day.index
        }
        return Summary(
            days: days.count,
            scoredNights: days.filter(\.row.isScored).count,
            redNights: days.filter(\.output.cusumIsRed).count,
            redEvents: redEvents,
            yellowNights: days.filter(\.output.acuteIsYellow).count,
            gateWithheldNights: days.filter(\.output.cusumGateWithheld).count,
            gateUnassessableNights: days.filter { day in
                day.output.degradations.contains { $0.key == Self.gateUnassessableKey }
            }.count,
            cusumActiveDays: days.filter(\.output.activeLayers.acuteCUSUM).count,
            acuteActiveDays: days.filter(\.output.activeLayers.acuteRules).count,
            hrvUpdates: days.filter { updated($0, .lnRMSSD) }.count,
            hrvMarginalizedUpdates: days.filter { updated($0, .lnRMSSD) && marginalized($0) }.count,
            rhrUpdates: days.filter { updated($0, .sleepRHR) }.count,
            rhrMarginalizedUpdates: days.filter { updated($0, .sleepRHR) && marginalized($0) }.count
        )
    }

    /// 当夜该特征的观测进了主滤波器的更新（有标准化创新）。
    static func updated(_ day: Day, _ key: FeatureKey) -> Bool {
        day.output.features[key]?.standardizedInnovation != nil
    }

    /// 当夜协变量缺列、做了高斯边缘化（引擎记的降级，阶段 7 Task 14）。
    static func marginalized(_ day: Day) -> Bool {
        day.output.degradations.contains { $0.key == Degradation.regressorsMarginalized.key }
    }

    /// 引擎在门「无从判定」时记的降级键（`ModelEngine.Degradation`，2.2.0）。
    static let gateUnassessableKey = "cusum.secondaryGateUnassessable"

    static func render(_ analysis: InspectAnalysis) -> String {
        var lines = ["## 3. 引擎全量重放", ""]
        guard analysis.profile != nil else {
            lines.append("跳过：\(analysis.profileNote)。")
            return lines.joined(separator: "\n")
        }
        let days = days(analysis)
        guard !days.isEmpty else {
            lines.append("库里没有周期，没有可重放的行。")
            return lines.joined(separator: "\n")
        }
        let summary = summary(days)
        lines.append(
            "`EngineRunner.replay`：\(days.count) 行（其中占位 \(days.filter(\.isPlaceholder).count)），引擎 \(ModelEngine.version)，"
                + "校准预算 \(analysis.options.calibrationSimulations) 条 AR(1) 路径"
                + (analysis.options.calibrationSimulations == EngineParameters.CUSUM.calibrationSimulations ? "（生产值）" : "（**非生产值**）")
                + "，种子来源：\(analysis.seedNote)。"
        )
        lines.append("")
        lines.append(contentsOf: summaryLines(summary, days: days))
        lines.append("")
        lines.append(tierDistribution(days).render())
        lines.append("")
        lines.append("### 逐日")
        lines.append("")
        lines.append(dayTable(days, settlements: analysis.dataset.settlements).render())
        return lines.joined(separator: "\n")
    }

    static func summaryLines(_ summary: Summary, days: [Day]) -> [String] {
        var lines: [String] = []
        lines.append("- 打分夜 \(summary.scoredNights) / \(summary.days)。")
        lines.append("- 各层首次激活：" + activationText(days))
        lines.append(
            "- 红色（确认层越阈、次夜仍越阈且过次要通道门）\(summary.redNights) 夜，合并 \(EngineParameters.AcuteRules.redEscalationWindowDays) 天内的升级后 "
                + "\(summary.redEvents) 个事件；黄色（R2 疑病候选）\(summary.yellowNights) 夜。"
        )
        lines.append(
            "- 确认成立但次要通道门没开（当夜与前 2 夜呼吸率、皮温基线 z 都 < \(InspectFormat.number(EngineParameters.CUSUM.secondaryGateZ, 0))，"
                + "R4 热夜的皮温不算；不报红、统计量不清零）\(summary.gateWithheldNights) 夜"
                + (summary.gateUnassessableNights > 0
                    ? "，其中 \(summary.gateUnassessableNights) 夜两个通道都没有 z（无从判定，看降级 `\(gateUnassessableKey)`）。"
                    : "。")
        )
        let target = 365.25 / EngineParameters.CUSUM.targetARL0Days
        if summary.cusumActiveDays >= EngineParameters.ColdStart.acuteCUSUMMinimumScoredNights {
            let perYear = Double(summary.redEvents) * 365.25 / Double(summary.cusumActiveDays)
            lines.append(
                "- 年化红色事件 = \(InspectFormat.number(perYear, 1)) 次 / 年（确认层激活 \(summary.cusumActiveDays) 天）；规格 7.1 目标 ARL0 = "
                    + "\(InspectFormat.number(EngineParameters.CUSUM.targetARL0Days, 0)) 天 ≈ 每年 \(InspectFormat.number(target, 1)) 次无意义报警"
                    + "（健康期；真实生病夜应在其上另计）。"
                    + (summary.cusumActiveDays < 365 ? "激活不足一年，年化只作量级参考（一个事件就差 \(InspectFormat.number(365.25 / Double(summary.cusumActiveDays), 1)) 次 / 年）。" : "")
                    + redRateVerdict(perYear: perYear, target: target)
            )
        } else {
            lines.append(
                "- 确认层只激活了 \(summary.cusumActiveDays) 天（< \(EngineParameters.ColdStart.acuteCUSUMMinimumScoredNights)），"
                    + "年化红色事件没有意义；规格 7.1 目标约每年 \(InspectFormat.number(target, 1)) 次。"
            )
        }
        if summary.acuteActiveDays > 0 {
            let yellowPerYear = Double(summary.yellowNights) * 365.25 / Double(summary.acuteActiveDays)
            lines.append("- 年化黄色夜 = \(InspectFormat.number(yellowPerYear, 1)) 夜 / 年（急性规则激活 \(summary.acuteActiveDays) 天）。")
        }
        lines.append(marginalizationLine(summary))
        lines.append(stabilityLine(days))
        return lines
    }

    /// 坡度档的稳定性（阶段 7 Task 16，实机第 30 项）：SWC 带层激活的天里，持续档与逐日档各自的翻档次数（跳过缺档日、与上一个有档日比，
    /// `StatusTierStability`，与回放 Z 表同一口径）、折成每 30 天，与持续档最长的 Care 段。只列次数与天数。
    static func stabilityLine(_ days: [Day]) -> String {
        let active = days.filter(\.output.activeLayers.swcBand)
        guard !active.isEmpty else { return "- 坡度档稳定性：SWC 带层还没激活。" }
        let sustained = StatusTierStability(tiers: active.map(\.tier))
        let raw = StatusTierStability(tiers: active.map(\.rawTier))
        let perMonth = { (flips: Int) in InspectFormat.number(Double(flips) * 30 / Double(active.count), 1) }
        let longestCare = sustained.segmentLengths(of: .care).max() ?? 0
        return "- 坡度档稳定性（SWC 带层激活 \(active.count) 天）：持续档翻档 \(sustained.flips) 次（每 30 天 \(perMonth(sustained.flips))），"
            + "逐日档（无滞回）\(raw.flips) 次（每 30 天 \(perMonth(raw.flips))）；持续档最长 Care 段 \(longestCare) 天、看到的 Care→Go "
            + "\(sustained.careToGo) 次（跳过缺档日，与回放 Z 表同一口径；滞回 m、n = \(SustainedBandSettings.production)）。"
    }

    /// 因协变量缺失而被边缘化的夜占比（阶段 7 Task 14，计划 T14 的 lr-inspect 项）：前一白天 strain、当夜 TST 或入睡时刻缺了、
    /// 统计量已建立的夜，观测照常入滤波（ModelEngine 2.11.0 整条丢掉）。只列比例。
    static func marginalizationLine(_ summary: Summary) -> String {
        func share(_ part: Int, of whole: Int) -> String {
            whole > 0 ? "\(part) / \(whole)（\(InspectFormat.number(100 * Double(part) / Double(whole), 1))%）" : "—"
        }
        return "- 因协变量缺失（前一白天 strain、当夜 TST 或入睡时刻）而被边缘化后入滤波的夜：ln rMSSD "
            + share(summary.hrvMarginalizedUpdates, of: summary.hrvUpdates) + "，睡眠 RHR "
            + share(summary.rhrMarginalizedUpdates, of: summary.rhrUpdates)
            + "（占入滤波夜；ModelEngine 2.11.0 在这些夜整条不入滤波，看降级 `\(Degradation.regressorsMarginalized.key)`）。"
    }

    /// 年化红色对目标的粗判：超过两倍才提示。裁定值：两倍（6 次）约是 Poisson(3) 一年计数的 P97。
    static func redRateVerdict(perYear: Double, target: Double) -> String {
        if perYear > 2 * target { return " ⚠ 明显多于目标：确认层对该用户偏敏感，先看红色夜是否集中在饮酒 / 旅行 / 经期。" }
        return ""
    }

    static func activationText(_ days: [Day]) -> String {
        let layers: [(String, (ActiveLayers) -> Bool)] = [
            ("SWC 带", { $0.swcBand }),
            ("急性规则", { $0.acuteRules }),
            ("确认层 CUSUM", { $0.acuteCUSUM }),
            ("行为层", { $0.behavior }),
            ("长期层", { $0.longTerm }),
        ]
        return layers.map { name, isActive in
            guard let day = days.first(where: { isActive($0.output.activeLayers) }) else { return "\(name) 未激活" }
            return "\(name) 第 \(day.index) 行（\(nightLabel(day.row))）"
        }.joined(separator: "；") + "。"
    }

    static func tierDistribution(_ days: [Day]) -> MarkdownTable {
        var table = MarkdownTable(["坡度档", "天数"])
        for slope in SlopeTier.allCases {
            let matching = days.filter { $0.slope == slope }
            let missing = matching.filter { $0.tier == nil }.count
            table.append([slopeName(slope), missing > 0 ? "\(matching.count)（其中缺档 \(missing)）" : String(matching.count)])
        }
        return table
    }

    static func dayTable(_ days: [Day], settlements: [DailySettlementSnapshot]) -> MarkdownTable {
        var settled: [String: DailySettlementSnapshot] = [:]
        for settlement in settlements { settled[settlement.cycleID] = settlement }
        var table = MarkdownTable([
            "行", "夜", "周期", "打分", "标签", "坡度档", "急性", "黄", "CUSUM", "红", "SWC", "持续带", "7 日均值", "降级", "库存档",
        ])
        for day in days {
            let output = day.output
            table.append([
                String(day.index),
                nightLabel(day.row),
                day.isPlaceholder ? "占位" : day.row.cycleID.rawValue,
                day.row.isScored ? (day.row.isCalibrating ? "校准中" : "是") : "否",
                output.labels.map(\.rawValue).sorted().joined(separator: " "),
                slopeName(day.slope) + (day.tier == nil ? "（缺档）" : "（\(tierName(day.tier))）"),
                acuteName(output.acute),
                output.acuteIsYellow ? "黄" : "",
                output.activeLayers.acuteCUSUM ? InspectFormat.number(output.cusumStatistic, 2) : "—",
                output.cusumIsRed ? "红" : (output.cusumGateWithheld ? "门" : ""),
                bandName(output.band),
                bandName(output.sustainedBand ?? output.band),
                InspectFormat.optional(output.swcRolling7Mean, 3),
                output.degradations.isEmpty ? "" : String(output.degradations.count),
                settled[day.row.cycleID.rawValue].map { tierName(StatusTier(rawValue: $0.statusTier)) + ($0.isProvisional ? "（临时）" : "") } ?? "",
            ])
        }
        return table
    }

    static func nightLabel(_ row: FeatureRow) -> String {
        InspectFormat.dateWithWeekday(row.cycleStart.addingTimeInterval(-12 * 3_600), offset: row.timezoneOffset)
    }

    static func slopeName(_ slope: SlopeTier) -> String {
        switch slope {
        // The slopes drawn since SceneEngine 3.14.0 (2 December 2026, D-UI-24).
        case .go: "下坡"
        case .steady: "平地"
        case .care: "上坡"
        case .recover: "很陡的坡"
        }
    }

    static func tierName(_ tier: StatusTier?) -> String {
        switch tier {
        case .recover: "Recover"
        case .care: "Care"
        case .steady: "Steady"
        case .go: "Go"
        case nil: "—"
        }
    }

    static func acuteName(_ verdict: AcuteVerdict) -> String {
        switch verdict {
        case .none: ""
        case .exogenousSingleNight: "R1 外源"
        case .illnessCandidate: "R2 疑病"
        case .hotNight: "R4 热夜"
        }
    }

    static func bandName(_ band: BandPosition) -> String {
        switch band {
        case .above: "带上"
        case .within: "带内"
        case .below: "带下"
        case .unavailable: "—"
        }
    }
}
