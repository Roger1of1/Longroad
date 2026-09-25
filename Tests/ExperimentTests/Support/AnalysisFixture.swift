import Foundation
import FocusSession
import VitalsCore
@testable import Experiment

/// 表驱动的手工单元（金标准与小算例用）：一行 = 日、会话、读段序号、两因子的 p 与水平、坡度档、休息日、三个结局、排除原因。
///
/// 构造口径与 `ExperimentPlanner` 一致：k = 0 没有走动（`walkBeforeMinutes` nil）；carry = 同会话上一行的水平；
/// p 与水平全 nil 的会话记 `skipReason = .userOverride`。起点 = 夹具起点 + 日 · 24 h + 同日第几场 · 4 h + k · 30 min，
/// 所以按 (plannedStart, sessionID, k) 排序与按 (日, 会话, k) 排序一致（Python 参考实现按后者排）。
///
/// 阶段 7 Task 8：每个单元都被提示（π = 1、走动段开始 = 计划终点）、读到了走动段开始，自评都是走动段开始后 1 分钟的 `.segmentPrompt`
/// 窗内应答——主分析集 = 全部合格且有自评的单元，与 `analysis-v1` 的口径逐位相同（金标准不变）。
enum AnalysisFixture {
    enum Exclusion: Sendable {
        /// 当日周期带 EXOGENOUS。
        case exogenous
        /// 会话被 3 小时兜底截断。
        case truncated
        /// 当日急性候选激活。
        case acute
    }

    struct Row: Sendable {
        var day: Int
        var session: Int
        var k: Int
        var pWalk: Double?
        var walk: Int?
        var pInterval: Double?
        var interval: Int?
        var tier: StatusTier?
        var rest: Bool?
        var rating: Int?
        var hr: Double?
        var coverage: Double?
        var exclusion: Exclusion?
    }

    struct Built: Sendable {
        var units: [ExperimentUnit]
        var dayIndex: [String: Int]
        var dayLabels: [String: Set<ContextLabel>]
        var acuteCycles: Set<String>

        func inputs(
            nextCycleDeviation: [String: Double] = [:],
            morningDeviation: [String: Double] = [:],
            alcoholAnswers: [String: Bool]? = nil
        ) -> AnalysisInputs {
            AnalysisInputs(
                units: units,
                dayLabels: dayLabels,
                acuteCandidateCycles: acuteCycles,
                nextCycleDeviation: nextCycleDeviation,
                morningDeviation: morningDeviation,
                alcoholAnswers: alcoholAnswers,
                unitDayIndex: dayIndex
            )
        }
    }

    static func row(
        _ day: Int, _ session: Int, _ k: Int,
        _ pWalk: Double?, _ walk: Int?, _ pInterval: Double?, _ interval: Int?,
        _ tier: StatusTier?, _ rest: Bool?, _ rating: Int?, _ hr: Double?, _ coverage: Double?,
        _ exclusion: Exclusion? = nil
    ) -> Row {
        Row(
            day: day, session: session, k: k, pWalk: pWalk, walk: walk, pInterval: pInterval, interval: interval,
            tier: tier, rest: rest, rating: rating, hr: hr, coverage: coverage, exclusion: exclusion
        )
    }

    /// 周期 id："c" + 两位日序号（与 Python 参考实现的 "c%02d" 相同）。
    static func cycleID(day: Int) -> String {
        day < 10 ? "c0\(day)" : "c\(day)"
    }

