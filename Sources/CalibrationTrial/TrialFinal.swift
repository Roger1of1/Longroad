import Foundation

/// The final analysis (section 9 step 3): every metric of section 7 on the final-evaluation data, scoring the stored entries of the
/// locked λ, the promotion rule of section 13 and the stability report of section 14. It refuses to run without the interim
/// amendment's values (`TrialPlan.Lock`), and reports only counts until the registered confirmation size is reached.
public struct TrialFinalReport: Sendable, Equatable {

    public struct MethodScore: Sendable, Equatable {
        public let method: String
        /// Participant-weighted mean ordinal error.
        public let error: Double?
        /// Participant-weighted exact-band agreement.
        public let agreement: Double?
    }

    public struct Contrast: Sendable, Equatable {
        public let name: String
        public let participants: Int
        public let estimate: Double?
        public let interval: TrialStatistics.Interval?
    }

    /// One analysed group: all final-evaluation data, the held-out group, or the development participants' later periods.
    public struct Group: Sendable, Equatable {
        public let name: String
        public let participants: Int
        public let pairs: Int
        public let scores: [MethodScore]
        public let contrasts: [Contrast]

        public func contrast(_ name: String) -> Contrast? { contrasts.first { $0.name == name } }
    }

    /// Point estimates within one stratum (night source, entry surface, clock slot, exposure, answer age, learning stage).
    public struct Stratum: Sendable, Equatable {
        public let dimension: String
        public let value: String
        public let participants: Int
        public let pairs: Int
        /// Every method, in the order of the groups' scores (F0-display, F0-fixed, C1, B-mid, B-freq, B-clock, B-persist).
        public let scores: [MethodScore]
        /// Δ₁, C1 − F0-fixed, F0-fixed − F0-display (participant-weighted points).
        public let contrasts: [Contrast]
    }

    public struct LowBand: Sendable, Equatable {
        public let method: String
        public let predictedLow: Int
        public let truePositives: Int
        public let observedLow: Int
    }

    public struct Divergence: Sendable, Equatable {
        public let issued: Int
        public let issuedDivergent: Int
        public let matched: Int
        public let matchedDivergent: Int

        public var matchedShare: Double? { matched > 0 ? Double(matchedDivergent) / Double(matched) : nil }
        public var issuedShare: Double? { issued > 0 ? Double(issuedDivergent) / Double(issued) : nil }
    }

    public struct Week: Sendable, Equatable {
        public let cutoff: Date
        public let steps: Int
        public let trainingCount: Int
    }

    public struct ParticipantRow: Sendable, Equatable {
        public let studyID: String
        public let role: String
        public let source: String
        public let eligible: Int
        public let matched: Int
        public let pairs: Int
        public let errorC1: Double?
        public let errorDisplay: Double?
        public let errorFixed: Double?
        /// Δ₁ for this participant with the 7-day moving-block bootstrap interval (operations and stability only).
        public let delta: Double?
        public let deltaInterval: TrialStatistics.Interval?
        public let divergence: Divergence
        public let calibratorRuns: Int
        public let calibratorMoves: Int
        public let firstMove: Date?
        /// The locked-λ weekly estimates (section 14).
        public let weeks: [Week]
        public let deltaChanges: Int
        public let weeksAtEdge: Int
        public let fallbacks: [String: Int]
        public let unmatchedRecords: Int
        public let pendingRecords: Int
        public let uncovered: Int
        public let displaced: Int
        /// Stored events that could not be decoded, recorded before the as-of instant in the participant's final-evaluation period
        /// (at or after enrolment, inside the block's dates; placed as the development report places them,
        /// `PreparedParticipant.Counts.decodingFailuresByPeriod`).
        public let decodingFailures: Int
    }

    public struct Condition: Sendable, Equatable {
        public let number: Int
        public let title: String
        /// nil: not evaluable on these data (counts as not met).
        public let met: Bool?
        public let detail: String
    }

    public enum Decision: String, Sendable, Equatable {
        case promote = "Promote: C1 replaces the four-parameter calibrator for the displayed sky (section 13)."
        case overNoPersonalisationOnly =
            "C1 beats no personalisation only: the divergent share is below the registered level, so this is not grounds to replace the calibrator; lengthen follow-up (section 13)."
        case keepDisplay = "Keep F0-display: the promotion rule is not met (section 13; the simpler method is retained by default)."
    }

