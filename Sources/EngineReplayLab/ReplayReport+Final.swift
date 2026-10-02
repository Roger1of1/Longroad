import Foundation
import Insights
import ModelEngine

/// 第 37 节（阶段 7 Task 28 收口，执行口径 R-P7-H12，先于任何 T28 回放提交）：终版引擎的全量回放。与第 20.5 节同一个生成器的全表，
/// 前面加 37.Ω：按计划第 6.2 节第 4 条的硬预算逐条勾，并与第 16 节（V₀，阶段 7 人群的「现行」）逐项并列。不选参；不过的写进收口闸报告。
extension ReplayReport {

    public static func finalMarkdown(_ results: ReplayResults, command: String, section: Section) -> String {
        let checklist = FinalChecklist(results: results, isHoldout: section == .p7FinalHoldout)
        var body = sections(results, command: command)
        let omega = "### Ω. 硬预算逐条勾、对第 16 节现行（阶段 7 收口，执行口径 R-P7-H12；ModelEngine \(ModelEngine.version)、Insights \(Insights.version)）\n\n"
            + finalChecklistTable(checklist)
        if let verdicts = body.range(of: "### B. ") {
            body.insert(contentsOf: omega, at: verdicts.lowerBound)
        } else {
            body += omega
        }
        return section.headingPrefix.isEmpty ? body : body.replacingOccurrences(of: "### ", with: "### \(section.headingPrefix)")
    }

    static func finalChecklistTable(_ checklist: FinalChecklist) -> String {
        let rows = checklist.items.map { item in
            [item.title, item.constraint, item.display, item.current ?? "—", item.passed.map { $0 ? "过" : "**不过**" } ?? "—"]
        }
        let failed = checklist.items.filter { $0.passed == false }.map(\.title)
        return table(["条目", "预算", "终版", "第 16 节现行", "判定"], rows) + "\n"
            + "计数口径同第 6.3 节（红色事件 7 天合并、无意义推送 = 红色事件 + 含误报的周报、各层按自己的激活人年；「有点不对劲」不推送、按 Y 表口径单列）。"
            + "按未取整的点估计比（R-P7-C5）。感染检出按簇计：急性注入跑里被确认层红色检出的感染簇占比。\n\n"
            + (failed.isEmpty
                ? "- 本组种子硬预算**全过**。\n\n"
                : "- 本组种子**不过**：" + failed.joined(separator: "；") + "——按执行口径不在本任务里重调，写进收口闸报告由 owner 裁。\n\n")
    }
}

/// 37.Ω 的各条（一组种子）。
struct FinalChecklist {
    struct Item {
        let title: String
        let constraint: String
        let display: String
        let current: String?
        let passed: Bool?
    }

    /// 第 16 节（V₀，ModelEngine 2.11.0，阶段 7 人群）的现行值：感染检出簇数、红色、推送、长期、行为（调参 / 留出）。
    static let currentInfection = (tuning: (hits: 379, clusters: 574), holdout: (hits: 393, clusters: 579))
    static let currentRates: [String: (tuning: Double, holdout: Double)] = [
        "red": (3.00, 3.19), "push": (5.44, 5.68), "longTerm": (0.46, 0.50), "behavior": (2.13, 2.14),
    ]

    let items: [Item]

    init(results: ReplayResults, isHoldout: Bool) {
        let null = results.nullTally()
        let red = NullTally.rate(null.redEvents, perDays: null.cusumDays)
        let longTerm = NullTally.rate(null.longTermTotal, perDays: null.longTermDays)
        let behavior = NullTally.rate(null.behaviorTotal, perDays: null.behaviorDays)
        let weeks = NullTally.rate(null.findingWeeks, perDays: null.behaviorDays)
        let push = red.flatMap { r in weeks.map { r + $0 } }
        let infection = results.effectOutcomes.filter { $0.kind == .infection && $0.scenario == .acute }
        let hits = infection.filter(\.detected).count
        let detection = infection.isEmpty ? nil : Double(hits) / Double(infection.count)
        let reference = isHoldout ? Self.currentInfection.holdout : Self.currentInfection.tuning
        let currentDetection = Double(reference.hits) / Double(reference.clusters)
        let detectionFloor = isHoldout ? currentDetection - 0.02 : currentDetection
        let offSignal = results.offSignals.points[.production]
        let possibleLimit = isHoldout ? 13.0 : 12.0
        func current(_ key: String) -> String {
            Self.currentRates[key].map { ReplayReport.fixed(isHoldout ? $0.holdout : $0.tuning) } ?? "—"
        }
        func atMost(_ value: Double?, _ limit: Double) -> Bool? { value.map { $0 <= limit } }
        items = [
            Item(
                title: "红色事件 / 激活人年", constraint: "≤ \(isHoldout ? "3.15" : "3.00")", display: ReplayReport.fixed(red),
                current: current("red"), passed: atMost(red, isHoldout ? 3.15 : 3.00)
            ),
            Item(
                title: "感染簇检出", constraint: isHoldout ? "≥ 现行 − 2 个百分点（\(ReplayReport.percent1(detectionFloor))）" : "≥ 现行（点估计）",
                display: ReplayReport.percent1(detection) + "（\(hits)/\(infection.count)）",
                current: ReplayReport.percent1(currentDetection) + "（\(reference.hits)/\(reference.clusters)）",
                passed: detection.map { $0 >= detectionFloor }
            ),
            Item(title: "无意义推送 / 人年", constraint: "≤ 6.00", display: ReplayReport.fixed(push), current: current("push"), passed: atMost(push, 6.0)),
            Item(
                title: "长期层发现 / 激活人年", constraint: "≤ 2.00", display: ReplayReport.fixed(longTerm), current: current("longTerm"),
                passed: atMost(longTerm, 2.0)
            ),
            Item(
                title: "行为层发现 / 激活人年", constraint: "≤ 4.00", display: ReplayReport.fixed(behavior), current: current("behavior"),
                passed: atMost(behavior, 4.0)
            ),
            Item(
                title: "「有点不对劲」空跑 possible / 确认层激活人年", constraint: "≤ \(Int(possibleLimit))",
                display: ReplayReport.fixed(offSignal?.possiblePerYear, 1), current: nil, passed: offSignal.flatMap { atMost($0.possiblePerYear, possibleLimit) }
            ),
            Item(
                title: "「有点不对劲」likely 与红事件期", constraint: "逐日一致",
                display: offSignal.map { $0.likelyMismatchDays == 0 ? "一致" : "\($0.likelyMismatchDays) 天不一致" } ?? "—", current: nil,
                passed: offSignal.map { $0.likelyMismatchDays == 0 }
            ),
        ]
    }

    var passes: Bool { items.allSatisfy { $0.passed == true } }
}