    static func build(_ rows: [Row]) -> Built {
        var built = Built(units: [], dayIndex: [:], dayLabels: [:], acuteCycles: [])
        var slots: [Int: [Int]] = [:]                    // 日 → 当日出现过的会话（按出现顺序）
        var previousInSession: [Int: Row] = [:]
        for row in rows {
            var sessions = slots[row.day] ?? []
            if !sessions.contains(row.session) { sessions.append(row.session) }
            slots[row.day] = sessions
            let slot = sessions.firstIndex(of: row.session) ?? 0
            let start = ExperimentFixture.start.addingTimeInterval(Double(row.day) * 86_400 + Double(slot) * 14_400 + Double(row.k) * 1_800)
            let previous = row.k == 0 ? nil : previousInSession[row.session]
            let cycle = cycleID(day: row.day)
            let skipped = row.pWalk == nil && row.pInterval == nil
            var unit = ExperimentUnit(
                sessionID: ExperimentFixture.sessionID(row.session),
                readingIndex: row.k,
                plannedStart: start,
                plannedEnd: start.addingTimeInterval(25 * 60),
                assignedReadingMinutes: row.interval == 1 ? 25 : 50,
                walkBeforeMinutes: row.k == 0 ? nil : (row.walk == 1 ? 10 : 5),
                pWalk: row.pWalk,
                pInterval: row.pInterval,
                walkBeforeHigh: row.walk.map { $0 == 1 },
                intervalHigh: row.interval.map { $0 == 1 },
                carryWalkHigh: previous?.walk.map { $0 == 1 },
                carryIntervalHigh: previous?.interval.map { $0 == 1 },
                skipReason: skipped ? .userOverride : nil,
                statusTier: row.tier,
                cycleID: cycle,
                labelsAtStart: [],
                isRestDay: row.rest,
                promptDecision: PromptDecision(
                    unitID: "\(ExperimentFixture.sessionID(row.session).uuidString)#\(row.k)",
                    walkStart: start.addingTimeInterval(25 * 60), probability: 1, prompted: true
                )
            )
            unit.effectiveMinutes = 25
            unit.truncatedByTimeout = row.exclusion == .truncated
            unit.readingCompleted = true
            if let rating = row.rating {
                unit.recordRating(rating, source: .segmentPrompt, at: start.addingTimeInterval(26 * 60), delayMinutes: 1)
            }
            unit.hrElevationBPM = row.hr
            unit.hrCoverage = row.coverage
            built.units.append(unit)
            built.dayIndex[unit.unitID] = row.day
            switch row.exclusion {
            case .exogenous: built.dayLabels[cycle, default: []].insert(.exogenous)
            case .acute: built.acuteCycles.insert(cycle)
            case .truncated, nil: break
            }
            previousInSession[row.session] = row
        }
        return built
    }

    /// 复制一个单元，只换计划时写的 p 与水平（`let` 字段），其余照抄（固定因子测试用）。
    static func replacingWalk(_ unit: ExperimentUnit, pWalk: Double?, walkBeforeHigh: Bool?) -> ExperimentUnit {
        var copy = ExperimentUnit(
            sessionID: unit.sessionID, readingIndex: unit.readingIndex, plannedStart: unit.plannedStart, plannedEnd: unit.plannedEnd,
            assignedReadingMinutes: unit.assignedReadingMinutes, walkBeforeMinutes: unit.walkBeforeMinutes,
            pWalk: pWalk, pInterval: unit.pInterval, walkBeforeHigh: walkBeforeHigh, intervalHigh: unit.intervalHigh,
            carryWalkHigh: unit.carryWalkHigh, carryIntervalHigh: unit.carryIntervalHigh, skipReason: unit.skipReason,
            statusTier: unit.statusTier, cycleID: unit.cycleID, labelsAtStart: unit.labelsAtStart, isRestDay: unit.isRestDay,
            timezoneOffset: unit.timezoneOffset, promptDecision: unit.promptDecision
        )
        copy.effectiveMinutes = unit.effectiveMinutes
        copy.readingCompleted = unit.readingCompleted
        copy.promptAnswered = unit.promptAnswered
        copy.truncatedByTimeout = unit.truncatedByTimeout
        copy.rating = unit.rating
        copy.ratingAt = unit.ratingAt
        copy.ratingDelayMinutes = unit.ratingDelayMinutes
        copy.ratingSource = unit.ratingSource
        copy.hrElevationBPM = unit.hrElevationBPM
        copy.hrCoverage = unit.hrCoverage
        copy.hrBaselineBPM = unit.hrBaselineBPM
        copy.hrFinalizedAt = unit.hrFinalizedAt
        copy.walkBeforeSteps = unit.walkBeforeSteps
        copy.walkAdopted = unit.walkAdopted
        return copy
    }
}
