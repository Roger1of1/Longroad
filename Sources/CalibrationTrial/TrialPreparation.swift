import Foundation

/// One participant prepared for the analysis: allocation and role (section 9), the matched pairs that are trial outcomes with every
/// method's band, each pair's period, and the counts sections 7 and 14 report.
///
/// Pairs come from one matching over all of the participant's records and cleaned answers (the same matching the device trains C1
/// on). A matched pair is a trial outcome when its answer was given at or after enrolment and inside the block's dates, and its
/// record is in the block. It is scored when its record holds F0-fixed and all five C1 entries; every method is then scored on
/// exactly the same pairs.
struct PreparedParticipant: Sendable {

    enum Role: String, Sendable, CaseIterable {
        /// Development-allocated, enrolled on or before D_dev, first matched response by D_dev + 28 days: selects λ. Until
        /// D_dev + 28 days has passed, a participant without a matched response yet is still in the cohort (it can still give one);
        /// its development period has not begun, so it has not ended.
        case developmentCohort = "development cohort"
        /// Development-allocated, enrolled after D_dev: the first 28 days are read by no analysis.
        case developmentLate = "development, enrolled after D_dev"
        /// Development cohort without a matched response by D_dev + 28 days, once that instant has passed: treated like
        /// `developmentLate` from then on (section 9 step 1).
        case developmentWithoutEarlyResponse = "development, no matched response by D_dev + 28 days"
        case heldOut = "held out"

        var isHeldOut: Bool { self == .heldOut }
    }

    enum Period: String, Sendable {
        /// The development period of the development cohort (λ selection reads it).
        case development
        /// Final evaluation.
        case final
        /// The development period of a development-allocated participant outside the cohort: read by no analysis.
        case unread
    }

    enum ExposureStratum: String, Sendable, CaseIterable, Comparable {
        case skySame = "(a) sky visible, shown band = F0-display"
        case skyOther = "(b) sky visible, shown band ≠ F0-display"
        case noSky = "(c) no sky visible"
        case notRecorded = "not recorded"

        static func < (lhs: ExposureStratum, rhs: ExposureStratum) -> Bool {
            allCases.firstIndex(of: lhs)! < allCases.firstIndex(of: rhs)!
        }
    }

    struct Pair: Sendable {
        let recordID: String
        let issuedAt: Date
        let answerID: String
        let observedAt: Date
        /// The answer's local day (its own offset).
        let day: Int
        let period: Period
        /// 1-based rank among the participant's matched trial responses (all periods), by answer time.
        let rank: Int
        let observed: TrialBand
        let display: TrialBand
        let fixed: TrialBand
        /// The five C1 bands, `TrialConstants.candidates` order.
        let candidates: [TrialBand]
        let mid: TrialBand
        let frequency: TrialBand
        let clock: TrialBand
        let persistence: TrialBand
        let persistenceAge: TimeInterval?
        let nightSource: String
        let surface: String
        let slot: TrialCalendar.Slot
        let exposure: ExposureStratum

        var divergent: Bool { display != fixed }
    }

    /// A record in the block issued at or after enrolment, with its period.
    struct BlockRecord: Sendable {
        let record: TrialRecord
        let day: Int
        let period: Period
        let matched: Bool
        let pending: Bool
    }

    /// What happened to answers and records, by period (sections 7 and 14).
    struct Counts: Sendable, Equatable {
        var answersBeforeEnrolment = 0
        var answersOutsideBlockDates = 0
        /// Answers dropped in cleaning over the whole history (available before the as-of instant).
        var invalidAnswers = 0
        var duplicateAnswers = 0
        var correctedAnswers = 0
        /// The same drops and the stored events that could not be decoded, by period: those at or after enrolment and inside the
        /// block's dates, placed like the eligible answers (a dropped answer on its own local day; an undecodable event, which has
        /// no offset of its own, at its recorded time under the first matched response's offset).
        var invalidByPeriod: [String: Int] = [:]
        var duplicatesByPeriod: [String: Int] = [:]
        var correctionsByPeriod: [String: Int] = [:]
        var decodingFailuresByPeriod: [String: Int] = [:]
        /// Cleaned answers that are possible outcomes, by period.
        var eligible: [String: Int] = [:]
        var matched: [String: Int] = [:]
        var uncovered: [String: Int] = [:]
        var displaced: [String: Int] = [:]
        /// Matched to a record outside the block (another SceneEngine version, or issued outside the block's dates).
        var matchedOutsideBlock: [String: Int] = [:]
        /// Matched trial responses that cannot be scored: period → reason → count.
        var incompleteByPeriod: [String: [String: Int]] = [:]
        var recordsOutsideBlock = 0
        var recordsBeforeEnrolment = 0
        var otherHorizon = 0
    }