    public let version: String
    public let blockID: String
    public let asOf: Date
    public let developmentCutoff: Date
    public let lock: TrialPlan.Lock
    public let roles: [String: Int]
    /// Participants with at least one scored final-evaluation pair, overall and held out.
    public let contributing: Int
    public let contributingHeldOut: Int
    /// The registered confirmation size is reached: the outcome statistics below are filled only then.
    public let isDue: Bool
    public let groups: [Group]
    public let divergentSubset: Group?
    public let divergence: Divergence
    public let strata: [Stratum]
    public let lowBand: [LowBand]
    public let participants: [ParticipantRow]
    /// Condition 4's counts.
    public let stableWeeks: Int
    public let stableWeeksPassing: Int
    public let transitionsC1: Int
    public let transitionsDisplay: Int
    public let transitionDays: Int
    public let fallbackRecords: Int
    public let finalRecords: Int
    public let fallbacksByReason: [String: Int]
    public let conditions: [Condition]
    public let decision: Decision?
    /// F0-fixed beats F0-display (CI upper bound < 0) on a sufficiently divergent sample: report to Roger (LP6-Q11).
    public let gridMayHurt: Bool
    public let notes: [String]
    public let duplicateStudyIDs: [String]

    public func group(_ name: String) -> Group? { groups.first { $0.name == name } }
}

public enum TrialFinalAnalysis {

    public enum Refusal: Error, Equatable, CustomStringConvertible {
        case missingLock
        case missingCommit
        case unknownLambda(Double)
        case invalidLevel(Double)
        case invalidTarget(Int)

        public var description: String {
            switch self {
            case .missingLock:
                "the final analysis needs the interim amendment's values (lock: commit, lambda, divergentShareLevel, targetParticipants)"
            case .missingCommit: "the final analysis refuses to run without the lock commit hash (section 9)"
            case .unknownLambda(let lambda): "the locked λ \(lambda) is not one of 0.25, 0.5, 1, 2, 4"
            case .invalidLevel(let level): "the divergent-share level \(level) is not in [0, 1]"
            case .invalidTarget(let target): "the confirmation size \(target) is not positive"
            }
        }
    }

    static let groupAll = "All final-evaluation data"
    static let groupHeldOut = "Held-out participants"
    static let groupDevelopment = "Development participants, later periods"
    static let delta1 = "Δ₁ = C1 − F0-display"
    static let c1MinusFixed = "C1 − F0-fixed"
    static let fixedMinusDisplay = "F0-fixed − F0-display"

    public static func run(plan: TrialPlan, participants: [TrialParticipantData]) throws -> TrialFinalReport {
        guard let lock = plan.lock else { throw Refusal.missingLock }
        guard !lock.commit.trimmingCharacters(in: .whitespaces).isEmpty else { throw Refusal.missingCommit }
        guard lock.candidateID != nil else { throw Refusal.unknownLambda(lock.lambda) }
        guard lock.divergentShareLevel >= 0, lock.divergentShareLevel <= 1 else { throw Refusal.invalidLevel(lock.divergentShareLevel) }
        guard lock.targetParticipants > 0, (lock.targetHeldOut ?? 1) > 0 else {
            throw Refusal.invalidTarget(min(lock.targetParticipants, lock.targetHeldOut ?? 1))
        }
        return report(PreparedTrial.prepare(plan: plan, participants: participants), lock: lock)
    }

    /// One scored method: its name and its band for a pair.
    struct Method {
        let name: String
        let predict: (PreparedParticipant.Pair) -> TrialBand
    }

    static func methods(locked index: Int, id: String) -> [Method] {
        [
            Method(name: "F0-display") { $0.display },
            Method(name: "F0-fixed") { $0.fixed },
            Method(name: id) { $0.candidates[index] },
            Method(name: "B-mid") { $0.mid },
            Method(name: "B-freq") { $0.frequency },
            Method(name: "B-clock") { $0.clock },
            Method(name: "B-persist") { $0.persistence },
        ]
    }

    /// (name, minuend index, subtrahend index) into `methods`.
    static let contrastDefinitions: [(String, Int, Int)] = [
        (delta1, 2, 0), (c1MinusFixed, 2, 1), (fixedMinusDisplay, 1, 0),
        ("C1 − B-mid", 2, 3), ("C1 − B-freq", 2, 4), ("C1 − B-clock", 2, 5), ("C1 − B-persist", 2, 6),
    ]

