import Foundation
import Insights
import ModelEngine

/// 第 35 节（车道 I T37 第二部分，裁定 R-P7-I23；预注册见车道 I 计划 T37「第二部分」，先于任何这部分的回放提交）：第一部分之后的采纳
///（T38、T21 第二次口径、T15₀、T18）与 T16 自己的约束在 Apple 队列上复验。三项判定，两组种子都过才算过：
/// - (a) 第 27 节 AJ 表的 (iii)：按性别的硬预算（`appleBudgetChecks`，R-P7-I20）；
/// - (b) T16：生产 (m, n) 在 Apple 轨迹上对 Apple 自己的 (0, 1) 满足 (i)–(iii) 且翻档更少（`TierPolicyPreregistration.DeviceConfirmation`）；
/// - (c) T21：生产设置在 Apple 空跑上 possible ≤ 12 / 确认层激活人年（留出 ≤ 13），likely 与红事件期逐日一致。
/// WHOOP 口径的对应数并列，作健全性检查（不判）。
extension ReplayReport {

    public static func appleT37bMarkdown(_ results: ReplayResults, command: String, section: Section) -> String {
        let isHoldout = section == .p7AppleT37bHoldout
        let verdict = AppleT37bVerdict(results: results, isHoldout: isHoldout)
        let out = runInfo(results, command: command)
            + "### AG. 只戴 Apple Watch vs WHOOP：推送与检出（成对；车道 I T37 第二部分——ModelEngine \(ModelEngine.version)、Insights \(Insights.version)）\n\n"
            + appleOutcomeTable(results, isT33: true)
            + "### AT. (a) 按性别的硬预算（第 27 节 AJ 表的 (iii)；裁定 R-P7-I20）\n\n" + appleT37bBudgetTable(verdict)
            + "### AU. (b) T16 持续带：生产 (m, n) 对同口径的 (0, 1)\n\n" + appleT37bTierTable(verdict)
            + "### AV. (c) T21「有点不对劲」：生产设置\n\n" + appleT37bOffSignalTable(results, verdict: verdict)
            + "### AW. T37 第二部分判定（裁定 R-P7-I23）\n\n" + appleT37bVerdictText(verdict)
        return section.headingPrefix.isEmpty ? out : out.replacingOccurrences(of: "### ", with: "### \(section.headingPrefix)")
    }

    static func appleT37bBudgetTable(_ verdict: AppleT37bVerdict) -> String {
        let rows = verdict.budgets.map { check in
            [check.title, check.constraint, fixed(check.value), check.passed == true ? "过" : check.passed == false ? "**不过**" : "—"]
        }
        return table(["条目", "约束", "Apple 口径", "判定"], rows) + "\n"
            + "空跑口径、当前生产引擎（含 T15₀ 的时钟拨动与身体不适标签、T18 的两个心肺通道：长期层合计含它们，推送里的周报数含它们的发现）。"
            + "红色预算留出种子放宽到 3.15；同一性别的 WHOOP 口径已超的那一项改为「不高于同性别 WHOOP」。\n\n"
    }

    static func appleT37bTierTable(_ verdict: AppleT37bVerdict) -> String {
        func cells(_ source: String, _ confirmation: TierPolicyPreregistration.DeviceConfirmation) -> [[String]] {
            [confirmation.current, confirmation.production].map { row in
                [
                    source, row.settings.description + (row.settings == .noHysteresis ? "（现行）" : "（生产）"),
                    fixed(row.flipsPerYear, 2), "\(row.careToGoSeen)",
                    row.rampCareDifference.map { fixed(100 * $0, 1) } ?? "—",
                    delayText(row.entryDelayMedian),
                    [row.meetsRampShare, row.meetsDelay, row.meetsCareToGo].map { $0 ? "✓" : "✗" }.joined(separator: " "),
                ]
            }
        }
        return table(
            ["口径", "m, n", "翻档 / 激活人年", "看到的 Care→Go（次）", "−0.12 爬坡 Care − 空跑（百分点）", "−0.12 首次进入 Care 延迟中位（夜）", "(i) (ii) (iii)"],
            cells("Apple", verdict.appleTier) + cells("WHOOP（对照）", verdict.whoopTier)
        ) + "\n"
            + "计数口径同第 22 节 Z 表：(i) −0.12 × 8 周爬坡期 Care 占比 − 成对空跑同窗 Care 占比 ≥ (0, 1) − 1 个百分点；(ii) 首次进入 Care 的延迟中位"
            + " ≤ (0, 1) + 3 夜（窗内没进 Care 按 +∞）；(iii) 看到的 Care→Go ≤ (0, 1)。通过 = 生产那一行 (i)–(iii) 都满足且翻档少于同口径的 (0, 1)"
            + "（T16 留出确认的同一条）。持续带在各口径自己的引擎轨迹上离线重算，生产那一点与引擎逐夜相同。\n\n"
    }

