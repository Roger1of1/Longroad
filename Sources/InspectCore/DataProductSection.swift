import Experiment
import Foundation
import Ingestion
import Insights
import ModelEngine
import VitalsCore

/// 第 12 节「数据产品分布」（阶段 7 Task 19；实机第 34 项、校准清单第 48、49 条）：手机上真实落下的每日报告（每个周期最后一条）里——
/// haze 全 / 部分 / 清的天数占比、置信三档占比（在有准备度的天里）、显示档 ≠ 持续档的天数占比与按原因分、修订次数与原因、
/// 每个周期平均几条报告事件、记过上屏的周期数；各指标近 12 个月图表序列的覆盖率与摘要判定（Task 23，用本机全量重放的输出按库重建）；
/// 周报 v2 各句的出现率、第一句「变化不够判断」与「数据还不够」的比例、推送那条在第二句的周数（Task 24，校准清单第 70、71 条）；
/// 行为关联每周可评估的对数与报出条数（Task 25，校准清单第 72 条）；感觉打卡与显示档的一致率（R-P7-40，校准清单第 57 条）；
/// 准备度解释的没有明显原因占比与首因频率（T20）、「有点不对劲」三级（T21）、个人实验的有效性门（T28）；EV-1's issued-readiness
/// records after the revisions (`IssuedReadinessLines`), then RD-1's tier probabilities scored against tomorrow's issued tier
/// (`IssuedTierScoreLines`).
/// 只列比例、次数与判定类别，不列健康数值（R-P6 以来的口径）。
enum DataProductSection {