    static func report(_ trial: PreparedTrial, lock: TrialPlan.Lock) -> TrialFinalReport {
        let lockedIndex = TrialConstants.candidates.firstIndex { $0.lambda == lock.lambda } ?? 0
        let lockedID = TrialConstants.candidates[lockedIndex].id
        let methods = methods(locked: lockedIndex, id: lockedID)
        var roles: [String: Int] = [:]
        for participant in trial.participants { roles[participant.role.rawValue, default: 0] += 1 }

        let finalPairs = trial.participants.map { participant in (participant, participant.pairs.filter { $0.period == .final }) }
        let contributing = finalPairs.filter { !$0.1.isEmpty }
        let contributingHeldOut = contributing.filter { $0.0.role.isHeldOut }.count
        let isDue = contributing.count >= lock.targetParticipants && contributingHeldOut >= (lock.targetHeldOut ?? 0)

        let rows = trial.participants.map { participant in
            participantRow(participant, lockedIndex: lockedIndex, lockedID: lockedID, asOf: trial.asOf, scored: isDue)
        }
        let stability = stability(trial.participants, lockedID: lockedID)
        let divergence = divergence(trial.participants)

        guard isDue else {
            return TrialFinalReport(
                version: TrialConstants.version, blockID: trial.plan.block.id, asOf: trial.asOf, developmentCutoff: trial.developmentCutoff,
                lock: lock, roles: roles, contributing: contributing.count, contributingHeldOut: contributingHeldOut, isDue: false,
                groups: [], divergentSubset: nil, divergence: .init(issued: 0, issuedDivergent: 0, matched: 0, matchedDivergent: 0),
                strata: [], lowBand: [], participants: rows, stableWeeks: 0, stableWeeksPassing: 0, transitionsC1: 0,
                transitionsDisplay: 0, transitionDays: 0, fallbackRecords: 0, finalRecords: 0, fallbacksByReason: [:], conditions: [],
                decision: nil, gridMayHurt: false, notes: TrialNotes.notes(trial.participants), duplicateStudyIDs: trial.duplicateStudyIDs
            )
        }

        let all = contributing.map(\.1)
        let heldOut = contributing.filter { $0.0.role.isHeldOut }.map(\.1)
        let development = contributing.filter { !$0.0.role.isHeldOut }.map(\.1)
        let groups = [
            group(groupAll, all, methods: methods), group(groupHeldOut, heldOut, methods: methods),
            group(groupDevelopment, development, methods: methods),
        ]
        let divergentPairs = all.map { $0.filter(\.divergent) }.filter { !$0.isEmpty }
        let divergentSubset = group(
            "Matched forecasts with F0-display ≠ F0-fixed", divergentPairs, methods: methods,
            contrasts: contrastDefinitions.filter { [delta1, fixedMinusDisplay].contains($0.0) }
        )

        var strata: [TrialFinalReport.Stratum] = []
        strata += stratify("Night source", all, methods: methods) { $0.nightSource }
        strata += stratify("Entry surface", all, methods: methods) { $0.surface }
        strata += stratify("Clock slot", all, methods: methods, order: TrialCalendar.Slot.allCases.map(\.name)) { $0.slot.name }
        strata += stratify("Exposure", all, methods: methods, order: PreparedParticipant.ExposureStratum.allCases.map(\.rawValue)) {
            $0.exposure.rawValue
        }
        strata += stratify("B-persist answer age", all, methods: methods, order: ["≤ 3 h", "3–6 h", "none (mid)"]) { pair in
            guard let age = pair.persistenceAge else { return "none (mid)" }
            return age <= TrialConstants.persistenceAgeSplit ? "≤ 3 h" : "3–6 h"
        }
        strata += stratify("Learning stage (rank of the matched response)", all, methods: methods, order: learningOrder) {
            learningStage($0.rank)
        }

        let pooled = all.flatMap { $0 }
        let lowBand = methods.map { method in
            TrialFinalReport.LowBand(
                method: method.name, predictedLow: pooled.filter { method.predict($0) == .low }.count,
                truePositives: pooled.filter { method.predict($0) == .low && $0.observed == .low }.count,
                observedLow: pooled.filter { $0.observed == .low }.count
            )
        }

        let conditions = conditions(
            groups: groups, strata: strata.filter { $0.dimension == "Night source" }, stability: stability
        )
        let allMet = conditions.allSatisfy { $0.met == true }
        let divergentEnough = (divergence.matchedShare ?? 0) >= lock.divergentShareLevel
        let decision: TrialFinalReport.Decision = allMet ? (divergentEnough ? .promote : .overNoPersonalisationOnly) : .keepDisplay
        let gridMayHurt = divergentEnough && (groups[0].contrast(fixedMinusDisplay)?.interval.map { $0.upper < 0 } ?? false)

        return TrialFinalReport(
            version: TrialConstants.version, blockID: trial.plan.block.id, asOf: trial.asOf, developmentCutoff: trial.developmentCutoff,
            lock: lock, roles: roles, contributing: contributing.count, contributingHeldOut: contributingHeldOut, isDue: true,
            groups: groups, divergentSubset: divergentSubset, divergence: divergence, strata: strata, lowBand: lowBand,
            participants: rows, stableWeeks: stability.weeks, stableWeeksPassing: stability.passing,
            transitionsC1: stability.transitionsC1, transitionsDisplay: stability.transitionsDisplay, transitionDays: stability.days,
            fallbackRecords: stability.fallbacks, finalRecords: stability.records, fallbacksByReason: stability.reasons,
            conditions: conditions, decision: decision, gridMayHurt: gridMayHurt, notes: TrialNotes.notes(trial.participants),
            duplicateStudyIDs: trial.duplicateStudyIDs
        )
    }

