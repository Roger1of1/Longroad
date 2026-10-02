import Foundation
import ModelEngine

/// 第 34 节（阶段 7 Task 18，执行口径见计划 T18、裁定 R-P7-H11；`--cardio`）：AD 表的引擎部分与判定。只排版与按 `CardioSelection` 判定。
extension ReplayReport {

    public static func cardioMarkdown(_ result: CardioGrid.Result, command: String, section: Section) -> String {
        let isHoldout = section == .p7CardioHoldout
        let prefix = section.headingPrefix
        let configuration = result.configuration
        let counts = result.counts
        var out = "### \(prefix)A. 运行信息\n\n"
        out += "- 引擎 `ModelEngine` \(ModelEngine.version)；生成命令 `\(command)`\n"
        out += "- 种子 \(configuration.populationSeeds.map(String.init).joined(separator: "、"))，每个种子 \(configuration.usersPerSeed) 人；"
            + "AR(1) 校准 \(configuration.calibrationSimulations) 条模拟路径\n"
        out += "- 场景：空假设（生产口径）与慢变化（大幅度：VO2 max −4，同步的步行心率 +4、心率恢复 −4）；生产引擎\n"
        out += "- 预注册于计划 T18（预注册验收与执行口径，R-P7-H11），未改动\n\n"

        let tally = counts.cardio
        func detection(_ value: DetectionTally) -> String {
            value.total > 0 ? "\(value.detected)/\(value.total)（\(percent1(Double(value.detected) / Double(value.total))))" : "—"
        }
        out += "### \(prefix)AD2. T18：心肺通道的空跑发现、长期层合计与推送\n\n"
        out += table(
            ["通道", "有值的天", "空跑发现 / 长期层激活人年", "VO2 大幅度下降期间同方向（变差）检出"],
            [
                [
                    "步行平均心率", percent1(tally.days > 0 ? Double(tally.walkingDays) / Double(tally.days) : nil),
                    fixed(tally.walkingNullRate, 3), detection(tally.walkingDetections),
                ],
                [
                    "一分钟心率恢复", percent1(tally.days > 0 ? Double(tally.recoveryDays) / Double(tally.days) : nil),
                    fixed(tally.recoveryNullRate, 3), detection(tally.recoveryDetections),
                ],
            ]
        ) + "\n"
        out += "长期层合计（全部键，含两通道）\(fixed(counts.longTerm.longTermRate, 3)) / 激活人年；推送 \(fixed(counts.longTerm.pushRate)) / 人年"
            + "（红色事件 / 确认层激活人年 + 含误报的周报 / 行为层激活人年，周报数含两通道的发现）。\n\n"

        out += "### \(prefix)AD3. T18 判定\n\n"
        for key in EngineParameters.Cardio.keys {
            let name = key == .walkingHeartRate ? "步行平均心率" : "一分钟心率恢复"
            let checks = CardioSelection.checks(counts, key: key)
            let passed = checks.allSatisfy(\.passed)
            out += "- \(name)：" + checks.map { "\($0.title) \($0.passed ? "✓" : "✗")" }.joined(separator: "；")
                + (isHoldout
                    ? (passed ? " → 留出过；调参种子也过时进周报（从 `longTermDigestExcludedKeys` 删掉）" : " → **不进周报**（照算、照记）")
                    : (passed ? " → 调参过，待留出种子确认（`--cardio --preset holdout`）" : " → **不进周报**（照算、照记）"))
                + "\n"
        }
        return out + "\n"
    }
}
