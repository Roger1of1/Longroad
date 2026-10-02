import Foundation
import ModelEngine

/// 第 32 节（阶段 7 Task 17，执行口径见计划 T17、裁定 R-P7-H9；`--long-term-inference`）：AC 表与判定。只排版与按
/// `LongTermInferenceSelection` 判定。
extension ReplayReport {

    public static func longTermInferenceMarkdown(
        _ result: LongTermInferenceGrid.Result, command: String, section: Section, selectedOnTuning: LongTermInferenceSettings? = nil
    ) -> String {
        let isHoldout = section == .p7LongTermInferenceHoldout
        let prefix = section.headingPrefix
        let configuration = result.configuration
        var out = "### \(prefix)A. 运行信息\n\n"
        out += "- 引擎 `ModelEngine` \(ModelEngine.version)；生成命令 `\(command)`\n"
        out += "- 种子 \(configuration.populationSeeds.map(String.init).joined(separator: "、"))，每个种子 \(configuration.usersPerSeed) 人；"
            + "AR(1) 校准 \(configuration.calibrationSimulations) 条模拟路径\n"
        out += "- 场景：空假设（生产口径）、空假设·只有噪声、慢变化（大幅度，取 VO2 max 下降）、缓慢 RHR 上升、ln rMSSD −0.12 / −0.24 / +0.12；"
            + "每个候选让引擎整段重跑（`UserReplay.run(longTermInference:)`）；C1、C2 连同比一起跑，同比的发现另数\n"
        out += "- 预注册于计划 T17（R-P7-H9），未改动\n\n"

        out += "### \(prefix)AC. T17：长期层推断的候选（五个慢变化的同方向检出与空跑预算）\n\n"
        out += longTermInferenceTable(result)
        out += "### \(prefix)AC2. T17 判定\n\n"
        out += longTermInferenceVerdict(result, isHoldout: isHoldout, selectedOnTuning: selectedOnTuning)
        return out
    }

    static func longTermInferenceTable(_ result: LongTermInferenceGrid.Result) -> String {
        guard let current = result.tallies[.production] else { return "" }
        let kinds = LongTermInferenceCounts.targets.map(\.kind)
        var out = "| 候选 | 缓慢 RHR 上升 | ln rMSSD −0.12 | ln rMSSD −0.24 | ln rMSSD +0.12 | VO2 max 下降 | 平均（目标） "
            + "| 空跑长期 / 人年 | 只有噪声 ln rMSSD / 人年 | 推送 / 人年 | 同比 / 人年 | 含同比的长期 | 含同比的推送 | 约束 |\n"
        out += "|---|---|---|---|---|---|---|---|---|---|---|---|---|---|\n"
        for settings in result.tallies.keys.sorted() {
            guard let counts = result.tallies[settings] else { continue }
            var cells = [settings.label]
            for kind in kinds {
                let tally = counts.detections[kind] ?? DetectionTally()
                cells.append("\(percent1(counts.detectionRate(kind)))（\(tally.detected)/\(tally.total)）")
            }
            cells.append(percent1(counts.meanDetection))
            cells.append(fixed(counts.longTermRate, 3))
            cells.append(fixed(counts.noiseHRVRate, 3))
            cells.append(fixed(counts.pushRate))
            cells.append(settings.yearOverYear ? fixed(counts.yearOverYearRate, 3) : "—")
            cells.append(settings.yearOverYear ? fixed(counts.longTermRateWithYearOverYear, 3) : "—")
            cells.append(settings.yearOverYear ? fixed(counts.pushRateWithYearOverYear) : "—")
            let constraints = LongTermInferenceSelection.constraints(counts, current: current)
            cells.append(LongTermInferenceSelection.Constraint.allCases.map { (constraints[$0] ?? false) ? "✓" : "✗" }.joined())
            out += "| " + cells.joined(separator: " | ") + " |\n"
        }
        out += "\n检出 = 效应开始后 112 夜内长期层报出同方向该特征 8 周发现的效应占比（第 16.G / 16.R 表口径，同比不算）；目标 = 五个率的不加权平均。"
            + "空跑长期 = 生产口径空跑的 8 周发现（四个特征、两个方向合计）/ 长期层激活人年；推送 = 红色事件 / 确认层激活人年 + 含误报的周报 / 行为层激活人年。"
            + "约束列依次为：" + LongTermInferenceSelection.Constraint.allCases.map(\.title).joined(separator: "；")
            + "（对照同一组种子上的 C0，未取整的点估计）。\n\n"
        return out
    }

    static func longTermInferenceVerdict(
        _ result: LongTermInferenceGrid.Result, isHoldout: Bool, selectedOnTuning: LongTermInferenceSettings?
    ) -> String {
        guard let current = result.tallies[.production] else { return "- C0 没有数，不判\n\n" }
        var out = ""
        let currentFeasible = LongTermInferenceSelection.isFeasible(current, current: current)
        out += "- C0（现行）" + (currentFeasible ? "本组种子上 (ii)–(iv) 都过" : "本组种子上有一条不过（不是可行格，只作对照）") + "\n"
        if isHoldout {
            guard let selected = selectedOnTuning, selected != .production, let counts = result.tallies[selected] else {
                out += "- 调参种子上没有选中 C1 / C2（或本组没跑它）：保留 C0\n\n"
                return out
            }
            let constraints = LongTermInferenceSelection.constraints(counts, current: current)
            let muted = LongTermInferenceSelection.isMuted(counts, current: current)
            out += "- 调参种子选中的 **\(selected.label)** 在留出种子上："
                + LongTermInferenceSelection.Constraint.allCases.map { "\($0.title) \((constraints[$0] ?? false) ? "✓" : "✗")" }
                    .joined(separator: "；")
                + "；防变哑（目标比 C0 低 5 个百分点以上）" + (muted ? "**触发**" : "没触发") + "\n"
            let passes = constraints.values.allSatisfy { $0 } && !muted
            out += "- 结论：" + (passes
                ? "**采纳 \(selected.label)**（调参种子上也没触发防变哑时）——`LongTermInferenceSettings.production` 改成它，ModelEngine +1"
                : "**不采纳**，保留 C0") + "\n"
            out += "- 同比（只报告，与调参种子的数一起判）：空跑同比 \(fixed(counts.yearOverYearRate, 3)) / 长期层激活人年、含同比的长期 "
                + "\(fixed(counts.longTermRateWithYearOverYear, 3))\n\n"
            return out
        }
        guard let selected = LongTermInferenceSelection.select(result.tallies) else { return out + "- 没有数，不判\n\n" }
        if selected == .production {
            out += "- 按预注册：**保留 C0**（C1、C2 没有可行格，或与 C0 并列时取改动更少的）\n\n"
            return out
        }
        let counts = result.tallies[selected] ?? LongTermInferenceCounts()
        let muted = LongTermInferenceSelection.isMuted(counts, current: current)
        out += "- 按预注册选中：**\(selected.label)**（目标 \(percent1(counts.meanDetection))，C0 \(percent1(current.meanDetection))）"
            + (muted ? "——**防变哑触发**：目标比 C0 低 5 个百分点以上，不自动采纳，交 owner 裁（第 6.2 节第 1 条）" : "（待留出种子确认，`--selected`）") + "\n"
        out += "- 同比（只在选中 C1 / C2 之后判，还要留出种子上同样过）：空跑同比 \(fixed(counts.yearOverYearRate, 3)) / 长期层激活人年（≤ 0.3）、"
            + "含同比的长期 \(fixed(counts.longTermRateWithYearOverYear, 3))（≤ 2）\n\n"
        return out
    }
}
