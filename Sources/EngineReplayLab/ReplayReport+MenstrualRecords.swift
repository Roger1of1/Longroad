import Foundation
import ModelEngine

/// 第 21 节 21.Q（阶段 7 Task 12 第二次预注册，裁定 R-P7-M13；`--menstrual-grid-2`）的排版。只排版与按 `MenstrualRecordsSelection` 判定。
extension ReplayReport {

    public static func menstrualRecordsGrid(_ result: MenstrualRecordsGrid.Result, command: String) -> String {
        let prefix = Section.p7MenstrualRecords.headingPrefix
        let shares = MenstrualVariant.healthRecordShares
        var out: String = menstrualRecordsRunInformation(result, command: command, prefix: prefix, shares: shares)

        // 子节字母按出现顺序排（确认种子没跑时少两张表，字母照样连续）。
        let letters = Array("BCDEFGHIJK")
        var letterIndex = 0
        func nextHeading(_ title: String) -> String {
            defer { letterIndex += 1 }
            return "### \(prefix)\(letters[letterIndex]). \(title)\n\n"
        }
        for share in shares {
            out += recordsSummaryTable(
                result.selection[share] ?? [:], share: share,
                heading: nextHeading("选择种子、p = \(fixed(share, 1))：各格的预算量与预注册约束")
            )
        }
        if !result.confirmation.isEmpty {
            for share in shares {
                out += recordsSummaryTable(
                    result.confirmation[share] ?? [:], share: share,
                    heading: nextHeading("确认种子、p = \(fixed(share, 1))：同一批格原样重跑（只确认，不选）")
                )
            }
        }

        out += nextHeading("预注册选择与采纳判定")
        out += menstrualRecordsVerdict(result, shares: shares)

        out += nextHeading("激素避孕者按记没记避孕方式（选择种子）")
        out += hormonalLoggingTable(result.selection)
        out += nextHeading("V 表：各格按记录状态 × 真实相位（选择种子、p = \(fixed(MenstrualRecordsSelection.selectionShare, 1))）")
        let cells = result.selection[MenstrualRecordsSelection.selectionShare] ?? [:]
        out += cycleCells(cells, variants: cells.keys.sorted())
        return out
    }

    /// Section A of 21.Q (the run's information), moved out of `menstrualRecordsGrid` statement for statement: one function
    /// body held so many string concatenations that its type-check passed the guard's limit for a function body
    /// (`tools/linux-check`; 6.3 to 8.8 s against 6 s on 13 November 2026). Only statements moved; the output is byte-identical.
    private static func menstrualRecordsRunInformation(
        _ result: MenstrualRecordsGrid.Result, command: String, prefix: String, shares: [Double]
    ) -> String {
        var out = ""
        out += "### \(prefix)A. 运行信息\n\n"
        out += "- 引擎 `ModelEngine` \(ModelEngine.version)；生成命令 `\(command)`\n"
        // Typed steps and one piece a statement (14 November 2026): the chained concatenations below still took 6.5 s to
        // type-check on a busy machine after the move. The pieces and their order are the same; the output is byte-identical.
        let selectionSeeds: [String] = result.selectionConfiguration.populationSeeds.map(String.init)
        let selectionSeedList: String = selectionSeeds.joined(separator: "、")
        out += "- 选择种子 \(selectionSeedList)，"
        out += "每个种子 \(result.selectionConfiguration.usersPerSeed) 人"
        if let confirmation = result.confirmationConfiguration {
            let confirmationSeeds: [String] = confirmation.populationSeeds.map(String.init)
            let confirmationSeedList: String = confirmationSeeds.joined(separator: "、")
            out += "；确认种子 \(confirmationSeedList)，每个种子 \(confirmation.usersPerSeed) 人"
        }
        out += "；AR(1) 校准 \(result.selectionConfiguration.calibrationSimulations) 条模拟路径\n"
        out += "- 场景：空假设（生产口径）与急性注入；每格让引擎整段重跑（`UserReplay.run(menstrual:reproductiveStatus:)`）；V0 读不到生殖区间，"
        out += "两档下引擎输出相同，只按「记没记」分组不同\n"
        var handlings: [String] = []
        for (offset, handling) in MenstrualHandling.allCases.enumerated() {
            handlings.append("Q\(offset + 1) = 新相位 · \(handling.rawValue)")
        }
        let handlingList: String = handlings.joined(separator: "；")
        let shareTexts: [String] = shares.map { fixed($0, 1) }
        let shareList: String = shareTexts.joined(separator: " 与 ")
        out += "- 格：V0 = \(MenstrualVariant.control.title)；"
        out += handlingList
        out += "；生殖区间按健康 app 记录读到：记经期的激素避孕 / 宫内节育器使用者以概率 p 记了避孕方式（p = "
        out += shareList
        out += "，两档都要过）\n"
        out += "- 预注册于计划 T12 第二次预注册（裁定 R-P7-M13），未改动\n\n"
        return out
    }

