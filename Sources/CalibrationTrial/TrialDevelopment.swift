import Foundation

/// The development analysis (section 9 step 1): it reads the development-period data of the development cohort only, selects λ by
/// the lowest participant-weighted prequential ordinal error of the stored entries (ties → the larger λ, section 6) and reports, at
/// the selected λ, the participant-level SD of the paired C1 − F0-display error difference and the missingness. As the protocol
/// requires, it outputs no contrast means and no promotion statistics; held-out participants and every final-evaluation answer are
/// not read beyond their counts of participants.
public struct TrialDevelopmentReport: Sendable, Equatable {

    public struct LambdaError: Sendable, Equatable {
        public let candidateID: String
        public let lambda: Double
        /// The participant-weighted mean ordinal error of the stored entries; nil without development pairs.
        public let error: Double?
    }

    public struct Missingness: Sendable, Equatable {
        public var eligibleResponses = 0
        public var matchedResponses = 0
        public var uncoveredResponses = 0
        public var displacedResponses = 0
        public var matchedOutsideBlock = 0
        /// Matched responses whose record cannot be scored, by reason.
        public var incomplete: [String: Int] = [:]
        public var scoredPairs = 0
        public var records = 0
        public var recordsMatched = 0
        public var recordsMissing = 0
        public var recordsPending = 0
        public var recordsWithoutShadowBlock = 0
        /// Stored C1 entries that fell back to F0-fixed, by candidate.
        public var fallbackEntries: [String: Int] = [:]
        /// Answers dropped in cleaning and stored events that could not be decoded, in the development period only (as every count
        /// here: `PreparedParticipant.Counts`).
        public var invalidAnswers = 0
        public var duplicateAnswers = 0
        public var correctedAnswers = 0
        public var decodingFailures = 0
    }

    public let version: String
    public let blockID: String
    public let asOf: Date
    public let developmentCutoff: Date
    /// Participants by role (`PreparedParticipant.Role` raw values).
    public let roles: [String: Int]
    /// Cohort participants with at least one scored development pair (they select λ), and their pairs.
    public let selectionParticipants: Int
    public let selectionPairs: Int
    public let lambdaErrors: [LambdaError]
    /// The selected candidate; nil without development pairs.
    public let selected: LambdaError?
    /// The candidates within `TrialConstants.tieTolerance` of the lowest error (the larger λ won among them).
    public let tied: [String]
    /// The participant-level SD of mean(|C1 − y|) − mean(|F0-display − y|) at the selected λ (n − 1); nil with fewer than two.
    public let differenceSD: Double?
    public let differenceSDParticipants: Int
    public let missingness: Missingness
    /// The registered run date (section 9 step 1): the first day after every cohort participant's development period has ended,
    /// and never before D_dev (the cohort enrols until then). While `awaitingFirstResponse` > 0 it is a lower bound: such a
    /// participant either gives a matched response by D_dev + 28 days and its period ends 28 local days later, or leaves the
    /// cohort at D_dev + 28 days.
    public let dueAt: Date
    /// No later than D_dev + 56 days.
    public let latestAt: Date
    /// Cohort participants whose development period has not ended at `asOf`, including those whose period has not begun.
    public let openPeriods: Int
    /// Cohort participants without a matched response yet (before D_dev + 28 days); counted in `openPeriods`.
    public let awaitingFirstResponse: Int
    public let notes: [String]
    public let duplicateStudyIDs: [String]

    /// The registered development analysis: every cohort period has ended, at or after `dueAt` (or D_dev + 56 days has passed).
    public var isDue: Bool { (openPeriods == 0 && asOf >= dueAt) || asOf >= latestAt }
}

public enum TrialDevelopmentAnalysis {

    public static func run(plan: TrialPlan, participants: [TrialParticipantData]) -> TrialDevelopmentReport {
        report(PreparedTrial.prepare(plan: plan, participants: participants))
    }

