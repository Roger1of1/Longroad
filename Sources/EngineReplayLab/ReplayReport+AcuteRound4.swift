import Foundation
import ModelEngine

/// T11 第四轮（裁定 R-P7-C12）的生成段：三组种子上的 V₀ 与 18 格、逐条判定、亚组。
extension ReplayReport {

    public static func acuteRound4(_ result: AcuteRound4.Result, command: String) -> String {
        var out = ""
        out += round4RunInfo(result, command: command)
        out += round4Table(result.tuning, legacy: result.tuning[.legacy], result: result, title: "B. 调参种子（选择；可行 = 红 ≤ 3.0、推送 ≤ 6、长期 ≤ 2、失效 0）", feasibility: true)
        out += round4Table(result.holdout, legacy: result.holdout[.legacy], result: result, title: "C. 留出种子（确认；过关 = 红 ≤ 3.15、检出 ≥ V₀、推送 ≤ 6、长期 ≤ 2、失效 0）", feasibility: false)
        out += round4Table(result.fresh, legacy: result.fresh[.legacy], result: result, title: "D. 新种子 20261001–03（确认；同上）", feasibility: false)
        out += round4Decision(result)
        out += round4Subgroups(result)
        return out.replacingOccurrences(of: "### ", with: "### \(Section.p7AcuteRound4.headingPrefix)")
    }

    static func round4RunInfo(_ result: AcuteRound4.Result, command: String) -> String {
        func seeds(_ configuration: ReplayConfiguration) -> String {
            configuration.populationSeeds.map(String.init).joined(separator: "、")
        }
        let tuning = result.tuningConfiguration
        let decision: String
        switch result.decision {
        case .adoptWinner(let variant): decision = "**(i) 采纳第四轮赢家 \(variant.id)**（\(variant.summary)）"
        case .adoptFallback(let variant): decision = "**(ii) 采纳 \(variant.id)**（\(variant.summary)）"
        case .keepProduction: decision = "**(iii) 维持生产**（T10 作为基础设施照样合入）"
        }
        return """
        ### A. 运行信息与判定

        - 引擎 `ModelEngine` \(ModelEngine.version)（生产 = 现行，未改）；生成命令 `\(command)`
        - 调参种子 \(seeds(tuning))、留出种子 \(seeds(result.holdoutConfiguration))、新种子 \(seeds(result.freshConfiguration))，\
        每组 \(tuning.populationSeeds.count * tuning.usersPerSeed) 人、每人 \(tuning.dayRange.lowerBound)–\(tuning.dayRange.upperBound) 夜，\
        \(tuning.population.title)；AR(1) 校准 \(tuning.calibrationSimulations) 条；每格引擎在空跑与急性注入上整段重跑，V₀ 同批成对
        - 预注册：回放第 20.3 节与计划裁定 R-P7-C12（先于本轮任何回放提交），未改动
        - 第四轮赢家（只看调参种子）：\(result.winner.map { "**\($0.id)**（\($0.summary)）" } ?? "没有可行格")
        - 判定：\(decision)


        """
    }

    static func round4Table(
        _ tallies: [AcuteTuning: AcuteVariantTally], legacy: AcuteVariantTally?, result: AcuteRound4.Result, title: String,
        feasibility: Bool
    ) -> String {
        let rows = result.variants.map { variant -> [String] in
            guard let tally = tallies[variant.tuning] else { return [variant.id] }
            let verdict: String
            if variant.stage == 0 {
                verdict = "—"
            } else if feasibility {
                verdict = AcuteRound4.isFeasible(tally) ? "可行" : "否"
            } else {
                verdict = legacy.map { AcuteRound4.passesConfirmation(tally, legacy: $0) ? "过" : "否" } ?? "—"
            }
            let mark = variant == result.winner ? "**\(variant.id)**" : variant.id
            return [
                mark, variant.summary, fixed(tally.redEventRate), fixed(tally.pushRate), fixed(tally.longTermRate), fixed(tally.behaviorRate),
                "\(tally.numericallyBrokenUsers)", detectionCell(tally.infections),
                legacy.map { "\(tally.infections.detected - $0.infections.detected >= 0 ? "+" : "")\(tally.infections.detected - $0.infections.detected)" } ?? "—",
                detectionCell(tally.vaccines), verdict,
            ]
        }
        return "### \(title)\n\n"
            + table(
                [
                    "编号", "格", "红色事件 / 人年", "推送 / 人年", "长期 / 人年", "行为 / 人年", "数值失效用户", "感染检出（95% 区间）",
                    "检出 − V₀（簇）", "疫苗簇红色", feasibility ? "可行" : "过关",
                ],
                rows
            )
            + "\n推送 = 本格自己的空跑（红色事件 + 含误报的周报）。粗体编号是只在调参种子上选出的第四轮赢家。\n\n"
    }

