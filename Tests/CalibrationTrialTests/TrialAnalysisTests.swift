import Foundation
import Testing
@testable import CalibrationTrial

/// The development and final analyses on neutral participants where the right answer is known: λ selection and its tie rule, roles
/// and periods, missing outcomes, the promotion rule and its refusals, and determinism of the report bytes.
@Suite("CalibrationTrial analyses (protocol sections 6, 7, 9, 13 and 14)")
struct TrialAnalysisTests {

    typealias F = TrialFixture

    /// A person whose answers cycle low → mid → high; C1 (every λ) gets them right, F0-display is one band off (cyclically, so its
    /// timeline changes as often as C1's), F0-fixed equals F0-display except on one slot a day when `divergent`.
    static func perfectC1(_ id: String, days: Int = 70, offset: Int = 0, divergent: Bool = true, steps: Int = 2) -> TrialParticipantData {
        F.participant(id, days: days) { day, slot in
            let observed = F.cycle(day + slot + offset)
            let display = F.cycle(day + slot + offset + 1)
            let fixed = divergent && slot == 0 ? observed : display
            return F.Slot(observed: observed, display: display, fixed: fixed, c1: [observed], steps: [steps])
        }
    }

    /// C1, F0-display and F0-fixed all equal and one band off the answer half of the time: nothing to promote.
    static func noBenefit(_ id: String, days: Int = 70, offset: Int = 0) -> TrialParticipantData {
        F.participant(id, days: days) { day, slot in
            let observed = F.cycle(day + slot + offset)
            let predicted = (day + slot) % 2 == 0 ? observed : F.cycle(day + slot + offset + 1)
            return F.Slot(observed: observed, display: predicted, fixed: predicted, c1: [predicted])
        }
    }

    static func population(_ make: (String, Int) -> TrialParticipantData) -> [TrialParticipantData] {
        let ids = F.studyIDs(.development, count: 4) + F.studyIDs(.heldOut, count: 3)
        return ids.enumerated().map { make($0.element, $0.offset) }
    }

    // MARK: - Development analysis

    @Test("λ selection: lowest participant-weighted error; an exact tie goes to the larger λ; all equal → λ = 4")
    func lambdaTie() throws {
        // λ 0.25 and 0.5 are both right every time; λ 1, 2, 4 are always one band off.
        let ids = F.studyIDs(.development, count: 3)
        let data = ids.map { id in
            F.participant(id, days: 35) { day, slot in
                let observed = F.cycle(day + slot)
                let wrong = F.cycle(day + slot + 1)
                return F.Slot(observed: observed, display: wrong, fixed: wrong, c1: [observed, observed, wrong])
            }
        }
        let report = TrialDevelopmentAnalysis.run(plan: F.plan(), participants: data)
        #expect(report.selectionParticipants == 3)
        #expect(report.selectionPairs == 3 * 28 * 4, "28 development days of 4 answers each; the last 7 days are final")
        let errors = report.lambdaErrors.compactMap(\.error)
        #expect(errors.count == 5 && errors[0] == 0 && errors[1] == 0)
        #expect(errors[2] > 1 && errors[2] == errors[3] && errors[3] == errors[4], "one band off cyclically: \(errors)")
        #expect(report.selected?.candidateID == "C1-λ0.5")
        #expect(report.tied == ["C1-λ0.25", "C1-λ0.5"])
        // Every λ the same: the largest.
        let equal = ids.map { id in
            F.participant(id, days: 35) { day, slot in
                F.Slot(observed: F.cycle(day + slot), display: .mid, fixed: .mid, c1: [.mid])
            }
        }
        let flat = TrialDevelopmentAnalysis.run(plan: F.plan(), participants: equal)
        #expect(flat.selected?.candidateID == "C1-λ4" && flat.tied.count == 5)
        // The SD of the paired difference: every participant has the same difference here, so 0.
        #expect(report.differenceSD == 0 && report.differenceSDParticipants == 3)
    }

    @Test("Development reads only the cohort's development periods: final answers and held-out data change nothing")
    func developmentIsBlind() {
        let cohort = F.studyIDs(.development, count: 2).map { Self.perfectC1($0) }
        let heldOut = F.studyIDs(.heldOut, count: 1).map { Self.perfectC1($0) }
        let asOf = F.at(day: 80, hour: 0)
        let base = TrialReportText.markdown(TrialDevelopmentAnalysis.run(plan: F.plan(asOf: asOf), participants: cohort + heldOut))
        // Change every answer after day 27 (final period) and every held-out answer to energy 5.
        func altered(_ data: TrialParticipantData, all: Bool) -> TrialParticipantData {
            let answers = data.answers.map { answer -> TrialAnswer in
                guard all || answer.observedAt >= F.at(day: 28, hour: 0) else { return answer }
                return TrialAnswer(
                    id: answer.id, observedAt: answer.observedAt, availableAt: answer.availableAt, timezoneOffset: 0, energy: 5, surface: "app"
                )
            }
            return TrialParticipantData(studyID: data.studyID, enrolledAt: data.enrolledAt, records: data.records, answers: answers, source: data.source)
        }
        let changed = TrialReportText.markdown(TrialDevelopmentAnalysis.run(
            plan: F.plan(asOf: asOf), participants: cohort.map { altered($0, all: false) } + heldOut.map { altered($0, all: true) }
        ))
        #expect(base == changed)
        #expect(!base.contains("Δ₁") && !base.contains("| Contrast |"), "no contrast in the development report")
    }

