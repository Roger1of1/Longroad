import AgeEngine
import Foundation
import Ingestion
import ModelEngine

/// The before-and-after table of section 5: one week's inputs through the body-age formula of AgeEngine 3.4.0 to 3.7.1
/// (`BaselineAgeCalculator.Legacy`) and through 3.8.0's, signal by signal. Roger decides on 3.8.0 with this table
/// (docs/plans/2026-12-25-age-engine-3-8-preregistration.md, section 8). A pure function.
enum BodyAgeComparison {

    /// The same readings as the old formula took them: cardio fitness counted 0 years once the latest reading was more than 28 days old, and
    /// was gone after 60. The other signals went in as they do now.
    static func formerInputs(_ inputs: AgeInputs, vo2MaxSamples: [(date: Date, value: Double)], now: Date) -> AgeInputs {
        var metrics = inputs.metrics
        if let fitness = inputs.metrics[.vo2Max] {
            let counted = AgeInputsBuilder.qualifiedVO2Samples(vo2MaxSamples, now: now)
            let fresh = AgeInputsBuilder.qualifiedVO2Samples(vo2MaxSamples, withinDays: AgeParameters.Metric.VO2Max.staleAfterDays, now: now)
            let former = MetricObservation(value: fitness.value, posteriorSD: fitness.posteriorSD, isStale: fresh.isEmpty)
            metrics[.vo2Max] = counted.isEmpty ? nil : former
        }
        return AgeInputs(
            profile: inputs.profile, metrics: metrics, vo2MaxCalibrationOffset: inputs.vo2MaxCalibrationOffset,
            sleepRHRReferenceOverride: inputs.sleepRHRReferenceOverride
        )
    }

    /// `lastShown`: the last number the phone showed with the old formula, with the version that made it.
    static func lines(
        inputs: AgeInputs, formerInputs: AgeInputs, estimate: BaselineAgeEstimate, lastShown: (delta: Int, version: String)?
    ) -> [String] {
        let before = BaselineAgeCalculator.Legacy.contributions(formerInputs)
        let after = BaselineAgeCalculator.contributions(inputs, b: AgeParameters.Gompertz.b, retention: .mid)
        let age = inputs.profile.ageYears

        var table = MarkdownTable(["", "读数", "旧：参照", "旧：系数", "旧：年", "新：参照", "新：系数", "新：年"])
        for (old, new) in zip(before, after) {
            let metric = new.metric
            let digits = metric == .walkingSpeed ? 2 : 1
            table.append([
                AgeSection.metricName(metric),
                reading(metric, inputs: inputs).map { InspectFormat.number($0, digits) } ?? "没有",
                InspectFormat.number(BaselineAgeCalculator.Legacy.reference(for: metric, inputs: formerInputs), digits),
                InspectFormat.number(old.weight, 1), years(old),
                InspectFormat.number(BaselineAgeCalculator.reference(for: metric, inputs: inputs), digits),
                InspectFormat.number(new.weight, 1), years(new),
            ])
        }
        let formerCenter = BaselineAgeCalculator.Legacy.center(formerInputs)
        let shrinkage = BaselineAgeCalculator.shrinkage(ageYears: age)
        table.append(["相加", "", "", "", InspectFormat.signed(sum(before), 2), "", "", InspectFormat.signed(sum(after), 2)])
        table.append(["× s(年龄)", "", "", "", InspectFormat.number(shrinkage, 1), "", "", "不再乘"])
        table.append(["合计（截到 ±10）", "", "", "", InspectFormat.signed(formerCenter, 2), "", "", InspectFormat.signed(estimate.delta, 2)])
        table.append(["显示", "", "", "", shown(IntegerLag.roundedCandidate(formerCenter), age: age), "", "", shownNow(estimate, age: age)])

        var lines = ["### 新旧公式对照（最近一周的同一份输入）", "", table.render(), ""]
        lines.append(
            "旧 = AgeEngine 3.7.1 及之前，新 = 3.8.0 起。r、b 与风险比两边相同；换的是系数、心肺适能的参照、乘不乘 s(年龄)，"
                + "和心肺适能的读数算多久（旧 28 天，新 90 天）。显示 = 合计四舍五入；新公式的身体年龄不低于 18 岁。"
        )
        if let lastShown {
            lines.append(
                "手机上最近一次由旧公式显示的是 \(shown(lastShown.delta, age: age))（AgeEngine \(lastShown.version)）；"
                    + "更新后的第一次结算直接显示新公式的数，只此一次。"
            )
        }
        return lines
    }

    // MARK: - Cells

    /// The value that went in; fitness with the lab offset.
    private static func reading(_ metric: AgeMetric, inputs: AgeInputs) -> Double? {
        guard let observation = inputs.metrics[metric] else { return nil }
        return metric == .vo2Max ? observation.value + (inputs.vo2MaxCalibrationOffset ?? 0) : observation.value
    }

    private static func years(_ contribution: MetricContribution) -> String {
        contribution.isGreyed ? "不计" : InspectFormat.signed(contribution.years, 2)
    }

    private static func sum(_ contributions: [MetricContribution]) -> Double {
        contributions.reduce(0) { $0 + $1.years }
    }

    /// The number, and the body age it makes: `-3（37 岁）`.
    private static func shown(_ delta: Int, age: Double) -> String {
        "\(InspectFormat.signed(Double(delta), 0))（\(Int(age.rounded(.down)) + delta) 岁）"
    }

    /// What the first settlement after the update shows: no lag, the floor at 18, or no number at all.
    private static func shownNow(_ estimate: BaselineAgeEstimate, age: Double) -> String {
        guard estimate.missing == nil else { return AgeSection.shownText(estimate) }
        return shown(BodyAgeFloor.raised(IntegerLag.roundedCandidate(estimate.delta), ageYears: age), age: age)
    }
}