    static func round4Decision(_ result: AcuteRound4.Result) -> String {
        var rows: [[String]] = []
        func add(_ label: String, _ variant: AcuteVariant?, _ tallies: [AcuteTuning: AcuteVariantTally]) {
            guard let variant, let tally = tallies[variant.tuning], let legacy = tallies[.legacy] else {
                rows.append([label, "—", "—", "—", "—", "—", "—", "—"])
                return
            }
            let red = tally.redEventRate ?? .infinity
            let pushes = tally.pushRate ?? .infinity
            let longTerm = tally.longTermRate ?? .infinity
            rows.append([
                label,
                "\(fixed(red)) \(red <= AcuteRound4.confirmationRedBudget ? "过" : "**不过**")",
                "\(tally.infections.detected) vs \(legacy.infections.detected) \(tally.infections.detected >= legacy.infections.detected ? "过" : "**不过**")",
                "\(fixed(pushes)) \(pushes <= AcuteVariantSelection.pushBudget ? "过" : "**不过**")",
                "\(fixed(longTerm)) \(longTerm <= AcuteRound4.longTermBudget ? "过" : "**不过**")",
                "\(tally.numericallyBrokenUsers) \(tally.numericallyBrokenUsers == 0 ? "过" : "**不过**")",
                AcuteRound4.passesConfirmation(tally, legacy: legacy) ? "**过**" : "**不过**",
                "V₀ 红 \(fixed(legacy.redEventRate))、推送 \(fixed(legacy.pushRate))",
            ])
        }
        let fallback = AcuteVariant.round4()[0]
        add("(i) 赢家 \(result.winner?.id ?? "—") · 留出", result.winner, result.holdout)
        add("(i) 赢家 \(result.winner?.id ?? "—") · 新种子", result.winner, result.fresh)
        add("(ii) \(fallback.id)（3-03、h × 1.00）· 新种子", fallback, result.fresh)
        add("参考：\(fallback.id) · 留出", fallback, result.holdout)
        return "### E. 逐条判定（按 (i) → (ii) → (iii) 的顺序取第一个成立的）\n\n"
            + table(["条件组", "红色 ≤ 3.15", "检出 ≥ V₀（簇）", "推送 ≤ 6", "长期 ≤ 2", "数值失效 0", "合计", "同组 V₀"], rows)
            + "\n"
    }

    static func round4Subgroups(_ result: AcuteRound4.Result) -> String {
        let shown = result.decision.adopted ?? result.winner ?? AcuteVariant.round4()[0]
        let columns: [(String, AcuteVariantTally?)] = [
            ("V₀·调参", result.tuning[.legacy]), ("\(shown.id)·调参", result.tuning[shown.tuning]),
            ("V₀·留出", result.holdout[.legacy]), ("\(shown.id)·留出", result.holdout[shown.tuning]),
            ("V₀·新种子", result.fresh[.legacy]), ("\(shown.id)·新种子", result.fresh[shown.tuning]),
        ]
        let cells = Set(columns.flatMap { $0.1?.cyclePhases.cells.keys.map { $0 } ?? [] }).sorted()
        guard !cells.isEmpty else { return "" }
        let rows = cells.map { cell -> [String] in
            [cell.title] + columns.flatMap { column -> [String] in
                let counts = column.1?.cyclePhases.cells[cell] ?? CyclePhaseCounts()
                return [
                    fixed(NullTally.rate(counts.redEvents, perDays: counts.cusumDays)),
                    counts.infections > 0 ? "\(counts.infectionsDetected)/\(counts.infections)" : "—",
                ]
            }
        }
        let header = ["记录状态·真实相位"] + columns.flatMap { ["\($0.0) 红色", "\($0.0) 检出"] }
        return "### F. 亚组：性别 × 记录状态 × 真实相位（V 表口径；V₀ 与 \(shown.id)）\n\n" + table(header, rows)
            + "\n红色事件按事件首个红色夜的相位归格（每激活人年）；感染检出按簇首夜的相位。\n\n"
    }
}
