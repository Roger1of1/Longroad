import Foundation

/// Matches issued forecasts to later explicit energy responses and scores them against simple baselines, exactly as preregistered
/// in docs/plans/2026-10-22-lp3-issued-forecast-evaluation.md (sections 3–6). Pure and deterministic: the result depends only on the
/// inputs and the cutoff, not on their order.
///
/// 1. Forecasts issued before the cutoff, one per issue slot (the earliest issued; ties by target, band, window).
/// 2. Responses recorded before the cutoff with energy 1…5; one per check-in id (the latest recorded, then the higher energy);
///    a response followed by another within less than 15 minutes is dropped as corrected.
/// 3. Only forecasts whose window has closed take part in matching. Eligible pairs (`IssuedPrediction.admits`) are sorted by
///    (distance to target, issue time, response time, response id) and accepted greedily when neither side is matched yet.
/// 4. Baselines for each matched forecast read only responses recorded strictly before its issue time, cleaned by the same rule
///    within that history; without usable history they fall back to mid (counted).
public enum IssuedForecastEvaluator {

    private typealias Pilot = InsightsConstants.ForecastEvaluation
    private static let secondsPerDay: TimeInterval = 86_400

    /// An eligible (prediction, response) pair by index.
    struct Pair {
        let prediction: Int
        let response: Int
        let distance: TimeInterval
    }

    public static func evaluate(
        predictions: [IssuedPrediction], responses: [EnergyResponse], at cutoff: Date
    ) -> IssuedForecastEvaluation {
        let (issued, duplicateIssues) = uniqueIssues(predictions, before: cutoff)
        let (deduped, duplicateResponses) = uniqueResponses(responses, before: cutoff)
        let kept = withoutCorrections(deduped)
        let closed = issued.filter { $0.isClosed(at: cutoff) }
        let open = issued.filter { !$0.isClosed(at: cutoff) }

        let closedPairs = eligiblePairs(closed, responses: kept)
        let assignment = assign(closedPairs, predictions: closed, responses: kept)
        let matchedResponses = Set(assignment.map(\.response))
        let coveredByClosed = Set(closedPairs.map(\.response))
        let coveredByOpen = Set(eligiblePairs(open, responses: kept).map(\.response))
        var uncovered = 0
        var displaced = 0
        var awaiting = 0
        for index in kept.indices where !matchedResponses.contains(index) {
            if coveredByClosed.contains(index) {
                displaced += 1
            } else if coveredByOpen.contains(index) {
                awaiting += 1
            } else {
                uncovered += 1
            }
        }

        var matches: [IssuedForecastMatch] = []
        var persistenceFallbacks = 0
        var frequencyFallbacks = 0
        var clockFallbacks = 0
        var days = Set<Int>()
        for pair in assignment {
            let prediction = closed[pair.prediction]
            let response = kept[pair.response]
            guard let observed = response.band else { continue }
            let history = withoutCorrections(deduped.filter { $0.recordedAt < prediction.issuedAt }).compactMap { item in
                item.band.map { (band: $0, bin: clockBin(item.recordedAt, offset: item.timezoneOffset)) }
            }
            let targetBin = clockBin(prediction.targetTime, offset: prediction.timezoneOffset)
            let persistence = history.last?.band
            let frequency = mode(history.map { $0.band })
            let clock = mode(history.filter { $0.bin == targetBin }.map { $0.band })
            if persistence == nil { persistenceFallbacks += 1 }
            if frequency == nil { frequencyFallbacks += 1 }
            if clock == nil { clockFallbacks += 1 }
            days.insert(localDayNumber(response.recordedAt, offset: response.timezoneOffset))
            matches.append(IssuedForecastMatch(
                issueSlot: prediction.issueSlot, issuedAt: prediction.issuedAt, targetTime: prediction.targetTime,
                responseID: response.id, responseAt: response.recordedAt, observed: observed, forecast: prediction.predicted,
                persistence: persistence ?? .mid, personalFrequency: frequency ?? .mid, clockTime: clock ?? .mid
            ))
        }
        matches.sort { lhs, rhs in (lhs.targetTime, lhs.issueSlot) < (rhs.targetTime, rhs.issueSlot) }

        let observed = matches.map(\.observed)
        let forecast = matches.map(\.forecast)
        let persistence = matches.map(\.persistence)
        let frequency = matches.map(\.personalFrequency)
        let clock = matches.map(\.clockTime)
        let mid = matches.map(\.alwaysMid)
        return IssuedForecastEvaluation(
            evaluatedAt: cutoff, issued: issued.count, duplicateIssues: duplicateIssues, matched: matches.count,
            missing: closed.count - matches.count, pending: open.count,
            responses: kept.count, duplicateResponses: duplicateResponses, correctedResponses: deduped.count - kept.count,
            unmatchedUncovered: uncovered, unmatchedDisplaced: displaced, unmatchedAwaiting: awaiting, matchedDays: days.count,
            persistenceFallbacks: persistenceFallbacks, personalFrequencyFallbacks: frequencyFallbacks, clockTimeFallbacks: clockFallbacks,
            forecast: .score(predictions: forecast, observed: observed),
            persistence: .score(predictions: persistence, observed: observed),
            personalFrequency: .score(predictions: frequency, observed: observed),
            clockTime: .score(predictions: clock, observed: observed),
            alwaysMid: .score(predictions: mid, observed: observed),
            versusPersistence: .compare(forecast: forecast, baseline: persistence, observed: observed),
            versusPersonalFrequency: .compare(forecast: forecast, baseline: frequency, observed: observed),
            versusClockTime: .compare(forecast: forecast, baseline: clock, observed: observed),
            versusAlwaysMid: .compare(forecast: forecast, baseline: mid, observed: observed),
            matches: matches
        )
    }

