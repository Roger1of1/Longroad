import Foundation
import ModelEngine

/// 第 23 节（阶段 7 车道 I Task 29）：只戴 Apple Watch 的成对队列。同一批人、同一段生活，WHOOP 口径与 Apple 口径各跑一遍空跑与急性注入；
/// 引擎未改（这一节是 T33 的「现行」）。三张表：AG 推送与检出（按性别与机型）、AH 模型与坡度、AI 覆盖。
/// 第 24 节（T33a，ModelEngine 2.14.0）同一形状，另加 AJ 表：按车道 I 计划 T33 的预注册逐条判定验收 (ii)、(iii)。
extension ReplayReport {

    /// `--preset apple` / `apple-holdout` 的生成段：运行信息 + AG、AH、AI（第 24 节再加 AJ）。
    /// 第 27 节（`apple-t37` / `apple-t37-holdout`，车道 I T37 的第一部分：T11 采纳的急性层在 Apple 队列上复验）同一形状加 AJ，
    /// 另加 AL（提醒精度与检出延迟；门网格照列、不选点）。
    public static func appleMarkdown(_ results: ReplayResults, command: String, section: Section) -> String {
        // 阶段 7 Task 28 收口（R-P7-H12）的 Apple 人群与 T37 第一部分同一套表（AG–AJ、AL）。
        let isFinal = section == .p7FinalApple || section == .p7FinalAppleHoldout
        let isT37 = section == .p7AppleT37 || section == .p7AppleT37Holdout || isFinal
        let isT33 = section == .p7AppleDevice || section == .p7AppleDeviceHoldout || isT37
        let outcomeTitle = isFinal
            ? "### AG. 只戴 Apple Watch vs WHOOP：推送与检出（成对；阶段 7 收口的终版引擎，ModelEngine \(ModelEngine.version)）\n\n"
            : isT37
            ? "### AG. 只戴 Apple Watch vs WHOOP：推送与检出（成对；车道 I T37 复验——T11 采纳的急性层 A3，ModelEngine \(ModelEngine.version)）\n\n"
            : isT33
            ? "### AG. 只戴 Apple Watch vs WHOOP：推送与检出（成对；车道 I T33a，Apple 档案按设备的结构）\n\n"
            : "### AG. 只戴 Apple Watch vs WHOOP：推送与检出（成对；计划车道 I Task 29；引擎未改）\n\n"
        var out = runInfo(results, command: command)
            + outcomeTitle + appleOutcomeTable(results, isT33: isT33)
            + "### AH. 模型与坡度：协变量、入滤波的夜、SWC 带（WHOOP / Apple）\n\n" + appleModelTable(results, isT33: isT33)
            + "### AI. Apple 覆盖（空跑口径，按机型）\n\n" + appleCoverageTable(results)
        if isT37 {
            out += "### AJ. T37 复验：按性别的硬预算（车道 I 计划 T37 与第 6.3 节；裁定 R-P7-I20；只按 (iii) 判，(ii) 是健全性检查）\n\n"
                + appleAcceptanceTable(results, isHoldout: section == .p7AppleT37Holdout || section == .p7FinalAppleHoldout)
                + "### AL. 提醒精度与检出延迟（R-P7-I22 的产品指标；门网格照列，不选点）\n\n" + appleGateTable(results)
        } else if isT33 {
            out += "### AJ. T33a 验收（预注册：车道 I 计划 T33；裁定 R-P7-I20）\n\n"
                + appleAcceptanceTable(results, isHoldout: section == .p7AppleDeviceHoldout)
        }
        return section.headingPrefix.isEmpty ? out : out.replacingOccurrences(of: "### ", with: "### \(section.headingPrefix)")
    }

    /// 分组：全体、男、女、三种机型。
    static func appleGroups(_ results: ReplayResults) -> [(title: String, outcomes: [UserOutcome])] {
        var groups: [(title: String, outcomes: [UserOutcome])] = [
            (title: "全体", outcomes: results.outcomes),
            (title: "男", outcomes: results.outcomes.filter { $0.cohort == .male }),
            (title: "女", outcomes: results.outcomes.filter { $0.cohort != .male }),
        ]
        for device in AppleDeviceClass.allCases {
            groups.append((title: device.title, outcomes: results.outcomes.filter { $0.appleDevice == device }))
        }
        return groups.filter { !$0.outcomes.isEmpty }
    }

