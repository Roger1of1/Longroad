import Foundation
import Ingestion
import VitalsCore

/// 按脚本答复的 WHOOP（阶段 7 Task 19 风险名单审查：真实结算编排器 + 真实场景服务的端到端测试用）。`recentCycles` 给当前这一页，
/// recovery 按周期查表，睡眠按区间过滤；追赶与训练都为空（历史由测试直接落库）。
actor ScriptedWhoop: WhoopReading {
    private var page: [CycleRecord] = []
    private var recoveries: [CycleID: RecoveryRecord] = [:]
    private var sleepRecords: [SleepRecord] = []

    /// 换成新的一页（进行中周期 + 刚闭合的上一个），并补上这一页的睡眠。
    func setPage(_ cycles: [CycleRecord], sleeps: [SleepRecord]) {
        page = cycles
        sleepRecords = sleeps
    }

    func setRecovery(_ recovery: RecoveryRecord) {
        recoveries[recovery.cycleID] = recovery
    }

    func recentCycles() async throws -> [CycleRecord] { page }

    func recovery(forCycle cycleID: CycleID) async throws -> RecoveryRecord? { recoveries[cycleID] }

    func sleeps(start: Date, end: Date?) async throws -> [SleepRecord] {
        sleepRecords.filter { record in
            guard record.end >= start else { return false }
            guard let end else { return true }
            return record.start < end
        }
    }

    func cycles(start: Date, end: Date?) async throws -> [CycleRecord] { [] }

    func workouts(start: Date, end: Date?) async throws -> [WhoopWorkoutRecord] { [] }
}
