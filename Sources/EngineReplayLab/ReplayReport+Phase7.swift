import Foundation
import ModelEngine
import VitalsCore

/// 阶段 7 的新表（计划第 6.1 节）：Task 1 的 U（SRI 通道）、V（按记录状态 × 真实相位）。只在阶段 7 人群的结果里出现。
extension ReplayReport {

    // MARK: - U：SRI 通道

    static func sriChannel(_ results: ReplayResults) -> String {
        let tally = results.sri
        guard !tally.users.isEmpty else { return "" }

        let weekRows = (0..<SRITally.weekBinTitles.count).map { bin -> [String] in
            let rows = tally.users.map { $0.filter { SRITally.weekBin($0) == bin } }
            let flat = rows.flatMap { $0 }
            let clusters = rows.map { user in
                (sum: user.compactMap(\.weeklyBias).reduce(0, +), count: user.compactMap(\.weeklyBias).count)
            }
            return [
                SRITally.weekBinTitles[bin], "\(flat.count)",
                percent(share(flat.filter { $0.observedWeekly != nil }.count, of: flat.count)),
                fixed(mean(flat.compactMap(\.truthWeekly)), 1),
                fixed(ratio(clusters), 1),
                ClusterBootstrap.ratioInterval(clusters).map { fixedRange($0, 1) } ?? "—",
            ]
        }

        let smoothRows = (0..<SRITally.smoothingBinTitles.count).map { bin -> [String] in
            let rows = tally.users.map { $0.filter { SRITally.smoothingBin($0) == bin } }
            let flat = rows.flatMap { $0 }
            let sriClusters = rows.map { user in
                (sum: user.compactMap(\.smoothedBias).reduce(0, +), count: user.compactMap(\.smoothedBias).count)
            }
            let yearClusters = rows.map { user in
                (sum: user.compactMap(\.yearsBias).reduce(0, +), count: user.compactMap(\.yearsBias).count)
            }
            return [
                SRITally.smoothingBinTitles[bin], "\(flat.count)",
                percent(share(flat.filter { $0.observedSmoothed != nil }.count, of: flat.count)),
                fixed(ratio(sriClusters), 1),
                ClusterBootstrap.ratioInterval(sriClusters).map { fixedRange($0, 1) } ?? "—",
                fixed(ratio(yearClusters), 2),
                ClusterBootstrap.ratioInterval(yearClusters).map { fixedRange($0, 2) } ?? "—",
            ]
        }

        let all = tally.users.flatMap { $0 }
        let evaluableWeeks = share(all.filter { $0.observedWeekly != nil }.count, of: all.count)
        let unwornShare = share(all.filter { $0.unwornNightsInWeek > 0 }.count, of: all.count)
        var irregular: [String] = []
        for magnitude in ReplayScenario.SlowMagnitude.allCases {
            guard let truth = tally.irregularityTruthDeltas[magnitude], !truth.isEmpty else { continue }
            let observed = tally.irregularityObservedDeltas[magnitude] ?? []
            irregular.append(
                "\(magnitude.title)：真值周 SRI \(fixed(mean(truth), 1))（\(truth.count) 周）、观测 \(fixed(mean(observed), 1))（\(observed.count) 周）"
            )
        }
        var out = "### U. SRI 通道：漏戴造成的偏差（生产口径空跑；真值 = 全部计划睡眠，含没戴的夜）\n\n"
            + "U.1 周值（8 日窗，与 `AgeInputsBuilder` 同一周界：周一清晨、以周日为末日），按与该窗相交的 9 夜里没戴 WHOOP 的夜数分箱：\n\n"
            + table(["窗内没戴的夜", "周更次数", "观测可评估", "真值周 SRI 均值", "观测 − 真值", "95% 区间"], weekRows)
            + "\nU.2 4 周平滑值（5 窗里 ≥ 4 个非 nil 周值的均值，截断 [60, 95]）与身体年龄 SRI 项的年数（收缩之前，"
            + "r = 0.85、w = 0.5、每 +10 分 HR 0.87、b = 0.09，参照 80），按平滑窗（36 日，与之相交 37 夜）的漏戴率分箱：\n\n"
            + table(["平滑窗漏戴率", "周更次数", "观测可评估", "平滑 SRI：观测 − 真值", "95% 区间", "SRI 项年数：观测 − 真值", "95% 区间"], smoothRows)
            + "\n可评估周（观测周值非 nil，有效日 ≥ 5）占 \(percent(evaluableWeeks))；最近一窗至少漏 1 夜的周占 \(percent(unwornShare))。"
            + "区间按用户整群自助（\(ClusterBootstrap.replicates) 次，百分位法）。年数偏差为正 = 漏戴让身体年龄偏老。"
        if !irregular.isEmpty {
            out += "作息不规律注入（保持段内、注入跑 − 成对空跑的周值差）：" + irregular.joined(separator: "；") + "。"
        }
        return out + "\n\n"
    }

