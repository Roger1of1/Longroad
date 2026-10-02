import Foundation
import ModelEngine

/// 第 36 节（车道 I T33b，裁定 R-P7-I24；预注册见车道 I 计划 T33「T33b 执行口径」，先于任何 T33b 的回放提交）：只戴 Apple Watch 时
/// 白天负荷（活动能量）的三种用法 L∅ / L0 / L1，同一批人、同一测量层，各跑一遍生产引擎（空跑与急性注入）。
/// - 采纳 L1 ⇔ 调参与留出两组种子上 Apple 感染检出 L1 ≥ L0（簇数不少）且 L1 的按性别硬预算满足；
/// - 否则采纳 L0 ⇔ 两组种子上 L0 的硬预算满足且检出 L0 ≥ L∅ − 1 个百分点；否则 L∅。一组种子只给本组的判定，两组都过才算。
extension ReplayReport {

    public static func appleLoadMarkdown(_ results: ReplayResults, command: String, section: Section) -> String {
        let verdict = AppleLoadVerdict(results: results, isHoldout: section == .p7AppleLoadHoldout)
        let out = runInfo(results, command: command)
            + "### AJ2. T33b：白天负荷的三种用法（L∅ / L0 / L1；ModelEngine \(ModelEngine.version)，生产引擎）\n\n" + appleLoadTable(results, verdict: verdict)
            + "### AJ3. T33b 判定（裁定 R-P7-I24）\n\n" + appleLoadVerdictText(verdict)
        return section.headingPrefix.isEmpty ? out : out.replacingOccurrences(of: "### ", with: "### \(section.headingPrefix)")
    }

    static func appleLoadTable(_ results: ReplayResults, verdict: AppleLoadVerdict) -> String {
        func null(_ scenario: ReplayScenario) -> NullTally {
            results.outcomes.compactMap { $0.nullTallies[scenario] }.reduce(NullTally(), +)
        }
        func pushes(_ tally: NullTally) -> Double? {
            let red = NullTally.rate(tally.redEvents, perDays: tally.cusumDays) ?? 0
            let weeks = NullTally.rate(tally.findingWeeks, perDays: tally.behaviorDays) ?? 0
            return tally.days > 0 ? red + weeks : nil
        }
        func row(_ title: String, null scenario: ReplayScenario, detection: AppleLoadVerdict.Detection, budgets: [AppleBudgetCheck]?) -> [String] {
            let tally = null(scenario)
            let covariates = results.covariates(scenario)
            return [
                title,
                percent1(detection.rate) + "（\(detection.hits)/\(detection.clusters)）",
                fixed(NullTally.rate(tally.redEvents, perDays: tally.cusumDays)),
                fixed(pushes(tally)),
                fixed(NullTally.rate(tally.longTermTotal, perDays: tally.longTermDays)),
                percent(share(covariates.engineDays - covariates.unestablishedDays, of: covariates.engineDays)),
                percent(share(covariates.rhrUpdates, of: covariates.engineDays)),
                budgets.map { $0.allSatisfy { $0.passed == true } ? "过" : "**不过**" } ?? "—",
            ]
        }
        var rows = [row("WHOOP 口径（对照）", null: .null, detection: verdict.whoop, budgets: nil)]
        for use in AppleLoadUse.allCases {
            rows.append(row(use.labTitle, null: use.nullScenario, detection: verdict.detection[use] ?? .init(), budgets: verdict.budgets[use]))
        }
        let failed = AppleLoadUse.allCases.flatMap { use in
            (verdict.budgets[use] ?? []).filter { $0.passed != true }.map { "\(use.labTitle) \($0.title)：\(fixed($0.value))（\($0.constraint)）" }
        }
        return table(
            ["口径", "感染簇检出", "红色事件 / 激活人年", "无意义推送 / 人年", "长期层发现 / 激活人年", "协变量已建立的天", "睡眠 RHR 入滤波的天", "按性别硬预算"],
            rows
        ) + "\n"
            + "空跑口径的红色、推送、长期层与第 24、27 节同一计法（全体）；按性别硬预算 = 第 27 节 AJ 表的 (iii)（红色 ≤ \(verdict.isHoldout ? "3.15" : "3.00")、"
            + "无意义推送 ≤ 6.0、长期层 ≤ 2 / 激活人年；同性别 WHOOP 已超的一项改为不高于 WHOOP，R-P7-I20），三行各自对同一批人的 WHOOP 口径判。"
            + "感染簇检出 = 急性注入跑里被检出的感染簇占比（同第 23 节 AG 表）。Apple 负荷 = 100 × exp(0.15 × strain) × LogNormal(0, 0.25) 千卡"
            + "（`AppleLoadModel`，随机流 19，手表白天没戴的日子缺）。L0 / L1 的负荷进 `aw-` 行的 strain 槽（TRAINING 标签、动作 D）；L1 另把它作回归块第一列"
            + "（负荷列未建立的夜取 0、β 不折扣）。\n"
            + (failed.isEmpty ? "" : "\n不过的项：" + failed.joined(separator: "；") + "。\n")
            + "\n"
    }