    let data: TrialParticipantData
    let arm: TrialAllocation.Arm
    let role: Role
    /// The first matched trial response and its local day (its own offset); nil without one.
    let firstMatchedDay: Int?
    let firstMatched: TrialAnswer?
    let pairs: [Pair]
    let records: [BlockRecord]
    let counts: Counts
    /// The answers' question ids and versions, and the C1 entries' versions, seen in the block (a change closes a block).
    let questions: Set<String>
    let entryVersions: Set<String>
    /// The first instant after the development period: local day firstMatchedDay + 28 under the smallest UTC offset among the
    /// first matched response and the answers and records (before the as-of instant) whose own local day lies in the period
    /// (`developmentEnd(firstDay:offset:answers:records:)`); nil without a matched response.
    let developmentEnd: Date?

    var studyID: String { data.studyID }

    /// The development period ends when its last local day has ended under every offset the participant showed in it. An answer's
    /// period follows its own local day (and a record's its issue-time one), so after a fall-back during the 28 days (+2 h → +1 h)
    /// an answer up to 23:00 UTC still falls on the last day although midnight under the first response's offset was 22:00 UTC:
    /// the period, the due date and the open-period count use the end under the smallest such offset. An offset first shown after
    /// the as-of instant (no answer or record between a change and the period's end) is not known to that run.
    static func developmentEnd(
        firstDay: Int, offset: TimeInterval, answers: [TrialAnswer], records: [TrialRecord]
    ) -> Date {
        let days = firstDay...(firstDay + TrialConstants.developmentDays - 1)
        var smallest = offset
        for answer in answers where days.contains(TrialCalendar.day(answer.observedAt, offset: answer.timezoneOffset)) {
            smallest = min(smallest, answer.timezoneOffset)
        }
        for record in records where days.contains(TrialCalendar.day(record.issuedAt, offset: record.timezoneOffset)) {
            smallest = min(smallest, record.timezoneOffset)
        }
        return TrialCalendar.start(ofDay: firstDay + TrialConstants.developmentDays, offset: smallest)
    }

