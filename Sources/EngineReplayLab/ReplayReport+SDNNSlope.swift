import Foundation
import ModelEngine

/// 车道 I T38 一格的预注册判定（车道 I 计划 T38 节）。
public struct SDNNSlopeVerdict: Sendable, Equatable {
    public let variant: SDNNSlopeVariant
    /// 目标：与 WHOOP 同档的覆盖。
    public let coverage: Double?
    /// (i) 反向率 ≤ 5%。
    public let oppositeHeld: Bool
    /// (ii) 翻档 ≤ 1.5 × 同一批人 WHOOP 的翻档 / 激活人年。
    public let flipsHeld: Bool
    /// (iii) 空跑 Care 占比 ≤ 同一批人 WHOOP 的 + 5 个百分点。
    public let careHeld: Bool

    public var feasible: Bool { oppositeHeld && flipsHeld && careHeld }
}

/// 第 29 节（T38）：只有 SDNN 的表的坡度变体。AN 表 = 各种取档对同一用户 WHOOP 档位的对照与爬坡痕迹；AN2 = 预注册判定。
extension ReplayReport {

    /// 预注册的三条约束的界。
    static let sdnnOppositeLimit = 0.05
    static let sdnnFlipsMultiple = 1.5
    static let sdnnCareMargin = 0.05

    /// `--preset apple-slope` / `apple-slope-holdout` 的生成段：运行信息 + AN + AN2。
    public static func appleSlopeMarkdown(_ results: ReplayResults, command: String, section: Section) -> String {
        let isHoldout = section == .p7AppleSlopeHoldout
        let tally = results.sdnnSlope
        let out = runInfo(results, command: command)
            + "### AN. T38：只有 SDNN 的表的坡度——与 WHOOP 同档、翻档、爬坡（预注册：车道 I 计划 T38）\n\n" + sdnnSlopeTable(tally)
            + "### AN2. T38 判定\n\n" + sdnnSlopeVerdictTable(tally, isHoldout: isHoldout)
        return section.headingPrefix.isEmpty ? out : out.replacingOccurrences(of: "### ", with: "### \(section.headingPrefix)")
    }

    static func sdnnSlopeTable(_ tally: SDNNSlopeTally) -> String {
        func ramp(_ counts: SDNNSlopeCounts, _ kind: EffectOutcome.Kind) -> String {
            let outcomes = counts.ramps.filter { $0.kind == kind }
            guard !outcomes.isEmpty else { return "—" }
            let delays = outcomes.compactMap(\.entryDelay).map(Double.init).sorted()
            let share = Double(delays.count) / Double(outcomes.count)
            return percent(share) + "（\(delays.count)/\(outcomes.count)；" + (quantile(delays, 0.5).map { fixed($0, 0) + " 夜" } ?? "—") + "）"
        }
        func row(_ title: String, users: Int, _ counts: SDNNSlopeCounts) -> [String] {
            [
                title,
                String(users),
                percent1(counts.matchedCoverage) + "（\(counts.matchedNights)/\(counts.whoopTierNights)）",
                percent(counts.tierShare),
                percent1(counts.oppositeRate),
                fixed(counts.flipsPerActiveYear, 1),
                percent(counts.careShare),
                ramp(counts, .hrvDecline),
                ramp(counts, .hrvFastDecline),
                ramp(counts, .hrvRise),
            ]
        }
        let rows = [
            row("WHOOP 口径（参照，同一批人）", users: tally.sdnnUsers, tally.whoop),
            row("Apple 生产（ModelEngine \(ModelEngine.version)）", users: tally.sdnnUsers, tally.current),
        ] + SDNNSlopeVariant.grid.map { variant in
            row("Apple · " + variant.label, users: tally.sdnnUsers, tally.variants[variant] ?? SDNNSlopeCounts())
        } + [row("参照：Series 12 / Ultra 4 的 Apple RMSSD（生产）", users: tally.series12Users, tally.series12)]
        let reproduction = tally.reproductionDays > 0
            ? "\(tally.reproducedDays)/\(tally.reproductionDays)（" + percent1(Double(tally.reproducedDays) / Double(tally.reproductionDays)) + "）"
            : "—"
        return table(
            [
                "取档", "用户", "与 WHOOP 同档的覆盖", "有档的天", "反向率", "翻档 / 激活人年", "空跑 Care 占比",
                "−0.12 × 8 周进入 Care", "−0.24 × 8 周进入 Care", "+0.12 × 8 周进入 Go",
            ],
            rows
        ) + "\n"
            + "只数只有 SDNN 的机型的用户（Series 8–11 / Ultra 1–3、SE），最后一行是 Series 12 用户的参照。同档覆盖 = 两边同档的夜 ÷ WHOOP 有档的夜"
            + "（按生活计划夜配对，没戴的夜算没对上）；反向率 = 两边都有档的夜里一边 Go、另一边 Care 的占比；有档的天、Care 占比与翻档只数 SWC 层激活的天。"
            + "爬坡列 = 注入开始后 8 周内出现目标档的用户占比（括号：人数、延迟中位，只看出现的）。变体只把只有 SDNN 的夜的 ln rMSSD 换成 ln SDNN、"
            + "在同一份 Apple 轨迹上离线重算 SWC 带与持续带（`SDNNSlopeVariant`）；急性、确认、长期层与推送不变。「Apple 生产」一行：ModelEngine 2.16.0 之前"
            + "只有 SDNN 的表没有坡度档（预注册的对照「现行」）；2.16.0 起生产读 ln SDNN（T38 第二部分，f 0.20 · g 1），这一行与那一格逐位相同。离线重算自检（WHOOP 口径、ln rMSSD、"
            + "生产下限，与引擎的生产档位逐日相同的天）：\(reproduction)。\n\n"
    }