    /// The body of 21.Q's selection and adoption section (the caller adds its heading), moved out the same way.
    private static func menstrualRecordsVerdict(_ result: MenstrualRecordsGrid.Result, shares: [Double]) -> String {
        var out = ""
        let selected = result.selected
        out += "- 预注册选择（选择种子，只在 Q1–Q4 里选；两档都要可行，目标看 p = \(fixed(MenstrualRecordsSelection.selectionShare, 1))）："
            + "\(selected.map { "**\(recordsID($0))**（新相位 · \($0.rawValue)）" } ?? "**没有可行格**")\n"
        for handling in MenstrualHandling.allCases {
            var parts: [String] = []
            for share in shares {
                guard let cell = MenstrualRecordsSelection.cell(handling, share: share, in: result.selection) else {
                    parts.append("p = \(fixed(share, 1))：没有数")
                    continue
                }
                let failed = MenstrualRecordsSelection.constraints(cell.tally, control: cell.control)
                    .filter { !$0.value }.map(\.key).sorted { $0.rawValue < $1.rawValue }
                parts.append(
                    "p = \(fixed(share, 1))：" + (failed.isEmpty ? "全部约束成立" : "不成立：" + failed.map(\.title).joined(separator: "、"))
                        + "，目标（有记录女性检出）\(percent1(MenstrualVariantSelection.trackedDetection(cell.tally)))"
                )
            }
            out += "  - \(recordsID(handling))：" + parts.joined(separator: "；") + "\n"
        }
        if let selected, !result.confirmation.isEmpty {
            let checks = MenstrualRecordsSelection.confirmation(selected, in: result.confirmation)
            for share in shares {
                out += "- \(recordsID(selected)) 的采纳判定（确认种子、p = \(fixed(share, 1))）："
                    + checks.filter { $0.share == share }.map { "\($0.title) \($0.passed ? "✓" : "✗")" }.joined(separator: "；") + "\n"
            }
            let adopted = MenstrualRecordsSelection.adopted(result) != nil
            out += "- 结论：" + (adopted
                ? "**采纳 \(recordsID(selected))**——`MenstrualTuning.production` 改为锚定规则 + \(selected.rawValue)，`ModelEngine` +1，T34 的读取随之生效"
                : "**不采纳**——确认种子上有一条不成立，生产留 `.legacy`") + "\n"
        } else if selected == nil {
            out += "- 结论：**不采纳**——没有可行格，生产留 `.legacy`（T34 的读取随之不生效）\n"
        }
        out += "\n"
        return out
    }

    /// 处理 → 第二次预注册里的编号（Q1–Q4，按 `MenstrualHandling` 的声明顺序）。
    static func recordsID(_ handling: MenstrualHandling) -> String {
        "Q\((MenstrualHandling.allCases.firstIndex(of: handling) ?? 0) + 1)"
    }

