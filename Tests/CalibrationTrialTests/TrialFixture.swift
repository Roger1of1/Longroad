import Foundation
@testable import CalibrationTrial

/// Neutral records and answers where the right answer is known. Day 0 is Monday 2 November 2026, 00:00 UTC (offset 0).
enum TrialFixture {

    static let day0 = Date(timeIntervalSince1970: 1_793_577_600)
    static let version = "3.9.0"
    static let seed: [UInt8] = TrialAllocation.bytes(hex: "4c503674657374") ?? []

    static func at(day: Int, hour: Double) -> Date {
        day0.addingTimeInterval(Double(day) * 86_400 + hour * 3_600)
    }

    static func entries(_ bands: [TrialBand], issuedAt: Date, steps: [Int]? = nil, fallback: String? = nil) -> [TrialEntry] {
        TrialConstants.candidates.enumerated().map { index, candidate in
            TrialEntry(
                candidateID: candidate.id, lambda: candidate.lambda, band: bands[min(index, bands.count - 1)],
                deltaSteps: steps?[min(index, (steps?.count ?? 1) - 1)] ?? 0, cutoff: TrialCalendar.weekCutoff(issuedAt, offset: 0),
                trainingCount: 0, fallback: fallback, version: "1.0.0"
            )
        }
    }

    /// A record issued at `hour` on `day` (horizon 60 minutes). `c1` gives one band per λ (the last repeats).
    static func record(
        day: Int, hour: Double, display: TrialBand, fixed: TrialBand?, c1: [TrialBand]?, steps: [Int]? = nil, fallback: String? = nil,
        version: String = version, nightSource: String = "whoop"
    ) -> TrialRecord {
        let issuedAt = at(day: day, hour: hour)
        return TrialRecord(
            id: "issued.\(issuedAt.timeIntervalSince1970)", issuedAt: issuedAt, targetTime: issuedAt.addingTimeInterval(3_600),
            horizon: 3_600, timezoneOffset: 0, sceneVersion: version, display: display, fixed: fixed, hasInputs: c1 != nil,
            entries: c1.map { entries($0, issuedAt: issuedAt, steps: steps, fallback: fallback) }, nightSource: nightSource
        )
    }

    static func answer(day: Int, hour: Double, energy: Int, plus seconds: TimeInterval = 0, id: String? = nil, surface: String? = "app") -> TrialAnswer {
        let time = at(day: day, hour: hour).addingTimeInterval(seconds)
        return TrialAnswer(
            id: id ?? "feel.\(Int(time.timeIntervalSince1970))", observedAt: time, availableAt: time, timezoneOffset: 0, energy: energy,
            surface: surface
        )
    }

    static func energy(_ band: TrialBand) -> Int { [2, 3, 4][band.rawValue] }

    /// The bands of one issued slot: what the person answers and what each method predicted.
    struct Slot {
        var observed: TrialBand?
        var display: TrialBand
        var fixed: TrialBand
        var c1: [TrialBand]
        var steps: [Int] = [0]
    }

    /// A participant with records at 09:00, 12:00, 15:00 and 18:00 every day for `days` days from `enrolmentDay`, answered an hour
    /// later when `slot` gives an observed band.
    static func participant(
        _ studyID: String, days: Int, enrolmentDay: Int = 0, nightSource: String = "whoop", slot: (Int, Int) -> Slot
    ) -> TrialParticipantData {
        var records: [TrialRecord] = []
        var answers: [TrialAnswer] = []
        for day in enrolmentDay..<(enrolmentDay + days) {
            for (index, hour) in [9.0, 12, 15, 18].enumerated() {
                let bands = slot(day, index)
                records.append(record(
                    day: day, hour: hour, display: bands.display, fixed: bands.fixed, c1: bands.c1, steps: bands.steps, nightSource: nightSource
                ))
                if let observed = bands.observed { answers.append(answer(day: day, hour: hour + 1, energy: energy(observed))) }
            }
        }
        return TrialParticipantData(
            studyID: studyID, enrolledAt: at(day: enrolmentDay, hour: 0), records: records, answers: answers, source: "fixture"
        )
    }

    /// The first `count` study ids "P-0", "P-1", … that the fixture seed allocates to `arm`.
    static func studyIDs(_ arm: TrialAllocation.Arm, count: Int) -> [String] {
        var ids: [String] = []
        var index = 0
        while ids.count < count {
            let id = "P-\(index)"
            if TrialAllocation.arm(seed: seed, studyID: id) == arm { ids.append(id) }
            index += 1
        }
        return ids
    }

    static func plan(lock: TrialPlan.Lock? = nil, asOf: Date? = nil, versions: Set<String> = [version]) -> TrialPlan {
        TrialPlan(allocationSeed: seed, block: .init(id: "B1", sceneVersions: versions), asOf: asOf, lock: lock)
    }

    static func lock(lambda: Double = 1, level: Double = 0.1, target: Int = 2, heldOut: Int? = nil) -> TrialPlan.Lock {
        TrialPlan.Lock(commit: "abc1234", lambda: lambda, divergentShareLevel: level, targetParticipants: target, targetHeldOut: heldOut)
    }

    static func cycle(_ value: Int) -> TrialBand { TrialBand(rawValue: ((value % 3) + 3) % 3) ?? .mid }
}
