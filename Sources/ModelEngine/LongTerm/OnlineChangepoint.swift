import Foundation

/// Bayesian online changepoint detection (BOCPD) with a conjugate Normal model of unknown mean and variance, a constant hazard and a
/// bounded number of run-length hypotheses. R. P. Adams and D. J. C. MacKay, "Bayesian Online Changepoint Detection", 2007,
/// https://arxiv.org/abs/0710.3742. RD-2's shadow detector (`LevelShiftShadow`) is its only user; nothing in the engine's outputs
/// reads it.
///
/// **Model.** A series is a sequence of segments. Within one, values are independent N(μ, 1/τ) with τ ~ Gamma(α₀, β₀) and
/// μ | τ ~ N(μ₀, 1/(κ₀τ)), the Normal-Gamma prior; segments are independent. A segment begins at a row with probability H whatever
/// the current run length (a constant hazard).
///
/// **Recursion.** The state holds one hypothesis per possible start of the current segment, with that segment's Normal-Gamma
/// posterior and the posterior probability that the current segment began there. A row with a value x: every hypothesis continues
/// with weight p · (1 − H) · f(x | its posterior), and a new segment begins at this row with weight H · f(x | prior) (the hypotheses'
/// probabilities sum to 1); then the weights are normalised and every posterior, the new one included, is updated with x. So the
/// first value of a new segment is evaluated under the prior predictive in its own row, and evidence for a change shows on the
/// change's first night. Adams & MacKay's Algorithm 1 evaluates that value one step later, under the predictive of the empty run
/// created in the row before; the model is the same up to this index. A row without a value applies the hazard and no likelihood: the
/// hypotheses continue with weight p · (1 − H) and a new, empty segment begins with weight H.
///
/// The predictive f(x | μ, κ, α, β) is Student-t with 2α degrees of freedom, location μ and scale² β(κ + 1)/(ακ); the update is
/// κ' = κ + 1, μ' = (κμ + x)/κ', α' = α + ½, β' = β + κ(x − μ)²/(2κ') (K. P. Murphy, "Conjugate Bayesian analysis of the Gaussian
/// distribution", 2007, section 3, https://www.cs.ubc.ca/~murphyk/Papers/bayesGauss.pdf). Densities are combined in log space with
/// their maximum subtracted, so a far outlier cannot underflow every weight.
///
/// **Truncation.** At most `maximumHypotheses` hypotheses. When a row would make one more, the oldest is merged into the next
/// oldest: their probabilities add, and the merged hypothesis keeps the younger one's start and statistics. The oldest hypothesis
/// therefore always holds the statistics of the values in the last `maximumHypotheses` rows ("the segment began at least that long
/// ago"): bounded memory and work per row, and bounded information in the longest run. Until a series has made that many rows
/// nothing is merged, and the result equals the untruncated recursion bit for bit.
///
/// **Determinism.** No randomness and no clock; hypotheses are kept youngest first and every sum runs in that order. `lgamma`, `log`,
/// `log1p` and `exp` come from the platform's libm, so Linux and macOS may differ in the last bits (B3).
public enum OnlineChangepoint {

    /// A Normal-Gamma distribution over (μ, τ).
    public struct NormalGamma: Sendable, Equatable, Codable {
        public let mean: Double
        public let kappa: Double
        public let alpha: Double
        public let beta: Double

        public init(mean: Double, kappa: Double, alpha: Double, beta: Double) {
            self.mean = mean
            self.kappa = kappa
            self.alpha = alpha
            self.beta = beta
        }

        /// The posterior after one more value.
        public func updated(with x: Double) -> NormalGamma {
            let kappa1 = kappa + 1
            let deviation = x - mean
            return NormalGamma(
                mean: (kappa * mean + x) / kappa1,
                kappa: kappa1,
                alpha: alpha + 0.5,
                beta: beta + kappa * deviation * deviation / (2 * kappa1)
            )
        }

        /// The predictive's degrees of freedom, 2α.
        public var predictiveDegreesOfFreedom: Double { 2 * alpha }

        /// The predictive's squared scale, β(κ + 1)/(ακ).
        public var predictiveScaleSquared: Double { beta * (kappa + 1) / (alpha * kappa) }

        /// ln f(x) of the Student-t predictive.
        public func logPredictive(_ x: Double) -> Double {
            logPredictive(x, logGammaRatio: lgamma(alpha + 0.5) - lgamma(alpha))
        }

        /// The same with lnΓ(α + ½) − lnΓ(α) given (the state caches it by the number of values).
        func logPredictive(_ x: Double, logGammaRatio: Double) -> Double {
            let nu = 2 * alpha
            let scale2 = predictiveScaleSquared
            let deviation = x - mean
            return logGammaRatio - 0.5 * log(nu * Double.pi * scale2) - (alpha + 0.5) * log1p(deviation * deviation / (nu * scale2))
        }
    }

    /// "The current segment began at row `start`."
    public struct Hypothesis: Sendable, Equatable {
        /// The row of the segment's first night.
        public let start: Int
        /// False for the segment a caller starts the state with (it began at a restart, not at a detected change).
        public let beganAtChange: Bool
        /// The segment's posterior: the prior updated with its values.
        public let posterior: NormalGamma
        /// How many values the posterior holds (beyond the prior).
        public let count: Int
        /// P(the current segment began at `start` | the values so far).
        public let probability: Double

        public init(start: Int, beganAtChange: Bool, posterior: NormalGamma, count: Int, probability: Double) {
            self.start = start
            self.beganAtChange = beganAtChange
            self.posterior = posterior
            self.count = count
            self.probability = probability
        }

