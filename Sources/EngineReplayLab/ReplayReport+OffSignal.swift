import Foundation
import Insights

/// 阶段 7 Task 21 一格的判定（计划 Task 21「执行口径」，裁定 R-P7-E45）。
public struct OffSignalVerdict: Sendable, Equatable {
    public let settings: OffSignalSettings
    /// 目标：感染簇早期命中（首夜与次夜里有一夜 ≥ possible）。
    public let earlyHitRate: Double?
    /// 空跑 possible ≤ 12（留出 13）/ 激活人年。
    public let possibleHeld: Bool
    /// likely 与红事件期逐日一致（不一致的天为 0）。
    public let likelyAligned: Bool

    public var feasible: Bool { possibleHeld && likelyAligned }
}

/// 第 30 节（T21）：「有点不对劲」的 Y 表与判定。
extension ReplayReport {

    /// 空跑 possible 的上限（每激活人年）：调参 12、留出 13（计划 Task 21 预注册）。
    static func offSignalPossibleLimit(isHoldout: Bool) -> Double { isHoldout ? 13 : 12 }

    /// `--off-signal` 的生成段：运行信息 + Y + Y2。
    public static func offSignalMarkdown(_ results: ReplayResults, command: String, section: Section) -> String {
        let isHoldout = section == .p7OffSignalHoldout
        let tally = results.offSignals
        let out = runInfo(results, command: command)
            + "### Y. T21：「有点不对劲」——空跑的 possible / likely、感染簇的早期命中（执行口径：计划 T21、裁定 R-P7-E45）\n\n"
            + offSignalTable(tally)
            + "### Y2. T21 判定\n\n" + offSignalVerdictTable(tally, isHoldout: isHoldout)
        return section.headingPrefix.isEmpty ? out : out.replacingOccurrences(of: "### ", with: "### \(section.headingPrefix)")
    }

    /// `--off-signal-2` 的生成段（第二次口径，裁定 R-P7-E46）：运行信息 + Y3 + Y4。`fresh` 与留出同一上限（13）。
    public static func offSignalSecondMarkdown(_ results: ReplayResults, command: String, section: Section) -> String {
        let isConfirmation = section == .p7OffSignal2Holdout || section == .p7OffSignal2Fresh
        let tally = results.offSignals
        let out = runInfo(results, command: command)
            + "### Y3. T21 第二次口径：门只算起始夜或不算、θ 到 3.0 的二十格（计划 T21「第二次口径」、裁定 R-P7-E46）\n\n"
            + offSignalTable(tally, settings: [.likelyOnly] + OffSignalSettings.secondGrid)
            + "### Y4. T21 第二次口径的判定\n\n"
            + offSignalVerdictTable(tally, isHoldout: isConfirmation, grid: OffSignalSettings.secondGrid, secondPass: true)
        return section.headingPrefix.isEmpty ? out : out.replacingOccurrences(of: "### ", with: "### \(section.headingPrefix)")
    }

    static func offSignalTable(_ tally: OffSignalTally, settings: [OffSignalSettings] = OffSignalTally.settings) -> String {
        let rows = settings.map { settings -> [String] in
            let counts = tally.points[settings] ?? OffSignalCounts()
            let causes = OffSignalGrader.Cause.allCases.map { String(counts.causes[$0] ?? 0) }.joined(separator: " / ")
            return [
                settings.label,
                fixed(counts.possiblePerYear, 1),
                fixed(counts.likelyPerYear, 1),
                counts.likelyMismatchDays == 0 ? "一致" : "**\(counts.likelyMismatchDays) 天不一致**",
                percent1(counts.displayChangedShare),
                causes,
                percent1(counts.earlyHitRate) + "（\(counts.infectionEarlyHits)/\(counts.infectionClusters)）",
                percent1(counts.hitRate) + "（\(counts.infectionHits)/\(counts.infectionClusters)）",
                percent1(counts.vaccineHitRate) + "（\(counts.vaccineHits)/\(counts.vaccineClusters)）",
            ]
        }
        return table(
            [
                "设置", "空跑 possible / 激活人年", "空跑 likely / 激活人年", "likely 与红事件期", "显示档改变的天（占有档的天）",
                "possible 来源（黄 / 门 / 两通道 / 连续）", "感染簇早期命中", "感染簇全簇命中", "疫苗簇 ≥ possible",
            ],
            rows
        ) + "\n"
            + "WHOOP 口径（生产引擎）。空跑的天数只数确认层激活的天（与红色事件率同一分母）；likely = [t − 6, t] 内有未撤销的确认红（与急性推送同一件事），"
            + "「一致」= 与按定义独立算的红事件期逐日相同。显示档改变 = 有生产档位的天里，possible 把 Go 收成 Steady、likely 改成 Recover 的天"
            + "（不计置信）。早期命中 = 感染簇首夜与次夜里有一夜 ≥ possible；全簇命中看簇窗（首夜到末夜 + 2 夜）；疫苗簇只报告。"
            + "「只给 likely」是 Y 表选格之前（Insights 1.0.0）的生产设置，也是不采纳时的退路。\n\n"
    }