    static func prepare(
        _ data: TrialParticipantData, plan: TrialPlan, developmentCutoff: Date, asOf: Date
    ) -> PreparedParticipant {
        var counts = Counts()
        let arm = TrialAllocation.arm(seed: plan.allocationSeed, studyID: data.studyID)
        let records = data.records.filter { $0.issuedAt < asOf }
        let available = data.answers.filter { $0.availableAt < asOf }
        let cleaning = TrialMatching.clean(available) { _ in true }
        counts.invalidAnswers = cleaning.invalid
        counts.duplicateAnswers = cleaning.duplicates
        counts.correctedAnswers = cleaning.corrections
        let matching = TrialMatching.match(answers: cleaning.kept, records: records)
        counts.otherHorizon = matching.otherHorizon

        // Trial responses: given at or after enrolment and inside the block's dates.
        var outcomes: [Int] = []
        for (index, answer) in matching.answers.enumerated() {
            if answer.observedAt < data.enrolledAt {
                counts.answersBeforeEnrolment += 1
            } else if !plan.block.contains(answer.observedAt) {
                counts.answersOutsideBlockDates += 1
            } else {
                outcomes.append(index)
            }
        }
        let inBlock = { (record: TrialRecord) in plan.block.contains(record) && record.issuedAt >= data.enrolledAt }
        let matchedOutcomes = outcomes.filter { index in
            matching.recordOfAnswer[index].map { inBlock(matching.records[$0]) } ?? false
        }
        let firstMatched = matchedOutcomes.first.map { matching.answers[$0] }
        let firstDay = firstMatched.map { TrialCalendar.day($0.observedAt, offset: $0.timezoneOffset) }

        // Section 9 step 1: a cohort participant with no matched response by D_dev + 28 days leaves the cohort from then on. Before
        // every answer up to that instant can have been read (the data run to just before `asOf`), one without a matched response
        // yet stays in the cohort: it can still give one and begin its 28 days.
        let graceEnd = developmentCutoff.addingTimeInterval(TrialConstants.cohortFirstResponseGrace)
        let role: Role
        if arm == .heldOut {
            role = .heldOut
        } else if data.enrolledAt > developmentCutoff {
            role = .developmentLate
        } else if let first = firstMatched {
            role = first.observedAt <= graceEnd ? .developmentCohort : .developmentWithoutEarlyResponse
        } else {
            role = asOf > graceEnd ? .developmentWithoutEarlyResponse : .developmentCohort
        }
        func period(day: Int) -> Period {
            if role == .heldOut { return .final }
            guard let firstDay else { return .unread }
            if day - firstDay >= TrialConstants.developmentDays { return .final }
            return role == .developmentCohort ? .development : .unread
        }
        // The drops and undecodable events of section 14, by period (`Counts`).
        let isTrialTime = { (date: Date) in date >= data.enrolledAt && plan.block.contains(date) }
        func tally(_ drops: [TrialMatching.Drop], into counts: inout [String: Int]) {
            for drop in drops where isTrialTime(drop.observedAt) {
                counts[period(day: TrialCalendar.day(drop.observedAt, offset: drop.timezoneOffset)).rawValue, default: 0] += 1
            }
        }
        tally(cleaning.invalidDrops, into: &counts.invalidByPeriod)
        tally(cleaning.duplicateDrops, into: &counts.duplicatesByPeriod)
        tally(cleaning.correctionDrops, into: &counts.correctionsByPeriod)
        let failureOffset = firstMatched?.timezoneOffset ?? 0
        for time in data.decodingFailureTimes where time < asOf && isTrialTime(time) {
            counts.decodingFailuresByPeriod[period(day: TrialCalendar.day(time, offset: failureOffset)).rawValue, default: 0] += 1
        }

        var baselines = TrialBaselines(answers: available)
        var pairs: [Pair] = []
        var rank = 0
        for index in outcomes {
            let answer = matching.answers[index]
            let day = TrialCalendar.day(answer.observedAt, offset: answer.timezoneOffset)
            let answerPeriod = period(day: day)
            counts.eligible[answerPeriod.rawValue, default: 0] += 1
            guard let recordIndex = matching.recordOfAnswer[index] else {
                if matching.displaced.contains(index) {
                    counts.displaced[answerPeriod.rawValue, default: 0] += 1
                } else {
                    counts.uncovered[answerPeriod.rawValue, default: 0] += 1
                }
                continue
            }
            let record = matching.records[recordIndex]
            guard inBlock(record) else {
                counts.matchedOutsideBlock[answerPeriod.rawValue, default: 0] += 1
                continue
            }
            counts.matched[answerPeriod.rawValue, default: 0] += 1
            rank += 1
            guard let observed = answer.band else { continue }
            let candidates = TrialConstants.candidates.compactMap { record.entry($0.id)?.band }
            let reason: String? = if record.fixed == nil {
                "record without F0-fixed"
            } else if record.entries == nil {
                "record without a shadow block"
            } else if candidates.count != TrialConstants.candidates.count {
                "shadow block without all five C1 entries"
            } else {
                nil
            }
            if let reason {
                counts.incompleteByPeriod[answerPeriod.rawValue, default: [:]][reason, default: 0] += 1
                continue
            }
            guard let fixed = record.fixed else { continue }
            let baseline = baselines.predict(for: record)
            pairs.append(Pair(
                recordID: record.id, issuedAt: record.issuedAt, answerID: answer.id, observedAt: answer.observedAt, day: day,
                period: answerPeriod, rank: rank, observed: observed, display: record.display, fixed: fixed, candidates: candidates,
                mid: .mid, frequency: baseline.frequency, clock: baseline.clock, persistence: baseline.persistence,
                persistenceAge: baseline.persistenceAge, nightSource: record.nightSource ?? "unknown",
                surface: answer.surface ?? "not recorded", slot: TrialCalendar.slot(answer.observedAt, offset: answer.timezoneOffset),
                exposure: exposure(answer.exposure, display: record.display)
            ))
        }

        let outcomeSet = Set(outcomes)
        var blockRecords: [BlockRecord] = []
        for (index, record) in matching.records.enumerated() {
            guard plan.block.contains(record) else {
                counts.recordsOutsideBlock += 1
                continue
            }
            guard record.issuedAt >= data.enrolledAt else {
                counts.recordsBeforeEnrolment += 1
                continue
            }
            let day = TrialCalendar.day(record.issuedAt, offset: record.timezoneOffset)
            let matched = matching.answerOfRecord[index].map { outcomeSet.contains($0) } ?? false
            let pending = !matched && record.issuedAt.addingTimeInterval(TrialConstants.matchEarliest) >= asOf
            blockRecords.append(BlockRecord(record: record, day: day, period: period(day: day), matched: matched, pending: pending))
        }

        let questions = Set(outcomes.compactMap { matching.answers[$0].question })
        let versions = Set(blockRecords.flatMap { $0.record.entries ?? [] }.map(\.version))
        var developmentEnd: Date?
        if let firstDay, let firstMatched {
            developmentEnd = Self.developmentEnd(
                firstDay: firstDay, offset: firstMatched.timezoneOffset, answers: available, records: records
            )
        }
        return PreparedParticipant(
            data: data, arm: arm, role: role, firstMatchedDay: firstDay, firstMatched: firstMatched, pairs: pairs,
            records: blockRecords, counts: counts, questions: questions, entryVersions: versions, developmentEnd: developmentEnd
        )
    }

