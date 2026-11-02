import Foundation
import Testing
@testable import ForecastScoring

/// RD-1's tier probabilities against T1 (tomorrow's issued tier): the cases and their references by hand, the counts, the minimum,
/// the small-sample correction, and independence from the input order.
@Suite("Issued tiers against tomorrow's tier: cases, references, counts, Weigel's correction, order")
struct IssuedTierEvaluationTests {

    typealias E = IssuedTierEvaluation

    static let origin = Date(timeIntervalSince1970: 1_790_000_000)

    static func issue(_ day: Int, tier: Int, _ probabilities: [Double]? = nil, hour: Double = 8) -> E.Issue {
        E.Issue(day: day, issuedAt: origin.addingTimeInterval(Double(day) * 86_400 + hour * 3_600), tier: tier, probabilities: probabilities)
    }

    /// Two scored cases worked by hand (settings: 4 tiers, a 2-day climatology from 1 issue, scores from 2 cases).
    static let small = E.Settings(categories: 4, climatologyDays: 2, minimumClimatologyIssues: 1, minimumPairs: 2)
    static let handIssues: [E.Issue] = [
        issue(0, tier: 1),
        issue(1, tier: 2, [0, 0.25, 0.5, 0.25]),
        issue(2, tier: 1, [0.125, 0.5, 0.375, 0]),
        issue(3, tier: 1),
        issue(5, tier: 3, [0, 0, 0.5, 0.5]),
    ]

    @Test("By hand: RPS of the vector, persistence and climatology; both skill scores; persistence's RPSS_D; counts")
    func workedByHand() throws {
        let result = E.evaluate(Self.handIssues, settings: Self.small)
        #expect(result.issues == 5 && result.withForecast == 3 && result.withoutNextDay == 1 && result.withoutClimatology == 0)
        #expect(result.scored == 2 && result.enough)
        let scores = try #require(result.scores)
        // Day 1 → day 2 (tier 1): F = (0, 0.25, 0.75) vs O = (0, 1, 1): 0.5625 + 0.0625 = 0.625. Persistence (2): 1.
        //   Climatology (day 0: tier 1): 0, D = 0.
        // Day 2 → day 3 (tier 1): F = (0.125, 0.625, 1): 0.015625 + 0.140625 = 0.15625. Persistence (1): 0.
        //   Climatology (days 0, 1: tiers 1, 2 → 0, ½, ½, 0): F = (0, 0.5, 1): 0.25; D = 0.5 × 0.5 = 0.25.
        #expect(scores.meanScore == (0.625 + 0.15625) / 2)
        #expect(scores.persistenceMeanScore == 0.5 && scores.climatologyMeanScore == 0.125)
        #expect(scores.skillAgainstClimatology.value == 1 - 0.390625 / 0.125)
        #expect(scores.skillAgainstPersistence.value == 1 - 0.390625 / 0.5)
        #expect(scores.persistenceDebiasedSkill.correction == 0.125)
        #expect(scores.persistenceDebiasedSkill.value == 1 - 0.5 / (0.125 + 0.125), "Weigel: persistence against climatology + D")
        // The cumulative events' mean Brier scores add up to the mean RPS.
        #expect(scores.reliability.count == 3)
        let sum = scores.reliability.reduce(0) { $0 + $1.meanScore }
        #expect(abs(sum - scores.meanScore) <= 1e-15)
    }

    @Test("Not enough data yet: fewer scored cases than the minimum give counts and no scores")
    func notEnough() {
        let strict = E.Settings(categories: 4, climatologyDays: 2, minimumClimatologyIssues: 1, minimumPairs: 3)
        let result = E.evaluate(Self.handIssues, settings: strict)
        #expect(result.scored == 2 && !result.enough && result.scores == nil)
        let empty = E.evaluate([])
        #expect(empty.issues == 0 && empty.scored == 0 && empty.scores == nil)
    }

    @Test("The climatology reads only earlier issues: too few in the window is counted, not scored")
    func climatologyWindow() {
        let needTwo = E.Settings(categories: 4, climatologyDays: 2, minimumClimatologyIssues: 2, minimumPairs: 1)
        let result = E.evaluate(Self.handIssues, settings: needTwo)
        // Day 1's window holds day 0 only; day 2's holds days 0 and 1.
        #expect(result.withoutClimatology == 1 && result.scored == 1)
        // An issue in the window but issued after the forecast (a late backfill) is left out.
        var late = Self.handIssues
        late[0] = Self.issue(0, tier: 1, hour: 24 * 3)
        let lateResult = E.evaluate(late, settings: needTwo)
        #expect(lateResult.withoutClimatology == 2 && lateResult.scored == 0)
    }

    @Test("Order and duplicates: any input order gives the same result; a day issued twice keeps its earliest issue")
    func orderAndDuplicates() {
        let reference = E.evaluate(Self.handIssues, settings: Self.small)
        #expect(E.evaluate(Self.handIssues.reversed(), settings: Self.small) == reference)
        let duplicate = Self.issue(1, tier: 0, [1, 0, 0, 0], hour: 20)
        #expect(E.evaluate(Self.handIssues + [duplicate], settings: Self.small) == reference)
    }

    @Test("A vector that is not a distribution counts as no forecast")
    func invalidVector() {
        let result = E.evaluate([Self.issue(0, tier: 1, [0.5, 0.5, 0.5, 0]), Self.issue(1, tier: 1)], settings: Self.small)
        #expect(result.withForecast == 0 && result.scored == 0)
    }

    @Test("A perfect forecast of tomorrow scores 0 and skill 1; the declared slope settings")
    func perfectForecastAndSettings() throws {
        var issues: [E.Issue] = []
        let tiers = (0..<60).map { ($0 / 5) % 4 }
        for day in 0..<60 {
            let next = day + 1 < 60 ? tiers[day + 1] : 0
            var vector = [0.0, 0, 0, 0]
            vector[next] = 1
            issues.append(Self.issue(day, tier: tiers[day], vector))
        }
        let result = E.evaluate(issues)
        let scores = try #require(result.scores)
        #expect(scores.meanScore == 0 && scores.skillAgainstClimatology.value == 1 && scores.skillAgainstPersistence.value == 1)
        #expect(result.scored == 59 - 14, "days 14…58 have 14 earlier issues and a next day")
        #expect(E.Settings.slopeTier == E.Settings(categories: 4, climatologyDays: 28, minimumClimatologyIssues: 14, minimumPairs: 28))
        #expect(ForecastScoring.version == "forecast-scoring 1.1.0")
    }
}
