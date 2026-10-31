import Foundation

/// Response cleaning and the matching rule of section 3, on the neutral types. The same rule as the device's C1 training (SceneEngine's
/// `trainingResponses` and `matchedPairs`; `TrialEndToEndTests.matchingAgreesWithDevice` checks that both pair the same answers with
/// the same records), restated here so that the analysis is frozen with its own version.
///
/// - Cleaning: energy 1…5; one answer per check-in id (the later answer time, then the higher energy, then the later
///   availability); an answer followed by another no more than 5 minutes later is a correction and is dropped (a chain keeps its
///   last). Corrections are judged among the answers the caller admits (for example those available by a cutoff).
/// - Matching: answers in (answer time, id) order; each takes the not yet matched record with horizon 60 minutes and the latest
///   issue time in [answer − 75 min, answer − 45 min]; equal issue times go to the smaller tie key. Each record and each answer is
///   used at most once. "After that day's wake time" holds for every matched answer, because records are issued only after the
///   wake (LP3) and the answer comes at least 45 minutes later; the analysis applies no other wake test (an interpretation, see
///   the how-to note).
enum TrialMatching {

    struct Cleaning: Sendable, Equatable {
        /// Ascending by (answer time, id).
        var kept: [TrialAnswer]
        /// Energy outside 1…5.
        var invalid = 0
        /// Extra copies of an id.
        var duplicates = 0
        /// Dropped as corrected.
        var corrections = 0
    }

    static func clean(_ answers: [TrialAnswer], admitting admits: (TrialAnswer) -> Bool) -> Cleaning {
        var latest: [String: TrialAnswer] = [:]
        var invalid = 0
        var admitted = 0
        for answer in answers where admits(answer) {
            guard answer.band != nil else {
                invalid += 1
                continue
            }
            admitted += 1
            if let kept = latest[answer.id], !supersedes(answer, kept) { continue }
            latest[answer.id] = answer
        }
        let sorted = latest.values.sorted(by: answerPrecedes)
        let kept = sorted.indices.compactMap { index -> TrialAnswer? in
            let next = index + 1
            guard next < sorted.count else { return sorted[index] }
            return sorted[next].observedAt.timeIntervalSince(sorted[index].observedAt) <= TrialConstants.correctionGap ? nil : sorted[index]
        }
        return Cleaning(kept: kept, invalid: invalid, duplicates: admitted - sorted.count, corrections: sorted.count - kept.count)
    }

    /// The matching of `answers` (cleaned, any order) to `records` (any order).
    struct Matching: Sendable {
        /// Horizon-60 records in (issue time, tie key) order.
        let records: [TrialRecord]
        /// The answers in (answer time, id) order.
        let answers: [TrialAnswer]
        /// For each answer, the index of its record; nil when unmatched.
        let recordOfAnswer: [Int?]
        /// For each record, the index of its answer; nil when unmatched.
        let answerOfRecord: [Int?]
        /// Unmatched answers whose window held at least one record, all taken by earlier answers.
        let displaced: Set<Int>
        /// Records with another horizon (never candidates).
        let otherHorizon: Int
    }

    static func match(answers: [TrialAnswer], records: [TrialRecord]) -> Matching {
        let candidates = records.filter { $0.horizon == TrialConstants.horizon }.sorted(by: recordPrecedes)
        let ordered = answers.filter { $0.band != nil }.sorted(by: answerPrecedes)
        var used = [Int?](repeating: nil, count: candidates.count)
        var recordOfAnswer = [Int?](repeating: nil, count: ordered.count)
        var displaced = Set<Int>()
        for (answerIndex, answer) in ordered.enumerated() {
            let lower = answer.observedAt.addingTimeInterval(-TrialConstants.matchEarliest)
            let upper = answer.observedAt.addingTimeInterval(-TrialConstants.matchLatest)
            var index = firstIndex(in: candidates, after: upper) - 1
            var chosen: Int?
            var covered = false
            while index >= 0, candidates[index].issuedAt >= lower {
                covered = true
                if let current = chosen, candidates[index].issuedAt < candidates[current].issuedAt { break }
                if used[index] == nil { chosen = index }
                index -= 1
            }
            guard let chosen else {
                if covered { displaced.insert(answerIndex) }
                continue
            }
            used[chosen] = answerIndex
            recordOfAnswer[answerIndex] = chosen
        }
        return Matching(
            records: candidates, answers: ordered, recordOfAnswer: recordOfAnswer, answerOfRecord: used, displaced: displaced,
            otherHorizon: records.count - candidates.count
        )
    }

    // MARK: - Orders

    static func answerPrecedes(_ lhs: TrialAnswer, _ rhs: TrialAnswer) -> Bool {
        (lhs.observedAt, lhs.id) < (rhs.observedAt, rhs.id)
    }

    /// Ascending by issue time; equal issue times by tie key (byte order), then id.
    static func recordPrecedes(_ lhs: TrialRecord, _ rhs: TrialRecord) -> Bool {
        if lhs.issuedAt != rhs.issuedAt { return lhs.issuedAt < rhs.issuedAt }
        if lhs.tieKey != rhs.tieKey { return lhs.tieKey.lexicographicallyPrecedes(rhs.tieKey) }
        return lhs.id < rhs.id
    }

    /// For one id: the later answer time wins, then the higher energy, then the later availability.
    private static func supersedes(_ candidate: TrialAnswer, _ kept: TrialAnswer) -> Bool {
        (candidate.observedAt, candidate.energy, candidate.availableAt) > (kept.observedAt, kept.energy, kept.availableAt)
    }

    /// The first index whose issue time is after `date` (`records` ascending by issue time).
    private static func firstIndex(in records: [TrialRecord], after date: Date) -> Int {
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