    static func report(_ trial: PreparedTrial) -> TrialDevelopmentReport {
        var roles: [String: Int] = [:]
        for participant in trial.participants { roles[participant.role.rawValue, default: 0] += 1 }
        let cohort = trial.participants.filter { $0.role == .developmentCohort }
        let selecting = cohort.map { participant in participant.pairs.filter { $0.period == .development } }.filter { !$0.isEmpty }

        var errors: [TrialDevelopmentReport.LambdaError] = []
        for (index, candidate) in TrialConstants.candidates.enumerated() {
            let means = selecting.map { pairs in meanError(pairs) { $0.candidates[index] } }
            errors.append(.init(candidateID: candidate.id, lambda: candidate.lambda, error: TrialStatistics.mean(means)))
        }
        let selection = select(errors)

        var differences: [Double] = []
        if let selected = selection.selected, let index = TrialConstants.candidates.firstIndex(where: { $0.id == selected.candidateID }) {
            differences = selecting.map { pairs in meanError(pairs) { $0.candidates[index] } - meanError(pairs) { $0.display } }
        }

        var missing = TrialDevelopmentReport.Missingness()
        let key = PreparedParticipant.Period.development.rawValue
        for participant in cohort {
            let counts = participant.counts
            missing.eligibleResponses += counts.eligible[key, default: 0]
            missing.matchedResponses += counts.matched[key, default: 0]
            missing.uncoveredResponses += counts.uncovered[key, default: 0]
            missing.displacedResponses += counts.displaced[key, default: 0]
            missing.matchedOutsideBlock += counts.matchedOutsideBlock[key, default: 0]
            missing.invalidAnswers += counts.invalidByPeriod[key, default: 0]
            missing.duplicateAnswers += counts.duplicatesByPeriod[key, default: 0]
            missing.correctedAnswers += counts.correctionsByPeriod[key, default: 0]
            missing.decodingFailures += counts.decodingFailuresByPeriod[key, default: 0]
            missing.scoredPairs += participant.pairs.filter { $0.period == .development }.count
            for item in participant.records where item.period == .development {
                missing.records += 1
                if item.matched {
                    missing.recordsMatched += 1
                } else if item.pending {
                    missing.recordsPending += 1
                } else {
                    missing.recordsMissing += 1
                }
                guard let entries = item.record.entries else {
                    missing.recordsWithoutShadowBlock += 1
                    continue
                }
                for entry in entries where entry.fallback != nil { missing.fallbackEntries[entry.candidateID, default: 0] += 1 }
            }
        }
        missing.incomplete = cohortIncomplete(cohort, period: .development)

        let latest = trial.developmentCutoff.addingTimeInterval(TrialConstants.developmentAnalysisLatest)
        return TrialDevelopmentReport(
            version: TrialConstants.version, blockID: trial.plan.block.id, asOf: trial.asOf, developmentCutoff: trial.developmentCutoff,
            roles: roles, selectionParticipants: selecting.count, selectionPairs: selecting.map(\.count).reduce(0, +),
            lambdaErrors: errors, selected: selection.selected, tied: selection.tied,
            differenceSD: TrialStatistics.sampleSD(differences), differenceSDParticipants: differences.count, missingness: missing,
            dueAt: dueAt(trial), latestAt: latest,
            openPeriods: cohort.filter { $0.developmentEnd.map { $0 > trial.asOf } ?? true }.count,
            awaitingFirstResponse: cohort.filter { $0.developmentEnd == nil }.count,
            notes: TrialNotes.notes(trial.participants.filter { $0.role == .developmentCohort }),
            duplicateStudyIDs: trial.duplicateStudyIDs
        )
    }

    /// The first day after every cohort participant's development period has ended (section 9 step 1), never before D_dev. A
    /// participant enrolled by D_dev without a matched response holds the cohort open until D_dev + 28 days: while it is still in
    /// the cohort (its period has not begun), and once it has left at that instant (`developmentWithoutEarlyResponse`).
    static func dueAt(_ trial: PreparedTrial) -> Date {
        let graceEnd = trial.developmentCutoff.addingTimeInterval(TrialConstants.cohortFirstResponseGrace)
        var bounds = [trial.developmentCutoff]
        for participant in trial.participants {
            switch participant.role {
            case .developmentCohort: bounds.append(participant.developmentEnd ?? graceEnd)
            case .developmentWithoutEarlyResponse: bounds.append(graceEnd)
            case .developmentLate, .heldOut: continue
            }
        }
        return bounds.max() ?? trial.developmentCutoff
    }

    /// The lowest error wins; candidates within the tie tolerance of it are tied and the larger λ among them is selected.
    static func select(_ errors: [TrialDevelopmentReport.LambdaError]) -> (selected: TrialDevelopmentReport.LambdaError?, tied: [String]) {
        let known = errors.filter { $0.error != nil }
        guard let lowest = known.compactMap(\.error).min() else { return (nil, []) }
        let tied = known.filter { ($0.error ?? .infinity) <= lowest + TrialConstants.tieTolerance }
        let selected = tied.max { $0.lambda < $1.lambda }
        return (selected, tied.count > 1 ? tied.map(\.candidateID) : [])
    }

    static func meanError(_ pairs: [PreparedParticipant.Pair], _ predict: (PreparedParticipant.Pair) -> TrialBand) -> Double {
        var total = 0
        for pair in pairs { total += predict(pair).error(to: pair.observed) }
        return Double(total) / Double(pairs.count)
    }

    /// Matched development-period responses of the cohort whose record cannot be scored, by reason.
    private static func cohortIncomplete(_ cohort: [PreparedParticipant], period: PreparedParticipant.Period) -> [String: Int] {
        var result: [String: Int] = [:]
        for participant in cohort {
            for (reason, count) in participant.counts.incompleteByPeriod[period.rawValue] ?? [:] { result[reason, default: 0] += count }
        }
        return result
    }
}

/// Warnings that a block may mix collection or candidate versions (section 4: such a change closes a block).
enum TrialNotes {
    static func notes(_ participants: [PreparedParticipant]) -> [String] {
        var notes: [String] = []
        let questions = Set(participants.flatMap(\.questions))
        if questions.count > 1 {
            notes.append("Energy answers in this block carry \(questions.count) question versions (\(questions.sorted().joined(separator: ", "))): a change to how answers are collected closes a block (section 4).")
        }
        let versions = Set(participants.flatMap(\.entryVersions))
        if versions.count > 1 {
            notes.append("C1 entries in this block carry \(versions.count) candidate versions (\(versions.sorted().joined(separator: ", "))).")
        }
        return notes
    }
}
