import Foundation
import VitalsCore

/// LP6 candidate C1, run in shadow: one personal offset on the weather threshold, learned weekly from the person's own explicit
/// energy answers (docs/plans/2026-10-22-lp6-calibration-trial-protocol.md sections 3, 5, 6, 10 and 11; Roger let the section 15
/// recommendations stand on 30 October 2026). Pure and deterministic: no clock, no randomness, and the result does not depend on
/// the order of the arguments.
///
/// - **Reference** (section 5): `IssuedForecast.referenceParameters`, stored in each record's `referenceForecast`.
/// - **Candidate** (section 4): θᵢ = θ₀ + δᵢ with every other parameter at the reference; δ = k · 0.02 for k ∈ −4…6, so θᵢ lies on
///   the calibrator's θ grid 0.25…0.45. The band is the weather of the reference trajectory's timeline at the target under θᵢ
///   (`IssuedForecast.weather(at:inputs:parameters:)`: hysteresis width and the 90-minute clear window unchanged), banded by R-P7-32.
///   k = 0 uses the reference parameters themselves, so it is F0-fixed bit for bit.
/// - **Training pairs** (section 3): explicit energy answers (1…5) available before the week's cutoff, one per check-in id and one
///   per correction group (`trainingResponses`), each matched to the latest unmatched record issued 45 to 75 minutes before it
///   (`matchedPairs`). Every matched record was issued after its wake, so "after that day's wake time" holds for every matched answer.
/// - **Objective** (section 6): L(k) = Σⱼ |b̂ⱼ(k) − bⱼ| + λ · k², with k = δ / 0.02 as an integer, so the sum is exact. Ties go to the
///   smallest |k|, then the smaller k. Pairs whose record has no stored inputs (written before LP6) are left out and counted.
/// - **Schedule**: one k per λ ∈ {0.25, 0.5, 1, 2, 4}, re-estimated at each week's cutoff, Monday 00:00 local: in the device's time
///   zone at issue (`weekCutoff(at:timezoneOffset:timeZone:)`; candidate version 1.1.0, 31 October 2026), so a week with a
///   daylight-saving change has one cutoff, not two (1.0.0 took Monday 00:00 under the record's issue-time UTC offset). Without any
///   usable pair every k is 0 (F0-fixed); there is no minimum count.
///
/// Recomputing an entry offline (`recomputedShadowForecasts`) from the stored record, the stored records before it and the stored
/// answers gives the stored entry bit for bit (protocol section 11, LP3 item 5); the week's cutoff is read back from the stored
/// entries (`estimationCutoff(of:)`), since the record keeps the issue-time offset but not the zone. That is a reproducibility
/// check, never a way to score: the trial scores the entries saved at issue time.
public enum PersonalOffsetCalibration {

    private typealias Trial = SceneConstants.Forecast.PersonalOffset
    private static let secondsPerDay: TimeInterval = 86_400

    /// One explicit energy answer, in neutral terms (AppCore maps stored `feelCheckIn` events, lr-inspect its energy responses).
    public struct Response: Sendable, Equatable, Codable {
        /// The check-in id (`feel.<seconds>`).
        public let id: String
        /// When the answer was given.
        public let observedAt: Date
        /// When the app held it. A check-in is stored when it is answered, so on the data path this equals `observedAt`.
        public let availableAt: Date
        /// 1…5.
        public let energy: Int

        public init(id: String, observedAt: Date, availableAt: Date, energy: Int) {
            self.id = id
            self.observedAt = observedAt
            self.availableAt = availableAt
            self.energy = energy
        }

        /// The R-P7-32 band (1–2 low, 3 mid, 4–5 high); nil outside 1…5.
        public var band: ForecastRatingBand? { ForecastRatingBand(rating: energy) }
    }

    /// A matched (issued record, energy answer) pair.
    public struct Pair: Sendable, Equatable {
        public let record: IssuedForecast
        public let response: Response

        public init(record: IssuedForecast, response: Response) {
            self.record = record
            self.response = response
        }
    }

    /// One λ's estimate for a week.
    public struct Estimate: Sendable, Equatable {
        public let candidateID: String
        public let lambda: Double
        /// k, with δ = k · 0.02.
        public let deltaSteps: Int
        public let cutoff: Date
        public let trainingCount: Int
        public let pairsWithoutInputs: Int