    @Test("Roles: enrolled after D_dev, or no matched response by D_dev + 28 days, leaves the cohort; their first 28 days are unread")
    func roles() throws {
        let ids = F.studyIDs(.development, count: 3)
        let early = Self.perfectC1(ids[0], days: 30)
        // Enrolled on day 60 (D_dev = day 56 from the first enrolment on day 0).
        let lateRecords = Self.perfectC1(ids[1], days: 40)
        let late = TrialParticipantData(
            studyID: ids[1], enrolledAt: F.at(day: 60, hour: 0),
            records: lateRecords.records.map { Self.shift($0, days: 60) }, answers: lateRecords.answers.map { Self.shift($0, days: 60) }
        )
        // Enrolled on day 1, but answers only from day 90 (after D_dev + 28 = day 84).
        let silent = Self.perfectC1(ids[2], days: 40)
        let quiet = TrialParticipantData(
            studyID: ids[2], enrolledAt: F.at(day: 1, hour: 0), records: silent.records.map { Self.shift($0, days: 90) },
            answers: silent.answers.map { Self.shift($0, days: 90) }
        )
        let trial = PreparedTrial.prepare(plan: F.plan(), participants: [early, late, quiet])
        var roles: [String: PreparedParticipant.Role] = [:]
        for participant in trial.participants { roles[participant.studyID] = participant.role }
        #expect(roles[ids[0]] == PreparedParticipant.Role.developmentCohort)
        #expect(roles[ids[1]] == PreparedParticipant.Role.developmentLate)
        #expect(roles[ids[2]] == PreparedParticipant.Role.developmentWithoutEarlyResponse)
        for participant in trial.participants where participant.role != PreparedParticipant.Role.developmentCohort {
            let periods: [PreparedParticipant.Period] = participant.pairs.map(\.period)
            #expect(!periods.contains(PreparedParticipant.Period.development))
            #expect(periods.filter { $0 == PreparedParticipant.Period.unread }.count == 28 * 4)
            #expect(periods.filter { $0 == PreparedParticipant.Period.final }.count == 12 * 4)
        }
        let report = TrialDevelopmentAnalysis.run(plan: F.plan(), participants: [early, late, quiet])
        #expect(report.selectionParticipants == 1 && report.roles["development cohort"] == 1)
    }

    @Test("Due (section 9 step 1): a cohort participant without a matched response yet holds the run open until D_dev + 28 days")
    func dueWaitsForTheCohort() throws {
        let ids = F.studyIDs(.development, count: 3)
        // P1, enrolled on day 0 (D_dev = day 56): λ 1 right every time, λ 0.5 right on half the slots.
        let first = F.participant(ids[0], days: 30) { day, slot in
            let observed = F.cycle(day + slot)
            let wrong = F.cycle(day + slot + 1)
            return F.Slot(observed: observed, display: wrong, fixed: wrong, c1: [wrong, slot % 2 == 0 ? observed : wrong, observed, wrong])
        }
        // P2, enrolled on day 50, answers from day 62 (before D_dev + 28 = day 84): λ 0.5 right every time, λ 1 always one band off.
        let answering = F.participant(ids[1], days: 40, enrolmentDay: 62) { day, slot in
            let observed = F.cycle(day + slot)
            let wrong = F.cycle(day + slot + 1)
            return F.Slot(observed: observed, display: wrong, fixed: wrong, c1: [wrong, observed, wrong])
        }
        let second = TrialParticipantData(studyID: ids[1], enrolledAt: F.at(day: 50, hour: 0), records: answering.records, answers: answering.answers)
        // P3, enrolled on day 1, never answers.
        let silent = TrialParticipantData(studyID: ids[2], enrolledAt: F.at(day: 1, hour: 0), records: [], answers: [])
        let all = [first, second, silent]
        func run(day: Int) -> TrialDevelopmentReport { TrialDevelopmentAnalysis.run(plan: F.plan(asOf: F.at(day: day, hour: 0)), participants: all) }

        // Day 60: P1's period ended on day 28, but P2 and P3 have no matched response yet and may still give one.
        let early = run(day: 60)
        #expect(!early.isDue, "the reviewer's probe: due on day 60, selecting λ 1 from P1 alone")
        #expect(early.roles["development cohort"] == 3 && early.openPeriods == 2 && early.awaitingFirstResponse == 2)
        #expect(early.dueAt == F.at(day: 84, hour: 0), "not before D_dev + 28 days")
        #expect(TrialReportText.markdown(early).contains("**Provisional:** 2 cohort development period(s) still open (2 not begun"))
        // Day 70: P2's period runs from day 62 to the end of day 89; P3 still has until day 84.
        let middle = run(day: 70)
        #expect(!middle.isDue && middle.openPeriods == 2 && middle.awaitingFirstResponse == 1)
        // Day 90: P3 left the cohort at day 84, P2's period has ended; both cohort participants select λ, and λ 0.5 wins.
        let due = run(day: 90)
        #expect(due.isDue && due.openPeriods == 0 && due.awaitingFirstResponse == 0 && due.dueAt == F.at(day: 90, hour: 0))
        #expect(due.roles["development cohort"] == 2 && due.roles["development, no matched response by D_dev + 28 days"] == 1)
        #expect(due.selectionParticipants == 2 && due.selected?.candidateID == "C1-λ0.5")
        #expect(run(day: 89).isDue == false)

        // Nobody in the cohort answers (alone, P3 sets D_dev = day 57): not due before D_dev + 28 days, due then with nothing to
        // select.
        #expect(!TrialDevelopmentAnalysis.run(plan: F.plan(asOf: F.at(day: 85, hour: 0)), participants: [silent]).isDue)
        let empty = TrialDevelopmentAnalysis.run(plan: F.plan(asOf: F.at(day: 86, hour: 0)), participants: [silent])
        #expect(empty.isDue && empty.selected == nil && empty.dueAt == F.at(day: 85, hour: 0))

        // Every cohort participant answered: due the first day after the last period ends, here before D_dev + 28 days; never
        // before D_dev (the cohort enrols until then).
        let prompt = F.participant(ids[1], days: 40, enrolmentDay: 50) { day, slot in
            F.Slot(observed: F.cycle(day + slot), display: .mid, fixed: .mid, c1: [.mid])
        }
        let both = [first, prompt]
        let onTime = TrialDevelopmentAnalysis.run(plan: F.plan(asOf: F.at(day: 78, hour: 0)), participants: both)
        #expect(onTime.isDue && onTime.dueAt == F.at(day: 78, hour: 0))
        #expect(!TrialDevelopmentAnalysis.run(plan: F.plan(asOf: F.at(day: 77, hour: 0)), participants: both).isDue)
        let beforeCutoff = TrialDevelopmentAnalysis.run(plan: F.plan(asOf: F.at(day: 40, hour: 0)), participants: [first])
        #expect(!beforeCutoff.isDue && beforeCutoff.dueAt == F.at(day: 56, hour: 0))
        #expect(TrialReportText.markdown(beforeCutoff).contains("the cohort enrols until D_dev"))
    }