    /// 一张网格的判定（缺省第一次的六格，顺序同 `OffSignalSettings.grid`；第二次口径传 `secondGrid`）。
    static func offSignalVerdicts(
        _ tally: OffSignalTally, isHoldout: Bool, grid: [OffSignalSettings] = OffSignalSettings.grid
    ) -> [OffSignalVerdict] {
        grid.map { settings in
            let counts = tally.points[settings] ?? OffSignalCounts()
            return OffSignalVerdict(
                settings: settings,
                earlyHitRate: counts.earlyHitRate,
                possibleHeld: (counts.possiblePerYear ?? .infinity) <= offSignalPossibleLimit(isHoldout: isHoldout),
                likelyAligned: counts.likelyMismatchDays == 0
            )
        }
    }

    /// 预注册的选格：可行格里早期命中最大；与最大值差 < 1 个百分点算平局，取更严的（θ 大、再「同一通道」、再门更严，`OffSignalSettings.<`）。
    /// 没有可行格为 nil。第一次与第二次口径同一条规则。
    static func offSignalChoice(_ verdicts: [OffSignalVerdict]) -> OffSignalSettings? {
        let feasible = verdicts.filter(\.feasible)
        guard let best = feasible.compactMap(\.earlyHitRate).max() else { return nil }
        return feasible.filter { ($0.earlyHitRate ?? 0) > best - 0.01 }.map(\.settings).max()
    }

    static func offSignalVerdictTable(
        _ tally: OffSignalTally, isHoldout: Bool, grid: [OffSignalSettings] = OffSignalSettings.grid, secondPass: Bool = false
    ) -> String {
        func mark(_ passed: Bool) -> String { passed ? "过" : "**不过**" }
        let verdicts = offSignalVerdicts(tally, isHoldout: isHoldout, grid: grid)
        let limit = fixed(offSignalPossibleLimit(isHoldout: isHoldout), 0)
        let rows = verdicts.map { verdict -> [String] in
            [
                verdict.settings.label, percent1(verdict.earlyHitRate), mark(verdict.possibleHeld), mark(verdict.likelyAligned),
                verdict.feasible ? "可行" : "—",
            ]
        }
        let conclusion: String
        if isHoldout && secondPass {
            conclusion = "确认组（留出种子与新种子 `fresh` 各一张）只确认调参种子选中的格（第 30b 节）：两组上该格都 possible ≤ 13 / 激活人年且 likely 一致才采纳，"
                + "否则不采纳（生产只给 likely）。"
        } else if isHoldout {
            conclusion = "留出种子只确认调参种子选中的格（第 30.1 节）：该格 possible ≤ 13 / 激活人年且 likely 一致才采纳，否则不采纳（生产只给 likely）。"
        } else if let choice = offSignalChoice(verdicts) {
            conclusion = "按预注册选中：**\(choice.label)**（待留出种子确认）。"
        } else {
            conclusion = "没有可行格：不采纳，生产只给 likely（红事件期），possible 恒不出。"
        }
        let tie = secondPass ? "取 θ 大的、再取「同一通道」、再取门「不算」。" : "取 θ 大的、再取「同一通道」。"
        return table(["设置", "早期命中（目标）", "possible ≤ \(limit) / 激活人年", "likely 一致", "可行"], rows) + "\n"
            + "目标 = 感染簇早期命中最大；与最大值差 < 1 个百分点算平局，" + tie + conclusion + "\n\n"
    }
}