    // MARK: - Groups and strata

    /// Participant-weighted scores and the paired-bootstrap contrasts of `participants` (each a non-empty pair list).
    static func group(
        _ name: String, _ participants: [[PreparedParticipant.Pair]], methods: [Method],
        contrasts definitions: [(String, Int, Int)] = contrastDefinitions
    ) -> TrialFinalReport.Group {
        let errors = methods.map { method in participants.map { TrialDevelopmentAnalysis.meanError($0, method.predict) } }
        let agreements = methods.map { method in participants.map { agreement($0, method.predict) } }
        let scores = methods.indices.map { index in
            TrialFinalReport.MethodScore(
                method: methods[index].name, error: TrialStatistics.mean(errors[index]), agreement: TrialStatistics.mean(agreements[index])
            )
        }
        let columns = definitions.map { _, minuend, subtrahend in zip(errors[minuend], errors[subtrahend]).map { $0 - $1 } }
        let intervals = TrialStatistics.participantBootstrap(columns)
        let contrasts = definitions.indices.map { index in
            TrialFinalReport.Contrast(
                name: definitions[index].0, participants: participants.count, estimate: TrialStatistics.mean(columns[index]),
                interval: intervals[index]
            )
        }
        return TrialFinalReport.Group(
            name: name, participants: participants.count, pairs: participants.map(\.count).reduce(0, +), scores: scores, contrasts: contrasts
        )
    }

    /// Point estimates in each value of `key` (participants with at least one pair in it), values in `order` first, then by name.
    static func stratify(
        _ dimension: String, _ participants: [[PreparedParticipant.Pair]], methods: [Method], order: [String] = [],
        key: (PreparedParticipant.Pair) -> String
    ) -> [TrialFinalReport.Stratum] {
        var values = Set<String>()
        for pairs in participants { for pair in pairs { values.insert(key(pair)) } }
        let sorted = values.sorted { lhs, rhs in
            (order.firstIndex(of: lhs) ?? order.count, lhs) < (order.firstIndex(of: rhs) ?? order.count, rhs)
        }
        // Every method's error, and the first three contrasts (Δ₁, C1 − F0-fixed, F0-fixed − F0-display).
        let shown = Array(methods.indices)
        let definitions = contrastDefinitions.prefix(3)
        return sorted.map { value in
            let subset = participants.map { $0.filter { key($0) == value } }.filter { !$0.isEmpty }
            let errors = methods.map { method in subset.map { TrialDevelopmentAnalysis.meanError($0, method.predict) } }
            let scores = shown.map { index in
                TrialFinalReport.MethodScore(method: methods[index].name, error: TrialStatistics.mean(errors[index]), agreement: nil)
            }
            let contrasts = definitions.map { name, minuend, subtrahend in
                TrialFinalReport.Contrast(
                    name: name, participants: subset.count,
                    estimate: TrialStatistics.mean(zip(errors[minuend], errors[subtrahend]).map { $0 - $1 }), interval: nil
                )
            }
            return TrialFinalReport.Stratum(
                dimension: dimension, value: value, participants: subset.count, pairs: subset.map(\.count).reduce(0, +), scores: scores,
                contrasts: contrasts
            )
        }
    }