    @Test("Development missingness counts dropped answers and undecodable events of the development period only")
    func missingnessByPeriod() throws {
        let id = F.studyIDs(.development, count: 1)[0]
        let base = Self.perfectC1(id, days: 35)
        // Development is days 0–27, final from day 28. On day 2 and day 30 each: an energy outside 1–5, an extra copy of an id
        // (earlier, so not kept) and a correction (2 minutes before the 10:00 answer).
        var answers = base.answers
        for day in [2, 30] {
            let kept = try #require(answers.first { $0.observedAt == F.at(day: day, hour: 13) })
            answers.append(F.answer(day: day, hour: 7, energy: 9, id: "invalid.\(day)"))
            answers.append(TrialAnswer(
                id: kept.id, observedAt: kept.observedAt.addingTimeInterval(-60), availableAt: kept.observedAt.addingTimeInterval(-60),
                timezoneOffset: 0, energy: kept.energy, surface: "app"
            ))
            answers.append(F.answer(day: day, hour: 10, energy: 3, plus: -120, id: "corrected.\(day)"))
        }
        // Undecodable events recorded before enrolment, in the development period and in the final period.
        let failures = [F.at(day: -1, hour: 12), F.at(day: 5, hour: 9), F.at(day: 33, hour: 9)]
        let data = TrialParticipantData(
            studyID: id, enrolledAt: base.enrolledAt, records: base.records, answers: answers, decodingFailureTimes: failures
        )
        let report = TrialDevelopmentAnalysis.run(plan: F.plan(), participants: [data])
        let missing = report.missingness
        #expect(missing.invalidAnswers == 1 && missing.duplicateAnswers == 1 && missing.correctedAnswers == 1)
        #expect(missing.decodingFailures == 1)
        #expect(missing.scoredPairs == 28 * 4, "the drops took no development pair")
        let participant = try #require(PreparedTrial.prepare(plan: F.plan(), participants: [data]).participants.first)
        #expect(participant.counts.invalidAnswers == 2 && participant.counts.duplicateAnswers == 2 && participant.counts.correctedAnswers == 2)
        #expect(participant.counts.decodingFailuresByPeriod == ["development": 1, "final": 1])
    }

    static func shift(_ record: TrialRecord, days: Int) -> TrialRecord {
        let issuedAt = record.issuedAt.addingTimeInterval(Double(days) * 86_400)
        return TrialRecord(
            id: "issued.\(issuedAt.timeIntervalSince1970)", issuedAt: issuedAt, targetTime: issuedAt.addingTimeInterval(3_600),
            horizon: record.horizon, timezoneOffset: 0, sceneVersion: record.sceneVersion, display: record.display, fixed: record.fixed,
            hasInputs: record.hasInputs, entries: F.entries(record.entries?.map(\.band) ?? [], issuedAt: issuedAt), nightSource: record.nightSource
        )
    }

