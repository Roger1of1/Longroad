import Foundation
import VitalsCore

extension ReportRenderer {

    /// 周报的句子，一句一行，按 `WeeklyDigest.sentences` 的顺序（Task 24）。纯函数，同一输入逐字同一输出。
    ///
    /// - `actionText`：周动作 W 的文字（动作码、措辞序号 → 句子；AppCore 经动作库按语言渲染，`Insights` 不依赖 ActionEngine）。
    ///   没给或认不得 → 「这周的一件事在周日的通知里」。
    public static func lines(
        for digest: WeeklyDigest, language: CopyLanguage, actionText: ((String, Int) -> String?)? = nil
    ) -> [String] {
        digest.sentences.map { line(for: $0, language: language, actionText: actionText) }
    }

    /// 一句。
    public static func line(for sentence: DigestSentence, language: CopyLanguage, actionText: ((String, Int) -> String?)? = nil) -> String {
        switch sentence.verdict {
        case .changed(let metric, let direction, let magnitude, let unit, let weeks):
            let values = [
                "metric": ReportCopy.metricName(metric).text(language),
                "amount": amountText(magnitude, unit: unit, language: language),
                "weeks": String(weeks),
            ]
            return changedCopy(topic: sentence.topic, metric: metric, direction: direction, unit: unit, weeks: weeks).text(language, values)
        case .notEnoughChangeToCall:
            return (sentence.topic == .sleepRegularity ? ReportCopy.digestRegularitySame : ReportCopy.digestWeekNotEnoughChange)
                .text(language)
        case .insufficientData:
            return (sentence.topic == .sleepRegularity ? ReportCopy.digestRegularityUnavailable : ReportCopy.digestWeekInsufficient)
                .text(language)
        case .experiment(let fact):
            return experimentCopy(fact).text(language, [
                "factor": ReportCopy.experimentFactor(fact.factorKey).text(language),
                "units": String(fact.units),
                "needed": fact.estimatedUnitsNeeded.map(String.init) ?? "",
            ])
        case .suggestion(let suggestion):
            switch suggestion {
            case .weeklyAction(let actionKey, let variant):
                guard let action = actionText?(actionKey, variant) else { return ReportCopy.digestSuggestionActionElsewhere.text(language) }
                return ReportCopy.digestSuggestionAction.text(language, ["action": action])
            case .tryAssociation(let behavior):
                return ReportCopy.digestSuggestionTryAssociation.text(language, ["behavior": ReportCopy.behaviorName(behavior).text(language)])
            case .keepGoing:
                return ReportCopy.digestSuggestionKeepGoing.text(language)
            }
        }
    }

    /// 幅度的文字：数按单位取位数（小时说成分钟），再套单位的写法。
    public static func amountText(_ magnitude: Double, unit: MetricUnit, language: CopyLanguage) -> String {
        let value = unit == .hours ? magnitude * 60 : magnitude
        return ReportCopy.amount(unit).text(language, ["value": ReportNumber.text(value, fractionDigits: amountFractionDigits(unit))])
    }

    /// 句子里幅度的小数位（变化量，不是读数本身：心率、步数、分钟、百分比取整，呼吸率、皮温、最大摄氧量一位，步速两位）。
    static func amountFractionDigits(_ unit: MetricUnit) -> Int {
        switch unit {
        case .milliseconds, .beatsPerMinute, .percent, .hours, .minuteOfDay, .sriPoints, .steps, .stepEquivalents, .years: 0
        case .breathsPerMinute, .degreesCelsiusDelta, .mlPerKgPerMin, .checkInPoints: 1
        case .metersPerSecond: 2
        }
    }

    /// `.changed` 按话题取句式：第一句（本周对前四周，1 周与连续几周两种）、第三句（规律性）、其余（有意义的趋势；只看方向的指标不写幅度，
    /// 作息波动单说）。
    static func changedCopy(topic: DigestTopic, metric: MetricID, direction: ChangeVerdict, unit: MetricUnit, weeks: Int) -> LocalizedCopy {
        let higher = direction == .higher
        switch topic {
        case .weekVersusMonth:
            if weeks >= 2 { return higher ? ReportCopy.digestWeekHigherRunning : ReportCopy.digestWeekLowerRunning }
            return higher ? ReportCopy.digestWeekHigher : ReportCopy.digestWeekLower
        case .sleepRegularity:
            return higher ? ReportCopy.digestRegularityHigher : ReportCopy.digestRegularityLower
        case .meaningfulTrends, .experiment, .oneSuggestion:
            if metric == .sleepRegularity, unit == .hours {
                return higher ? ReportCopy.digestTimingLessVariable : ReportCopy.digestTimingMoreVariable
            }
            if MetricStyleCatalog.style(for: metric).directionOnly {
                return higher ? ReportCopy.digestTrendHigherDirectionOnly : ReportCopy.digestTrendLowerDirectionOnly
            }
            return higher ? ReportCopy.digestTrendHigher : ReportCopy.digestTrendLower
        }
    }

    static func experimentCopy(_ fact: ExperimentStatusFact) -> LocalizedCopy {
        switch fact.verdict {
        case .helps: ReportCopy.digestExperimentHelps
        case .probablyNoDifference: ReportCopy.digestExperimentProbablyNoDifference
        case .possiblyWorse: ReportCopy.digestExperimentPossiblyWorse
        case .observing: fact.estimatedUnitsNeeded == nil ? ReportCopy.digestExperimentObserving : ReportCopy.digestExperimentObservingNeeded
        }
    }
}