    // MARK: - Cleaning

    /// Predictions issued before `cutoff`, one per issue slot (the earliest issued), ascending by issue time; and how many were dropped.
    static func uniqueIssues(_ predictions: [IssuedPrediction], before cutoff: Date) -> (kept: [IssuedPrediction], duplicates: Int) {
        let eligible = predictions.filter { $0.issuedAt < cutoff }.sorted { lhs, rhs in
            (lhs.issueSlot, lhs.issuedAt, lhs.targetTime, lhs.predicted.rawValue, lhs.responseWindow)
                < (rhs.issueSlot, rhs.issuedAt, rhs.targetTime, rhs.predicted.rawValue, rhs.responseWindow)
        }
        var kept: [IssuedPrediction] = []
        for prediction in eligible where kept.last?.issueSlot != prediction.issueSlot {
            kept.append(prediction)
        }
        kept.sort { lhs, rhs in (lhs.issuedAt, lhs.issueSlot) < (rhs.issuedAt, rhs.issueSlot) }
        return (kept, eligible.count - kept.count)
    }

    /// Responses recorded before `cutoff` with energy 1…5, one per id (the latest recorded, then the higher energy), ascending by
    /// (recorded time, id); and how many copies were dropped.
    static func uniqueResponses(_ responses: [EnergyResponse], before cutoff: Date) -> (kept: [EnergyResponse], duplicates: Int) {
        let valid = responses.filter { $0.recordedAt < cutoff && $0.band != nil }.sorted { lhs, rhs in
            if lhs.id != rhs.id { return lhs.id < rhs.id }
            return (lhs.recordedAt, lhs.energy) > (rhs.recordedAt, rhs.energy)
        }
        var kept: [EnergyResponse] = []
        for response in valid where kept.last?.id != response.id {
            kept.append(response)
        }
        kept.sort { lhs, rhs in (lhs.recordedAt, lhs.id) < (rhs.recordedAt, rhs.id) }
        return (kept, valid.count - kept.count)
    }