    static func render(_ analysis: InspectAnalysis) -> String {
        var lines = ["## 12. 数据产品分布", ""]
        let dataset = analysis.dataset
        let reports = dataset.dailyReports
        guard !reports.isEmpty else {
            lines.append("库里还没有 `dailyReport` 事件（阶段 7 之前的库，或还没结算过）。")
            lines.append("")
            lines.append(contentsOf: seriesBlock(analysis))
            lines.append("")
            lines.append(contentsOf: digestBlock(dataset.weeklyDigests))
            lines.append("")
            lines.append(contentsOf: associationBlock(dataset.associationRuns))
            lines.append("")
            lines.append(contentsOf: feelAgreementBlock(dataset.feelAgreementReports))
            return lines.joined(separator: "\n")
        }
        let total = Double(reports.count)
        let full = reports.filter(\.haze.isFull).count
        let partial = reports.filter(\.haze.isPartial).count
        lines.append("每日报告 \(reports.count) 份（每个周期最后一条）；报告事件 \(dataset.dailyReportEventCounts.values.reduce(0, +)) 条；"
            + "记过上屏的周期 \(dataset.reportShownCycles) 个。")
        lines.append("")
        lines.append("### haze 与置信")
        lines.append("")
        var table = MarkdownTable(["项", "天数（占比）"])
        table.append(["haze 全（没有档）", countShare(full, of: total)])
        table.append(["haze 部分", countShare(partial, of: total)])
        table.append(["haze 清", countShare(reports.count - full - partial, of: total)])
        let rated = reports.filter { $0.readiness != nil }
        for level in ConfidenceLevel.allCases.reversed() {
            table.append(["置信 \(level)（占有档的天）", countShare(rated.filter { $0.confidence == level }.count, of: Double(rated.count))])
        }
        lines.append(table.render())
        lines.append("")
        lines.append("### 显示档与持续档（校准清单第 49 条：占比 > 15% 要看）")
        lines.append("")
        var tiers = MarkdownTable(["项", "天数（占有档的天）"])
        let adjusted = rated.filter { $0.readiness?.displayTier != $0.readiness?.sustainedTier }
        tiers.append(["显示档 ≠ 持续档", countShare(adjusted.count, of: Double(rated.count))])
        for adjustment in DisplayAdjustment.allCases {
            tiers.append(["　其中 \(adjustment.rawValue)", countShare(rated.filter { $0.readiness?.displayAdjustment == adjustment }.count, of: Double(rated.count))])
        }
        for tier in StatusTier.allCases.reversed() {
            tiers.append(["显示档 \(tier)", countShare(rated.filter { $0.displayTier == tier }.count, of: Double(rated.count))])
        }
        lines.append(tiers.render())
        lines.append("")
        lines.append("### 准备度解释（T20，实机第 34 项：没有明显原因的占比、各信号作为首因的频率）")
        lines.append("")
        lines.append("补齐时换上的解释；T20 之前补齐的报告没有解释，按「没有明显原因」计。Steady 日恒为没有明显原因（只给「值得注意」）。")
        lines.append("")
        var drivers = MarkdownTable(["项", "天数（占有档的天）"])
        drivers.append(["没有明显原因", countShare(rated.filter { $0.readiness?.driver == .noClearDriver }.count, of: Double(rated.count))])
        for signal in ContributorSignal.allCases {
            let first = rated.filter { $0.readiness?.driver == .contributors && $0.readiness?.contributors.first?.signal == signal }.count
            if first > 0 { drivers.append(["首因 \(signal.rawValue)", countShare(first, of: Double(rated.count))]) }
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
        lines.append(contentsOf: IssuedReadinessLines.lines(dataset, offset: analysis.rows.last?.timezoneOffset ?? 0))
        lines.append("")
        lines.append(contentsOf: IssuedTierScoreLines.lines(dataset))
        lines.append("")
        lines.append(contentsOf: offSignalBlock(reports))
        lines.append("")
        lines.append(contentsOf: seriesBlock(analysis))
        lines.append("")
        lines.append(contentsOf: digestBlock(dataset.weeklyDigests))
        lines.append("")
        lines.append(contentsOf: associationBlock(dataset.associationRuns))
        lines.append("")
        lines.append(contentsOf: feelAgreementBlock(dataset.feelAgreementReports))
        lines.append("")
        lines.append(contentsOf: experimentBlock(dataset.experimentAnalyses))
        return lines.joined(separator: "\n")
    }

    /// 感觉打卡与显示档的一致率（R-P7-40；`FeelAgreementJob` 累计 ≥ 60 条后每 4 周一份）：最新一份的一致与两个方向的分歧（各带 Wilson 95% 区间）。
    /// 校准清单第 57 条：同一方向分歧 > 40% 且下界 > 30% → 交 owner 裁是否按人调 SWC 带（先在实验室模拟，不自动改）。只列比例与条数。
    /// 「条数（占比）」：占比按 `whole` 算（`whole` 为 0 时按 1，免得除零）。
    private static func countShare(_ count: Int, of whole: Double) -> String {
        "\(count)（\(InspectFormat.percent(Double(count) / max(whole, 1)))）"
    }

    static func feelAgreementBlock(_ reports: [FeelAgreementReport]) -> [String] {
        typealias C = InsightsConstants.CheckIn
        var lines = ["### 感觉打卡：与显示档的一致率（校准清单第 57 条）", ""]
        guard let latest = reports.last else {
            lines.append("库里还没有 `feelAgreement` 事件（累计 ≥ \(C.agreementReportingMinimum) 条打卡后每 \(C.agreementReportingWeeks) 周一份）。")
            return lines
        }
        let stats = latest.stats
        func interval(_ range: ClosedRange<Double>) -> String {
            InspectFormat.percent(range.lowerBound) + "–" + InspectFormat.percent(range.upperBound)
        }
        lines.append("一致率报告 \(reports.count) 份（每周最后一份）；最新一份：第 \(latest.weekIndex) 周，累计打卡 \(latest.totalCheckIns) 条，"
            + "可比的早上打卡 \(stats.count) 条（最近 \(C.statisticsWindow) 条）。")
        lines.append("")
        var table = MarkdownTable(["对显示档", "比例", "95% 区间（Wilson）"])
        table.append(["一致（相邻即算）", InspectFormat.percent(stats.agreeRate), interval(stats.agreeInterval95)])
        table.append(["感觉比显示好", InspectFormat.percent(stats.betterRate), interval(latest.directionInterval95(stats.betterRate))])
        table.append(["感觉比显示差", InspectFormat.percent(stats.worseRate), interval(latest.directionInterval95(stats.worseRate))])
        lines.append(table.render())
        lines.append("")
        let gate = "同一方向分歧 > \(InspectFormat.percent(C.directionalDisagreementRate))、下界 > \(InspectFormat.percent(C.directionalDisagreementLowerBound))"
        switch latest.directionalDisagreement {
        case .feelsBetterThanData?:
            lines.append("- ⚠ 第 57 条的门过了（\(gate)）：感觉一贯比显示好 → 交 owner 裁是否按人放宽 SWC 带（先在实验室模拟，不自动改）。")
        case .feelsWorseThanData?:
            lines.append("- ⚠ 第 57 条的门过了（\(gate)）：感觉一贯比显示差 → 交 owner 裁是否按人收窄 SWC 带（先在实验室模拟，不自动改）。")
        default:
            lines.append("- 第 57 条的门没过（\(gate)）。")
        }
        return lines
    }

    /// 个人实验的有效性门（阶段 7 Task 8，裁定 R-P7-10；实机第 32 项、校准清单第 50 条：应答率 < 50% 持续 4 周 → π 可降到 0.5）：
    /// 最后一份周分析里每个因子按臂的读段完成率（读到走动段开始 / 开始的读段）与提示应答率（窗内应答 / 被提示），以及门挡不挡定案。只列次数与比例。
    static func experimentBlock(_ analyses: [ExperimentAnalysis]) -> [String] {
        var lines = ["### 个人实验：按臂的完成与应答（实机第 32 项；校准清单第 50 条）", ""]
        guard let latest = analyses.last else {
            lines.append("库里还没有 `experimentAnalysis` 事件（实验关着、或还没有过一次周分析）。")
            return lines
        }
        lines.append("最后一份周分析：截止 \(InspectFormat.timestamp(latest.asOf, offset: 0))（UTC）；单元 \(latest.totalUnits) 个、合格 \(latest.eligibleUnits) 个；口径 `\(latest.analysisTag)`。")
        lines.append("")
        func proportion(_ value: Proportion) -> String {
            value.trials == 0 ? "0 / 0" : "\(value.successes) / \(value.trials)（\(InspectFormat.percent(Double(value.successes) / Double(value.trials)))）"
        }
        var table = MarkdownTable(["因子", "完成：多动臂", "完成：少动臂", "应答：多动臂", "应答：少动臂", "门挡定案"])
        for factor in ExperimentFactor.allCases {
            guard let gate = latest.attrition[factor] else { continue }
            table.append([
                factor == .walkLength ? "走动段（10 对 5 分钟）" : "读段间隔（25 对 50 分钟）",
                proportion(gate.completionByArm.high), proportion(gate.completionByArm.low),
                proportion(gate.responseByArm.high), proportion(gate.responseByArm.low),
                InspectFormat.yesNo(gate.blocksConclusion),
            ])
        }
        if latest.attrition.isEmpty {
            lines.append("这份分析没有有效性门（阶段 7 之前的口径 `\(ExperimentAnalysis.legacyAnalysisTag)`）。")
        } else {
            lines.append(table.render())
        }
        return lines
    }

    /// 「有点不对劲」三级（T21；实机第 35 项、校准清单第 68 条：possible > 2 天 / 月 → 阈值升一格）：每个周期最后一份报告的级别、
    /// possible 的首要通道（当夜超出的第一个，按 `OffSignalChannel` 声明顺序）、likely 与急性推送事件是否对齐、用户标了身体不适的天。
    static func offSignalBlock(_ reports: [DailyReport]) -> [String] {
        var lines = ["### 「有点不对劲」（T21，实机第 35 项；校准清单第 68 条：possible > 2 天 / 月要看）", ""]
        let total = Double(reports.count)
        let months = total / 30.4375
        func share(_ count: Int) -> String {
            "\(count)（\(InspectFormat.percent(Double(count) / max(total, 1)))）"
        }
        let possible = reports.filter { $0.offSignal.grade == .possible }
        let likely = reports.filter { $0.offSignal.grade == .likely }
        var table = MarkdownTable(["项", "天数（占报告的天）"])
        table.append(["possible", share(possible.count) + (months > 0 ? "；约 \(InspectFormat.number(Double(possible.count) / months, 1)) 天 / 月" : "")])
        table.append(["likely", share(likely.count)])
        table.append(["likely 而没对上急性红事件期（应为 0）", String(likely.filter { !$0.offSignal.alignedWithAlert }.count)])
        table.append(["用户标了身体不适", share(reports.filter(\.offSignal.userMarkedUnwell).count)])
        for channel in OffSignalChannel.allCases {
            let first = possible.filter { $0.offSignal.channelsOutOfRange.first == channel }.count
            if first > 0 { table.append(["possible 的首要通道 \(channel.rawValue)", String(first)]) }
        }
        let noChannel = possible.filter(\.offSignal.channelsOutOfRange.isEmpty).count
        if noChannel > 0 { table.append(["possible 当夜没有通道超出（急性黄）", String(noChannel)]) }
        lines.append(table.render())
        return lines
    }

    /// 行为关联（Task 25）：每周此刻有效的一次里，可评估的对数、报出的条数（clear / suggestive）、按行为分的报出次数与带提议的条数。
    /// 校准清单第 72 条：报出 > 3 条 / 月 → q 改 0.05；可评估的对 < 5 → 窗改 180 天。
    static func associationBlock(_ runs: [BehaviorAssociationRun]) -> [String] {
        var lines = ["### 行为关联：可评估的对与报出条数（校准清单第 72 条）", ""]
        guard !runs.isEmpty else {
            lines.append("库里还没有 `behaviorAssociations` 事件。")
            return lines
        }
        let total = Double(runs.count)
        let associations = runs.flatMap(\.associations)
        lines.append("行为关联 \(runs.count) 周（每周最后一次）；每周可评估的对平均 \(InspectFormat.number(Double(runs.map(\.evaluatedPairs).reduce(0, +)) / total, 1))，"
            + "报出平均 \(InspectFormat.number(Double(associations.count) / total, 1)) 条 / 周。")
        lines.append("")
        var table = MarkdownTable(["行为", "报出的周（clear / suggestive）", "带自我实验提议"])
        for behavior in BehaviorKey.allCases {
            let reported = associations.filter { $0.behavior == behavior }
            guard !reported.isEmpty else { continue }
            table.append([
                behavior.rawValue,
                "\(reported.filter { $0.strength == .clear }.count) / \(reported.filter { $0.strength == .suggestive }.count)",
                String(reported.filter { $0.proposal != nil }.count),
            ])
        }
        lines.append(associations.isEmpty ? "没有报出任何关联。" : table.render())
        return lines
    }

    /// 周报 v2（Task 24）：每周此刻有效的一份里，各话题出现的周数、第一句的判定、推送那条在不在第二句（不变式：带推送的周应当 100%）。
    static func digestBlock(_ digests: [WeeklyDigest]) -> [String] {
        var lines = ["### 周报 v2：各句的出现率（校准清单第 70、71 条）", ""]
        guard !digests.isEmpty else {
            lines.append("库里还没有 `weeklyDigest` 事件。")
            return lines
        }
        let total = Double(digests.count)
        lines.append("周报 \(digests.count) 周（每周最后一份）；平均 \(InspectFormat.number(Double(digests.map(\.sentences.count).reduce(0, +)) / total, 1)) 句。")
        lines.append("")
        var table = MarkdownTable(["项", "周数（占比）"])
        for topic in DigestTopic.allCases {
            table.append(["有「\(topic.rawValue)」", countShare(digests.filter { $0.sentences.contains { $0.topic == topic } }.count, of: total)])
        }
        func firstIs(_ match: (DigestVerdict) -> Bool) -> Int { digests.filter { $0.sentences.first.map { match($0.verdict) } ?? false }.count }
        table.append(["第一句说了变化", countShare(firstIs { if case .changed = $0 { true } else { false } }, of: total)])
        table.append(["第一句「变化不够判断」", countShare(firstIs { if case .notEnoughChangeToCall = $0 { true } else { false } }, of: total)])
        table.append(["第一句「数据还不够」", countShare(firstIs { if case .insufficientData = $0 { true } else { false } }, of: total)])
        let pushed = digests.filter { $0.pushedFindingKey != nil }
        let second = pushed.filter { $0.sentences.count >= 2 && $0.sentences[1].topic == .meaningfulTrends }
        table.append(["带推送的周里推送那条在第二句", countShare(second.count, of: Double(pushed.count))])
        lines.append(table.render())
        return lines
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
            hardwareChanges: analysis.hardwareChanges, holidays: analysis.holidays,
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
