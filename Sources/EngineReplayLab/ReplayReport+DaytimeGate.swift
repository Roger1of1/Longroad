import Foundation
import ModelEngine

/// 第 33 节（阶段 7 Task 13，执行口径见计划 T13、裁定 R-P7-H10；`--daytime-gate`）：X2（采纳判定）与 X3（白天辅助 z 的诊断）。
/// 只排版与按 `DaytimeGateSelection` 判定。
extension ReplayReport {

    public static func daytimeGateMarkdown(_ result: DaytimeGateGrid.Result, command: String, section: Section) -> String {
        let isHoldout = section == .p7DaytimeGateHoldout
        let prefix = section.headingPrefix
        let configuration = result.configuration
        let counts = result.counts
        var out = "### \(prefix)A. 运行信息\n\n"
        out += "- 引擎 `ModelEngine` \(ModelEngine.version)；生成命令 `\(command)`\n"
        out += "- 种子 \(configuration.populationSeeds.map(String.init).joined(separator: "、"))，每个种子 \(configuration.usersPerSeed) 人；"
            + "AR(1) 校准 \(configuration.calibrationSimulations) 条模拟路径\n"
        out += "- 场景：空假设（生产口径）与急性注入；生产与变体（门 + 白天零步心率 z ≥ \(fixed(EngineParameters.AcuteScale.daytimeHeartRateGateZ, 1))，"
            + "查行 t 与 t − 1）各让引擎整段重跑\n"
        out += "- 预注册于计划 T13（采纳条件与执行口径，R-P7-H10），未改动\n\n"

        out += "### \(prefix)X2. T13：门加白天零步心率之后的检出与预算\n\n"
        var rows: [[String]] = []
        func row(_ title: String, _ tally: AcuteVariantTally) -> [String] {
            [
                title,
                "\(tally.infections.detected)/\(tally.infections.total)（\(percent1(tally.infections.rate))）",
                fixed(tally.redEventRate, 3),
                fixed(tally.pushRate),
                "\(tally.null.users)",
            ]
        }
        rows.append(row("生产（全人群）", counts.total(counts.production)))
        rows.append(row("变体（全人群）", counts.total(counts.variant)))
        rows.append(row("生产（有白天零步心率的用户）", counts.production[true] ?? AcuteVariantTally()))
        rows.append(row("变体（有白天零步心率的用户）", counts.variant[true] ?? AcuteVariantTally()))
        rows.append(row("生产（没有白天零步心率的用户）", counts.production[false] ?? AcuteVariantTally()))
        rows.append(row("变体（没有白天零步心率的用户）", counts.variant[false] ?? AcuteVariantTally()))
        out += table(["设置与人群", "感染检出", "红色 / 激活人年", "推送 / 人年", "用户"], rows) + "\n"
        out += "没有白天零步心率的用户里，变体与生产红色逐日不同的用户：\(counts.differingWithoutDaytime)（应为 0）。"
            + "推送 = 红色事件 / 确认层激活人年 + 含误报的周报 / 行为层激活人年（与 AE 表同一口径）。\n\n"

        out += "### \(prefix)X3. 白天零步心率的辅助 z（生产轨迹）\n\n"
        let share: Double? = counts.nullRows > 0 ? Double(counts.rowsWithDaytime) / Double(counts.nullRows) : nil
        let early: Double? = counts.infectionClusters > 0 ? Double(counts.infectionEarlyDaytime) / Double(counts.infectionClusters) : nil
        let drink: Double? = counts.drinkNextDays > 0 ? Double(counts.drinkNextDaysElevated) / Double(counts.drinkNextDays) : nil
        out += table(
            ["量", "值"],
            [
                ["有夜前白天值的行（空跑）", "\(counts.rowsWithDaytime)/\(counts.nullRows)（\(percent1(share))）"],
                ["白天 z 的个数与 SD（空跑）", "\(counts.zCount)；SD \(fixed(counts.zStandardDeviation, 2))"],
                ["感染簇首夜或前一夜的白天 z ≥ 2（前驱在白天）", "\(counts.infectionEarlyDaytime)/\(counts.infectionClusters)（\(percent1(early))）"],
                ["饮酒次日白天 z ≥ 2（宿醉心动过速）", "\(counts.drinkNextDaysElevated)/\(counts.drinkNextDays)（\(percent1(drink))）"],
            ]
        ) + "\n"

        out += "### \(prefix)X4. T13 判定\n\n"
        let checks = DaytimeGateSelection.checks(counts, isHoldout: isHoldout)
        out += "- " + checks.map { "\($0.title) \($0.passed ? "✓" : "✗")" }.joined(separator: "；") + "\n"
        let passes = checks.allSatisfy(\.passed)
        if isHoldout {
            out += "- 结论（留出）：" + (passes
                ? "**过**——调参种子上也过时采纳：`AcuteTuning.production` 的门改成 `.withDaytimeHeartRate(z: 2)`，ModelEngine +1"
                : "**不过** → 不采纳，白天辅助 z 只输出（给「有点不对劲」与详情层）") + "\n\n"
        } else {
            out += "- 结论（调参）：" + (passes ? "**过**，待留出种子确认（`--daytime-gate --preset holdout`）" : "**不过** → 不采纳，白天辅助 z 只输出") + "\n\n"
        }
        return out
    }
}