    static func appleT37bOffSignalTable(_ results: ReplayResults, verdict: AppleT37bVerdict) -> String {
        let limit = offSignalPossibleLimit(isHoldout: verdict.isHoldout)
        func row(_ source: String, _ settings: OffSignalSettings, _ counts: OffSignalCounts, judged: Bool) -> [String] {
            let passed = (counts.possiblePerYear ?? .infinity) <= limit && counts.likelyMismatchDays == 0
            return [
                source, settings.label,
                fixed(counts.possiblePerYear, 1), fixed(counts.likelyPerYear, 1),
                counts.likelyMismatchDays == 0 ? "一致" : "**\(counts.likelyMismatchDays) 天不一致**",
                percent1(counts.displayChangedShare),
                percent1(counts.earlyHitRate) + "（\(counts.infectionEarlyHits)/\(counts.infectionClusters)）",
                percent1(counts.hitRate) + "（\(counts.infectionHits)/\(counts.infectionClusters)）",
                judged ? (passed ? "过" : "**不过**") : "—",
            ]
        }
        let apple = results.appleOffSignals.points
        let rows = [
            row("Apple", .production, apple[.production] ?? OffSignalCounts(), judged: true),
            row("Apple", .likelyOnly, apple[.likelyOnly] ?? OffSignalCounts(), judged: false),
            row("WHOOP（对照）", .production, results.offSignals.points[.production] ?? OffSignalCounts(), judged: false),
        ]
        return table(
            [
                "口径", "设置", "空跑 possible / 激活人年", "空跑 likely / 激活人年", "likely 与红事件期", "显示档改变的天（占有档的天）",
                "感染簇早期命中", "感染簇全簇命中", "判定",
            ],
            rows
        ) + "\n"
            + "计法同第 30b 节 Y3 表（空跑的天只数确认层激活的天）。判定只看 Apple 生产那一行：possible ≤ \(fixed(limit, 0)) / 激活人年、likely 一致；"
            + "早期命中与全簇命中只报告。「只给 likely」是 Insights 1.0.0 的生产设置，作 Apple 上的对照。\n\n"
    }

    static func appleT37bVerdictText(_ verdict: AppleT37bVerdict) -> String {
        func mark(_ passed: Bool) -> String { passed ? "过" : "**不过**" }
        let failed = verdict.budgets.filter { $0.passed != true }.map(\.title)
        var lines = [
            "- (a) 按性别硬预算：" + mark(verdict.budgetsPass) + (failed.isEmpty ? "" : "（" + failed.joined(separator: "；") + "）"),
            "- (b) T16 生产 \(SustainedBandSettings.production) 对 Apple 的 (0, 1)：" + mark(verdict.tierPasses),
            "- (c) T21 生产设置（\(OffSignalSettings.production.label)）：" + mark(verdict.offSignalPasses),
        ]
        lines.append(
            verdict.passes
                ? "- 本组种子三项都过；两组种子（35. 与 35h.）都过 → 两种来源共用这些采纳值"
                : "- 本组种子有一项不过 → 按预注册：(a) 先关掉 T15₀ / T18 定位，再按原任务的预注册在 Apple 队列上重选；(b)(c) 按 T16 / T21 的网格在 Apple 队列上重选（新预注册、先提交）"
        )
        return lines.joined(separator: "\n") + "\n\n"
    }
}

/// 第 35 节的三项判定（一组种子）。
struct AppleT37bVerdict {
    let isHoldout: Bool
    let budgets: [ReplayReport.AppleBudgetCheck]
    let appleTier: TierPolicyPreregistration.DeviceConfirmation
    let whoopTier: TierPolicyPreregistration.DeviceConfirmation
    let appleOffSignal: OffSignalCounts

    init(results: ReplayResults, isHoldout: Bool) {
        self.isHoldout = isHoldout
        budgets = ReplayReport.appleBudgetChecks(results, isHoldout: isHoldout)
        appleTier = TierPolicyPreregistration.DeviceConfirmation(
            current: results.appleTierPolicy(.current), production: results.appleTierPolicy(.production)
        )
        whoopTier = TierPolicyPreregistration.DeviceConfirmation(
            current: results.tierPolicy(.current), production: results.tierPolicy(.production)
        )
        appleOffSignal = results.appleOffSignals.points[.production] ?? OffSignalCounts()
    }

    var budgetsPass: Bool { !budgets.isEmpty && budgets.allSatisfy { $0.passed == true } }
    var tierPasses: Bool { appleTier.passes }
    var offSignalPasses: Bool {
        (appleOffSignal.possiblePerYear ?? .infinity) <= ReplayReport.offSignalPossibleLimit(isHoldout: isHoldout)
            && appleOffSignal.likelyMismatchDays == 0
    }
    var passes: Bool { budgetsPass && tierPasses && offSignalPasses }
}
