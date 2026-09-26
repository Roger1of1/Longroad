import Foundation
import VitalsCore

/// 周报 v2（B5；计划 Task 24，裁定 R-P7-30）：同一周的至多五句，按 `DigestTopic` 顺序，缺的跳过。纯函数、确定性。
///
/// 1. **本周对前四周**（总有一句）：HRV、睡眠 RHR、睡眠时长、步数里，按 T23 的摘要口径（最近 7 天对之前 28 天、门槛与 1.96 × 标准误两道、
///    同一设备才比）过了门槛、且幅度比（|差| / 门槛）最大的一项——写清多少（「比前四周平均高 4 bpm」）与持续多久（往回逐周重算同一个摘要，
///    同方向连着几周，至多 8 周）。都不过 → 「变化不够判断」（记最接近门槛的那一项）；都没有足够的数 → 「数据还不够」。
/// 2. **有意义的趋势**：推送选中的那条**必须**在这里，而且就是全文第二句（不变式，R-P7-30）；另可加一条同窗的其余发现（去重同推送）。
///    没有 → 省略。
/// 3. **规律性**：本周 SRI 对之前 8 周的中位，|差| ≥ 5 分才说高 / 低，否则「和平常差不多」；之前的周值不到 4 个不比（省略）；
///    本周算不出 SRI → 「这周戴得不够」（完全没有睡眠数据、也没有历史的新用户省略）。
/// 4. **实验**：每个要报的因子一句（四态与读段数 / 所需读段数）；关闭或未开始 → 省略。
/// 5. **一条建议**：`SuggestionPicker`。
///
/// **至多五句**（裁定 R-P7-E23）：第二、四两个话题可能各有两句，于是先放「必有」的——第一句、推送的那条（没有推送时第二个话题的第一条）、
/// 规律性、第一个实验因子、建议，这五样至多五句——再按话题顺序补「可选」的（第二个话题的另一条、其余的实验因子），满五句为止。
/// 推送那条永远在全文第二句：第一句总在，它是第二个话题的第一条。
///
/// 句子里只放判定（枚举、数与键），不存文字；数字在渲染时只经占位符进句子（`ReportRenderer.lines(for:language:actionText:)`）。
/// 身体年龄不是周报的话题（关闭身体年龄的用户周报本来就不含它，R-P7-A11）。
public enum WeeklyDigestBuilder {

    public static func build(_ inputs: WeeklyDigestInputs) -> WeeklyDigest {
        let weekHasData = weekHasData(inputs)
        var slots: [(sentence: DigestSentence, optional: Bool)] = [
            (DigestSentence(topic: .weekVersusMonth, verdict: weekVersusMonth(inputs)), false),
        ]
        if let pushed = inputs.pushed {
            slots.append((DigestSentence(topic: .meaningfulTrends, verdict: pushed.verdict), false))
        }
        if let extra = inputs.otherFindings.first(where: { $0.key != inputs.pushed?.key }) {
            slots.append((DigestSentence(topic: .meaningfulTrends, verdict: extra.verdict), inputs.pushed != nil))
        }
        if let regularity = sleepRegularity(inputs) {
            slots.append((DigestSentence(topic: .sleepRegularity, verdict: regularity), false))
        }
        for (index, fact) in inputs.experiments.enumerated() {
            slots.append((DigestSentence(topic: .experiment, verdict: .experiment(fact)), index > 0))
        }
        if let suggestion = SuggestionPicker.pick(
            weeklyAction: inputs.weeklyAction, associations: inputs.associations, weekHasData: weekHasData
        ) {
            slots.append((DigestSentence(topic: .oneSuggestion, verdict: .suggestion(suggestion)), false))
        }
        let limit = InsightsConstants.Digest.maximumSentences
        var budget = limit - slots.filter { !$0.optional }.count
        let sentences = slots.compactMap { slot -> DigestSentence? in
            guard slot.optional else { return slot.sentence }
            guard budget > 0 else { return nil }
            budget -= 1
            return slot.sentence
        }
        return WeeklyDigest(
            weekIndex: inputs.weekIndex, days: inputs.days, sentences: Array(sentences.prefix(limit)),
            pushedFindingKey: inputs.pushed?.key, charts: charts(sentences)
        )
    }

    // MARK: - 第一句：本周对前四周

    /// 一个候选指标在以 `end` 结尾的「最近 7 天对之前 28 天」上的摘要。
    static func summary(_ series: MetricSeries, changes: [LocalDay], endingAt end: LocalDay) -> SeriesSummary {
        typealias S = InsightsConstants.Series
        let start = end.adding(days: -(S.summaryLatestDays + S.summaryPreviousDays - 1))
        let points = series.points.filter { $0.day >= start && $0.day <= end }
        return SeriesSummarizer.summary(metric: series.metric, points: points, days: start...end, deviceChanges: changes)
    }