    /// "1–15", "16–30", "31–60", "61–120", "over 120".
    static var learningOrder: [String] {
        let bounds = [0] + TrialConstants.learningCheckpoints
        let labels = bounds.indices.dropFirst().map { "\(bounds[$0 - 1] + 1)–\(bounds[$0])" }
        return labels + ["over \(TrialConstants.learningCheckpoints.last ?? 0)"]
    }

    static func learningStage(_ rank: Int) -> String {
        var lower = 1
        for checkpoint in TrialConstants.learningCheckpoints {
            if rank <= checkpoint { return "\(lower)–\(checkpoint)" }
            lower = checkpoint + 1
        }
        return "over \(TrialConstants.learningCheckpoints.last ?? 0)"
    }

    static func agreement(_ pairs: [PreparedParticipant.Pair], _ predict: (PreparedParticipant.Pair) -> TrialBand) -> Double {
        Double(pairs.filter { predict($0) == $0.observed }.count) / Double(pairs.count)
    }

    // MARK: - Divergence (section 7) and stability (sections 13 and 14)

    static func divergence(_ participants: [PreparedParticipant]) -> TrialFinalReport.Divergence {
        var issued = 0, issuedDivergent = 0, matched = 0, matchedDivergent = 0
        for participant in participants {
            let counts = divergence(participant)
            issued += counts.issued
            issuedDivergent += counts.issuedDivergent
            matched += counts.matched
            matchedDivergent += counts.matchedDivergent
        }
        return .init(issued: issued, issuedDivergent: issuedDivergent, matched: matched, matchedDivergent: matchedDivergent)
    }

    /// Final-evaluation records with F0-fixed, and scored final pairs, with F0-display ≠ F0-fixed (known at issue time).
    static func divergence(_ participant: PreparedParticipant) -> TrialFinalReport.Divergence {
        let records = participant.records.filter { $0.period == .final && $0.record.fixed != nil }
        let pairs = participant.pairs.filter { $0.period == .final }
        return .init(
            issued: records.count, issuedDivergent: records.filter { $0.record.fixed != $0.record.display }.count,
            matched: pairs.count, matchedDivergent: pairs.filter(\.divergent).count
        )
    }

    struct Stability {
        var weeks = 0
        var passing = 0
        var transitionsC1 = 0
        var transitionsDisplay = 0
        var days = 0
        var records = 0
        var fallbacks = 0
        var reasons: [String: Int] = [:]
    }

    static func stability(_ participants: [PreparedParticipant], lockedID: String) -> Stability {
        var result = Stability()
        for participant in participants {
            let weeks = weeks(participant, lockedID: lockedID)
            for index in weeks.indices where index >= TrialConstants.stableWeeksAfter {
                result.weeks += 1
                if abs(weeks[index].steps - weeks[index - 1].steps) <= TrialConstants.stableMaximumStep { result.passing += 1 }
            }
            let final = participant.records.filter { $0.period == .final }
            var byDay: [Int: [PreparedParticipant.BlockRecord]] = [:]
            for item in final {
                result.records += 1
                if let reason = fallbackReason(item.record, lockedID: lockedID) {
                    result.fallbacks += 1
                    result.reasons[reason, default: 0] += 1
                }
                if item.record.entry(lockedID) != nil { byDay[item.day, default: []].append(item) }
            }
            for day in byDay.keys.sorted() {
                let ordered = byDay[day, default: []].sorted { TrialMatching.recordPrecedes($0.record, $1.record) }
                result.days += 1
                for (previous, next) in zip(ordered, ordered.dropFirst()) {
                    if previous.record.entry(lockedID)?.band != next.record.entry(lockedID)?.band { result.transitionsC1 += 1 }
                    if previous.record.display != next.record.display { result.transitionsDisplay += 1 }
                }
            }
        }
        return result
    }

