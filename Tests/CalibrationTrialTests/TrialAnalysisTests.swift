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
        #expect(participant.role == .developmentWithoutEarlyResponse, "no matched in-block response, so no development period")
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
