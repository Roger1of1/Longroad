import Foundation
import ModelEngine

/// 第 22 节的预注册网格（阶段 7 Task 12，V 表；`--menstrual-grid`）的排版。只排版与按 `MenstrualVariantSelection` 判定，不做别的判断。
extension ReplayReport {

    public static func menstrualGrid(_ result: MenstrualVariantGrid.Result, command: String) -> String {
        let prefix = Section.p7MenstrualGrid.headingPrefix
        var out = ""
        out += "### \(prefix)A. 运行信息\n\n"
        out += "- 引擎 `ModelEngine` \(ModelEngine.version)；生成命令 `\(command)`\n"
        out += "- 调参种子 \(result.tuningConfiguration.populationSeeds.map(String.init).joined(separator: "、"))，"
            + "每个种子 \(result.tuningConfiguration.usersPerSeed) 人"
        if let holdout = result.holdoutConfiguration {
            out += "；留出种子 \(holdout.populationSeeds.map(String.init).joined(separator: "、"))，每个种子 \(holdout.usersPerSeed) 人"
        }
        out += "；AR(1) 校准 \(result.tuningConfiguration.calibrationSimulations) 条模拟路径\n"
        out += "- 场景：空假设（生产口径）与急性注入；每格让引擎整段重跑（`UserReplay.run(menstrual:)`）\n"
        out += "- 格：" + result.variants.map { "\($0.id) = \($0.title)" }.joined(separator: "；") + "\n"
        out += "- 预注册于计划 Task 12，未改动；执行口径（约束的比较、平局次序、Q2 假设只报告）见裁定 R-P7-M8、R-P7-M9\n\n"

        out += summaryTable(result.tuning, variants: result.variants, heading: "### \(prefix)B. 调参种子：各格的预算量与预注册约束\n\n")
        if !result.holdout.isEmpty {
            out += summaryTable(result.holdout, variants: result.variants, heading: "### \(prefix)C. 留出种子：同一批格原样重跑（只确认，不选）\n\n")
        }

        out += "### \(prefix)D. 预注册选择与采纳判定\n\n"
        let selected = result.selected
        out += "- 预注册选择（调参种子，只在 M1–M4 里选）：\(selected.map { "**\($0.id)**（\($0.title)）" } ?? "**没有可行格**")\n"
        if let control = result.tuning[.control] {
            for variant in MenstrualVariant.candidates {
                guard let tally = result.tuning[variant] else { continue }
                let failed = MenstrualVariantSelection.constraints(tally, control: control)
                    .filter { !$0.value }.map(\.key).sorted { $0.rawValue < $1.rawValue }
                out += "  - \(variant.id)：\(failed.isEmpty ? "全部约束成立" : "不成立：" + failed.map(\.title).joined(separator: "、"))"
                    + "；目标（有记录女性检出）\(percent1(MenstrualVariantSelection.trackedDetection(tally)))\n"
            }
        }
        let counterfactual = result.selectedWithoutPrecision
        out += "- 审查材料（不是选择）：去掉「激素避孕组 LUTEAL 精确率 ≥ 0.9」一条后会选 "
            + "\(counterfactual.map { "\($0.id)（\($0.title)）" } ?? "没有可行格")\n"
        for (label, variant) in [("预注册选中", selected), ("去掉精确率一条后", counterfactual)] {
            guard let variant, variant != selected || label == "预注册选中" else { continue }
            for (setLabel, tallies, isHoldout) in [("调参", result.tuning, false), ("留出", result.holdout, true)] {
                guard let tally = tallies[variant], let control = tallies[.control] else { continue }
                let budgets = MenstrualVariantSelection.budgets(tally, control: control, isHoldout: isHoldout)
                out += "- \(label) \(variant.id) 的采纳预算（\(setLabel)种子）："
                    + budgets.map { "\($0.title) \($0.passed ? "✓" : "✗")" }.joined(separator: "；") + "\n"
            }
        }
        out += "\n"

        out += "### \(prefix)E. V 表：各格按记录状态 × 真实相位（调参种子）\n\n"
        out += cycleCells(result.tuning, variants: result.variants.filter { $0.statusSource == .notRead })
        if !result.holdout.isEmpty {
            out += "### \(prefix)F. V 表：各格按记录状态 × 真实相位（留出种子）\n\n"
            out += cycleCells(result.holdout, variants: result.variants.filter { $0.statusSource == .notRead })
        }
        return out
    }