    /// The participant's locked-λ weekly estimates (non-fallback entries), one per week from the enrolment week on, ascending. A
    /// week is the one its stored cutoff opens under the record's issue-time offset (`TrialCalendar.week(ofCutoff:offset:)`), so
    /// two cutoffs of one week (a daylight-saving change under candidate version 1.0.0, a flight to another zone) are one
    /// participant-week; it keeps the estimate of its first record. The locked entry's stored cutoff is read by the rule B-freq
    /// reads it with (`TrialRecord.estimationCutoff(of:)`), so an implausible one (after the issue, or more than three hours from
    /// that week's Monday 00:00) counts in the record's own week.
    static func weeks(_ participant: PreparedParticipant, lockedID: String) -> [TrialFinalReport.Week] {
        var byWeek: [Int: TrialFinalReport.Week] = [:]
        for item in participant.records {
            guard let entry = item.record.entry(lockedID), entry.fallback == nil else { continue }
            let offset = item.record.timezoneOffset
            let cutoff = item.record.estimationCutoff(of: entry)
            let week = TrialCalendar.week(ofCutoff: cutoff, offset: offset)
            guard week >= TrialCalendar.week(participant.data.enrolledAt, offset: offset), byWeek[week] == nil else { continue }
            byWeek[week] = .init(cutoff: cutoff, steps: entry.deltaSteps, trainingCount: entry.trainingCount)
        }
        return byWeek.keys.sorted().compactMap { byWeek[$0] }
    }

    /// Why a record has no usable locked-λ prediction of its own (section 14); nil when the entry was estimated.
    static func fallbackReason(_ record: TrialRecord, lockedID: String) -> String? {
        guard let entries = record.entries else {
            return record.hasInputs ? "no shadow block" : "missing stored inputs (no shadow block)"
        }
        guard let entry = entries.first(where: { $0.candidateID == lockedID }) else { return "no entry for the locked λ" }
        return entry.fallback.map { "estimation fallback: \($0)" }
    }

    static func conditions(
        groups: [TrialFinalReport.Group], strata: [TrialFinalReport.Stratum], stability: Stability
    ) -> [TrialFinalReport.Condition] {
        let m = TrialConstants.margin
        func primary(_ group: TrialFinalReport.Group) -> (Bool?, String) {
            guard let contrast = group.contrast(delta1), let estimate = contrast.estimate else { return (nil, "\(group.name): no pairs") }
            guard let interval = contrast.interval else {
                return (nil, "\(group.name): Δ₁ \(TrialText.signed(estimate)), no interval with \(contrast.participants) participant(s)")
            }
            let met = estimate <= -m && interval.upper < 0
            return (met, "\(group.name): Δ₁ \(TrialText.signed(estimate)) (95 % CI \(TrialText.interval(interval)))")
        }
        let overall = primary(groups[0])
        let heldOut = primary(groups[1])
        let condition1Met: Bool? = (overall.0 == nil || heldOut.0 == nil) ? nil : (overall.0 == true && heldOut.0 == true)

        let c1Fixed = groups[0].contrast(c1MinusFixed)?.estimate
        let condition2 = TrialFinalReport.Condition(
            number: 2, title: "C1 − F0-fixed point estimate ≤ 0", met: c1Fixed.map { $0 <= 0 },
            detail: c1Fixed.map { "C1 − F0-fixed \(TrialText.signed($0))" } ?? "no pairs"
        )

        let nightPoints = strata.compactMap { stratum in stratum.contrasts.first { $0.name == delta1 }?.estimate.map { (stratum.value, $0) } }
        let condition3 = TrialFinalReport.Condition(
            number: 3, title: "No night-source stratum with C1 − F0-display above +m", met: nightPoints.isEmpty ? nil : nightPoints.allSatisfy { $0.1 <= m },
            detail: nightPoints.isEmpty ? "no pairs" : nightPoints.map { "\($0.0) \(TrialText.signed($0.1))" }.joined(separator: ", ")
        )

        let weeksShare = stability.weeks > 0 ? Double(stability.passing) / Double(stability.weeks) : nil
        let weeksMet = weeksShare.map { $0 >= TrialConstants.stableShare }
        let transitionsMet = stability.days > 0
            ? Double(stability.transitionsC1) <= TrialConstants.transitionAllowance * Double(stability.transitionsDisplay) : nil
        let condition4Met: Bool? = (weeksMet == nil || transitionsMet == nil) ? nil : (weeksMet == true && transitionsMet == true)
        let condition4 = TrialFinalReport.Condition(
            number: 4, title: "Stability: weekly δ moves ≤ 1 step in ≥ 90 % of participant-weeks after week 4; C1 transitions ≤ F0-display + 10 %",
            met: condition4Met,
            detail: "δ within one step in \(stability.passing) of \(stability.weeks) participant-weeks"
                + (weeksShare.map { " (\(TrialText.percent($0)))" } ?? "")
                + "; transitions C1 \(stability.transitionsC1) vs F0-display \(stability.transitionsDisplay) over \(stability.days) days"
        )

        let fallbackShare = stability.records > 0 ? Double(stability.fallbacks) / Double(stability.records) : nil
        let condition5 = TrialFinalReport.Condition(
            number: 5, title: "Operations: the locked-λ entry falls back for ≤ 5 % of issued forecasts",
            met: fallbackShare.map { $0 <= TrialConstants.maximumFallbackShare },
            detail: "\(stability.fallbacks) of \(stability.records) final-evaluation records" + (fallbackShare.map { " (\(TrialText.percent($0)))" } ?? "")
        )
        return [
            TrialFinalReport.Condition(
                number: 1, title: "Δ₁ ≤ −m and 95 % CI upper bound < 0, overall and held out (m = 0.05)", met: condition1Met,
                detail: overall.1 + "; " + heldOut.1
            ),
            condition2, condition3, condition4, condition5,
        ]
    }