    static func appleOutcomeTable(_ results: ReplayResults, isT33: Bool = false) -> String {
        func null(_ outcomes: [UserOutcome], _ scenario: ReplayScenario) -> NullTally {
            outcomes.compactMap { $0.nullTallies[scenario] }.reduce(NullTally(), +)
        }
        func infection(_ outcomes: [UserOutcome], _ scenario: ReplayScenario) -> String {
            let clusters = outcomes.flatMap(\.effectOutcomes).filter { $0.kind == .infection && $0.scenario == scenario }
            guard !clusters.isEmpty else { return "—" }
            let hits = clusters.filter(\.detected).count
            return percent(Double(hits) / Double(clusters.count)) + "（\(hits)/\(clusters.count)）"
        }
        func pushes(_ tally: NullTally) -> Double? {
            let red = NullTally.rate(tally.redEvents, perDays: tally.cusumDays) ?? 0
            let weeks = NullTally.rate(tally.findingWeeks, perDays: tally.behaviorDays) ?? 0
            return tally.days > 0 ? red + weeks : nil
        }
        let rows = appleGroups(results).map { title, outcomes -> [String] in
            let whoop = null(outcomes, .null)
            let apple = null(outcomes, .appleNull)
            return [
                title, String(outcomes.count),
                fixed(Double(whoop.cusumDays) / 365.25, 1) + " / " + fixed(Double(apple.cusumDays) / 365.25, 1),
                fixed(NullTally.rate(whoop.redEvents, perDays: whoop.cusumDays)) + " / "
                    + fixed(NullTally.rate(apple.redEvents, perDays: apple.cusumDays)),
                infection(outcomes, .acute) + " / " + infection(outcomes, .appleAcute),
                fixed(pushes(whoop)) + " / " + fixed(pushes(apple)),
                fixed(NullTally.rate(whoop.longTermTotal, perDays: whoop.longTermDays)) + " / "
                    + fixed(NullTally.rate(apple.longTermTotal, perDays: apple.longTermDays)),
            ]
        }
        return table(
            ["组", "人", "确认层激活人年 W / A", "红色事件 / 激活人年 W / A", "感染簇检出 W / A", "无意义推送 / 人年 W / A",
             "长期层发现 / 激活人年 W / A"],
            rows
        ) + "\n"
            + "W = WHOOP 口径，A = 同一批人只戴 Apple Watch。硬预算（计划第 6.2 节，按性别各自满足，R-P7-I5）：红色 ≤ 3.00、推送 ≤ 6.0、"
            + (isT33 ? "长期层 ≤ 2；判定见 AJ 表。\n\n" : "长期层 ≤ 2；本节引擎未改，只作 T33 的现行，不判。\n\n")
    }

    static func appleModelTable(_ results: ReplayResults, isT33: Bool = false) -> String {
        func covariates(_ outcomes: [UserOutcome], _ scenario: ReplayScenario) -> CovariateTally {
            outcomes.compactMap { $0.covariates[scenario] }.reduce(CovariateTally(), +)
        }
        func null(_ outcomes: [UserOutcome], _ scenario: ReplayScenario) -> NullTally {
            outcomes.compactMap { $0.nullTallies[scenario] }.reduce(NullTally(), +)
        }
        func pair(_ whoop: Double?, _ apple: Double?) -> String { percent(whoop) + " / " + percent(apple) }
        let rows = appleGroups(results).map { title, outcomes -> [String] in
            let cw = covariates(outcomes, .null)
            let ca = covariates(outcomes, .appleNull)
            let nw = null(outcomes, .null)
            let na = null(outcomes, .appleNull)
            return [
                title,
                pair(share(cw.engineDays - cw.unestablishedDays, of: cw.engineDays), share(ca.engineDays - ca.unestablishedDays, of: ca.engineDays)),
                pair(share(cw.hrvUpdates, of: cw.engineDays), share(ca.hrvUpdates, of: ca.engineDays)),
                pair(share(cw.rhrUpdates, of: cw.engineDays), share(ca.rhrUpdates, of: ca.engineDays)),
                pair(share(nw.swcDays, of: nw.days), share(na.swcDays, of: na.days)),
                pair(share(nw.cusumDays, of: nw.days), share(na.cusumDays, of: na.days)),
            ]
        }
        return table(
            ["组", "协变量已建立的天 W / A", "ln rMSSD 入滤波的天 W / A", "睡眠 RHR 入滤波的天 W / A", "SWC 带激活的天 W / A", "确认层激活的天 W / A"],
            rows
        ) + "\n"
            + (isT33
                ? "空跑口径，分母 = 引擎运行的天（含占位行）。Apple 档案的协变量是两列 z(TST)、入睡偏移（T33a，没有 strain）；"
                    + "SWC 层按打分夜数开启，只有 SDNN 的机型照样开，但带里没有 ln rMSSD 可比（T38）。\n\n"
                : "空跑口径，分母 = 引擎运行的天（含占位行）。Apple 口径没有 strain，协变量建立不起来时 ln rMSSD 与睡眠 RHR 不进滤波"
                    + "（车道 I 计划第 0 节坑 1，T33 修）；SWC 层按打分夜数开启，只有 SDNN 的机型照样开，但带里没有 ln rMSSD 可比（T33 定口径）。\n\n")
    }

    static func appleCoverageTable(_ results: ReplayResults) -> String {
        let coverage = results.appleCoverage
        guard coverage.total.users > 0 else { return "（配置里没有 Apple 口径。）\n\n" }
        let groups: [(String, AppleCoverageTally.Counts)] = [("全体", coverage.total)]
            + AppleDeviceClass.allCases.compactMap { device in coverage.byDevice[device].map { (device.title, $0) } }
        let rows = groups.map { title, c -> [String] in
            [
                title, String(c.users), percent(share(c.worn, of: c.nights)),
                percent(share(c.sleepRHR, of: c.worn)), percent(share(c.rmssd, of: c.worn)),
                fixed(c.sdnn > 0 ? Double(c.sdnnSamples) / Double(c.sdnn) : nil, 1),
                percent(share(c.wristTemperature, of: c.worn)), percent(share(c.spo2, of: c.worn)),
                percent(share(c.scored, of: c.worn)), String(c.calibrating),
            ]
        }
        return table(
            ["机型", "人", "戴表的夜", "睡眠 RHR 有值", "RMSSD 有值", "SDNN 每夜样本（均值）", "腕温有值", "SpO2 有值", "打分的夜", "校准夜"],
            rows
        ) + "\n"
            + "占比的分母：「戴表的夜」按全部夜，其余按戴表的夜。参数与证据等级见 `AppleMeasurementParameters`（[L] 为假设）。\n\n"
    }
}
