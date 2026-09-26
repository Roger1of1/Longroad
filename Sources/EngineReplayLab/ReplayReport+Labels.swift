import Foundation
import Ingestion
import ModelEngine

/// 第 31 节（阶段 7 Task 15，执行口径见计划 T15、裁定 R-P7-H8；`--labels`）：W2 表与判定。只排版与按 `LabelVariantSelection` 判定。
extension ReplayReport {

    public static func labelsMarkdown(
        _ result: LabelVariantGrid.Result, command: String, section: Section, selectedOnTuning: LabelVariant? = nil
    ) -> String {
        let isHoldout = section == .p7LabelsHoldout
        let prefix = section.headingPrefix
        let configuration = result.configuration
        var out = "### \(prefix)A. 运行信息\n\n"
        out += "- 引擎 `ModelEngine` \(ModelEngine.version)；生成命令 `\(command)`\n"
        out += "- 种子 \(configuration.populationSeeds.map(String.init).joined(separator: "、"))，每个种子 \(configuration.usersPerSeed) 人；"
            + "AR(1) 校准 \(configuration.calibrationSimulations) 条模拟路径\n"
        out += "- 场景：空假设（生产口径）、急性注入、高原行；每格让引擎整段重跑，标签按格打（身体不适按第 16.AA 表的实验室模型，"
            + "ALTITUDE 按实时时点贴、事后补标从受影响的夜续跑，已推的不撤回）\n"
        out += "- 预注册于计划 T15（R-P7-H8），未改动\n\n"

        out += "### \(prefix)W2. T15：各格的高原段、夏令时段与预算量\n\n"
        out += labelsTable(result, isHoldout: isHoldout)
        out += "### \(prefix)W3. T15 判定\n\n"
        out += labelsVerdict(result, isHoldout: isHoldout, selectedOnTuning: selectedOnTuning)
        return out
    }

    static func labelsTable(_ result: LabelVariantGrid.Result, isHoldout: Bool) -> String {
        guard let control = result.tallies[.control] else { return "" }
        var out = "| 格 | 高原段红色 / 100 段（目标） | 高原段黄簇 / 100 段 | 前两夜打上的段 | 段内打上的夜 | 空跑高原起段 / 人年 "
            + "| 春季切换后红色 / 100 段 | 秋季切换夜红色 / 100 段 | 红色 / 激活人年 | 感染检出 | 推送 / 人年 | 长期 | 行为 | 失效用户 | 预算 |\n"
        out += "|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|\n"
        for variant in result.variants.sorted() {
            guard let tally = result.tallies[variant] else { continue }
            let altitude = tally.altitudeSegments
            let early: Double? = altitude.segments > 0 ? Double(altitude.segmentsLabeledEarly) / Double(altitude.segments) : nil
            let labeledNights: Double? = altitude.nightsWithRows > 0
                ? Double(altitude.altitudeLabeledNights) / Double(altitude.nightsWithRows) : nil
            let yellow: Double? = altitude.segments > 0 ? 100 * Double(altitude.yellowClusters) / Double(altitude.segments) : nil
            let checks = variant == .control
                ? "—"
                : LabelVariantSelection.checks(tally, control: control, isHoldout: isHoldout, altitude: variant.settings.altitude != nil)
                    .map { $0.passed ? "✓" : "✗" }.joined()
            let cells: [String] = [
                "\(variant.id)（\(variant.title)）",
                fixed(tally.altitudeRedPer100, 1),
                fixed(yellow, 1),
                percent(early),
                percent(labeledNights),
                fixed(tally.nullAltitudeSegmentsPerYear, 2),
                fixed(tally.redPer100(.springForward), 1),
                fixed(tally.redPer100(.fallBack), 1),
                fixed(tally.redEventRate, 3),
                "\(tally.infections.detected)/\(tally.infections.total)（\(percent1(tally.detection))）",
                fixed(tally.pushRate),
                fixed(tally.longTermRate),
                fixed(tally.behaviorRate),
                "\(tally.numericallyBrokenUsers)",
                checks,
            ]
            out += "| " + cells.joined(separator: " | ") + " |\n"
        }
        out += "\n高原段 = `.altitudeTrips` 场景的每一段（跨不跨时区合计），窗 = 段首到段尾 + 2 夜，红色 7 天合并、按窗内开始计（第 16.W 表口径），"
            + "按实时输出数；「前两夜打上的段」= 段的前两夜里有一夜实时带 ALTITUDE；空跑高原起段 = 空跑实时输出里一段连续带 ALTITUDE 的行算一次、"
            + "分母为空跑全部引擎行 ÷ 365.25。夏令时两类段同第 16.W 表（对照不列）。预算列依次为："
            + (isHoldout ? "（高原格）起段、检出 ≥ 现行 − 2 个百分点、红色 ≤ 3.15、推送、长期、高原段红色低于现行；T15₀ 没有起段与最后一条"
                : "（高原格）起段、检出 ≥ 现行 − 1 个百分点、红色 ≤ 3.00、推送、长期、行为、DLM 失效；T15₀ 没有起段与失效两条")
            + "（对照同一组种子上的现行，未取整的点估计）。\n\n"
        return out
    }

    static func labelsVerdict(_ result: LabelVariantGrid.Result, isHoldout: Bool, selectedOnTuning: LabelVariant?) -> String {
        var out = ""
        let without = LabelVariantSelection.withoutAltitudePasses(result.tallies, isHoldout: isHoldout)
        out += "- T15₀（CLOCK_SHIFT 与 FEELING_UNWELL，不选格）：这组种子上" + (without ? "**预算全过**" : "**有一条不过**（停在风险名单审查）") + "\n"
        if isHoldout {
            guard let selected = selectedOnTuning, let tally = result.tallies[selected], let control = result.tallies[.control] else {
                out += "- ALTITUDE：调参种子上没有选中的格（或本组没跑它），不采纳\n\n"
                return out
            }
            let passed = LabelVariantSelection.checks(tally, control: control, isHoldout: true, altitude: true).allSatisfy(\.passed)
            out += "- ALTITUDE：调参种子选中 \(selected.id)（\(selected.settings.altitude?.label ?? "")），留出"
                + (passed ? "**全过 → 采纳**" : "**有一条不过 → 不采纳**") + "\n\n"
        } else if let selected = LabelVariantSelection.selectAltitude(result.tallies) {
            out += "- ALTITUDE：按预注册选中 **\(selected.id)（\(selected.settings.altitude?.label ?? "")）**（待留出种子确认）\n\n"
        } else {
            out += "- ALTITUDE：**没有可行格**，不采纳（生产不打 ALTITUDE）\n\n"
        }
        return out
    }
}
