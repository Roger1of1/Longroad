import Foundation
import Insights
import VitalsCore

/// 第 12 节「数据产品分布」（阶段 7 Task 19；实机第 34 项、校准清单第 48、49 条）：手机上真实落下的每日报告（每个周期最后一条）里——
/// haze 全 / 部分 / 清的天数占比、置信三档占比（在有准备度的天里）、显示档 ≠ 持续档的天数占比与按原因分、修订次数与原因、
/// 每个周期平均几条报告事件、记过上屏的周期数。只列比例与次数，不列健康数值（R-P6 以来的口径）。T20–T25 往这一节加行。
enum DataProductSection {

    static func render(_ analysis: InspectAnalysis) -> String {
        var lines = ["## 12. 数据产品分布", ""]
        let dataset = analysis.dataset
        let reports = dataset.dailyReports
        guard !reports.isEmpty else {
            lines.append("库里还没有 `dailyReport` 事件（阶段 7 之前的库，或还没结算过）。")
            return lines.joined(separator: "\n")
        }
        let total = Double(reports.count)
        func share(_ count: Int, of whole: Double) -> String {
            "\(count)（\(InspectFormat.percent(Double(count) / max(whole, 1)))）"
        }
        let full = reports.filter(\.haze.isFull).count
        let partial = reports.filter(\.haze.isPartial).count
        lines.append("每日报告 \(reports.count) 份（每个周期最后一条）；报告事件 \(dataset.dailyReportEventCounts.values.reduce(0, +)) 条；"
            + "记过上屏的周期 \(dataset.reportShownCycles) 个。")
        lines.append("")
        lines.append("### haze 与置信")
        lines.append("")
        var table = MarkdownTable(["项", "天数（占比）"])
        table.append(["haze 全（没有档）", share(full, of: total)])
        table.append(["haze 部分", share(partial, of: total)])
        table.append(["haze 清", share(reports.count - full - partial, of: total)])
        let rated = reports.filter { $0.readiness != nil }
        for level in ConfidenceLevel.allCases.reversed() {
            table.append(["置信 \(level)（占有档的天）", share(rated.filter { $0.confidence == level }.count, of: Double(rated.count))])
        }
        lines.append(table.render())
        lines.append("")
        lines.append("### 显示档与持续档（校准清单第 49 条：占比 > 15% 要看）")
        lines.append("")
        var tiers = MarkdownTable(["项", "天数（占有档的天）"])
        let adjusted = rated.filter { $0.readiness?.displayTier != $0.readiness?.sustainedTier }
        tiers.append(["显示档 ≠ 持续档", share(adjusted.count, of: Double(rated.count))])
        for adjustment in DisplayAdjustment.allCases {
            tiers.append(["　其中 \(adjustment.rawValue)", share(rated.filter { $0.readiness?.displayAdjustment == adjustment }.count, of: Double(rated.count))])
        }
        for tier in StatusTier.allCases.reversed() {
            tiers.append(["显示档 \(tier)", share(rated.filter { $0.displayTier == tier }.count, of: Double(rated.count))])
        }
        lines.append(tiers.render())
        lines.append("")
        lines.append("### 修订（实机第 34 项：只该出现在修正与升版日）")
        lines.append("")
        let revised = reports.compactMap(\.revision)
        var revisions = MarkdownTable(["原因", "份数"])
        for reason in RevisionReason.allCases {
            revisions.append([reason.rawValue, String(revised.filter { $0.reason == reason }.count)])
        }
        revisions.append(["档被粘住（上屏的 ≠ 新算的）", String(revised.filter { $0.shownTier != nil && $0.shownTier != $0.recomputedTier }.count)])
        lines.append(revisions.render())
        return lines.joined(separator: "\n")
    }
}