    static func weekVersusMonth(_ inputs: WeeklyDigestInputs) -> DigestVerdict {
        typealias D = InsightsConstants.Digest
        let end = inputs.days.upperBound
        let window = end.adding(days: -(D.windowDays - 1))...end
        var changed: [(metric: MetricID, ratio: Double, summary: SeriesSummary, weeks: Int)] = []
        var quiet: [(metric: MetricID, ratio: Double)] = []
        for metric in D.weekVersusMonthMetrics {
            let series = MetricSeriesBuilder.series(metric, inputs: inputs.series, days: window)
            let changes = SeriesAnnotator.deviceChanges(for: metric, inputs: inputs.series)
            let current = summary(series, changes: changes, endingAt: end)
            let ratio = (current.change.map(abs) ?? 0) / InsightsConstants.Series.summaryThreshold(metric)
            switch current.verdict {
            case .higher, .lower:
                var weeks = 1
                while weeks < D.maximumStreakWeeks,
                      summary(series, changes: changes, endingAt: end.adding(days: -7 * weeks)).verdict == current.verdict {
                    weeks += 1
                }
                changed.append((metric, ratio, current, weeks))
            case .notEnoughChangeToCall:
                quiet.append((metric, ratio))
            case .insufficientData:
                continue
            }
        }
        // 并列取候选顺序靠前的：`max(by:)` 在相等时返回后者，所以用严格的「更大才换」。
        if let best = changed.reduce(nil as (metric: MetricID, ratio: Double, summary: SeriesSummary, weeks: Int)?, { best, next in
            guard let best else { return next }
            return next.ratio > best.ratio ? next : best
        }), let change = best.summary.change {
            let (magnitude, unit) = amount(metric: best.metric, change: change)
            return .changed(metric: best.metric, direction: best.summary.verdict, magnitude: magnitude, unit: unit, weeks: best.weeks)
        }
        if let closest = quiet.reduce(nil as (metric: MetricID, ratio: Double)?, { best, next in
            guard let best else { return next }
            return next.ratio > best.ratio ? next : best
        }) {
            return .notEnoughChangeToCall(metric: closest.metric)
        }
        return .insufficientData(metric: D.weekVersusMonthMetrics[0])
    }

    /// 摘要的差 → 句子里的幅度与单位：HRV 的 ln 差换成百分比（`DigestFinding.percent`），其余按存储单位取绝对值。
    static func amount(metric: MetricID, change: Double) -> (Double, MetricUnit) {
        let style = MetricStyleCatalog.style(for: metric)
        if style.scale == .logarithmic { return (DigestFinding.percent(lnChange: change), .percent) }
        return (abs(change), style.unit)
    }

    /// 这一周有没有任何数：第一句的四个指标在这 7 天里有值，或本周算得出 SRI。
    static func weekHasData(_ inputs: WeeklyDigestInputs) -> Bool {
        let week = inputs.days
        if inputs.series.sleepRegularity.contains(where: { $0.day == week.upperBound }) { return true }
        return InsightsConstants.Digest.weekVersusMonthMetrics.contains { metric in
            MetricSeriesBuilder.series(metric, inputs: inputs.series, days: week).points.contains { $0.value != nil }
        }
    }

    // MARK: - 第三句：规律性

    static func sleepRegularity(_ inputs: WeeklyDigestInputs) -> DigestVerdict? {
        typealias D = InsightsConstants.Digest
        let end = inputs.days.upperBound
        let weekly = inputs.series.sleepRegularity.sorted { $0.day < $1.day }
        let usual = weekly.filter { $0.day < inputs.days.lowerBound && $0.day >= end.adding(days: -7 * D.sriUsualWeeks) }
            .suffix(D.sriUsualWeeks).map(\.value)
        guard let thisWeek = weekly.last(where: { $0.day == end })?.value else {
            let sleptThisWeek = inputs.series.nights.contains { inputs.days.contains($0.day) && $0.row.sleepOnset != nil }
            return sleptThisWeek || !usual.isEmpty ? .insufficientData(metric: .sleepRegularity) : nil
        }
        guard usual.count >= D.sriUsualMinimum, let median = DeterministicStats.median(usual) else { return nil }
        let difference = thisWeek - median
        guard abs(difference) >= D.sriChangeThreshold else { return .notEnoughChangeToCall(metric: .sleepRegularity) }
        return .changed(
            metric: .sleepRegularity, direction: difference > 0 ? .higher : .lower, magnitude: abs(difference), unit: .sriPoints, weeks: 1
        )
    }

    // MARK: - 图

    /// 建议配的 12 个月图：句子里说了变化（或规律性有值）的指标，按句子顺序去重。
    static func charts(_ sentences: [DigestSentence]) -> [MetricID] {
        var result: [MetricID] = []
        for sentence in sentences {
            let metric: MetricID?
            switch sentence.verdict {
            case .changed(let changed, _, _, _, _): metric = changed
            case .notEnoughChangeToCall(let quiet): metric = sentence.topic == .sleepRegularity ? quiet : nil
            case .insufficientData, .experiment, .suggestion: metric = nil
            }
            if let metric, !result.contains(metric) { result.append(metric) }
        }
        return result
    }
}