    static func appleLoadVerdictText(_ verdict: AppleLoadVerdict) -> String {
        func mark(_ passed: Bool) -> String { passed ? "✓" : "✗" }
        let l0 = verdict.detection[.strainSlot] ?? .init()
        let l1 = verdict.detection[.regressionColumn] ?? .init()
        let none = verdict.detection[.off] ?? .init()
        return [
            "- L1：检出 \(l1.hits) ≥ L0 \(l0.hits) 簇 \(mark(verdict.l1DetectionHolds))；按性别硬预算 \(mark(verdict.budgetsPass(.regressionColumn)))",
            "- L0：检出 \(percent1(l0.rate)) ≥ L∅ \(percent1(none.rate)) − 1 个百分点 \(mark(verdict.l0DetectionHolds))；按性别硬预算 \(mark(verdict.budgetsPass(.strainSlot)))",
            "- 本组种子的判定：**\(verdict.selected.labTitle)**（两组种子都给出同一个才采纳；两组不同时取两组都满足的那一档，"
                + "L1 两组都满足 → L1，否则 L0 两组都满足 → L0，否则 L∅）",
        ].joined(separator: "\n") + "\n\n"
    }
}

/// 第 36 节一组种子上的三行与判定。
struct AppleLoadVerdict {
    struct Detection {
        var hits = 0
        var clusters = 0
        var rate: Double? { clusters > 0 ? Double(hits) / Double(clusters) : nil }
    }

    let isHoldout: Bool
    let whoop: Detection
    let detection: [AppleLoadUse: Detection]
    let budgets: [AppleLoadUse: [ReplayReport.AppleBudgetCheck]]

    init(results: ReplayResults, isHoldout: Bool) {
        func infection(_ scenario: ReplayScenario) -> Detection {
            let clusters = results.outcomes.flatMap(\.effectOutcomes).filter { $0.kind == .infection && $0.scenario == scenario }
            return Detection(hits: clusters.filter(\.detected).count, clusters: clusters.count)
        }
        self.isHoldout = isHoldout
        whoop = infection(.acute)
        var detection: [AppleLoadUse: Detection] = [:]
        var budgets: [AppleLoadUse: [ReplayReport.AppleBudgetCheck]] = [:]
        for use in AppleLoadUse.allCases {
            detection[use] = infection(use.acuteScenario)
            budgets[use] = ReplayReport.appleBudgetChecks(results, isHoldout: isHoldout, appleScenario: use.nullScenario)
        }
        self.detection = detection
        self.budgets = budgets
    }

    func budgetsPass(_ use: AppleLoadUse) -> Bool {
        guard let checks = budgets[use], !checks.isEmpty else { return false }
        return checks.allSatisfy { $0.passed == true }
    }

    /// L1 的检出不少于 L0（簇数）。
    var l1DetectionHolds: Bool {
        (detection[.regressionColumn]?.hits ?? 0) >= (detection[.strainSlot]?.hits ?? .max)
    }

    /// L0 的检出不低于 L∅ − 1 个百分点。
    var l0DetectionHolds: Bool {
        guard let l0 = detection[.strainSlot]?.rate, let none = detection[.off]?.rate else { return false }
        return l0 >= none - 0.01
    }

    /// 本组种子的判定（预注册的顺序：先 L1、再 L0、否则 L∅）。
    var selected: AppleLoadUse {
        if l1DetectionHolds && budgetsPass(.regressionColumn) { return .regressionColumn }
        if l0DetectionHolds && budgetsPass(.strainSlot) { return .strainSlot }
        return .off
    }
}

extension AppleLoadUse {
    /// 第 36 节的显式 Apple 口径（不随生产变）。
    var dataVariant: ReplayScenario.DataVariant {
        switch self {
        case .off: .appleWatchLoadNone
        case .strainSlot: .appleWatchLoadStrain
        case .regressionColumn: .appleWatchLoadColumn
        }
    }

    var nullScenario: ReplayScenario { ReplayScenario(effects: .none, data: dataVariant) }
    var acuteScenario: ReplayScenario { ReplayScenario(effects: .acute, data: dataVariant) }

    var labTitle: String {
        switch self {
        case .off: "L∅（不用负荷）"
        case .strainSlot: "L0（负荷进 strain 槽，两列）"
        case .regressionColumn: "L1（L0 + 回归块三列）"
        }
    }
}
