import Foundation
import Ingestion
import Insights
import ModelEngine
import VitalsCore

/// 第 12 节「数据产品分布」（阶段 7 Task 19；实机第 34 项、校准清单第 48、49 条）：手机上真实落下的每日报告（每个周期最后一条）里——
/// haze 全 / 部分 / 清的天数占比、置信三档占比（在有准备度的天里）、显示档 ≠ 持续档的天数占比与按原因分、修订次数与原因、
/// 每个周期平均几条报告事件、记过上屏的周期数；各指标近 12 个月图表序列的覆盖率与摘要判定（Task 23，用本机全量重放的输出按库重建）。
/// 只列比例、次数与判定类别，不列健康数值（R-P6 以来的口径）。T20–T25 往这一节加行（T20：准备度解释的没有明显原因占比与首因频率）。
enum DataProductSection {

    static func render(_ analysis: InspectAnalysis) -> String {
        var lines = ["## 12. 数据产品分布", ""]
        let dataset = analysis.dataset
        let reports = dataset.dailyReports
        guard !reports.isEmpty else {
            lines.append("库里还没有 `dailyReport` 事件（阶段 7 之前的库，或还没结算过）。")
            lines.append("")
            lines.append(contentsOf: seriesBlock(analysis))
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
        lines.append("### 准备度解释（T20，实机第 34 项：没有明显原因的占比、各信号作为首因的频率）")
        lines.append("")
        lines.append("补齐时换上的解释；T20 之前补齐的报告没有解释，按「没有明显原因」计。Steady 日恒为没有明显原因（只给「值得注意」）。")
        lines.append("")
        var drivers = MarkdownTable(["项", "天数（占有档的天）"])
        drivers.append(["没有明显原因", share(rated.filter { $0.readiness?.driver == .noClearDriver }.count, of: Double(rated.count))])
        for signal in ContributorSignal.allCases {
            let first = rated.filter { $0.readiness?.driver == .contributors && $0.readiness?.contributors.first?.signal == signal }.count
            if first > 0 { drivers.append(["首因 \(signal.rawValue)", share(first, of: Double(rated.count))]) }
        }
        lines.append(drivers.render())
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
        lines.append("")
        lines.append(contentsOf: seriesBlock(analysis))
        return lines.joined(separator: "\n")
    }

    /// 各指标近 12 个月的图表序列（实机第 34 项「序列覆盖」）：窗 = 库里最后一夜往前 365 天；带与离群按本机全量重放的输出
    ///（没有档案、跳过了重放时只有 Apple 的与周值的指标有意义，照列）。
    static func seriesBlock(_ analysis: InspectAnalysis) -> [String] {
        var lines = ["### 图表序列：近 12 个月的覆盖率与摘要判定", ""]
        guard let lastRow = analysis.rows.last else {
            lines.append("库里没有周期。")
            return lines
        }
        let last = DailyReportBuilder.day(of: lastRow)
        let days = last.adding(days: -364)...last
        var outputs: [CycleID: DailyEngineOutput] = [:]
        for output in analysis.outputs ?? [] { outputs[output.cycleID] = output }
        let dataset = analysis.dataset
        let inputs = SeriesInputsAssembler.inputs(
            days: days, cycles: dataset.cycles, sleeps: dataset.sleeps, recoveries: dataset.recoveries, appleDailies: dataset.appleDailies,
            settlements: dataset.settlements, outputs: outputs, relabels: [:], reports: dataset.dailyReports,
            hardwareChanges: analysis.settings.whoopHardwareChanges, holidays: analysis.holidays,
            baselineOptions: analysis.profile.map(BaselineOptions.forProfile) ?? .standard, vo2SampleSD: AgeInputsBuilder.vo2MaxSampleSD
        )
        var table = MarkdownTable(["指标", "有值的天（覆盖率）", "最近一周对前四周", "离群的天", "排出基线的天"])
        for metric in MetricID.allCases {
            let series = MetricSeriesBuilder.series(metric, inputs: inputs, days: days)
            table.append([
                metric.rawValue,
                "\(series.summary.validDays)（\(InspectFormat.percent(series.summary.coverage))）",
                series.summary.verdict.rawValue,
                String(series.points.filter { $0.outlier != nil }.count),
                String(series.points.filter(\.excludedFromBaseline).count),
            ])
        }
        lines.append(table.render())
        return lines
    }
}