    static func shift(_ answer: TrialAnswer, days: Int) -> TrialAnswer {
        let time = answer.observedAt.addingTimeInterval(Double(days) * 86_400)
        return TrialAnswer(id: "feel.\(Int(time.timeIntervalSince1970))", observedAt: time, availableAt: time, timezoneOffset: 0, energy: answer.energy)
    }

    @Test("Missing outcomes: records without an answer, answers without a record, displaced answers and open windows are counted")
    func missingOutcomes() throws {
        let id = F.studyIDs(.development, count: 1)[0]
        let records = [
            F.record(day: 0, hour: 9, display: .mid, fixed: .mid, c1: [.mid]),
            F.record(day: 0, hour: 12, display: .mid, fixed: .mid, c1: [.mid]),
            F.record(day: 0, hour: 15, display: .mid, fixed: nil, c1: nil),
            F.record(day: 0, hour: 20, display: .mid, fixed: .mid, c1: [.mid]),
        ]
        let answers = [
            F.answer(day: 0, hour: 10, energy: 3),
            // Displaced: its window [08:59, 09:29] holds only the 09:00 record, taken by the 10:00 answer.
            F.answer(day: 0, hour: 10.25, energy: 3, plus: -60),
            // Uncovered: nothing issued 45–75 minutes before.
            F.answer(day: 0, hour: 14, energy: 3),
            // Matched to a pre-LP6 record (no F0-fixed, no shadow block): matched but not scorable.
            F.answer(day: 0, hour: 16, energy: 3),
        ]
        let data = TrialParticipantData(studyID: id, enrolledAt: F.at(day: 0, hour: 0), records: records, answers: answers)
        let asOf = F.at(day: 0, hour: 20.5)
        let report = TrialDevelopmentAnalysis.run(plan: F.plan(asOf: asOf), participants: [data])
        let missing = report.missingness
        #expect(missing.eligibleResponses == 4 && missing.matchedResponses == 2)
        #expect(missing.displacedResponses == 1 && missing.uncoveredResponses == 1)
        #expect(missing.incomplete == ["record without F0-fixed": 1] && missing.scoredPairs == 1)
        #expect(missing.records == 4 && missing.recordsMatched == 2 && missing.recordsMissing == 1 && missing.recordsPending == 1)
        #expect(missing.recordsWithoutShadowBlock == 1)
    }

    // MARK: - Final analysis and promotion

    @Test("C1 right every time, F0-display one band off, F0-fixed divergent on a quarter: promote; F0-fixed beats display")
    func promote() throws {
        let data = Self.population { Self.perfectC1($0, offset: $1) }
        let report = try TrialFinalAnalysis.run(plan: F.plan(lock: F.lock(target: 7, heldOut: 3)), participants: data)
        #expect(report.isDue && report.contributing == 7 && report.contributingHeldOut == 3)
        let all = try #require(report.group(TrialFinalAnalysis.groupAll))
        let delta = try #require(all.contrast(TrialFinalAnalysis.delta1))
        #expect(try #require(delta.estimate) < -0.05)
        #expect(try #require(delta.interval).upper < 0)
        #expect(report.conditions.map(\.met) == [true, true, true, true, true], "\(report.conditions)")
        #expect(report.decision == .promote)
        #expect(report.gridMayHurt, "F0-fixed is right on the divergent quarter, so it beats F0-display")
        let held = try #require(report.group(TrialFinalAnalysis.groupHeldOut))
        #expect(held.participants == 3)
        // Development participants contribute only their days 28…69, held-out ones all 70 days.
        #expect(all.pairs == 4 * 42 * 4 + 3 * 70 * 4)
        #expect(report.stableWeeks > 0 && report.stableWeeksPassing == report.stableWeeks)
    }

    @Test("The same benefit without any divergence: C1 beats no personalisation only, not grounds to replace the calibrator")
    func noDivergence() throws {
        let data = Self.population { Self.perfectC1($0, offset: $1, divergent: false) }
        let report = try TrialFinalAnalysis.run(plan: F.plan(lock: F.lock(target: 7)), participants: data)
        #expect(report.conditions.allSatisfy { $0.met == true })
        #expect(report.divergence.matchedShare == 0)
        #expect(report.decision == .overNoPersonalisationOnly)
        #expect(!report.gridMayHurt)
    }

    @Test("A person whose answers match F0 (C1 = F0-display = F0-fixed): no promotion")
    func matchingF0() throws {
        let data = Self.population { Self.noBenefit($0, offset: $1) }
        let report = try TrialFinalAnalysis.run(plan: F.plan(lock: F.lock(target: 7)), participants: data)
        let delta = try #require(report.group(TrialFinalAnalysis.groupAll)?.contrast(TrialFinalAnalysis.delta1))
        #expect(delta.estimate == 0)
        #expect(report.conditions.first?.met == false)
        #expect(report.decision == .keepDisplay)
    }