    // MARK: - Participants

    static func participantRow(
        _ participant: PreparedParticipant, lockedIndex: Int, lockedID: String, asOf: Date, scored: Bool
    ) -> TrialFinalReport.ParticipantRow {
        let key = PreparedParticipant.Period.final.rawValue
        let pairs = participant.pairs.filter { $0.period == .final }
        let counts = participant.counts
        let runs = participant.data.calibratorRuns.filter { $0.ranAt >= participant.data.enrolledAt && $0.ranAt < asOf }
        let weeks = weeks(participant, lockedID: lockedID)
        let edges: Set<Int> = [TrialConstants.deltaSteps.lowerBound, TrialConstants.deltaSteps.upperBound]
        var fallbacks: [String: Int] = [:]
        for item in participant.records where item.period == .final {
            if let reason = fallbackReason(item.record, lockedID: lockedID) { fallbacks[reason, default: 0] += 1 }
        }
        let finalRecords = participant.records.filter { $0.period == .final }
        var delta: Double?
        var interval: TrialStatistics.Interval?
        var errors: (Double?, Double?, Double?) = (nil, nil, nil)
        if scored, !pairs.isEmpty {
            let c1 = TrialDevelopmentAnalysis.meanError(pairs) { $0.candidates[lockedIndex] }
            let display = TrialDevelopmentAnalysis.meanError(pairs) { $0.display }
            errors = (c1, display, TrialDevelopmentAnalysis.meanError(pairs) { $0.fixed })
            delta = c1 - display
            interval = TrialStatistics.blockBootstrap(
                days: pairs.map(\.day),
                values: pairs.map { Double($0.candidates[lockedIndex].error(to: $0.observed) - $0.display.error(to: $0.observed)) }
            )
        }
        return TrialFinalReport.ParticipantRow(
            studyID: participant.studyID, role: participant.role.rawValue, source: participant.data.source,
            eligible: counts.eligible[key, default: 0], matched: counts.matched[key, default: 0], pairs: pairs.count,
            errorC1: errors.0, errorDisplay: errors.1, errorFixed: errors.2, delta: delta, deltaInterval: interval,
            divergence: divergence(participant), calibratorRuns: runs.count, calibratorMoves: runs.filter(\.moved).count,
            firstMove: runs.filter(\.moved).map(\.ranAt).min(), weeks: weeks,
            deltaChanges: zip(weeks, weeks.dropFirst()).filter { $0.steps != $1.steps }.count,
            weeksAtEdge: weeks.filter { edges.contains($0.steps) }.count, fallbacks: fallbacks,
            unmatchedRecords: finalRecords.filter { !$0.matched && !$0.pending }.count, pendingRecords: finalRecords.filter(\.pending).count,
            uncovered: counts.uncovered[key, default: 0], displaced: counts.displaced[key, default: 0],
            decodingFailures: counts.decodingFailuresByPeriod[key, default: 0]
        )
    }
}
