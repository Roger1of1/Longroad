import Foundation
import ModelEngine

/// 车道 I T33d 一个网格点的预注册判定（车道 I 计划 T33d）。
public struct AppleGateVerdict: Sendable, Equatable {
    public let point: AppleGatePoint
    /// (a) 按性别的硬预算：红色 ≤ 3.00（留出 3.15）、推送 ≤ 6.0；同性别 WHOOP 已超的那一项改为「不高于同性别 WHOOP」（R-P7-I20）。
    public let budgetsMet: Bool
    /// (b) 精度护栏：提醒精度不低于同一次运行里的现行点。
    public let precisionHeld: Bool
    /// 检出不低于现行点（留出的确认条件之一）。
    public let detectionHeld: Bool
    public let detection: Double?

    /// 可行点 = (a) 且 (b)；(c) WHOOP 逐字节不变由构造保证（门只对 Apple 档案），与第 24 节逐行比对。
    public var feasible: Bool { budgetsMet && precisionHeld }
}

/// 第 26 节（T33d）：Apple 档案的呼吸率门网格。AL 表 = 各点的检出、提醒精度、检出延迟与推送；AM 表 = 按性别的预算与判定。
extension ReplayReport {

    /// `--preset apple-gate` / `apple-gate-holdout` 的生成段：运行信息 + AL + AM。
    public static func appleGateMarkdown(_ results: ReplayResults, command: String, section: Section) -> String {
        let isHoldout = section == .p7AppleGateHoldout
        let out = runInfo(results, command: command)
            + "### AL. T33d：Apple 档案的呼吸率门——检出、提醒精度、检出延迟（预注册：车道 I 计划 T33d）\n\n" + appleGateTable(results)
            + "### AM. T33d 判定：按性别的硬预算与精度护栏\n\n" + appleGateVerdictTable(results, isHoldout: isHoldout)
        return section.headingPrefix.isEmpty ? out : out.replacingOccurrences(of: "### ", with: "### \(section.headingPrefix)")
    }

    static func appleGateTable(_ results: ReplayResults) -> String {
        func row(_ title: String, _ tally: AppleGateTally) -> [String] {
            let delays = tally.detectionDelays.map { Double($0) }.sorted()
            let latency = quantile(delays, 0.5).map { median in
                fixed(median, 1) + "［" + fixed(quantile(delays, 0.25), 1) + "–" + fixed(quantile(delays, 0.75), 1) + "］"
            } ?? "—"
            return [
                title,
                percent1(tally.detection) + "（\(tally.infectionDetected)/\(tally.infectionClusters)）",
                percent1(tally.precision) + "（\(tally.acuteRedEventsInInfection)/\(tally.acuteRedEvents)）",
                latency,
                fixed(tally.redRate),
                fixed(tally.pushesPerYear),
            ]
        }
        let rows = [row("WHOOP 口径（现行门）", ReplayResults.whoopGateReference(in: results.outcomes))]
            + AppleGatePoint.grid.map { point in row("Apple：" + point.title, ReplayResults.appleGate(point, in: results.outcomes)) }
        return table(["口径", "感染簇检出", "提醒精度", "检出延迟（夜，中位［四分位］）", "红色事件 / 激活人年", "无意义推送 / 人年"], rows) + "\n"
            + "提醒精度 = 急性注入跑的红色事件（7 天合并）里首夜落在感染簇窗内（簇首夜到末夜 + 2 夜）的比例；检出延迟 = 检出的感染簇从簇首夜到窗内"
            + "第一个红夜的夜数。两项只报告、不参与选点（预注册）。红色与推送是空跑口径，计法同 AJ 表；各点只换门里呼吸率那一条，"
            + "在同一份 Apple 轨迹上离线重算（`CUSUMVariant`），现行点与引擎逐位一致。\n\n"
    }

    /// 各网格点的判定（顺序同 `AppleGatePoint.grid`）。
    static func appleGateVerdicts(_ results: ReplayResults, isHoldout: Bool) -> [AppleGateVerdict] {
        let redBudget = isHoldout ? 3.15 : 3.00
        let pushBudget = 6.0
        let groups = [
            results.outcomes.filter { $0.cohort == .male },
            results.outcomes.filter { $0.cohort != .male },
        ].filter { !$0.isEmpty }
        let current = ReplayResults.appleGate(.current, in: results.outcomes)
        return AppleGatePoint.grid.map { point in
            let all = ReplayResults.appleGate(point, in: results.outcomes)
            let budgetsMet = groups.allSatisfy { outcomes in
                let whoop = outcomes.compactMap { $0.nullTallies[.null] }.reduce(NullTally(), +)
                let apple = ReplayResults.appleGate(point, in: outcomes)
                let whoopRed = NullTally.rate(whoop.redEvents, perDays: whoop.cusumDays)
                let whoopPushes = whoopPushesPerYear(whoop)
                return within(apple.redRate, budget: redBudget, whoop: whoopRed)
                    && within(apple.pushesPerYear, budget: pushBudget, whoop: whoopPushes)
            }
            return AppleGateVerdict(
                point: point,
                budgetsMet: budgetsMet,
                precisionHeld: (all.precision ?? 0) >= (current.precision ?? 0),
                detectionHeld: (all.detection ?? 0) >= (current.detection ?? 0),
                detection: all.detection
            )
        }
    }