    @Test("Refusals: no lock, no commit, an unknown λ; before the confirmation size only counts are reported")
    func refusals() throws {
        let data = Self.population { Self.perfectC1($0, offset: $1) }
        #expect(throws: TrialFinalAnalysis.Refusal.missingLock) { try TrialFinalAnalysis.run(plan: F.plan(), participants: data) }
        let noCommit = TrialPlan.Lock(commit: " ", lambda: 1, divergentShareLevel: 0.1, targetParticipants: 2)
        #expect(throws: TrialFinalAnalysis.Refusal.missingCommit) {
            try TrialFinalAnalysis.run(plan: F.plan(lock: noCommit), participants: data)
        }
        #expect(throws: TrialFinalAnalysis.Refusal.unknownLambda(3)) {
            try TrialFinalAnalysis.run(plan: F.plan(lock: F.lock(lambda: 3)), participants: data)
        }
        let early = try TrialFinalAnalysis.run(plan: F.plan(lock: F.lock(target: 8)), participants: data)
        #expect(!early.isDue && early.decision == nil && early.groups.isEmpty)
        #expect(early.participants.allSatisfy { $0.errorC1 == nil && $0.delta == nil })
        let text = TrialReportText.markdown(early)
        #expect(text.contains("Not due") && !text.contains("| Contrast |"))
    }

    @Test("Fallbacks and stability: a fallback entry counts against condition 5; δ jumping two steps fails condition 4")
    func stabilityAndFallbacks() throws {
        let data = Self.population { id, offset in
            F.participant(id, days: 70) { day, slot in
                let observed = F.cycle(day + slot + offset)
                // δ alternates 0 / 2 steps week by week: every change is two steps.
                let steps = (day / 7) % 2 == 0 ? 0 : 2
                return F.Slot(observed: observed, display: F.cycle(day + slot + offset + 1), fixed: observed, c1: [observed], steps: [steps])
            }
        }
        let report = try TrialFinalAnalysis.run(plan: F.plan(lock: F.lock(target: 7)), participants: data)
        let stability = try #require(report.conditions.first { $0.number == 4 })
        #expect(stability.met == false && report.stableWeeksPassing == 0)
        #expect(report.decision == .keepDisplay)

        var withFallback = Self.population { Self.perfectC1($0, offset: $1) }
        let first = withFallback[0]
        let records = first.records.enumerated().map { index, record -> TrialRecord in
            guard index % 10 == 0 else { return record }
            return TrialRecord(
                id: record.id, issuedAt: record.issuedAt, targetTime: record.targetTime, horizon: record.horizon, timezoneOffset: 0,
                sceneVersion: record.sceneVersion, display: record.display, fixed: record.fixed, hasInputs: true,
                entries: F.entries([record.fixed ?? .mid], issuedAt: record.issuedAt, fallback: "trainingDataUnavailable"),
                nightSource: record.nightSource
            )
        }
        withFallback[0] = TrialParticipantData(studyID: first.studyID, enrolledAt: first.enrolledAt, records: records, answers: first.answers)
        let fallbackReport = try TrialFinalAnalysis.run(plan: F.plan(lock: F.lock(target: 7)), participants: withFallback)
        #expect(fallbackReport.fallbacksByReason["estimation fallback: trainingDataUnavailable"].map { $0 > 0 } == true)
        let condition5 = try #require(fallbackReport.conditions.first { $0.number == 5 })
        #expect(condition5.met == true, "a tenth of one participant's records is under 5 % overall: \(condition5.detail)")
    }

    /// A record issued at `hourUTC` on fixture day `day` under `offset`, its five entries storing `cutoff` and `steps`.
    static func zoned(day: Int, hourUTC: Double, offset: TimeInterval, cutoff: Date, steps: Int) -> TrialRecord {
        let issuedAt = F.at(day: day, hour: hourUTC)
        let entries = TrialConstants.candidates.map { candidate in
            TrialEntry(
                candidateID: candidate.id, lambda: candidate.lambda, band: .mid, deltaSteps: steps, cutoff: cutoff, trainingCount: 3,
                fallback: nil, version: "1.0.0"
            )
        }
        return TrialRecord(
            id: "issued.\(issuedAt.timeIntervalSince1970)", issuedAt: issuedAt, targetTime: issuedAt.addingTimeInterval(3_600), horizon: 3_600,
            timezoneOffset: offset, sceneVersion: F.version, display: .mid, fixed: .mid, hasInputs: true, entries: entries, nightSource: "whoop"
        )
    }

    @Test("Daylight saving and travel: two stored cutoffs in one week are one participant-week; B-freq trains before the stored cutoff")
    func weeksAcrossZoneChanges() throws {
        // Fixture day 0 is Monday 2 November 2026 (UTC). A Berlin-like person: +2 h until Sunday of week 1 (day 13), +1 h from
        // then on. Candidate version 1.0.0 stored Monday 00:00 under the issue-time offset, so Sunday day 13 got a second cutoff of
        // week 1 (an hour later); from week 2 on every record is +1 h.
        let weekZero = F.at(day: 0, hour: -2)
        let weekOne = F.at(day: 7, hour: -2)
        var records: [TrialRecord] = []
        for day in 0..<21 {
            let offset: TimeInterval = day < 13 ? 7_200 : 3_600
            let cutoff = day < 7 ? weekZero : day < 13 ? weekOne : day < 14 ? weekOne.addingTimeInterval(3_600) : F.at(day: 14, hour: -1)
            records.append(Self.zoned(day: day, hourUTC: 10, offset: offset, cutoff: cutoff, steps: day < 13 ? 0 : 1))
        }
        let id = F.studyIDs(.heldOut, count: 1)[0]
        let data = TrialParticipantData(studyID: id, enrolledAt: F.at(day: 0, hour: -2), records: records, answers: [])
        let participant = try #require(PreparedTrial.prepare(plan: F.plan(), participants: [data]).participants.first)
        let weeks = TrialFinalAnalysis.weeks(participant, lockedID: "C1-λ1")
        #expect(weeks.map(\.cutoff) == [weekZero, weekOne, F.at(day: 14, hour: -1)], "three weeks, not four")
        #expect(weeks.map(\.steps) == [0, 0, 1], "a week keeps its first record's estimate")

        // A flight from +2 h to +8 h on day 3: the new zone's Monday 00:00 (six hours earlier) is the same week.
        let flown = (0..<7).map { day in
            Self.zoned(day: day, hourUTC: 10, offset: day < 3 ? 7_200 : 28_800, cutoff: day < 3 ? weekZero : F.at(day: 0, hour: -8), steps: 0)
        }
        let traveller = TrialParticipantData(studyID: id, enrolledAt: F.at(day: 0, hour: -2), records: flown, answers: [])
        let away = try #require(PreparedTrial.prepare(plan: F.plan(), participants: [traveller]).participants.first)
        #expect(TrialFinalAnalysis.weeks(away, lockedID: "C1-λ1").count == 1)

        // B-freq reads the cutoff the record's entries store: an answer between Monday 00:00 in the zone (22:00 UTC) and Monday
        // 00:00 under the issue-time offset (23:00 UTC) is this week's, so it does not train.
        let sunday = Self.zoned(day: 13, hourUTC: 10, offset: 3_600, cutoff: weekOne, steps: 0)
        let between = TrialAnswer(
            id: "between", observedAt: weekOne.addingTimeInterval(1_800), availableAt: weekOne.addingTimeInterval(1_800), timezoneOffset: 7_200,
            energy: 5
        )
        var baselines = TrialBaselines(answers: [between])
        #expect(baselines.predict(for: sunday).frequency == .mid, "no answer before the stored cutoff")
        #expect(TrialCalendar.weekCutoff(sunday.issuedAt, offset: 3_600) == weekOne.addingTimeInterval(3_600), "premise: the fixed-offset cutoff is later")
    }

    @Test("A stored cutoff is read by the recomputation rule: one after the issue trains no baseline on later answers")
    func storedCutoffAfterTheIssue() throws {
        // The reviewer's probe: issued Thursday day 3 09:00 (offset 0), its entries storing Saturday day 5 00:00 as the cutoff,
        // three answers of 5 on day 4. They came after the issue, so they train nothing; the week's cutoff is Monday day 0 00:00.
        let record = Self.zoned(day: 3, hourUTC: 9, offset: 0, cutoff: F.at(day: 5, hour: 0), steps: 2)
        let after = (0..<3).map { F.answer(day: 4, hour: 9 + Double($0) * 2, energy: 5) }
        #expect(record.estimationCutoff == F.at(day: 0, hour: 0))
        var probe = TrialBaselines(answers: after)
        let alone = probe.predict(for: record)
        #expect(alone.frequency == .mid && alone.clock == .mid, "was high: trained on the three answers after the issue")
        // With two low answers of the week before (one in the target's morning slot), both baselines read those alone.
        let before = [F.answer(day: -2, hour: 9, energy: 1), F.answer(day: -2, hour: 15, energy: 1)]
        var baselines = TrialBaselines(answers: before + after)
        let prediction = baselines.predict(for: record)
        #expect(prediction.frequency == .low && prediction.clock == .low && !prediction.clockFellBack)
        // A stored cutoff before the issue but a day off Monday 00:00 is not that week's either; within three hours it is kept.
        #expect(Self.zoned(day: 3, hourUTC: 9, offset: 0, cutoff: F.at(day: 1, hour: 0), steps: 0).estimationCutoff == F.at(day: 0, hour: 0))
        #expect(Self.zoned(day: 3, hourUTC: 9, offset: 0, cutoff: F.at(day: 0, hour: -2), steps: 0).estimationCutoff == F.at(day: 0, hour: -2))

        // Stability weeks read the locked entry's cutoff by the same rule: Saturday day 5 storing the next Monday counts in week 0
        // (it was week 1), Tuesday day 8 storing Sunday day 6 in week 1 (it was week 0).
        let records = [
            Self.zoned(day: 1, hourUTC: 10, offset: 0, cutoff: F.at(day: 0, hour: 0), steps: 0),
            Self.zoned(day: 5, hourUTC: 10, offset: 0, cutoff: F.at(day: 7, hour: 0), steps: 3),
            Self.zoned(day: 8, hourUTC: 10, offset: 0, cutoff: F.at(day: 6, hour: 0), steps: 1),
        ]
        let id = F.studyIDs(.heldOut, count: 1)[0]
        let data = TrialParticipantData(studyID: id, enrolledAt: F.at(day: 0, hour: 0), records: records, answers: [])
        let participant = try #require(PreparedTrial.prepare(plan: F.plan(), participants: [data]).participants.first)
        let weeks = TrialFinalAnalysis.weeks(participant, lockedID: "C1-λ1")
        #expect(weeks.map(\.cutoff) == [F.at(day: 0, hour: 0), F.at(day: 7, hour: 0)])
        #expect(weeks.map(\.steps) == [0, 1])
    }

    /// `record` under the fixed UTC offset `offset`, its entries storing Monday 00:00 under it.
    static func zoned(_ record: TrialRecord, offset: TimeInterval) -> TrialRecord {
        let cutoff = TrialCalendar.weekCutoff(record.issuedAt, offset: offset)
        return TrialRecord(
            id: record.id, issuedAt: record.issuedAt, targetTime: record.targetTime, horizon: record.horizon, timezoneOffset: offset,
            sceneVersion: record.sceneVersion, display: record.display, fixed: record.fixed, hasInputs: record.hasInputs,
            entries: record.entries?.map { entry in
                TrialEntry(
                    candidateID: entry.candidateID, lambda: entry.lambda, band: entry.band, deltaSteps: entry.deltaSteps, cutoff: cutoff,
                    trainingCount: entry.trainingCount, fallback: entry.fallback, version: entry.version
                )
            },
            nightSource: record.nightSource, tieKey: record.tieKey
        )
    }

    static func zoned(_ answer: TrialAnswer, offset: TimeInterval) -> TrialAnswer {
        TrialAnswer(
            id: answer.id, observedAt: answer.observedAt, availableAt: answer.availableAt, timezoneOffset: offset, energy: answer.energy,
            surface: answer.surface, exposure: answer.exposure, question: answer.question
        )
    }

    @Test("The development period ends after its last local day under every offset shown in it (a fall-back during the 28 days)")
    func developmentEndAcrossFallBack() throws {
        let ids = F.studyIDs(.development, count: 2)
        // A: enrolled on day 0 (D_dev = day 56), answers on days 0–27 at offset 0.
        let first = F.participant(ids[0], days: 28) { day, slot in F.Slot(observed: F.cycle(day + slot), display: .mid, fixed: .mid, c1: [.mid]) }
        // B (the reviewer's probe): enrolled on day 40, answers from day 50 to day 80; +2 h until day 70, +1 h from then on. Its
        // period is local days 50–77.
        let raw = F.participant(ids[1], days: 31, enrolmentDay: 50) { day, slot in
            F.Slot(observed: F.cycle(day + slot), display: .mid, fixed: .mid, c1: [F.cycle(day + slot), .mid])
        }
        func offset(_ date: Date) -> TimeInterval { date < F.at(day: 70, hour: 0) ? 7_200 : 3_600 }
        var records = raw.records.map { Self.zoned($0, offset: offset($0.issuedAt)) }
        var answers = raw.answers.map { Self.zoned($0, offset: offset($0.observedAt)) }
        // Day 77, 22:30 UTC is 23:30 under +1 h: still local day 77, the period's last; midnight under +2 h was 22:00 UTC.
        records.append(Self.zoned(F.record(day: 77, hour: 21.5, display: .mid, fixed: .mid, c1: [.high, .high]), offset: 3_600))
        answers.append(TrialAnswer(
            id: "late", observedAt: F.at(day: 77, hour: 22.5), availableAt: F.at(day: 77, hour: 22.5), timezoneOffset: 3_600, energy: 5
        ))
        let second = TrialParticipantData(studyID: ids[1], enrolledAt: F.at(day: 40, hour: 0), records: records, answers: answers)
        let all = [first, second]
        func run(_ asOf: Date) -> TrialDevelopmentReport { TrialDevelopmentAnalysis.run(plan: F.plan(asOf: asOf), participants: all) }

        let lastDayEnd = F.at(day: 77, hour: 23)
        let prepared = PreparedTrial.prepare(plan: F.plan(asOf: F.at(day: 78, hour: 0)), participants: all)
        let late = try #require(prepared.participants.first { $0.studyID == ids[1] })
        #expect(late.developmentEnd == lastDayEnd && late.pairs.first { $0.answerID == "late" }?.period == .development)
        let early = try #require(prepared.participants.first { $0.studyID == ids[0] })
        #expect(early.developmentEnd == F.at(day: 28, hour: 0), "no offset change: midnight under its own offset")

        #expect(run(F.at(day: 90, hour: 0)).dueAt == lastDayEnd, "was 22:00 UTC")
        let beforeEnd = run(F.at(day: 77, hour: 22))
        #expect(!beforeEnd.isDue && beforeEnd.openPeriods == 1, "the probe: due here, missing the 22:30 answer")
        let atDue = run(lastDayEnd)
        let later = run(F.at(day: 78, hour: 0))
        #expect(atDue.isDue && atDue.selectionPairs == 225 && later.selectionPairs == 225)
        #expect(atDue.lambdaErrors == later.lambdaErrors && atDue.differenceSD == later.differenceSD)
    }

    @Test("Final report: decoding failures of the final-evaluation period before the as-of instant, as the development report counts")
    func finalDecodingFailures() throws {
        let development = F.studyIDs(.development, count: 1)[0]
        let heldOut = F.studyIDs(.heldOut, count: 1)[0]
        // Development is days 0–27 for the first, final from day 28; the held-out participant is all final.
        let base = Self.perfectC1(development, days: 35)
        let three = Self.perfectC1(heldOut, days: 3)
        let data = [
            TrialParticipantData(
                studyID: development, enrolledAt: base.enrolledAt, records: base.records, answers: base.answers,
                decodingFailureTimes: [F.at(day: 10, hour: 12), F.at(day: 30, hour: 12), F.at(day: 36, hour: 12)]
            ),
            TrialParticipantData(
                studyID: heldOut, enrolledAt: three.enrolledAt, records: three.records, answers: three.answers,
                decodingFailureTimes: [F.at(day: -1, hour: 12), F.at(day: 1, hour: 12), F.at(day: 40, hour: 0)]
            ),
        ]
        let asOf = F.at(day: 35, hour: 0)
        let report = try TrialFinalAnalysis.run(plan: F.plan(lock: F.lock(target: 3), asOf: asOf), participants: data)
        let rows = Dictionary(uniqueKeysWithValues: report.participants.map { ($0.studyID, $0.decodingFailures) })
        #expect(rows == [development: 1, heldOut: 1], "day 30 and day 1; not development, before enrolment or after as-of")
        #expect(TrialDevelopmentAnalysis.run(plan: F.plan(asOf: asOf), participants: data).missingness.decodingFailures == 1)
        // The reviewer's probe: a failure on day 30, as of day 3, is not counted.
        let probe = TrialParticipantData(
            studyID: heldOut, enrolledAt: three.enrolledAt, records: three.records, answers: three.answers,
            decodingFailureTimes: [F.at(day: 30, hour: 0)]
        )
        let early = try TrialFinalAnalysis.run(plan: F.plan(lock: F.lock(), asOf: F.at(day: 3, hour: 0)), participants: [probe])
        #expect(early.participants.map(\.decodingFailures) == [0])
    }

    @Test("Blocks: records of another SceneEngine version are left out, answers matched to them are not outcomes")
    func blocks() throws {
        let id = F.studyIDs(.development, count: 1)[0]
        let data = F.participant(id, days: 35) { day, slot in
            F.Slot(observed: F.cycle(day + slot), display: .mid, fixed: .mid, c1: [.mid])
        }
        let report = TrialDevelopmentAnalysis.run(plan: F.plan(versions: ["4.0.0"]), participants: [data])
        #expect(report.selectionPairs == 0 && report.selected == nil)
        let trial = PreparedTrial.prepare(plan: F.plan(versions: ["4.0.0"]), participants: [data])
        let participant = try #require(trial.participants.first)
        #expect(participant.counts.recordsOutsideBlock == 35 * 4 && participant.pairs.isEmpty)
        #expect(participant.counts.matchedOutsideBlock.values.reduce(0, +) == 35 * 4, "every answer took a record of another version")
        // No matched in-block response, so no development period: in the cohort, waiting, until D_dev + 28 days (day 84), then out.
        #expect(participant.role == .developmentCohort && participant.developmentEnd == nil)
        let later = PreparedTrial.prepare(plan: F.plan(asOf: F.at(day: 85, hour: 0), versions: ["4.0.0"]), participants: [data])
        #expect(later.participants.first?.role == .developmentWithoutEarlyResponse)
        #expect(TrialDevelopmentAnalysis.run(plan: F.plan(), participants: [data]).selectionPairs == 28 * 4)
    }

    @Test("Determinism: the same input gives the same report bytes, whatever the order of participants, records and answers")
    func determinism() throws {
        let data = Self.population { Self.perfectC1($0, offset: $1) }
        let plan = F.plan(lock: F.lock(target: 7))
        let first = TrialReportText.markdown(try TrialFinalAnalysis.run(plan: plan, participants: data))
        let second = TrialReportText.markdown(try TrialFinalAnalysis.run(plan: plan, participants: data))
        #expect(first == second)
        let shuffled = data.reversed().map { participant in
            TrialParticipantData(
                studyID: participant.studyID, enrolledAt: participant.enrolledAt, records: participant.records.reversed(),
                answers: participant.answers.reversed(), source: participant.source
            )
        }
        #expect(TrialReportText.markdown(try TrialFinalAnalysis.run(plan: plan, participants: shuffled)) == first)
        #expect(
            TrialReportText.markdown(TrialDevelopmentAnalysis.run(plan: plan, participants: shuffled))
                == TrialReportText.markdown(TrialDevelopmentAnalysis.run(plan: plan, participants: data))
        )
    }
}
