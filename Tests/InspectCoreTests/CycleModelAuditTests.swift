import Foundation
import Testing
import VitalsCore
@testable import InspectCore

/// 第 0 项逐周期核对的边界：混合、两者都不符、无法判定、容差边界。纯函数，不建库。
@Suite("第 0 项：逐周期核对")
struct CycleModelAuditTests {

    private static func audit(_ history: SyntheticWhoop) -> CycleModelAudit.Result {
        CycleModelAudit.audit(
            cycles: history.cycles, sleeps: history.sleeps,
            recoveries: Dictionary(uniqueKeysWithValues: history.recoveries.map { ($0.cycleID, $0) }),
            appleDailies: Dictionary(uniqueKeysWithValues: history.appleDailies.map { ($0.cycleID, $0) })
        )
    }

    @Test("文档模型里有几条 recovery 指向下一夜（周期末那一觉）：结论「混合」，反例正是这几条")
    func someRecoveriesPointToTailGiveMixed() {
        let base = SyntheticWhoop.documented(days: 20)
        let tampered = Set(["c3", "c9"])
        let recoveries = base.recoveries.map { recovery -> RecoveryRecord in
            guard tampered.contains(recovery.cycleID.rawValue),
                  let index = Int(recovery.cycleID.rawValue.dropFirst()) else { return recovery }
            return RecoveryRecord(
                cycleID: recovery.cycleID, sleepID: SleepID("s\(index + 1)"), scoreState: recovery.scoreState,
                userCalibrating: false, restingHeartRate: recovery.restingHeartRate, hrvRMSSD: recovery.hrvRMSSD,
                spo2Percentage: recovery.spo2Percentage, skinTempCelsius: recovery.skinTempCelsius, updatedAt: recovery.updatedAt
            )
        }
        let result = Self.audit(SyntheticWhoop(cycles: base.cycles, sleeps: base.sleeps, recoveries: recoveries, appleDailies: base.appleDailies))
        #expect(result.verdict == .mixed)
        #expect(result.reversedCount == 2)
        #expect(Set(result.counterexamples.map(\.cycle.cycleID.rawValue)) == tampered)
    }

    @Test("周期开头离最近一次入睡 45 分钟（超出 ±30 分钟）：入睡一项判「不符」并记下分钟差，不算相反")
    func onsetBeyondToleranceIsViolation() {
        let base = SyntheticWhoop.documented(days: 5)
        let shifted = base.cycles.enumerated().map { index, cycle -> CycleRecord in
            guard index == 2 else { return cycle }
            return CycleRecord(
                cycleID: cycle.cycleID, start: cycle.start.addingTimeInterval(45 * 60), end: cycle.end,
                timezoneOffset: cycle.timezoneOffset, strain: cycle.strain, scoreState: cycle.scoreState, updatedAt: cycle.updatedAt
            )
        }
        let result = Self.audit(SyntheticWhoop(cycles: shifted, sleeps: base.sleeps, recoveries: base.recoveries, appleDailies: base.appleDailies))
        let check = result.checks[2]
        #expect(check.onsetGapMinutes == 45)
        guard case .violated = check.onset else {
            Issue.record("期望入睡一项为「不符」，实际 \(check.onset)")
            return
        }
        #expect(result.verdict == .documented)
        #expect(result.reversedCount == 0)
    }

    @Test("恰好 30 分钟仍在容差内（与 DayBoundary.onsetTolerance 的 ≤ 同口径）")
    func onsetAtToleranceIsDocumented() {
        let base = SyntheticWhoop.documented(days: 5)
        let shifted = base.cycles.enumerated().map { index, cycle -> CycleRecord in
            guard index == 2 else { return cycle }
            return CycleRecord(
                cycleID: cycle.cycleID, start: cycle.start.addingTimeInterval(DayBoundary.onsetTolerance), end: cycle.end,
                timezoneOffset: cycle.timezoneOffset, strain: cycle.strain, scoreState: cycle.scoreState, updatedAt: cycle.updatedAt
            )
        }
        let result = Self.audit(SyntheticWhoop(cycles: shifted, sleeps: base.sleeps, recoveries: base.recoveries, appleDailies: base.appleDailies))
        #expect(result.checks[2].onset == .documented)
    }

    @Test("多数核对两种模型都对不上、只有个别周期碰巧符合文档：无法判定，不给「方向对」")
    func violationsOutweighingEvidenceAreUndetermined() {
        let base = SyntheticWhoop.documented(days: 10)
        // 第 1 个周期起整体错后 2 小时（start 与 end 一起挪）：入睡、recovery、strain 三项都两头不靠；只有第 0 个周期原样。
        let shift: TimeInterval = 2 * 3_600
        let shifted = base.cycles.enumerated().map { index, cycle -> CycleRecord in
            guard index >= 1 else { return cycle }
            return CycleRecord(
                cycleID: cycle.cycleID, start: cycle.start.addingTimeInterval(shift), end: cycle.end.map { $0.addingTimeInterval(shift) },
                timezoneOffset: cycle.timezoneOffset, strain: cycle.strain, scoreState: cycle.scoreState, updatedAt: cycle.updatedAt
            )
        }
        let result = Self.audit(SyntheticWhoop(cycles: shifted, sleeps: base.sleeps, recoveries: base.recoveries, appleDailies: base.appleDailies))
        #expect(result.documentedCount == 3)
        #expect(result.reversedCount == 0)
        #expect(result.violatedCount > result.documentedCount)
        #expect(result.verdict == .undetermined)
    }

    @Test("库里只有周期、没有睡眠与 recovery：无法判定")
    func cyclesWithoutSleepsAreUndetermined() {
        let base = SyntheticWhoop.documented(days: 5)
        let result = Self.audit(SyntheticWhoop(cycles: base.cycles, sleeps: [], recoveries: [], appleDailies: []))
        #expect(result.verdict == .undetermined)
        #expect(result.documentedCount == 0)
        #expect(result.reversedCount == 0)
    }

    @Test("旁证：文档模型下 strain 与同周期步数的秩相关高于与上一周期步数的")
    func strainCorrelatesWithSameWindowSteps() throws {
        let result = Self.audit(.documented(days: 40))
        let same = try #require(result.strainStepsSameWindow)
        let previous = try #require(result.strainStepsPreviousWindow)
        #expect(same > 0.5)
        #expect(same > previous)
    }
}
