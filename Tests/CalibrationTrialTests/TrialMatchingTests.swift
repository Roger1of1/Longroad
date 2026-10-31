import Foundation
import Testing
@testable import CalibrationTrial

/// Section 3 on the neutral types: cleaning, the 45–75 minute window, latest record first, each record and answer used once, and the
/// baselines of section 4 made from answers available at issue time.
@Suite("CalibrationTrial matching and baselines (protocol sections 3 and 4)")
struct TrialMatchingTests {

    typealias F = TrialFixture

    @Test("Cleaning: energy 1…5, one answer per id (latest wins), a chain within 5 minutes keeps its last answer")
    func cleaning() {
        let answers = [
            F.answer(day: 0, hour: 9, energy: 2, id: "a"),
            F.answer(day: 0, hour: 10, energy: 1, id: "b"),
            F.answer(day: 0, hour: 10, energy: 2, plus: 300, id: "c"),
            F.answer(day: 0, hour: 10, energy: 3, plus: 540, id: "d"),
            F.answer(day: 0, hour: 12, energy: 4, id: "e"),
            F.answer(day: 0, hour: 12, energy: 5, plus: 301, id: "f"),
            F.answer(day: 0, hour: 13, energy: 0, id: "g"),
            F.answer(day: 0, hour: 14, energy: 6, id: "h"),
            F.answer(day: 0, hour: 16, energy: 5, id: "k"),
            F.answer(day: 0, hour: 15, energy: 1, id: "k"),
        ]
        let cleaning = TrialMatching.clean(answers) { _ in true }
        #expect(cleaning.kept.map(\.id) == ["a", "d", "e", "f", "k"])
        #expect(cleaning.kept.last?.energy == 5)
        #expect(cleaning.invalid == 2 && cleaning.duplicates == 1 && cleaning.corrections == 2)
        #expect(TrialMatching.clean(answers.reversed()) { _ in true } == cleaning, "order does not matter")
    }