    // MARK: - V：按记录状态 × 真实相位

    static func cyclePhases(_ results: ReplayResults) -> String {
        let tally = results.cyclePhases
        guard !tally.cells.isEmpty else { return "" }
        let rows = tally.cells.keys.sorted().map { cell -> [String] in
            let counts = tally.cells[cell] ?? CyclePhaseCounts()
            return [
                cell.title,
                fixed(Double(counts.cusumDays) / 365.25, 1),
                fixed(NullTally.rate(counts.redEvents, perDays: counts.cusumDays)),
                fixed(NullTally.rate(counts.yellowClusters, perDays: counts.acuteRulesDays)),
                counts.infections > 0 ? "\(counts.infectionsDetected)/\(counts.infections)（\(percent(share(counts.infectionsDetected, of: counts.infections)))）" : "—",
                percent(counts.share(.go)), percent(counts.share(.steady)), percent(counts.share(.care)), percent(counts.share(.recover)),
                percent(share(counts.missingTierDays, of: counts.swcDays)),
            ]
        }
        let labelRows = CycleRecordStatus.allCases.compactMap { status -> [String]? in
            guard let accuracy = tally.lutealLabels[status] else { return nil }
            return [status.title, "\(accuracy.labeled)", "\(accuracy.trueLuteal)", percent(accuracy.precision), percent(accuracy.recall)]
        }
        return "### V. 月经周期：按记录状态 × 真实相位（生产口径空跑；感染检出 = 急性注入，按簇首夜的相位）\n\n"
            + table(
                ["记录状态·真实相位", "确认层人年", "红色事件 / 人年", "黄簇 / 人年", "感染检出", "Go", "Steady", "Care", "Recover", "缺档"],
                rows
            )
            + "\n真实相位是实验室真值：黄体期 = 有排卵周期里排卵夜起到下次开始前；无相位 = 无排卵周期、激素避孕、男性。"
            + "红色事件按事件首个红色夜、黄簇按簇首夜的相位归格；坡度档占 SWC 激活日（`StatusItem.tier`）。"
            + "各格确认层人年之和 = 结论表的确认层激活人年。\n\n"
            + "LUTEAL 标签（现行引擎按逐日锚点——当时已登记、HealthKit 180 天回看之内的起点——在行上打的标签）对真黄体：\n\n"
            + table(["记录状态", "打了 LUTEAL 的夜", "真黄体夜", "精确率", "召回率"], labelRows)
            + "\n只数真实行（占位行没有标签）。未记录的女性引擎没有锚点、不打标签；激素避孕有记录者把撤退性出血登记为经期，"
            + "现行引擎照样按周期后半打 LUTEAL（没有真黄体，精确率无定义时记「—」）。\n\n"
    }

    // MARK: - 小工具

    static func share(_ part: Int, of whole: Int) -> Double? {
        whole > 0 ? Double(part) / Double(whole) : nil
    }

    static func mean(_ values: [Double]) -> Double? {
        values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }

    static func ratio(_ clusters: [(sum: Double, count: Int)]) -> Double? {
        let count = clusters.reduce(0) { $0 + $1.count }
        return count > 0 ? clusters.reduce(0) { $0 + $1.sum } / Double(count) : nil
    }

    static func fixedRange(_ range: ClosedRange<Double>, _ digits: Int) -> String {
        fixed(range.lowerBound, digits) + " … " + fixed(range.upperBound, digits)
    }
}
