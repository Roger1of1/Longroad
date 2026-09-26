import Foundation
import ModelEngine

/// AE 表（阶段 7 Task 10）：A3 预注册网格的全部候选行（调参种子上逐阶段选、留出种子上原样确认），诊断与亚组。
extension ReplayReport {

    /// 生成段（嵌在 `Section.p7AcuteGrid` 的两个标记之间）。
    public static func acuteVariantGrid(_ result: AcuteVariantGrid.Result, command: String) -> String {
        let prefix = Section.p7AcuteGrid.headingPrefix
        var out = ""
        out += gridRunInfo(result, command: command)
        out += gridSelectionTable(result)
        out += gridHoldoutTable(result)
        out += gridDiagnostics(result)
        out += gridSubgroups(result)
        return out.replacingOccurrences(of: "### ", with: "### \(prefix)")
    }

    // MARK: - 运行信息与选择过程

    static func gridRunInfo(_ result: AcuteVariantGrid.Result, command: String) -> String {
        let tuning = result.tuningConfiguration
        let seeds = tuning.populationSeeds.map(String.init).joined(separator: "、")
        let holdoutSeeds = result.holdoutConfiguration.map { $0.populationSeeds.map(String.init).joined(separator: "、") } ?? "未跑"
        let users = tuning.populationSeeds.count * tuning.usersPerSeed
        var winners: [String] = []
        for stage in 1...3 {
            if let winner = result.winners[stage] {
                winners.append("阶段 \(stage)：**\(winner.id)**（\(winner.summary)）")
            } else if result.variants.contains(where: { $0.stage == stage }) {
                winners.append("阶段 \(stage)：**没有满足约束的格**——网格到此为止")
            }
        }
        return """
        ### A. 运行信息与选择过程

        - 引擎 `ModelEngine` \(ModelEngine.version)（默认 `AcuteTuning.production` = 现行，未改）；生成命令 `\(command)`
        - 调参种子 \(seeds)、留出种子 \(holdoutSeeds)，每组 \(users) 人、每人 \(tuning.dayRange.lowerBound)–\(tuning.dayRange.upperBound) 夜，\
        \(tuning.population.title)；AR(1) 校准 \(tuning.calibrationSimulations) 条；每格让引擎在生产口径空跑与急性注入上整段重跑
        - 预注册于计划 Task 10，未改动（网格、目标、约束、平局规则；平局的细化与「某阶段无可行格即停」见裁定 R-P7-C4、按未取整的点估计判见 R-P7-C5）。\
        阶段 1、2 的推送 = 本格红色事件 + 现行的误报周报（\(fixed(result.legacyFindingWeekRate)) / 人年）；阶段 3 = 本格自己的空跑
        - 赢家：\(winners.joined(separator: "；"))
        - 交互作用的风险：每阶段只把赢家带到下一阶段，没有跑全因子（18 × 6 × 8）；留出种子兜底（计划附录 C 第 3 条）。


        """
    }

    /// 调参种子：全部候选行。
    static func gridSelectionTable(_ result: AcuteVariantGrid.Result) -> String {
        let rows = result.variants.map { variant -> [String] in
            guard let tally = result.tuning[variant.tuning] else { return [variant.id] }
            let push = AcuteVariantSelection.pushRate(
                for: tally, stage: variant.stage, legacyFindingWeekRate: result.legacyFindingWeekRate
            )
            let feasible = AcuteVariantSelection.isFeasible(
                tally, stage: variant.stage, legacyFindingWeekRate: result.legacyFindingWeekRate
            )
            let isWinner = result.winners[variant.stage] == variant
            return [
                isWinner ? "**\(variant.id)**" : variant.id,
                variant.summary,
                "\(variant.tuning.changesFromLegacy)",
                fixed(tally.redEventRate),
                fixed(push),
                fixed(tally.pushRate),
                detectionCell(tally.infections),
                fixed(tally.longTermRate),
                fixed(tally.behaviorRate),
                "\(tally.numericallyBrokenUsers)",
                variant.stage == 0 ? "—" : (feasible ? "是" : "否"),
                isWinner ? "赢家" : "",
            ]
        }
        return "### B. 调参种子：全部候选行（目标 = 感染检出最大；约束 = 红色事件 ≤ 3.00、推送 ≤ 6.0）\n\n"
            + table(
                [
                    "编号", "变体", "改动数", "红色事件 / 人年", "推送（选择用）", "推送（本格空跑）", "感染检出（95% 区间）",
                    "长期 / 人年", "行为 / 人年", "数值失效用户", "满足约束", "",
                ],
                rows
            )
            + "\n红色事件 7 天合并、按确认层激活人年；推送 = 红色事件 + 含误报的周报（结论表口径）。感染检出 = 急性注入里感染簇被确认层红色检出"
            + "（窗 = 簇首夜至簇末 + 2 夜），各格面对同一批簇。改动数 = 相对现行（2.11.0）改了几处：刻度、每个设了的下限、φ、校准、R1 补喂、"
            + "R1 判据、门各算一处。数值失效用户 = 空跑或急性注入里某特征的 DLM 至少一天没有输出（O 表口径）。\n\n"
    }

