import Foundation
import FocusSession
import VitalsCore
@testable import Experiment

/// 浮点近似比较，容差显式写出（阶段 4 计划 Global Constraints「浮点断言」）。
func isApproximatelyEqual(_ a: Double, _ b: Double, tolerance: Double) -> Bool {
    abs(a - b) <= tolerance
}

/// 实验夹具：固定起点 2026-03-01 10:00 (+08:00)（与 FocusSessionTests 同值），全部时刻用「起点 + 分钟」的秒级算术，不经日历。
enum ExperimentFixture {
    static let start = Date(timeIntervalSince1970: 1_772_330_400)
    static let sessionID = UUID(uuidString: "6F0C5B1E-0000-4000-8000-00000000A001") ?? UUID()
    static let seed: UInt64 = 0x0123_4567_89AB_CDEF
    static let cycleID = "cycle-20260301"

    /// 起点后 `minutes` 分钟。
    static func at(_ minutes: Double) -> Date {
        start.addingTimeInterval(minutes * 60)
    }

    /// 由整数计数器确定性构造的会话 id（前 8 字节 = 计数器小端，版本 / 变体位按 RFC 4122 v4 摆放）。
    /// 低熵的顺序 id 是对 FNV-1a + SplitMix64 混合质量的保守检验。
    static func sessionID(_ counter: Int) -> UUID {
        let v = UInt64(truncatingIfNeeded: counter)
        func byte(_ shift: UInt64) -> UInt8 { UInt8(truncatingIfNeeded: v >> shift) }
        return UUID(uuid: (
            byte(0), byte(8), byte(16), byte(24), byte(32), byte(40), 0x40, byte(48),
            0x80, byte(56), 0, 0, 0, 0, 0, 0
        ))
    }

    /// 实验上下文；缺省 = 读书、实验开启、缓坡、非急性、无覆盖、两因子随机。
    static func context(
        enabled: Bool = true,
        seed: UInt64 = seed,
        kind: FocusKind = .reading,
        tier: StatusTier? = .steady,
        acute: Bool = false,
        userOverride: Rhythm? = nil,
        explicitRhythm: Rhythm? = nil,
        tableRhythm: Rhythm? = nil,
        factorModes: [ExperimentFactor: FactorMode] = [:],
        dayLabels: Set<ContextLabel> = [.weekend, .late],
        isRestDay: Bool? = true,
        timezoneOffset: TimeInterval? = nil,
        firstReadingMinutes: Int? = nil
    ) -> ExperimentContext {
        ExperimentContext(
            enabled: enabled,
            seed: seed,
            kind: kind,
            statusTier: tier,
            acuteCandidateActive: acute,
            userOverride: userOverride,
            explicitRhythm: explicitRhythm,
            tableRhythm: tableRhythm ?? Rhythm.standard(for: tier),
            factorModes: factorModes,
            cycleID: cycleID,
            dayLabels: dayLabels,
            isRestDay: isRestDay,
            timezoneOffset: timezoneOffset,
            firstReadingMinutes: firstReadingMinutes
        )
    }

    /// 按每对节奏预排的读书会话（与 `FocusSessionMachine.plannedSegments(kind:start:rhythms:)` 同一段表）。
    static func readingSession(rhythms: [Rhythm], id: UUID = sessionID) -> FocusSessionState {
        FocusSessionState(
            id: id, kind: .reading, start: start, rhythm: rhythms[0], statusTier: .steady,
            plannedSegments: FocusSessionMachine.plannedSegments(kind: .reading, start: start, rhythms: rhythms)
        )
    }

    /// 已在 `minutes` 分钟时以 `reason` 结束的读书会话。
    static func endedReadingSession(rhythms: [Rhythm], endMinutes: Double, reason: EndReason = .user) -> FocusSessionState {
        var session = readingSession(rhythms: rhythms)
        FocusSessionMachine.end(&session, at: at(endMinutes), reason: reason)
        return session
    }

    /// 已写结束字段的合格单元（25 分钟读段、未截断），供合格判定的测试逐项破坏。
    static func finishedUnit(effectiveMinutes: Double? = 25, truncatedByTimeout: Bool? = false, labelsAtStart: [String] = []) -> ExperimentUnit {
        var unit = ExperimentUnit(
            sessionID: sessionID, readingIndex: 1, plannedStart: at(30), plannedEnd: at(55),
            assignedReadingMinutes: 25, walkBeforeMinutes: 5, pWalk: 0.5, pInterval: 0.5,
            walkBeforeHigh: false, intervalHigh: true, carryWalkHigh: nil, carryIntervalHigh: true,
            skipReason: nil, statusTier: .steady, cycleID: cycleID, labelsAtStart: labelsAtStart, isRestDay: false
        )
        unit.effectiveMinutes = effectiveMinutes
        unit.truncatedByTimeout = truncatedByTimeout
        return unit
    }
}
