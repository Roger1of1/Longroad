import Foundation
import FocusSession
import Testing
import VitalsCore
@testable import Experiment

@Suite("合格读段判定（规格 9.2 I_k，分析时做）")
struct UnitEligibilityTests {
    typealias Reason = UnitEligibility.Reason

    @Test("合格：EXOGENOUS / TRAVEL / TRANSIENT_IMMUNE 日、急性候选日、兜底截断、< 10 分钟都不合格")
    func exclusions() {
        let unit = ExperimentFixture.finishedUnit()
        // 基线：不排除的标签（WEEKEND / LATE / TRAINING / LUTEAL）不影响合格。
        let clean = UnitEligibility.evaluate(unit: unit, dayLabels: [.weekend, .late, .training, .luteal], acuteCandidateActive: false)
        #expect(clean == EligibilityVerdict(eligible: true, reasons: []))

        for label in [ContextLabel.exogenous, .travel, .transientImmune] {
            let verdict = UnitEligibility.evaluate(unit: unit, dayLabels: [label, .weekend], acuteCandidateActive: false)
            #expect(verdict == EligibilityVerdict(eligible: false, reasons: [Reason.label(label)]))
        }
        #expect(UnitEligibility.evaluate(unit: unit, dayLabels: [], acuteCandidateActive: true)
            == EligibilityVerdict(eligible: false, reasons: [Reason.acuteCandidate]))

        let truncated = ExperimentFixture.finishedUnit(effectiveMinutes: 15, truncatedByTimeout: true)
        #expect(UnitEligibility.evaluate(unit: truncated, dayLabels: [], acuteCandidateActive: false)
            == EligibilityVerdict(eligible: false, reasons: [Reason.truncatedByTimeout]))

        let short = ExperimentFixture.finishedUnit(effectiveMinutes: 9.99)
        #expect(UnitEligibility.evaluate(unit: short, dayLabels: [], acuteCandidateActive: false)
            == EligibilityVerdict(eligible: false, reasons: [Reason.tooShort]))
        // 恰 10 分钟合格（「未在开始 10 分钟内被用户结束」）。
        #expect(UnitEligibility.evaluate(unit: ExperimentFixture.finishedUnit(effectiveMinutes: 10), dayLabels: [], acuteCandidateActive: false).eligible)

        // 会话还没写结束字段：不合格（结局未定）。
        let open = ExperimentFixture.finishedUnit(effectiveMinutes: nil, truncatedByTimeout: nil)
        #expect(UnitEligibility.evaluate(unit: open, dayLabels: [], acuteCandidateActive: false)
            == EligibilityVerdict(eligible: false, reasons: [Reason.notEnded]))

        // 多条同时成立：原因按固定顺序全列（截断 → 过短 → 标签按 rawValue → 急性）。
        let everything = UnitEligibility.evaluate(
            unit: ExperimentFixture.finishedUnit(effectiveMinutes: 5, truncatedByTimeout: true),
            dayLabels: [.travel, .exogenous, .transientImmune], acuteCandidateActive: true
        )
        #expect(everything.reasons == [
            Reason.truncatedByTimeout, Reason.tooShort,
            Reason.label(.exogenous), Reason.label(.transientImmune), Reason.label(.travel),
            Reason.acuteCandidate,
        ])
        #expect(!everything.eligible)
    }

    @Test("合格判定用分析时的最新标签（次日改标 EXOGENOUS 后变不合格）")
    func usesLatestLabels() {
        // 开始时当日没有排除标签；次夜 R1 把当日改标 EXOGENOUS。
        let unit = ExperimentFixture.finishedUnit(labelsAtStart: ["WEEKEND"])
        #expect(UnitEligibility.evaluate(unit: unit, dayLabels: [.weekend], acuteCandidateActive: false).eligible)
        let relabeled = UnitEligibility.evaluate(unit: unit, dayLabels: [.weekend, .exogenous], acuteCandidateActive: false)
        #expect(!relabeled.eligible)
        #expect(relabeled.reasons == [Reason.label(.exogenous)])
        // 反过来：开始时带的排除标签后来被撤掉，以最新为准；开始时的标签只留作审计。
        let staleStart = ExperimentFixture.finishedUnit(labelsAtStart: ["TRAVEL"])
        #expect(UnitEligibility.evaluate(unit: staleStart, dayLabels: [], acuteCandidateActive: false).eligible)
        #expect(staleStart.labelsAtStart == ["TRAVEL"])
    }

    /// 单元的结束字段由 `recordSessionEnd` 写，合格判定与 `FocusSessionMachine.isEligibleReadingSegment` 必须同口径：
    /// 每半分钟扫一个结束时刻（含兜底之后的补记），每个读段两边的结论逐一相同。
    @Test("结束写入的有效时长与兜底截断，与 isEligibleReadingSegment 同口径")
    func recordSessionEndMatchesMachine() {
        let rhythms = [Rhythm(readingMinutes: 50, walkingMinutes: 5), Rhythm(readingMinutes: 25, walkingMinutes: 10)]
        let readings = ExperimentFixture.readingSession(rhythms: rhythms).plannedSegments.filter { $0.kind == .reading }
        func unit(_ k: Int) -> ExperimentUnit {
            ExperimentUnit(
                sessionID: ExperimentFixture.sessionID, readingIndex: k, plannedStart: readings[k].start, plannedEnd: readings[k].end,
                assignedReadingMinutes: rhythms[min(k, rhythms.count - 1)].readingMinutes, walkBeforeMinutes: nil,
                pWalk: nil, pInterval: nil, walkBeforeHigh: nil, intervalHigh: nil, carryWalkHigh: nil, carryIntervalHigh: nil,
                skipReason: nil, statusTier: .steady, cycleID: ExperimentFixture.cycleID, labelsAtStart: [], isRestDay: nil
            )
        }
        for minute in stride(from: 0.0, through: 200, by: 0.5) {
            let session = ExperimentFixture.endedReadingSession(rhythms: rhythms, endMinutes: minute)
            for (k, segment) in readings.enumerated() {
                var recorded = unit(k)
                recorded.recordSessionEnd(session)
                let verdict = UnitEligibility.evaluate(unit: recorded, dayLabels: [], acuteCandidateActive: false)
                #expect(verdict.eligible == FocusSessionMachine.isEligibleReadingSegment(segment, session: session))
                #expect((recorded.effectiveMinutes ?? -1) >= 0)
            }
        }
        // 抽具体值：第 40 分钟用户结束 → 读段 0 读了 40 分钟、未截断；读段 1 还没开始，有效 0 分钟。
        let session = ExperimentFixture.endedReadingSession(rhythms: rhythms, endMinutes: 40)
        var first = unit(0)
        first.recordSessionEnd(session)
        #expect(first.effectiveMinutes == 40 && first.truncatedByTimeout == false)
        var second = unit(1)
        second.recordSessionEnd(session)
        #expect(second.effectiveMinutes == 0 && second.truncatedByTimeout == false)
        // 兜底收尾：跑满 3 小时，末段读段（160–180）被截断。
        let timedOut = ExperimentFixture.endedReadingSession(rhythms: rhythms, endMinutes: 180, reason: .timeout)
        var last = unit(readings.count - 1)
        last.recordSessionEnd(timedOut)
        #expect(last.effectiveMinutes == 20 && last.truncatedByTimeout == true)
    }
}