    static func exposure(_ exposure: TrialExposure?, display: TrialBand) -> ExposureStratum {
        switch exposure {
        case .none: .notRecorded
        case .noSky: .noSky
        case .sky(let band): band == display ? .skySame : .skyOther
        }
    }
}

/// All participants of one run, prepared with the same D_dev and as-of instant.
struct PreparedTrial: Sendable {
    let plan: TrialPlan
    let developmentCutoff: Date
    let asOf: Date
    /// Ascending by study id.
    let participants: [PreparedParticipant]
    /// Study ids given more than once (all copies after the first are ignored).
    let duplicateStudyIDs: [String]

    static func prepare(plan: TrialPlan, participants: [TrialParticipantData]) -> PreparedTrial {
        var seen = Set<String>()
        var duplicates: [String] = []
        var unique: [TrialParticipantData] = []
        for data in participants.sorted(by: { ($0.studyID, $0.source) < ($1.studyID, $1.source) }) {
            if seen.insert(data.studyID).inserted {
                unique.append(data)
            } else {
                duplicates.append(data.studyID)
            }
        }
        let firstEnrolment = unique.map(\.enrolledAt).min() ?? Date(timeIntervalSince1970: 0)
        let cutoff = plan.developmentCutoff ?? firstEnrolment.addingTimeInterval(TrialConstants.developmentCutoffAfterFirstEnrolment)
        let latest = unique.flatMap { $0.records.map(\.issuedAt) + $0.answers.map(\.availableAt) }.max()
        let asOf = plan.asOf ?? (latest ?? firstEnrolment).addingTimeInterval(1)
        return PreparedTrial(
            plan: plan, developmentCutoff: cutoff, asOf: asOf,
            participants: unique.map { PreparedParticipant.prepare($0, plan: plan, developmentCutoff: cutoff, asOf: asOf) },
            duplicateStudyIDs: duplicates
        )
    }
}
