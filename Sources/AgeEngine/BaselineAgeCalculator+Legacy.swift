import Foundation
import ModelEngine

extension BaselineAgeCalculator {

    /// The body-age arithmetic of AgeEngine 3.4.0 to 3.7.1, bit for bit, **for comparison only**: the before-and-after table of lr-inspect,
    /// on which 3.8.0 is decided, and the tests' column of old values. The app shows, stores and exports nothing that comes from here.
    ///
    /// Δ = clamp( s(age) × Σ_i r_i · w_i · ln(HR_i) / b · deviation_i , ±10 ), with w = 0.6, 0.6, 0.5 for fitness, sleeping heart rate and
    /// sleep regularity, and the HUNT means as the fitness reference. Everything else is what 3.8.0 uses.
    public enum Legacy {

        /// As `BaselineAgeCalculator.contributions` at b 0.09 and the middle r.
        public static func contributions(_ inputs: AgeInputs) -> [MetricContribution] {
            BaselineAgeCalculator.contributions(
                inputs, b: AgeParameters.Gompertz.b, retention: .mid,
                weight: { weight(for: $0, profile: inputs.profile) }, reference: { reference(for: $0, inputs: inputs) }
            )
        }

        public static func center(_ inputs: AgeInputs) -> Double {
            let sum = contributions(inputs).reduce(0) { $0 + $1.years }
            return clampedTotal(shrinkage(ageYears: inputs.profile.ageYears) * sum)
        }

        /// w. Walking speed's weight by age is the same in both.
        static func weight(for metric: AgeMetric, profile: UserProfile) -> Double {
            switch metric {
            case .vo2Max: AgeParameters.Metric.VO2Max.Legacy.weight
            case .sleepRHR: AgeParameters.Metric.SleepRHR.Legacy.weight
            case .sleepRegularity: AgeParameters.Metric.SleepRegularity.Legacy.weight
            case .walkingSpeed: BaselineAgeCalculator.weight(for: metric, profile: profile)
            }
        }

        /// The reference: only fitness's differs.
        public static func reference(for metric: AgeMetric, inputs: AgeInputs) -> Double {
            guard metric == .vo2Max else { return BaselineAgeCalculator.reference(for: metric, inputs: inputs) }
            return AgeParameters.Norms.Legacy.vo2Max(sex: inputs.profile.sex, ageYears: inputs.profile.ageYears)
        }
    }
}
