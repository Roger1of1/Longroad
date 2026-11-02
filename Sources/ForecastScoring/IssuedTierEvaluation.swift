import Foundation

/// RD-1's tier probabilities scored against EV-4's target T1, tomorrow's issued tier (docs/research/2026-11-01-backend-and-prediction-
/// research.md; the draft targets in docs/plans/2026-11-02-rd1-slope-tier-validation-targets.md). Neutral types, so lr-inspect and
/// the replay lab can feed it; nothing here knows Longroad's records.
///
/// **The cases.** Each issued tier (one per local day) that carries a probability vector is a forecast of the next local day's
/// issued tier; a case needs that next-day issue (T1's outcome, "the next cycle's issued record"). Its two references read only what
/// was issued strictly before the forecast:
/// - **persistence**, "same as yesterday": the forecast day's own issued tier as a point forecast (`OrdinalForecast.certain`), a
///   one-member ensemble;
/// - **personal climatology**: the frequencies of the tiers issued on the `climatologyDays` local days before the forecast day
///   (`OrdinalForecast.frequencies`), needing at least `minimumClimatologyIssues` of them; a case without them is counted, not
///   scored.
///
/// **The scores** (`RankedProbability`, `SkillScore`, `BinaryReliability`), once at least `minimumPairs` cases are scored:
/// - the mean RPS of the vector, of persistence and of the climatology on the same cases;
/// - the classical RPSS of the vector against the climatology and against persistence (the vector is an analytic distribution,
///   so no ensemble correction applies to it, `SkillScore.debiased`'s documentation). Against a climatology estimated from at most
///   `climatologyDays` days the classical skill is optimistic; it is reported as such, not corrected;
/// - the small-sample correction of Weigel, Liniger & Appenzeller 2007 for the one-member reference: persistence's debiased RPSS_D
///   against the climatology, 1 − ⟨RPS_pers⟩ / (⟨RPS_Cl⟩ + ⟨D⟩), with D = `RankedProbability.intrinsicUnreliability(climatology:
///   members: 1)` of each case's own climatology, averaged (the paper's argument holds case by case: a one-member draw from a
///   case's climatology scores on average D worse than that climatology), so a "same as yesterday" with no skill expects 0;
/// - the CORP reliability of the vector's cumulative events "tier ≤ k" (`RankedProbability.cumulativeReliability`).
///
/// Below `minimumPairs` scored cases only the counts are given ("not enough data yet"). Sums run in case order (the issues sorted by
/// day, then issue time), so the result does not depend on the input order.
public enum IssuedTierEvaluation {

    /// One issued tier.
    public struct Issue: Sendable, Equatable {
        /// The local day it is the tier of, as a day number (consecutive days differ by 1).
        public let day: Int
        public let issuedAt: Date
        /// The tier shown, 0..<categories, lowest first.
        public let tier: Int
        /// P(tier = k) issued with it, k = 0..<categories; nil when none was.
        public let probabilities: [Double]?

        public init(day: Int, issuedAt: Date, tier: Int, probabilities: [Double]?) {
            self.day = day
            self.issuedAt = issuedAt
            self.tier = tier
            self.probabilities = probabilities
        }
    }

    /// The declared choices (EV-4: fixed before any record is read).
    public struct Settings: Sendable, Equatable {
        public let categories: Int
        public let climatologyDays: Int
        public let minimumClimatologyIssues: Int
        public let minimumPairs: Int

        public init(categories: Int, climatologyDays: Int, minimumClimatologyIssues: Int, minimumPairs: Int) {
            precondition(categories >= 2 && climatologyDays >= 1 && minimumClimatologyIssues >= 1 && minimumPairs >= 1)
            self.categories = categories
            self.climatologyDays = climatologyDays
            self.minimumClimatologyIssues = minimumClimatologyIssues
            self.minimumPairs = minimumPairs
        }

        /// The slope tier: four tiers; a 28-day climatology (the band's own baseline length) with at least 14 issues (the band's
        /// minimum nights); 28 scored cases before any score is given.
        public static let slopeTier = Settings(categories: 4, climatologyDays: 28, minimumClimatologyIssues: 14, minimumPairs: 28)
    }

    /// The scores, available only with `enough`.
    public struct Scores: Sendable, Equatable {
        public let meanScore: Double
        public let persistenceMeanScore: Double
        public let climatologyMeanScore: Double
        public let skillAgainstClimatology: SkillScore
        public let skillAgainstPersistence: SkillScore
        /// Persistence's RPSS_D against the climatology (Weigel et al. 2007, one member).
        public let persistenceDebiasedSkill: SkillScore
        /// The cumulative events "tier ≤ k", k = 0..<categories − 1.
        public let reliability: [BinaryReliability]
    }