    /// 一档记录比例下各格一行：全人群与各记录状态的红色、检出、推送、长期、行为、失效用户、LUTEAL 标签与七条约束。
    static func recordsSummaryTable(_ cells: MenstrualRecordsGrid.Cells, share: Double, heading: String) -> String {
        guard let control = cells[.control] else { return "" }
        var out = heading
        out += "| 格 | 红色 / 人年 | 男 | 女·有记录 | 女·未记录 | 女·激素避孕 | 感染检出 | 有记录检出 | 推送 / 人年 | 长期 | 行为 | 失效用户 "
            + "| 有记录 LUTEAL 精确 / 召回 | 避孕·记了 LUTEAL 夜 / 精确 | 避孕·没记 LUTEAL 夜 | 约束 |\n"
        out += "|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|\n"
        for variant in cells.keys.sorted() {
            guard let tally = cells[variant] else { continue }
            let tracked = tally.detection(.femaleTracked)
            let trackedLabels = tally.lutealLabels(.femaleTracked)
            let logged = tally.hormonalLutealLabels(logged: true)
            let unlogged = tally.hormonalLutealLabels(logged: false)
            let constraints = MenstrualRecordsSelection.constraints(tally, control: control)
            let constraintText = variant == .control
                ? "—"
                : MenstrualRecordsSelection.Constraint.allCases.map { (constraints[$0] ?? false) ? "✓" : "✗" }.joined()
            let trackedRate: Double? = tracked.total > 0 ? Double(tracked.detected) / Double(tracked.total) : nil
            var row: [String] = [variant == .control ? variant.id : "\(variant.id)（p = \(fixed(share, 1))）"]
            row.append(fixed(tally.redEventRate, 3))
            row.append(fixed(tally.redEventRate(.male)))
            row.append(fixed(tally.redEventRate(.femaleTracked)))
            row.append(fixed(tally.redEventRate(.femaleUntracked)))
            row.append(fixed(tally.redEventRate(.femaleHormonal)))
            row.append("\(tally.infections.detected)/\(tally.infections.total)（\(percent1(tally.detection))）")
            row.append("\(tracked.detected)/\(tracked.total)（\(percent1(trackedRate))）")
            row.append(fixed(tally.pushRate))
            row.append(fixed(tally.longTermRate))
            row.append(fixed(tally.behaviorRate))
            row.append("\(tally.numericallyBrokenUsers)")
            row.append("\(percent(trackedLabels.precision)) / \(percent(trackedLabels.recall))")
            row.append("\(logged.labeled) / \(logged.labeled > 0 ? percent(logged.precision) : "—")")
            row.append("\(unlogged.labeled)")
            row.append(constraintText)
            out += "| " + row.joined(separator: " | ") + " |\n"
        }
        out += "\n约束列依次为：" + MenstrualRecordsSelection.Constraint.allCases.map(\.title).joined(separator: "；")
            + "（对照同一组种子、同一档 p 的 V0，未取整的点估计）。V0 在两档下引擎输出相同，只是激素避孕者按这一档「记没记避孕方式」分组；"
            + "红色 / 人年按确认层激活人年；推送 = 红色事件 + 含误报的周报；有记录检出 = 有记录女性（自然周期与宫内节育器）的感染簇。\n\n"
        return out
    }

    /// 激素避孕者按记没记避孕方式：各档各格的红色 / 人年与 LUTEAL 夜。
    static func hormonalLoggingTable(_ grid: [Double: MenstrualRecordsGrid.Cells]) -> String {
        var out = "| 记录比例 | 格 | 记了：红色 / 人年 | 记了：LUTEAL 夜 | 没记：红色 / 人年 | 没记：LUTEAL 夜 |\n"
        out += "|---|---|---|---|---|---|\n"
        for share in MenstrualVariant.healthRecordShares {
            guard let cells = grid[share] else { continue }
            for variant in cells.keys.sorted() {
                guard let tally = cells[variant] else { continue }
                out += "| \(fixed(share, 1)) | \(variant.id) | \(fixed(tally.hormonalRedEventRate(logged: true))) | "
                    + "\(tally.hormonalLutealLabels(logged: true).labeled) | \(fixed(tally.hormonalRedEventRate(logged: false))) | "
                    + "\(tally.hormonalLutealLabels(logged: false).labeled) |\n"
            }
        }
        out += "\n激素避孕者里只有记经期的人有周期模型；「记了」的人读到一段从头到尾的避孕区间，按门控不建周期（LUTEAL 夜应为 0），"
            + "「没记」的人读到空区间、按自然周期的规则走（撤退性出血会被当成经期）。\n\n"
        return out
    }
}
