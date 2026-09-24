import Foundation
import VitalsCore

/// 第 2 节「第 0 项：WHOOP 周期模型方向」：`CycleModelAudit` 的结论、分项计数、反例清单与最近 14 个周期的逐条核对。
enum CycleModelSection {

    /// 反例清单最多列这么多条（其余只报条数）。
    static let counterexampleLimit = 100
    /// 逐条核对表列最近这么多个周期（与第 0b 项「连续观察 ≥ 3 个清晨」配合，两周足够看出是否稳定）。
    static let recentCycleCount = 14

    static func render(_ analysis: InspectAnalysis) -> String {
        render(analysis.cycleAudit)
    }

    static func render(_ result: CycleModelAudit.Result) -> String {
        var lines = ["## 2. 第 0 项：WHOOP 周期模型方向", ""]
        guard !result.checks.isEmpty else {
            lines.append("**结论：\(CycleModelAudit.Verdict.undetermined.rawValue)** —— 库里没有周期。")
            return lines.joined(separator: "\n")
        }
        lines.append(
            "**结论：\(result.verdict.rawValue)** —— \(result.checks.count) 个周期、三项核对共 \(result.documentedCount) 次符合文档模型、"
                + "\(result.reversedCount) 次呈相反模型特征、\(result.violatedCount) 次两者都不符。"
        )
        lines.append("")
        lines.append(verdictAdvice(result.verdict))
        lines.append("")

        var table = MarkdownTable(["核对", "符合文档", "相反", "不符", "不适用"])
        let rows: [(String, (CycleModelAudit.CycleCheck) -> CycleModelAudit.Outcome)] = [
            ("入睡：cycle.start ≈ 最近一次非小睡入睡（±30 分钟）", \.onset),
            ("recovery.sleep_id → 周期首那一觉", \.recovery),
            ("strain 属 [主睡眠结束, 下一周期开始) 的白天", \.strain),
        ]
        for (label, pick) in rows {
            let outcomes = result.checks.map(pick)
            table.append([
                label,
                String(outcomes.filter { $0 == .documented }.count),
                String(outcomes.filter { $0 == .reversed }.count),
                String(outcomes.filter { if case .violated = $0 { true } else { false } }.count),
                String(outcomes.filter { if case .notApplicable = $0 { true } else { false } }.count),
            ])
        }
        lines.append(table.render())
        lines.append("")
        lines.append(
            "旁证（不进结论）：已闭合周期的 strain 与**同一周期**白天 Apple 步数的 Spearman ρ = "
                + "\(InspectFormat.optional(result.strainStepsSameWindow, 2))（n = \(result.correlationPairs)），与**上一周期**白天步数 ρ = "
                + "\(InspectFormat.optional(result.strainStepsPreviousWindow, 2))。文档模型下前者应明显更高；配对 < "
                + "\(InspectStatistics.minimumCorrelationPairs) 时不算。"
        )
        lines.append("")

        let counterexamples = result.counterexamples
        lines.append("### 反例清单（\(counterexamples.count) 个周期）")
        lines.append("")
        if counterexamples.isEmpty {
            lines.append("没有反例。")
        } else {
            lines.append(checkTable(Array(counterexamples.prefix(counterexampleLimit))).render())
            if counterexamples.count > counterexampleLimit {
                lines.append("")
                lines.append("另有 \(counterexamples.count - counterexampleLimit) 个反例未列出。")
            }
        }
        lines.append("")
        lines.append("### 最近 \(min(recentCycleCount, result.checks.count)) 个周期逐条")
        lines.append("")
        lines.append(checkTable(Array(result.checks.suffix(recentCycleCount))).render())
        return lines.joined(separator: "\n")
    }

    static func checkTable(_ checks: [CycleModelAudit.CycleCheck]) -> MarkdownTable {
        var table = MarkdownTable(["周期", "start", "end", "start − 入睡（分钟）", "入睡", "recovery", "指向", "strain", "白天窗（小时）"])
        for check in checks {
            let cycle = check.cycle
            table.append([
                cycle.cycleID.rawValue,
                InspectFormat.timestamp(cycle.start, offset: cycle.timezoneOffset),
                cycle.end.map { InspectFormat.timestamp($0, offset: cycle.timezoneOffset) } ?? "进行中",
                check.onsetGapMinutes.map { InspectFormat.signed($0, 0) } ?? "—",
                check.onset.label,
                check.recovery.label,
                check.recoveryDetail,
                check.strain.label,
                InspectFormat.optional(check.daytimeHours, 1),
            ])
        }
        return table
    }

    /// 结论对应的下一步（`docs/field-validation.md` 第 0 项的二选一）。
    static func verdictAdvice(_ verdict: CycleModelAudit.Verdict) -> String {
        switch verdict {
        case .documented:
            "按第 0 项：现有实现（`CycleSelection.latest`、`DayBoundary.mainSleep`、`DayBoundary.daytimeWindow`）方向正确，无需改动。"
                + "反例清单若非空，逐条看是不是 WHOOP 事后修订了入睡边界或当天有异常记录。"
        case .reversed:
            "按第 0 项「相反」分支只改三处：`FeatureRow` 顶部注释与周期图；`FeatureRow.precedingDaytimeStrain` 的偏移（t−1 → t）；"
                + "`CycleSelection.latest` 改回只取已闭合周期、`DayBoundary.mainSleep` 改为取 `cycle.start` 之后第一条非小睡、"
                + "`DayBoundary.daytimeWindow` 改为 [`cycle.start`, 主睡眠 `start`)。"
        case .mixed:
            "两种特征都出现：先看反例清单集中在哪几天（时区跳变、手动编辑睡眠、WHOOP 重算），不要据此改代码；连续 ≥ 3 个清晨稳定之后再下结论。"
        case .undetermined:
            "没有一项核对得上任何一种模型，或多数核对两种模型都对不上：多半是库里睡眠与周期对不上号（只拉了周期、睡眠未入库，"
                + "或时刻整体错位），先看数据覆盖一节与反例清单里的分钟差。"
        }
    }
}