    @Test("Matching: window [answer − 75, answer − 45] inclusive, the latest unmatched record, horizon 60 minutes only")
    func window() {
        let records = [9.0, 9.25, 9.5].map { F.record(day: 0, hour: $0, display: .mid, fixed: .mid, c1: [.mid]) }
        let answers = [
            F.answer(day: 0, hour: 10.25, energy: 2, id: "a"),
            F.answer(day: 0, hour: 10, energy: 3, plus: 1_200, id: "b"),
            F.answer(day: 0, hour: 10, energy: 4, plus: 1_560, id: "c"),
        ]
        let matching = TrialMatching.match(answers: answers, records: records.reversed())
        #expect(matching.recordOfAnswer.map { $0.map { matching.records[$0].issuedAt } } == [
            F.at(day: 0, hour: 9.5), F.at(day: 0, hour: 9.25), nil,
        ])
        #expect(matching.displaced == [2], "c's window held 09:15 and 09:30, both taken")
        let edge = TrialMatching.match(answers: [F.answer(day: 0, hour: 10.25, energy: 2)], records: [records[0]])
        #expect(edge.recordOfAnswer == [0], "75 minutes is inside")
        let outside = TrialMatching.match(answers: [F.answer(day: 0, hour: 10.25, energy: 2, plus: 0.001)], records: [records[0]])
        #expect(outside.recordOfAnswer == [nil] && outside.displaced.isEmpty, "just outside: uncovered")
        let other = TrialRecord(
            id: "x", issuedAt: records[0].issuedAt, targetTime: records[0].issuedAt.addingTimeInterval(7_200), horizon: 7_200,
            timezoneOffset: 0, sceneVersion: F.version, display: .mid, fixed: .mid, hasInputs: true, entries: nil, nightSource: nil
        )
        let otherHorizon = TrialMatching.match(answers: [F.answer(day: 0, hour: 10, energy: 2)], records: [other])
        #expect(otherHorizon.recordOfAnswer == [nil] && otherHorizon.otherHorizon == 1)
    }

    @Test("Ties: equal issue times go to the smaller tie key (the canonical encoding), whatever the input order")
    func equalIssueTimes() {
        let base = F.record(day: 0, hour: 9, display: .mid, fixed: .mid, c1: [.mid])
        func copy(_ key: [UInt8], display: TrialBand) -> TrialRecord {
            TrialRecord(
                id: base.id, issuedAt: base.issuedAt, targetTime: base.targetTime, horizon: base.horizon, timezoneOffset: 0,
                sceneVersion: base.sceneVersion, display: display, fixed: .mid, hasInputs: true, entries: base.entries, nightSource: "whoop",
                tieKey: key
            )
        }
        let first = copy([1, 2], display: .low)
        let second = copy([1, 3], display: .high)
        let answers = [F.answer(day: 0, hour: 10, energy: 3, id: "a"), F.answer(day: 0, hour: 10, energy: 3, plus: 600, id: "b")]
        for records in [[first, second], [second, first]] {
            let matching = TrialMatching.match(answers: answers, records: records)
            #expect(matching.recordOfAnswer.map { $0.map { matching.records[$0].display } } == [.low, .high])
        }
    }

    @Test("One answer is never counted twice: duplicates and corrections give one pair; two records in a window give one pair")
    func neverTwice() throws {
        let records = [9.0, 9.25].map { F.record(day: 0, hour: $0, display: .mid, fixed: .mid, c1: [.mid]) }
        let answers = [
            F.answer(day: 0, hour: 10.2, energy: 2, id: "same"),
            F.answer(day: 0, hour: 10.2, energy: 2, id: "same"),
            F.answer(day: 0, hour: 10.2, energy: 4, plus: 120, id: "correction"),
        ]
        let data = TrialParticipantData(studyID: "P-0", enrolledAt: F.at(day: -1, hour: 0), records: records, answers: answers)
        let trial = PreparedTrial.prepare(plan: F.plan(asOf: F.at(day: 1, hour: 0)), participants: [data])
        let participant = try #require(trial.participants.first)
        #expect(participant.pairs.count == 1)
        #expect(participant.pairs.first?.answerID == "correction")
        #expect(participant.pairs.first?.recordID == records[1].id, "the latest record in the window")
        #expect(participant.counts.duplicateAnswers == 1 && participant.counts.correctedAnswers == 1)
        #expect(participant.records.filter(\.matched).count == 1)
    }

    @Test("B-freq and B-clock read the cleaned answers before the weekly cutoff; ties go to mid; B-persist looks back 6 h at issue")
    func baselines() {
        // Last week: two high answers in the morning, one low in the evening. This week (after the cutoff): many low ones.
        let answers = [
            F.answer(day: -6, hour: 10, energy: 5), F.answer(day: -5, hour: 10, energy: 4), F.answer(day: -4, hour: 19, energy: 1),
            F.answer(day: 0, hour: 8, energy: 1), F.answer(day: 0, hour: 9, energy: 1), F.answer(day: 0, hour: 9.5, energy: 2),
        ]
        var baselines = TrialBaselines(answers: answers)
        let morning = baselines.predict(for: F.record(day: 0, hour: 10, display: .mid, fixed: .mid, c1: [.mid]))
        #expect(morning.frequency == .high, "only last week's answers train: high 2, low 1")
        #expect(morning.clock == .high && !morning.clockFellBack)
        #expect(morning.persistence == .low && morning.persistenceAge == 1_800, "the 09:30 answer, 30 minutes old")
        let evening = baselines.predict(for: F.record(day: 0, hour: 18, display: .mid, fixed: .mid, c1: [.mid]))
        #expect(evening.clock == .low, "the evening slot: one low answer")
        let afternoon = baselines.predict(for: F.record(day: 0, hour: 13, display: .mid, fixed: .mid, c1: [.mid]))
        #expect(afternoon.clockFellBack && afternoon.clock == .high, "no afternoon answer: B-freq")
        let late = baselines.predict(for: F.record(day: 0, hour: 16, display: .mid, fixed: .mid, c1: [.mid]))
        #expect(late.persistence == .mid && late.persistenceAge == nil, "the last answer is 6.5 h old: mid")
        #expect(TrialBaselines.mode([]) == .mid && TrialBaselines.mode([.low, .high]) == .mid && TrialBaselines.mode([.low, .low, .high]) == .low)
        // An answer given before the issue but only available after it is not read.
        let delayed = TrialAnswer(
            id: "late", observedAt: F.at(day: 0, hour: 15.5), availableAt: F.at(day: 0, hour: 16.5), timezoneOffset: 0, energy: 5
        )
        var withDelay = TrialBaselines(answers: answers + [delayed])
        #expect(withDelay.predict(for: F.record(day: 0, hour: 16, display: .mid, fixed: .mid, c1: [.mid])).persistence == .mid)
    }
}