    /// Drops every response that another follows within less than the correction gap. `sorted` must ascend by recorded time.
    static func withoutCorrections(_ sorted: [EnergyResponse]) -> [EnergyResponse] {
        sorted.indices.compactMap { index in
            let next = sorted.index(after: index)
            guard next < sorted.endIndex else { return sorted[index] }
            let gap = sorted[next].recordedAt.timeIntervalSince(sorted[index].recordedAt)
            return gap < Pilot.correctionGap ? nil : sorted[index]
        }
    }

    // MARK: - Matching

    /// Every (prediction, response) pair the prediction admits. `responses` must ascend by recorded time.
    static func eligiblePairs(_ predictions: [IssuedPrediction], responses: [EnergyResponse]) -> [Pair] {
        var pairs: [Pair] = []
        for (predictionIndex, prediction) in predictions.enumerated() {
            let lower = prediction.targetTime.addingTimeInterval(-prediction.responseWindow)
            let upper = prediction.targetTime.addingTimeInterval(prediction.responseWindow)
            var index = firstIndex(in: responses, notBefore: lower)
            while index < responses.count, responses[index].recordedAt <= upper {
                if prediction.admits(responses[index]) {
                    let distance = abs(responses[index].recordedAt.timeIntervalSince(prediction.targetTime))
                    pairs.append(Pair(prediction: predictionIndex, response: index, distance: distance))
                }
                index += 1
            }
        }
        return pairs
    }

    /// The one-to-one greedy assignment (class comment, step 3).
    static func assign(_ pairs: [Pair], predictions: [IssuedPrediction], responses: [EnergyResponse]) -> [Pair] {
        let ordered = pairs.sorted { lhs, rhs in
            let left = (lhs.distance, predictions[lhs.prediction].issuedAt, responses[lhs.response].recordedAt, responses[lhs.response].id)
            let right = (rhs.distance, predictions[rhs.prediction].issuedAt, responses[rhs.response].recordedAt, responses[rhs.response].id)
            return left < right
        }
        var usedPredictions = Set<Int>()
        var usedResponses = Set<Int>()
        var accepted: [Pair] = []
        for pair in ordered where !usedPredictions.contains(pair.prediction) && !usedResponses.contains(pair.response) {
            usedPredictions.insert(pair.prediction)
            usedResponses.insert(pair.response)
            accepted.append(pair)
        }
        return accepted
    }

    /// First index whose recorded time is at or after `date` (binary search; `responses` ascending).
    static func firstIndex(in responses: [EnergyResponse], notBefore date: Date) -> Int {
        var low = 0
        var high = responses.count
        while low < high {
            let middle = (low + high) / 2
            if responses[middle].recordedAt < date {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low
    }

    // MARK: - Baselines

    /// The most frequent band; ties broken mid, low, high. Empty → nil (the caller falls back to mid).
    static func mode(_ bands: [EnergyBand]) -> EnergyBand? {
        guard !bands.isEmpty else { return nil }
        var counts = [Int](repeating: 0, count: EnergyBand.allCases.count)
        for band in bands {
            counts[band.rawValue] += 1
        }
        var best = Pilot.tieOrder[0]
        for band in Pilot.tieOrder.dropFirst() where counts[band.rawValue] > counts[best.rawValue] {
            best = band
        }
        return best
    }

    /// The local 3-hour bin of the day (0…7) of `date` under the fixed offset `offset`.
    static func clockBin(_ date: Date, offset: TimeInterval) -> Int {
        var seconds = (date.timeIntervalSince1970 + offset).truncatingRemainder(dividingBy: secondsPerDay)
        if seconds < 0 { seconds += secondsPerDay }
        let binSeconds = Double(Pilot.clockBinHours) * 3_600
        let lastBin = 24 / Pilot.clockBinHours - 1
        return min(Int((seconds / binSeconds).rounded(.down)), lastBin)
    }

    /// Days since 1970-01-01 of `date`'s local day under the fixed offset `offset`.
    static func localDayNumber(_ date: Date, offset: TimeInterval) -> Int {
        Int(((date.timeIntervalSince1970 + offset) / secondsPerDay).rounded(.down))
    }
}
