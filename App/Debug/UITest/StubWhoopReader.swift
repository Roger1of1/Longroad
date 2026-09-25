#if DEBUG
import Foundation
import Ingestion
import VitalsCore
import WhoopClient

/// UI 测试的 WHOOP 读取（裁定 R-P6-17）：什么都没有——结算得「没有数据」，回填每一类第一页即空、立即完成。不发任何网络请求。
struct StubWhoopReader: WhoopReading, WhoopBackfillReading {
    func recentCycles() async throws -> [CycleRecord] { [] }
    func recovery(forCycle cycleID: CycleID) async throws -> RecoveryRecord? { nil }
    func sleeps(start: Date, end: Date?) async throws -> [SleepRecord] { [] }
    func cycles(start: Date, end: Date?) async throws -> [CycleRecord] { [] }
    func workouts(start: Date, end: Date?) async throws -> [WhoopWorkoutRecord] { [] }

    func cyclePage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<CycleRecord> {
        WhoopPage(records: [], nextToken: nil)
    }

    func sleepPage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<SleepRecord> {
        WhoopPage(records: [], nextToken: nil)
    }

    func recoveryPage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<RecoveryRecord> {
        WhoopPage(records: [], nextToken: nil)
    }

    func workoutPage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<WhoopWorkoutRecord> {
        WhoopPage(records: [], nextToken: nil)
    }
}
#endif