    /// 各格一行：全人群与各记录状态的红色事件率、检出、推送、长期、行为、失效用户、LUTEAL 标签准确度与预注册约束。
    static func summaryTable(
        _ tallies: [MenstrualVariant: MenstrualVariantTally], variants: [MenstrualVariant], heading: String
    ) -> String {
        guard let control = tallies[.control] else { return "" }
        var out = heading
        out += "| 格 | 红色 / 人年 | 男 | 女·有记录 | 女·未记录 | 女·激素避孕 | 感染检出 | 有记录检出 | 推送 / 人年 | 长期 | 行为 | 失效用户 "
            + "| 有记录 LUTEAL 精确 / 召回 | 避孕组 LUTEAL 夜 / 精确 | 约束 |\n"
        out += "|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|\n"
        for variant in variants.sorted() {
            guard let tally = tallies[variant] else { continue }
            let tracked = tally.detection(.femaleTracked)
            let trackedLabels = tally.lutealLabels(.femaleTracked)
            let hormonalLabels = tally.lutealLabels(.femaleHormonal)
            let constraints = MenstrualVariantSelection.constraints(tally, control: control)
            let constraintText = variant == .control
                ? "—"
                : MenstrualVariantSelection.Constraint.allCases.map { (constraints[$0] ?? false) ? "✓" : "✗" }.joined()
            let trackedRate: Double? = tracked.total > 0 ? Double(tracked.detected) / Double(tracked.total) : nil
            let hormonalPrecision: String = hormonalLabels.labeled > 0 ? percent(hormonalLabels.precision) : "—"
            var cells: [String] = [variant.id]
            cells.append(fixed(tally.redEventRate, 3))
            cells.append(fixed(tally.redEventRate(.male)))
            cells.append(fixed(tally.redEventRate(.femaleTracked)))
            cells.append(fixed(tally.redEventRate(.femaleUntracked)))
            cells.append(fixed(tally.redEventRate(.femaleHormonal)))
            cells.append("\(tally.infections.detected)/\(tally.infections.total)（\(percent1(tally.detection))）")
            cells.append("\(tracked.detected)/\(tracked.total)（\(percent1(trackedRate))）")
            cells.append(fixed(tally.pushRate))
            cells.append(fixed(tally.longTermRate))
            cells.append(fixed(tally.behaviorRate))
            cells.append("\(tally.numericallyBrokenUsers)")
            cells.append("\(percent(trackedLabels.precision)) / \(percent(trackedLabels.recall))")
            cells.append("\(hormonalLabels.labeled) / \(hormonalPrecision)")
            cells.append(constraintText)
            out += "| " + cells.joined(separator: " | ") + " |\n"
        }
        out += "\n约束列依次为：" + MenstrualVariantSelection.Constraint.allCases.map(\.title).joined(separator: "；")
            + "（对照同一组种子上的 V0，未取整的点估计）。红色 / 人年按确认层激活人年，各记录状态同口径；推送 = 红色事件 + 含误报的周报；"
            + "有记录检出 = 有记录女性（自然周期与宫内节育器）的感染簇。\n\n"
        return out
    }

    /// 各格的 V 表分格：红色事件 / 人年、黄簇 / 人年、感染检出。
    static func cycleCells(_ tallies: [MenstrualVariant: MenstrualVariantTally], variants: [MenstrualVariant]) -> String {
        let ordered = variants.sorted()
        let cells = Set(ordered.flatMap { tallies[$0]?.cyclePhases.cells.keys.map { $0 } ?? [] }).sorted()
        let redHeads: [String] = ordered.map { "\($0.id) 红色" }
        let yellowHeads: [String] = ordered.map { "\($0.id) 黄簇" }
        let detectionHeads: [String] = ordered.map { "\($0.id) 检出" }
        let heads: [String] = ["记录状态·真实相位", "确认层人年"] + redHeads + yellowHeads + detectionHeads
        var out = "| " + heads.joined(separator: " | ") + " |\n"
        out += "|---|---|" + String(repeating: "---|", count: ordered.count * 3) + "\n"
        for cell in cells {
            let years = tallies[.control]?.cyclePhases.cells[cell].map { Double($0.cusumDays) / 365.25 }
            var row = "| \(cell.title) | \(fixed(years, 1)) |"
            for variant in ordered {
                let counts = tallies[variant]?.cyclePhases.cells[cell]
                row += " \(fixed(counts.flatMap { NullTally.rate($0.redEvents, perDays: $0.cusumDays) })) |"
            }
            for variant in ordered {
                let counts = tallies[variant]?.cyclePhases.cells[cell]
                row += " \(fixed(counts.flatMap { NullTally.rate($0.yellowClusters, perDays: $0.acuteRulesDays) })) |"
            }
            for variant in ordered {
                let counts = tallies[variant]?.cyclePhases.cells[cell]
                row += " \(counts.map { "\($0.infectionsDetected)/\($0.infections)" } ?? "—") |"
            }
            out += row + "\n"
        }
        out += "\n真实相位是实验室真值（排卵夜起到下次开始前为黄体）；红色事件按事件首个红色夜、黄簇按簇首夜、感染按簇首夜的相位归格。"
            + "确认层人年取 V0（各格的激活天相同）。\n\n"
        return out
    }
}