    /// 各格的判定（顺序同 `SDNNSlopeVariant.grid`）。
    static func sdnnSlopeVerdicts(_ tally: SDNNSlopeTally) -> [SDNNSlopeVerdict] {
        let whoopFlips = tally.whoop.flipsPerActiveYear
        let whoopCare = tally.whoop.careShare
        return SDNNSlopeVariant.grid.map { variant in
            let counts = tally.variants[variant] ?? SDNNSlopeCounts()
            return SDNNSlopeVerdict(
                variant: variant,
                coverage: counts.matchedCoverage,
                oppositeHeld: (counts.oppositeRate ?? 1) <= sdnnOppositeLimit,
                flipsHeld: whoopFlips.map { (counts.flipsPerActiveYear ?? .infinity) <= sdnnFlipsMultiple * $0 } ?? false,
                careHeld: whoopCare.map { (counts.careShare ?? 1) <= $0 + sdnnCareMargin } ?? false
            )
        }
    }

    /// 预注册的选格：可行格里同档覆盖最大；与最大值差 < 1 个百分点的算平局，取 f 大的、再取 g 大的。没有可行格为 nil。
    static func sdnnSlopeChoice(_ verdicts: [SDNNSlopeVerdict]) -> SDNNSlopeVariant? {
        let feasible = verdicts.filter(\.feasible)
        guard let best = feasible.compactMap(\.coverage).max() else { return nil }
        return feasible.filter { ($0.coverage ?? 0) > best - 0.01 }.map(\.variant).max()
    }

    static func sdnnSlopeVerdictTable(_ tally: SDNNSlopeTally, isHoldout: Bool) -> String {
        func mark(_ passed: Bool) -> String { passed ? "过" : "**不过**" }
        let verdicts = sdnnSlopeVerdicts(tally)
        let rows = verdicts.map { verdict -> [String] in
            [
                verdict.variant.label, percent1(verdict.coverage), mark(verdict.oppositeHeld), mark(verdict.flipsHeld),
                mark(verdict.careHeld), verdict.feasible ? "可行" : "—",
            ]
        }
        let conclusion: String
        if isHoldout {
            conclusion = "留出种子只确认调参种子选中的格（第 29.1 节）：该格 (i)–(iii) 全过才采纳（进生产要第二部分：引擎 +1），否则不采纳。"
        } else if let choice = sdnnSlopeChoice(verdicts) {
            conclusion = "按预注册选中：**\(choice.label)**（待留出种子确认）。"
        } else {
            conclusion = "没有可行格：不采纳，只有 SDNN 的表坡度保持朦胧（现状），报告写明原因。"
        }
        return table(["格", "同档覆盖（目标）", "(i) 反向 ≤ 5%", "(ii) 翻档 ≤ 1.5 × WHOOP", "(iii) Care ≤ WHOOP + 5 点", "可行"], rows)
            + "\n"
            + "WHOOP 参照（同一批人）：翻档 \(fixed(tally.whoop.flipsPerActiveYear, 1)) / 激活人年、空跑 Care 占比 \(percent(tally.whoop.careShare))。"
            + "目标 = 与 WHOOP 同档的覆盖最大；与最大值差 < 1 个百分点算平局，取带宽下限 f 大的、再取样本数门 g 大的。" + conclusion + "\n\n"
    }
}