    public struct Result: Sendable, Equatable {
        public let settings: Settings
        /// Issues given (after dropping all but the earliest issue of a day).
        public let issues: Int
        /// Issues with a probability vector.
        public let withForecast: Int
        /// Forecasts whose next local day has no issue.
        public let withoutNextDay: Int
        /// Forecasts with a next-day issue but fewer than `minimumClimatologyIssues` issues in their climatology window.
        public let withoutClimatology: Int
        /// Cases scored.
        public let scored: Int
        public let scores: Scores?

        public var enough: Bool { scores != nil }
    }

    /// The evaluation of `issues` (any order; a day with two issues keeps the earliest).
    public static func evaluate(_ issues: [Issue], settings: Settings = .slopeTier) -> Result {
        precondition(issues.allSatisfy { (0..<settings.categories).contains($0.tier) }, "an issued tier is outside the categories")
        var byDay: [Issue] = []
        for issue in issues.sorted(by: { ($0.day, $0.issuedAt) < ($1.day, $1.issuedAt) }) where byDay.last?.day != issue.day {
            byDay.append(issue)
        }
        var forecasts: [OrdinalForecast] = []
        var persistence: [OrdinalForecast] = []
        var climatologies: [OrdinalForecast] = []
        var outcomes: [Int] = []
        var withForecast = 0
        var withoutNextDay = 0
        var withoutClimatology = 0
        var start = 0
        for (index, issue) in byDay.enumerated() {
            guard let vector = issue.probabilities.flatMap(OrdinalForecast.init(probabilities:)),
                  vector.categories == settings.categories else { continue }
            withForecast += 1
            let next = index + 1 < byDay.count ? byDay[index + 1] : nil
            guard let next, next.day == issue.day + 1, next.issuedAt > issue.issuedAt else {
                withoutNextDay += 1
                continue
            }
            // The window: the climatologyDays local days before the forecast day, issued before the forecast.
            while start < index, byDay[start].day < issue.day - settings.climatologyDays { start += 1 }
            let window = byDay[start..<index].filter { $0.issuedAt < issue.issuedAt }.map(\.tier)
            guard window.count >= settings.minimumClimatologyIssues,
                  let climatology = OrdinalForecast.frequencies(of: window, categories: settings.categories),
                  let point = OrdinalForecast.certain(issue.tier, categories: settings.categories) else {
                withoutClimatology += 1
                continue
            }
            forecasts.append(vector)
            persistence.append(point)
            climatologies.append(climatology)
            outcomes.append(next.tier)
        }
        let scored = outcomes.count
        var scores: Scores?
        if scored >= settings.minimumPairs {
            let forecastScores = zip(forecasts, outcomes).map { RankedProbability.score($0, observed: $1) }
            let persistenceScores = zip(persistence, outcomes).map { RankedProbability.score($0, observed: $1) }
            let climatologyScores = zip(climatologies, outcomes).map { RankedProbability.score($0, observed: $1) }
            let corrections = climatologies.map { RankedProbability.intrinsicUnreliability(climatology: $0, members: 1) }
            if let skillClimatology = SkillScore.classical(scores: forecastScores, referenceScores: climatologyScores),
               let skillPersistence = SkillScore.classical(scores: forecastScores, referenceScores: persistenceScores),
               let persistenceClassical = SkillScore.classical(scores: persistenceScores, referenceScores: climatologyScores),
               let correction = SkillScore.mean(corrections),
               let reliability = RankedProbability.cumulativeReliability(forecasts, observed: outcomes) {
                scores = Scores(
                    meanScore: skillClimatology.meanScore, persistenceMeanScore: skillPersistence.referenceMeanScore,
                    climatologyMeanScore: skillClimatology.referenceMeanScore, skillAgainstClimatology: skillClimatology,
                    skillAgainstPersistence: skillPersistence,
                    persistenceDebiasedSkill: SkillScore(
                        count: scored, meanScore: persistenceClassical.meanScore,
                        referenceMeanScore: persistenceClassical.referenceMeanScore, correction: correction
                    ),
                    reliability: reliability
                )
            }
        }
        return Result(
            settings: settings, issues: byDay.count, withForecast: withForecast, withoutNextDay: withoutNextDay,
            withoutClimatology: withoutClimatology, scored: scored, scores: scores
        )
    }
}