    /// 留出种子：同一批格原样重跑（只确认）。
    static func gridHoldoutTable(_ result: AcuteVariantGrid.Result) -> String {
        guard !result.holdout.isEmpty else { return "" }
        let rows = result.variants.map { variant -> [String] in
            guard let tally = result.holdout[variant.tuning] else { return [variant.id] }
            return [
                result.winners[variant.stage] == variant ? "**\(variant.id)**" : variant.id,
                fixed(tally.redEventRate),
                fixed(tally.pushRate),
                detectionCell(tally.infections),
                fixed(tally.longTermRate),
                fixed(tally.behaviorRate),
                "\(tally.numericallyBrokenUsers)",
            ]
        }
        return "### C. 留出种子：同一批格（只确认、不选；T11 的采纳门槛：红色 ≤ 3.15、感染检出 ≥ 现行、推送 ≤ 6.0、长期 ≤ 2）\n\n"
            + table(
                ["编号", "红色事件 / 人年", "推送（本格空跑）", "感染检出（95% 区间）", "长期 / 人年", "行为 / 人年", "数值失效用户"], rows
            )
            + "\n留出种子上的每一格都是用调参种子选出的阶段路径原样重跑的；选择只看 B 表。\n\n"
    }

    /// 诊断：干净夜 z 的刻度、逐人红色、φ、实际 ARL0（计划 Task 10「同表另报」）。
    static func gridDiagnostics(_ result: AcuteVariantGrid.Result) -> String {
        let rows = result.variants.map { variant -> [String] in
            guard let tally = result.tuning[variant.tuning] else { return [variant.id] }
            let sd = { (channel: AcuteChannel) in fixed(tally.zMoments[channel]?.sd) }
            let perUser = tally.perUserRedRates.sorted()
            let arl = tally.perUserARL0.sorted()
            return [
                variant.id,
                sd(.sleepRHR), sd(.respiratoryRate), sd(.skinTemp), sd(.lnRMSSD),
                percent(tally.zMoments[.sleepRHR]?.beyondTwoShare),
                percent(tally.zMoments[.respiratoryRate]?.beyondTwoShare),
                fixed(quantile(perUser, 0.9)),
                fixed(quantile(tally.phiBiases.sorted(), 0.5)),
                fixed(tally.pooledARL0, 0),
                fixed(quantile(arl, 0.5), 0),
                detectionCell(tally.vaccines),
            ]
        }
        return "### D. 调参种子：诊断（干净夜 z 的 SD 目标约 1.1，只报告、不作约束）\n\n"
            + table(
                [
                    "编号", "z-SD 睡眠 RHR", "z-SD 呼吸率", "z-SD 皮温", "z-SD ln rMSSD", "RHR z ≥ 2", "RR z ≥ 2", "逐人红色 P90",
                    "φ̂ − 真 φ 中位", "实际 ARL0（合并）", "实际 ARL0（逐人中位）", "疫苗簇红色",
                ],
                rows
            )
            + "\n干净夜 = 有效标签不含 R0 / EXOGENOUS / TRANSIENT_IMMUNE、有该通道的基线 z（AB 表同一口径，z 不裁）。φ̂ = 该用户空跑里各次校准"
            + "所用 φ 的中位，减去生成它的真 φ（特质），取用户中位。实际 ARL0 = 校准日次日起到第一次越阈的暴露天数 ÷ 越阈次数（截尾到下一次校准）；"
            + "设计值 120 天。疫苗簇红色是无意义推送的一种（疫苗反应不是病），越低越好。\n\n"
    }

    /// 亚组：现行与选中的组合按记录状态 × 真实相位（V 表口径）。
    static func gridSubgroups(_ result: AcuteVariantGrid.Result) -> String {
        var columns: [(title: String, tally: AcuteVariantTally?)] = [("现行·调参", result.tuning[.legacy])]
        if let selected = result.selected {
            columns.append(("\(selected.id)·调参", result.tuning[selected.tuning]))
        }
        if !result.holdout.isEmpty {
            columns.append(("现行·留出", result.holdout[.legacy]))
            if let selected = result.selected {
                columns.append(("\(selected.id)·留出", result.holdout[selected.tuning]))
            }
        }
        let cells = Set(columns.flatMap { $0.tally?.cyclePhases.cells.keys.map { $0 } ?? [] }).sorted()
        guard !cells.isEmpty else { return "" }
        let rows = cells.map { cell -> [String] in
            [cell.title] + columns.flatMap { column -> [String] in
                let counts = column.tally?.cyclePhases.cells[cell] ?? CyclePhaseCounts()
                return [
                    fixed(NullTally.rate(counts.redEvents, perDays: counts.cusumDays)),
                    counts.infections > 0
                        ? "\(counts.infectionsDetected)/\(counts.infections)（\(percent(share(counts.infectionsDetected, of: counts.infections)))）"
                        : "—",
                ]
            }
        }
        let header = ["记录状态·真实相位"] + columns.flatMap { ["\($0.title) 红色事件 / 人年", "\($0.title) 感染检出"] }
        return "### E. 亚组：性别 × 记录状态 × 真实相位（V 表口径；现行与预注册选出的组合）\n\n"
            + table(header, rows)
            + "\n红色事件按事件首个红色夜的相位归格（每激活人年）；感染检出按簇首夜的相位。格小（激素避孕、无相位）时区间很宽，只看方向。\n\n"
    }

    static func detectionCell(_ tally: DetectionTally) -> String {
        guard tally.total > 0 else { return "—" }
        let interval = wilsonInterval(successes: tally.detected, total: tally.total)
        return "\(tally.detected)/\(tally.total) = \(percent(tally.rate))" + (interval.map { "（\(percentRange($0))）" } ?? "")
    }
}