        /// The segment's age at `day`: rows since it began, its first row counting as 1.
        public func age(at day: Int) -> Int {
            day - start + 1
        }
    }

    /// The detector's state.
    public struct State: Sendable, Equatable {
        public let prior: NormalGamma
        public let hazard: Double
        public let maximumHypotheses: Int
        /// The hypotheses, youngest first. Their probabilities sum to 1.
        public private(set) var hypotheses: [Hypothesis]
        /// The last row processed.
        public private(set) var day: Int
        /// lnΓ(α₀ + n/2 + ½) − lnΓ(α₀ + n/2) for n = 0…`maximumHypotheses` + `initialCount`: every hypothesis's α is α₀ + count/2.
        private let logGammaRatios: [Double]

        /// A state whose only hypothesis is `initial` (probability 1), after row `day`. `initial.posterior` must be `prior`
        /// updated with `initial.count` values.
        public init(prior: NormalGamma, hazard: Double, maximumHypotheses: Int, initial: Hypothesis, day: Int) {
            precondition(hazard > 0 && hazard < 1, "hazard in (0, 1)")
            precondition(maximumHypotheses >= 2, "at least two hypotheses")
            self.prior = prior
            self.hazard = hazard
            self.maximumHypotheses = maximumHypotheses
            self.day = day
            self.hypotheses = [Hypothesis(
                start: initial.start, beganAtChange: initial.beganAtChange, posterior: initial.posterior, count: initial.count,
                probability: 1
            )]
            let tableSize = min(maximumHypotheses, 4_096) + initial.count + 1
            self.logGammaRatios = (0..<tableSize).map { n in
                let alpha = prior.alpha + Double(n) / 2
                return lgamma(alpha + 0.5) - lgamma(alpha)
            }
        }

        private func logPredictive(_ x: Double, of hypothesis: Hypothesis) -> Double {
            if hypothesis.count < logGammaRatios.count {
                return hypothesis.posterior.logPredictive(x, logGammaRatio: logGammaRatios[hypothesis.count])
            }
            return hypothesis.posterior.logPredictive(x)
        }

        /// Processes rows up to `day`: rows before it without a value, `day` itself with `value` (nil: no value). A `day` not
        /// after the last processed row is ignored.
        public mutating func advance(day: Int, value: Double?) {
            guard day > self.day else { return }
            while self.day + 1 < day {
                step(value: nil)
            }
            step(value: value)
        }

        private mutating func step(value: Double?) {
            let row = day + 1
            var next: [Hypothesis] = []
            next.reserveCapacity(hypotheses.count + 1)
            if let x = value {
                // Log weights: ln H + ln f(x | prior) for the new segment, ln p + ln(1 − H) + ln f(x | posterior) for the others
                // (ln 0 = −∞ for a probability that underflowed). The new segment's is finite, so the peak is too.
                let logNew = log(hazard) + prior.logPredictive(x, logGammaRatio: logGammaRatios[0])
                let logContinue = log1p(-hazard)
                let logs = hypotheses.map { log($0.probability) + logContinue + logPredictive(x, of: $0) }
                var peak = logNew
                for l in logs where l > peak { peak = l }
                let newWeight = exp(logNew - peak)
                var weights: [Double] = []
                weights.reserveCapacity(hypotheses.count)
                var total = newWeight
                for l in logs {
                    let w = exp(l - peak)
                    weights.append(w)
                    total += w
                }
                next.append(Hypothesis(
                    start: row, beganAtChange: true, posterior: prior.updated(with: x), count: 1, probability: newWeight / total
                ))
                for (hypothesis, w) in zip(hypotheses, weights) {
                    next.append(Hypothesis(
                        start: hypothesis.start, beganAtChange: hypothesis.beganAtChange, posterior: hypothesis.posterior.updated(with: x),
                        count: hypothesis.count + 1, probability: w / total
                    ))
                }
            } else {
                var total = hazard
                var weights: [Double] = []
                weights.reserveCapacity(hypotheses.count)
                for hypothesis in hypotheses {
                    let w = hypothesis.probability * (1 - hazard)
                    weights.append(w)
                    total += w
                }
                next.append(Hypothesis(start: row, beganAtChange: true, posterior: prior, count: 0, probability: hazard / total))
                for (hypothesis, w) in zip(hypotheses, weights) {
                    next.append(Hypothesis(
                        start: hypothesis.start, beganAtChange: hypothesis.beganAtChange, posterior: hypothesis.posterior,
                        count: hypothesis.count, probability: w / total
                    ))
                }
            }
            if next.count > maximumHypotheses {
                let oldest = next.removeLast()
                let younger = next.removeLast()
                next.append(Hypothesis(
                    start: younger.start, beganAtChange: younger.beganAtChange, posterior: younger.posterior, count: younger.count,
                    probability: younger.probability + oldest.probability
                ))
            }
            hypotheses = next
            day = row
        }

        /// P(the current segment began at a change and its age is in `ages`), summed youngest first.
        public func probability(ofAges ages: ClosedRange<Int>) -> Double {
            var total = 0.0
            for hypothesis in hypotheses where hypothesis.beganAtChange && ages.contains(hypothesis.age(at: day)) {
                total += hypothesis.probability
            }
            return total
        }

        /// The most probable hypothesis that began at a change with an age in `ages`; of equal ones, the youngest.
        public func mostProbable(ofAges ages: ClosedRange<Int>) -> Hypothesis? {
            var best: Hypothesis?
            for hypothesis in hypotheses where hypothesis.beganAtChange && ages.contains(hypothesis.age(at: day)) {
                if best.map({ hypothesis.probability > $0.probability }) ?? true {
                    best = hypothesis
                }
            }
            return best
        }
    }
}