        public init(candidateID: String, lambda: Double, deltaSteps: Int, cutoff: Date, trainingCount: Int, pairsWithoutInputs: Int) {
            self.candidateID = candidateID
            self.lambda = lambda
            self.deltaSteps = deltaSteps
            self.cutoff = cutoff
            self.trainingCount = trainingCount
            self.pairsWithoutInputs = pairsWithoutInputs
        }
    }

    // MARK: - Schedule

    /// The latest Monday 00:00 at or before `date`, local under the fixed UTC offset `timezoneOffset` (the same instant as
    /// `ExperimentAnalysisJob.weekStart` under `Calendar.deterministic(offset:)`). Answers available before it train that week's δ.
    public static func weekCutoff(at date: Date, timezoneOffset: TimeInterval) -> Date {
        let localDay = Int(((date.timeIntervalSince1970 + timezoneOffset) / secondsPerDay).rounded(.down))
        let sinceMonday = ((localDay - Trial.epochMondayDay) % 7 + 7) % 7
        return Date(timeIntervalSince1970: Double(localDay - sinceMonday) * secondsPerDay - timezoneOffset)
    }

    /// The latest Monday 00:00 at or before `date` in `timeZone`, the way `ExperimentAnalysisJob.weekStart` finds it under the app's
    /// calendar (protocol section 6: "the same cutoff"). Unlike the fixed issue-time offset, a zone knows the offset in force on that
    /// Monday, so every record of a week that contains a daylight-saving change gets the same cutoff (Berlin, Sunday 25 October
    /// 2026 after 03:00: 18 October 22:00 UTC, as on the Saturday, not 23:00). For a fixed-offset zone it is
    /// `weekCutoff(at:timezoneOffset:)`.
    public static func weekCutoff(at date: Date, timeZone: TimeZone) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let day = calendar.startOfDay(for: date)
        // `weekday`: 1 is Sunday, 2 Monday, … 7 Saturday.
        let sinceMonday = (calendar.component(.weekday, from: day) + 5) % 7
        guard let monday = calendar.date(byAdding: .day, value: -sinceMonday, to: day) else {
            return weekCutoff(at: date, timezoneOffset: TimeInterval(timeZone.secondsFromGMT(for: date)))
        }
        return calendar.startOfDay(for: monday)
    }

    /// The cutoff the device estimates a record's week at (`PersonalOffsetShadow`): in the device's zone at issue
    /// (`weekCutoff(at:timeZone:)`) when it has one whose offset at `date` is the record's issue-time offset, else under that fixed
    /// offset. The entries store it (`estimationCutoff`); the record does not name the zone, so offline the cutoff is read back
    /// from them (`estimationCutoff(of:)`).
    public static func weekCutoff(at date: Date, timezoneOffset: TimeInterval, timeZone: TimeZone?) -> Date {
        guard let timeZone, TimeInterval(timeZone.secondsFromGMT(for: date)) == timezoneOffset else {
            return weekCutoff(at: date, timezoneOffset: timezoneOffset)
        }
        return weekCutoff(at: date, timeZone: timeZone)
    }

    /// How far a stored cutoff may lie from Monday 00:00 under the record's issue-time offset and still be that week's Monday 00:00
    /// in the device's zone: a daylight-saving shift (one hour in almost every zone, two at most) with room to spare. Two weekly
    /// cutoffs are at least 6 days 22 hours apart, so no other week's cutoff comes this close.
    public static let storedCutoffSlack: TimeInterval = 3 * 3_600

    /// The cutoff `record`'s C1 entries were estimated at, for recomputing them offline: the one the entries store (all five store
    /// the same) when it is at or before the issue and within `storedCutoffSlack` of Monday 00:00 under the issue-time offset, else
    /// that Monday 00:00 itself (so an implausible stored cutoff shows as a mismatch). nil without stored inputs.
    public static func estimationCutoff(of record: IssuedForecast) -> Date? {
        guard let inputs = record.forecastInputs else { return nil }
        let stored = record.shadowForecasts?.lazy.compactMap { $0.auxiliary.personalOffset?.estimationCutoff }.first
        return estimationCutoff(stored: stored, issuedAt: record.issuedAt, timezoneOffset: inputs.timezoneOffset)
    }

    /// The acceptance rule of `estimationCutoff(of:)` on plain values, so that the LP6 analysis applies the same rule to the cutoff
    /// it reads back (`TrialRecord.estimationCutoff`, 1 November 2026): `stored` when it is at or before `issuedAt` and within
    /// `storedCutoffSlack` of Monday 00:00 under the issue-time offset `timezoneOffset`, else that Monday 00:00 (also without a
    /// stored cutoff).
    public static func estimationCutoff(stored: Date?, issuedAt: Date, timezoneOffset: TimeInterval) -> Date {
        let fixed = weekCutoff(at: issuedAt, timezoneOffset: timezoneOffset)
        guard let stored, stored <= issuedAt, abs(stored.timeIntervalSince(fixed)) <= storedCutoffSlack else { return fixed }
        return stored
    }

    // MARK: - Training data (protocol section 3)

    /// The answers that can train the δ of the week starting at `cutoff`, ascending by (answer time, id): available before `cutoff`,
    /// energy 1…5, one per id (the latest answer time, then the higher energy, then the later availability), and without
    /// corrections: an answer followed by another no more than 5 minutes later is dropped, so a chain keeps only its last answer.
    /// Corrections are judged among these answers only (an answer corrected after the cutoff still trains this week).
    public static func trainingResponses(_ responses: [Response], before cutoff: Date) -> [Response] {
        var latest: [String: Response] = [:]
        for response in responses where response.availableAt < cutoff && response.band != nil {
            if let kept = latest[response.id], !supersedes(response, kept) { continue }
            latest[response.id] = response
        }
        let sorted = latest.values.sorted { lhs, rhs in (lhs.observedAt, lhs.id) < (rhs.observedAt, rhs.id) }
        return sorted.indices.compactMap { index in
            let next = index + 1
            guard next < sorted.count else { return sorted[index] }
            return sorted[next].observedAt.timeIntervalSince(sorted[index].observedAt) <= Trial.correctionGap ? nil : sorted[index]
        }
    }

    /// The issue times a record must have to be matched to `response`: 75 to 45 minutes before the answer, both ends included.
    public static func candidateWindow(for response: Response) -> ClosedRange<Date> {
        response.observedAt.addingTimeInterval(-Trial.matchEarliest)...response.observedAt.addingTimeInterval(-Trial.matchLatest)
    }

    /// The protocol's matching rule (section 3, steps 2–3): answers in time order (then id); each takes the not yet matched record
    /// with the latest issue time in its window (`candidateWindow`), horizon 60 minutes; ties (equal issue times, hence equal
    /// `recordID`s) go to the record whose canonical encoding sorts first. Each record and each answer is used at most once.
    /// `responses` should come from `trainingResponses`; answers outside 1…5 are skipped.
    public static func matchedPairs(responses: [Response], records: [IssuedForecast]) -> [Pair] {
        let candidates = records.filter { $0.horizon == Trial.horizon }.sorted(by: precedes)
        let ordered = responses.filter { $0.band != nil }.sorted { lhs, rhs in (lhs.observedAt, lhs.id) < (rhs.observedAt, rhs.id) }
        var used = [Bool](repeating: false, count: candidates.count)
        var pairs: [Pair] = []
        for response in ordered {
            let window = candidateWindow(for: response)
            var index = firstIndex(in: candidates, after: window.upperBound) - 1
            var chosen: Int?
            while index >= 0, candidates[index].issuedAt >= window.lowerBound {
                if let current = chosen, candidates[index].issuedAt < candidates[current].issuedAt { break }
                if !used[index] { chosen = index }
                index -= 1
            }
            guard let chosen else { continue }
            used[chosen] = true
            pairs.append(Pair(record: candidates[chosen], response: response))
        }
        return pairs
    }

    // MARK: - Estimation (protocol section 6)

    /// One estimate per λ (`SceneConstants.Forecast.PersonalOffset.candidates` order) from `pairs`, with every band recomputed
    /// from the pair's stored inputs under `reference` with θ₀ + δ.
    public static func estimates(pairs: [Pair], reference: ForecastParameters, cutoff: Date) -> [Estimate] {
        let steps = Array(Trial.deltaSteps)
        let candidates = steps.map { parameters(reference, steps: $0) }
        var errors = [Int](repeating: 0, count: steps.count)
        var trainingCount = 0
        var pairsWithoutInputs = 0
        for pair in pairs {
            guard let observed = pair.response.band else { continue }
            guard let inputs = pair.record.forecastInputs else {
                pairsWithoutInputs += 1
                continue
            }
            var bands: [ForecastRatingBand] = []
            bands.reserveCapacity(candidates.count)
            for candidate in candidates {
                guard let weather = IssuedForecast.weather(at: pair.record.targetTime, inputs: inputs, parameters: candidate) else { break }
                bands.append(ForecastRatingBand(weather: weather))
            }
            guard bands.count == candidates.count else {
                pairsWithoutInputs += 1
                continue
            }
            for (index, band) in bands.enumerated() {
                errors[index] += abs(band.rawValue - observed.rawValue)
            }
            trainingCount += 1
        }
        let totals = errors
        return Trial.candidates.map { candidate in
            Estimate(
                candidateID: candidate.id, lambda: candidate.lambda, deltaSteps: bestSteps(errors: totals, lambda: candidate.lambda),
                cutoff: cutoff, trainingCount: trainingCount, pairsWithoutInputs: pairsWithoutInputs
            )
        }
    }

    /// The k minimizing L(k) = errors[k − (−4)] + λ · k² over k ∈ −4…6 (`errors` holds Σⱼ |b̂ⱼ(k) − bⱼ| for each k in order). Ties
    /// go to the smallest |k|, then the smaller k: candidates are tried in the order 0, −1, 1, −2, 2, … and only a strictly smaller
    /// loss replaces the best so far. Every term is an integer or λ times a perfect square (λ a small dyadic number), so the
    /// comparison is exact.
    static func bestSteps(errors: [Int], lambda: Double) -> Int {
        let steps = Array(Trial.deltaSteps)
        precondition(errors.count == steps.count, "one error total per grid step")
        let lowest = Trial.deltaSteps.lowerBound
        func loss(_ k: Int) -> Double { Double(errors[k - lowest]) + lambda * Double(k * k) }
        let tieOrder = steps.sorted { lhs, rhs in (abs(lhs), lhs) < (abs(rhs), rhs) }
        var best = tieOrder[0]
        var bestLoss = loss(best)
        for k in tieOrder.dropFirst() {
            let candidateLoss = loss(k)
            if candidateLoss < bestLoss {
                best = k
                bestLoss = candidateLoss
            }
        }
        return best
    }

    /// The week's estimates straight from stored data: `trainingResponses` before `cutoff`, `matchedPairs`, `estimates(pairs:)`.
    public static func estimates(
        records: [IssuedForecast], responses: [Response], cutoff: Date, reference: ForecastParameters
    ) -> [Estimate] {
        let trained = trainingResponses(responses, before: cutoff)
        return estimates(pairs: matchedPairs(responses: trained, records: records), reference: reference, cutoff: cutoff)
    }

    // MARK: - Shadow entries

    /// The shadow block of a forecast issued for `targetTime` from `inputs`: one entry per estimate, its band under `reference` with
    /// θ₀ + δ. nil when the weather is undefined (`targetTime` before the wake), which an issued record never has.
    public static func shadowForecasts(
        inputs: ForecastInputs, targetTime: Date, reference: ForecastParameters, estimates: [Estimate]
    ) -> [IssuedForecast.ShadowForecast]? {
        var weatherBySteps: [Int: Weather] = [:]
        var entries: [IssuedForecast.ShadowForecast] = []
        for estimate in estimates {
            let candidate = parameters(reference, steps: estimate.deltaSteps)
            let weather: Weather
            if let known = weatherBySteps[estimate.deltaSteps] {
                weather = known
            } else {
                guard let computed = IssuedForecast.weather(at: targetTime, inputs: inputs, parameters: candidate) else { return nil }
                weatherBySteps[estimate.deltaSteps] = computed
                weather = computed
            }
            let details = IssuedForecast.ShadowForecast.PersonalOffset(
                lambda: estimate.lambda, deltaSteps: estimate.deltaSteps, delta: delta(steps: estimate.deltaSteps),
                theta: candidate.theta, estimationCutoff: estimate.cutoff, trainingCount: estimate.trainingCount,
                pairsWithoutInputs: estimate.pairsWithoutInputs, fallback: nil
            )
            entries.append(IssuedForecast.ShadowForecast(
                candidateID: estimate.candidateID, version: Trial.candidateVersion, weather: weather,
                band: ForecastRatingBand(weather: weather), auxiliary: .init(personalOffset: details)
            ))
        }
        return entries
    }

    /// The five entries when no δ could be estimated (`reason`): δ = 0, F0-fixed's weather and band, no training pairs.
    public static func fallbackShadowForecasts(
        reference: IssuedForecast.ReferenceForecast, cutoff: Date, reason: IssuedForecast.ShadowForecast.Fallback
    ) -> [IssuedForecast.ShadowForecast] {
        Trial.candidates.map { candidate in
            let details = IssuedForecast.ShadowForecast.PersonalOffset(
                lambda: candidate.lambda, deltaSteps: 0, delta: delta(steps: 0), theta: reference.parameters.theta,
                estimationCutoff: cutoff, trainingCount: 0, pairsWithoutInputs: 0, fallback: reason
            )
            return IssuedForecast.ShadowForecast(
                candidateID: candidate.id, version: Trial.candidateVersion, weather: reference.weather, band: reference.band,
                auxiliary: .init(personalOffset: details)
            )
        }
    }

    /// `record`'s shadow block recomputed from stored data: its own inputs and reference, its week's cutoff (`estimationCutoff(of:)`:
    /// the stored one, else Monday 00:00 under the issue-time offset), the stored `records` (any superset of those issued before
    /// that cutoff) and the stored answers. nil without stored inputs or reference.
    public static func recomputedShadowForecasts(
        for record: IssuedForecast, records: [IssuedForecast], responses: [Response]
    ) -> [IssuedForecast.ShadowForecast]? {
        guard let inputs = record.forecastInputs, let reference = record.referenceForecast,
              let cutoff = estimationCutoff(of: record) else { return nil }
        let weekly = estimates(records: records, responses: responses, cutoff: cutoff, reference: reference.parameters)
        return shadowForecasts(inputs: inputs, targetTime: record.targetTime, reference: reference.parameters, estimates: weekly)
    }

    // MARK: - Grid

    /// δ for k steps, quantized like the calibrator's grid points (`ForecastCalibrator.gridPoints`): k = 3 gives the literal 0.06.
    public static func delta(steps: Int) -> Double {
        quantized(Double(steps) * Trial.deltaStep)
    }

    /// `reference` with θ = θ₀ + δ (quantized the same way); k = 0 returns `reference` unchanged.
    public static func parameters(_ reference: ForecastParameters, steps: Int) -> ForecastParameters {
        guard steps != 0 else { return reference }
        var shifted = reference
        shifted.theta = quantized(reference.theta + delta(steps: steps))
        return shifted
    }

    static func quantized(_ value: Double) -> Double {
        let scale = SceneConstants.Forecast.Calibration.gridScale
        return (value * scale).rounded() / scale + 0
    }

    // MARK: - Helpers

    /// For one id: the later answer time wins, then the higher energy, then the later availability.
    private static func supersedes(_ candidate: Response, _ kept: Response) -> Bool {
        (candidate.observedAt, candidate.energy, candidate.availableAt) > (kept.observedAt, kept.energy, kept.availableAt)
    }

    /// Ascending by issue time; equal issue times by canonical encoding (a record that cannot be encoded sorts first).
    private static func precedes(_ lhs: IssuedForecast, _ rhs: IssuedForecast) -> Bool {
        if lhs.issuedAt != rhs.issuedAt { return lhs.issuedAt < rhs.issuedAt }
        let left = (try? CanonicalJSON.encode(lhs)) ?? Data()
        let right = (try? CanonicalJSON.encode(rhs)) ?? Data()
        return left.lexicographicallyPrecedes(right)
    }

    /// The first index whose issue time is after `date` (binary search; `records` ascending by issue time).
    private static func firstIndex(in records: [IssuedForecast], after date: Date) -> Int {
        var low = 0
        var high = records.count
        while low < high {
            let middle = (low + high) / 2
            if records[middle].issuedAt <= date {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low
    }
}