    /// 预注册的选点：可行点里检出最大；与最大值差 < 1 个百分点的算平局，取离现行最近的（`AppleGatePoint` 的顺序）。没有可行点为 nil。
    static func appleGateChoice(_ verdicts: [AppleGateVerdict]) -> AppleGatePoint? {
        let feasible = verdicts.filter(\.feasible)
        guard let best = feasible.compactMap(\.detection).max() else { return nil }
        return feasible.filter { ($0.detection ?? 0) > best - 0.01 }.map(\.point).min()
    }

    /// R-P7-I20：同性别 WHOOP 已超预算时，约束改为「不高于同性别 WHOOP」。
    static func within(_ value: Double?, budget: Double, whoop: Double?) -> Bool {
        guard let value else { return false }
        let limit = (whoop ?? 0) > budget ? (whoop ?? budget) : budget
        return value <= limit
    }

    static func whoopPushesPerYear(_ tally: NullTally) -> Double? {
        guard tally.days > 0 else { return nil }
        let red = NullTally.rate(tally.redEvents, perDays: tally.cusumDays) ?? 0
        let weeks = NullTally.rate(tally.findingWeeks, perDays: tally.behaviorDays) ?? 0
        return red + weeks
    }

    static func appleGateVerdictTable(_ results: ReplayResults, isHoldout: Bool) -> String {
        func mark(_ passed: Bool) -> String { passed ? "过" : "**不过**" }
        let male = results.outcomes.filter { $0.cohort == .male }
        let female = results.outcomes.filter { $0.cohort != .male }
        let verdicts = appleGateVerdicts(results, isHoldout: isHoldout)
        let rows = verdicts.map { verdict -> [String] in
            let men = ReplayResults.appleGate(verdict.point, in: male)
            let women = ReplayResults.appleGate(verdict.point, in: female)
            return [
                verdict.point.title,
                fixed(men.redRate), fixed(men.pushesPerYear), fixed(women.redRate), fixed(women.pushesPerYear),
                mark(verdict.budgetsMet), mark(verdict.precisionHeld), mark(verdict.detectionHeld),
            ]
        }
        var limits: [String] = []
        for (title, outcomes) in [("男", male), ("女", female)] where !outcomes.isEmpty {
            let whoop = outcomes.compactMap { $0.nullTallies[.null] }.reduce(NullTally(), +)
            let apple = outcomes.compactMap { $0.nullTallies[.appleNull] }.reduce(NullTally(), +)
            limits.append(
                "\(title)：WHOOP 红色 \(fixed(NullTally.rate(whoop.redEvents, perDays: whoop.cusumDays)))、推送 \(fixed(whoopPushesPerYear(whoop)))；"
                    + "Apple 长期层 \(fixed(NullTally.rate(apple.longTermTotal, perDays: apple.longTermDays))) / 激活人年（门不影响，≤ 2）"
            )
        }
        let redBudget = isHoldout ? "3.15" : "3.00"
        let conclusion: String
        if isHoldout {
            conclusion = "留出种子只确认调参种子选中的点（第 26.1 节）：该点 (a)、(b) 过且检出不低于现行才采纳，否则不采纳、停下等 owner。"
        } else if let choice = appleGateChoice(verdicts) {
            conclusion = "按预注册选中：**\(choice.title)**" + (choice == .current ? "（现行点：引擎不改）。" : "（待留出种子确认）。")
        } else {
            conclusion = "没有可行点（连现行点都不过）：停下等 owner。"
        }
        return table(
            ["网格点", "男：红色", "男：推送", "女：红色", "女：推送", "(a) 按性别预算", "(b) 精度 ≥ 现行", "检出 ≥ 现行"], rows
        ) + "\n"
            + "预算：红色 ≤ \(redBudget)、推送 ≤ 6.0 / 人年，同性别 WHOOP 已超的那一项改为「不高于同性别 WHOOP」（R-P7-I20）。"
            + limits.joined(separator: "；") + "。"
            + "可行 = (a) 且 (b)；目标 = Apple 感染簇检出最大；与最大值差 < 1 个百分点算平局，取离现行最近的点（先比门阈离 2.0 的距离，再比统计量，单夜优先）。"
            + conclusion + "\n\n"
    }
}
