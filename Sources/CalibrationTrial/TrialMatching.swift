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
        /// When the dropped answers were given (ascending), by reason: energy outside 1…5, an extra copy of an id (each copy that was
        /// not kept), a correction. The analysis counts them by period.
        var invalidDrops: [Drop] = []
        var duplicateDrops: [Drop] = []
        var correctionDrops: [Drop] = []

        var invalid: Int { invalidDrops.count }
        var duplicates: Int { duplicateDrops.count }
        var corrections: Int { correctionDrops.count }
    }

    /// A dropped answer's time and its own offset (enough to place it in a period).
    struct Drop: Sendable, Equatable, Comparable {
        let observedAt: Date
        let timezoneOffset: TimeInterval

        init(_ answer: TrialAnswer) {
            observedAt = answer.observedAt
            timezoneOffset = answer.timezoneOffset
        }

        static func < (lhs: Drop, rhs: Drop) -> Bool { (lhs.observedAt, lhs.timezoneOffset) < (rhs.observedAt, rhs.timezoneOffset) }
    }

    static func clean(_ answers: [TrialAnswer], admitting admits: (TrialAnswer) -> Bool) -> Cleaning {
        var latest: [String: TrialAnswer] = [:]
        var invalid: [Drop] = []
        var duplicates: [Drop] = []
        for answer in answers where admits(answer) {
            guard answer.band != nil else {
                invalid.append(Drop(answer))
                continue
            }
            if let kept = latest[answer.id] {
                guard supersedes(answer, kept) else {
                    duplicates.append(Drop(answer))
                    continue
                }
                duplicates.append(Drop(kept))
            }
            latest[answer.id] = answer
        }
        let sorted = latest.values.sorted(by: answerPrecedes)
        var corrections: [Drop] = []
        let kept = sorted.indices.compactMap { index -> TrialAnswer? in
            let next = index + 1
            guard next < sorted.count else { return sorted[index] }
            guard sorted[next].observedAt.timeIntervalSince(sorted[index].observedAt) <= TrialConstants.correctionGap else { return sorted[index] }
            corrections.append(Drop(sorted[index]))
            return nil
        }
        return Cleaning(kept: kept, invalidDrops: invalid.sorted(), duplicateDrops: duplicates.sorted(), correctionDrops: corrections.sorted())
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
